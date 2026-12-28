#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -frontend -parse RoadLens/*.swift RoadLens/{Core,Services,Views}/*.swift
swiftc -swift-version 5 -O RoadLens/Core/*.swift Tests/main.swift -o .build/road-tests
.build/road-tests
if [[ "$(uname -s)" == Darwin ]]; then
  xcrun --sdk macosx swift Scripts/CheckModel.swift
fi
