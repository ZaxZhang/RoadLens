#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != Darwin ]] || ! xcrun --find xcodebuild >/dev/null 2>&1; then
    echo "请在已安装完整 Xcode 的 Mac 上运行，或使用随附的 macOS 工作流。" >&2
    exit 1
fi
build="$PWD/.build/ios"
stage="$(mktemp -d "$PWD/.package.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
xcodebuild -project RoadLens.xcodeproj -scheme RoadLens -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$build" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
app="$build/Build/Products/Release-iphoneos/RoadLens.app"
test -x "$app/RoadLens"
test -d "$app/RoadObjects.mlmodelc"
test -d "$app/RoadReview.mlmodelc"
plutil -lint "$app/Info.plist"
mkdir -p "$stage/Payload"
ditto "$app" "$stage/Payload/RoadLens.app"
(cd "$stage" && /usr/bin/zip -qry -y RoadLens-unsigned.ipa Payload)
unzip -tq "$stage/RoadLens-unsigned.ipa"
mv "$stage/RoadLens-unsigned.ipa" .build/
echo "已生成 .build/RoadLens-unsigned.ipa，签名后才能安装。"
