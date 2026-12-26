#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./test-model.sh
xcodebuild -project Bearing.xcodeproj -scheme Bearing -configuration Debug -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Bearing.xcodeproj -scheme Bearing -configuration Debug -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
