#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
python3 -B Scripts/test_events.py
# plist parsers may silently accept two objects with the same Xcode identifier.
awk '
  /=[[:space:]]*\{[[:space:]]*isa[[:space:]]*=/ && length($1) == 24 {
    if (seen[$1]++) { print "Duplicate Xcode object: " $1 > "/dev/stderr"; bad = 1 }
  }
  END { exit bad }
' RoadLens.xcodeproj/project.pbxproj
swiftc -frontend -parse RoadLens/*.swift RoadLens/{Core,Services,Views}/*.swift
swiftc -swift-version 5 -O RoadLens/Core/*.swift Tests/main.swift -o .build/road-tests
.build/road-tests
if [[ "$(uname -s)" == Darwin ]]; then
  xcrun --sdk macosx swift Scripts/CheckModel.swift
  xcrun coremlcompiler compile RoadLens/Resources/RoadObjects.mlmodel .build
  xcrun coremlcompiler compile RoadLens/Resources/RoadReview.mlmodel .build
  xcrun --sdk macosx swiftc -swift-version 5 -target "$(uname -m)-apple-macos14.0" \
    RoadLens/Core/*.swift RoadLens/Services/{Recorder,VideoStamp,VideoReview,StreetVision,Detector}.swift Scripts/CheckRecording.swift \
    -o .build/check-recording
  .build/check-recording
fi
