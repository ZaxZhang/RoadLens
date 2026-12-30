#!/bin/bash
# Build the app, then boot fresh simulator devices (never existing user devices).
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -version
xcrun simctl list runtimes
xcodebuild -project RoadLens.xcodeproj -scheme RoadLens \
  -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$PWD/.build/simulator" CODE_SIGNING_ALLOWED=NO build
app="$PWD/.build/simulator/Build/Products/Debug-iphonesimulator/RoadLens.app"
bundle=com.personal.roadlens.app
out="$PWD/.build/screenshots"
mkdir -p "$out"
xcrun swiftc Scripts/CheckScreenshot.swift -o .build/check-screenshot
xcrun simctl list runtimes -j > .build/runtimes.json
udid=""
cleanup() {
  if [[ -n "$udid" ]]; then
    xcrun simctl shutdown "$udid" || true
    xcrun simctl delete "$udid" || true
    udid=""
  fi
}
trap cleanup EXIT
failed=0
launch_preview() {
  xcrun simctl launch --terminate-running-process "$udid" "$bundle" -AppleLanguages '(zh-Hans)' \
    -PreviewRecognition "$recognition" -PreviewWide "$wide" -PreviewDemo "$demo" -preferFocus "$focus" -appearance "$theme" -minimalFocus "$minimal" -mapExpanded "$expanded" \
    -musicLink "$playlist" -musicName "通勤歌单"
}
for model in iPhone-17 "iPhone-SE-3rd-generation" iPhone-17-Pro-Max; do
  if [[ "${SIM_DEVICE:-all}" != all && "${SIM_DEVICE:-all}" != "$model" ]]; then continue; fi
  runtime=$(python3 - "$model" <<'PY'
import json, sys
runtimes = [r for r in json.load(open(".build/runtimes.json"))["runtimes"]
            if r["isAvailable"] and ".iOS-" in r["identifier"]]
for r in sorted(runtimes, key=lambda r: list(map(int, r["version"].split("."))), reverse=True):
    supported = r.get("supportedDeviceTypes", [])
    if not supported or any(d["identifier"].endswith("."+sys.argv[1]) for d in supported):
        print(r["identifier"])
        break
else:
    sys.exit("No installed iOS runtime for "+sys.argv[1])
PY
)
  echo "Testing $model on $runtime"
  udid=$(xcrun simctl create "RoadLens-$model" "com.apple.CoreSimulator.SimDeviceType.$model" "$runtime")
  xcrun simctl bootstatus "$udid" -b
  xcrun simctl install "$udid" "$app"
  # A public landmark, never a tester's location.
  xcrun simctl privacy "$udid" grant location "$bundle"
  xcrun simctl location "$udid" set 31.2397,121.4900
  for scene in recognition recognitionWide start landscape night demo wide focus expanded minimal; do
    if [[ "${REVIEW_ONLY:-false}" == true && "$scene" != recognition* ]]; then continue; fi
    recognition=NO; wide=NO; demo=NO; focus=NO; theme=1; expanded=NO; minimal=NO; playlist=""
    case "$scene" in
      recognition) recognition=YES ;;
      recognitionWide) recognition=YES; wide=YES; theme=2 ;;
      landscape) wide=YES; playlist="https://music.163.com/playlist?id=123" ;;
      expanded) wide=YES; expanded=YES ;;
      minimal) wide=YES; demo=YES; focus=YES; minimal=YES; theme=2 ;;
      night) wide=YES; theme=2 ;;
      demo) demo=YES ;;
      wide) wide=YES; demo=YES ;;
      focus) wide=YES; demo=YES; focus=YES; theme=2 ;;
    esac
    launch_preview
    file="$out/$model-$scene.png"
    # Cold MapKit launches may show only the launch screen on a busy host.
    # Allow a second launch and preserve the other scenes for diagnosis.
    for ((attempt=1; attempt<=16; ++attempt)); do
      sleep 7
      xcrun simctl io "$udid" screenshot "$file"
      if .build/check-screenshot "$file"; then
        sleep 4
        xcrun simctl io "$udid" screenshot "$file"
        if .build/check-screenshot "$file"; then break; fi
      fi
      if [[ "$attempt" == 8 ]]; then
        launch_preview
      elif [[ "$attempt" == 16 ]]; then
        echo "No usable preview for $model $scene" >&2
        failed=1
      fi
    done
    xcrun simctl terminate "$udid" "$bundle" || true
  done
  cleanup
done
exit "$failed"
