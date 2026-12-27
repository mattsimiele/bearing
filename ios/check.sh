#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./test-cloud.sh
./test-model.sh
./test-session.sh
plutil -lint PrivacyInfo.xcprivacy
archive="$(mktemp -d)/Bearing.xcarchive"
xcodebuild -project Bearing.xcodeproj -scheme Bearing -configuration Release -destination 'generic/platform=iOS' -archivePath "$archive" CODE_SIGNING_ALLOWED=NO archive
app="$archive/Products/Applications/Bearing.app"
test -f "$app/Bearing"
test -f "$app/Assets.car"
plutil -lint "$app/PrivacyInfo.xcprivacy"
plutil -extract NSCalendarsFullAccessUsageDescription raw "$app/Info.plist"
bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")
test "$bundle" = net.simiele.bearing
sdk=$(plutil -extract DTSDKName raw "$app/Info.plist")
echo "Checked unsigned Release archive for $bundle on $sdk"
xcodebuild -project Bearing.xcodeproj -scheme Bearing -configuration Debug -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
widget="$app/PlugIns/BearingWidget.appex"
test -f "$widget/BearingWidget"
test "$(plutil -extract CFBundleIdentifier raw "$widget/Info.plist")" = net.simiele.bearing.widget
for field in CFBundleVersion CFBundleShortVersionString BearingWidgetGroup; do
    test "$(plutil -extract "$field" raw "$widget/Info.plist")" = "$(plutil -extract "$field" raw "$app/Info.plist")"
done
