#!/bin/bash
# Dry run in a throwaway checkout. This never uploads a build or uses a signing key.
set -euo pipefail
cd "$(dirname "$0")"
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
mkdir -p "$root/ios"
cp -R Bearing.xcodeproj Info.plist "$root/ios/"
export CI_PRIMARY_REPOSITORY_PATH="$root" CI_XCODE_CLOUD=TRUE CI_BRANCH=main CI_TEAM_ID=TEST000000 CI_BUILD_NUMBER=57 CI_BUNDLE_ID=net.simiele.bearing
unset CI_TAG CI_PULL_REQUEST_NUMBER BEARING_EXEMPT_ENCRYPTION_CONFIRMED
hook=./ci_scripts/ci_post_clone.sh
for input in CI_BRANCH=feature CI_TEAM_ID=wrong CI_BUILD_NUMBER=0 CI_PULL_REQUEST_NUMBER=7 CI_TAG=release CI_BUNDLE_ID=wrong; do
    if env "$input" "$hook" >/dev/null 2>&1; then echo "Unexpectedly accepted $input"; exit 1; fi
done
"$hook"
"$hook"
file="$root/ios/Bearing.xcodeproj/project.pbxproj"
[[ $(grep -o 'DEVELOPMENT_TEAM = TEST000000;' "$file" | wc -l | tr -d ' ') == 2 ]]
[[ $(grep -c 'CURRENT_PROJECT_VERSION = 57;' "$file") == 2 ]]
cmp Info.plist "$root/ios/Info.plist"
if [[ $(uname -s) == Darwin ]]; then
    plutil -lint "$file"
    BEARING_EXEMPT_ENCRYPTION_CONFIRMED=YES "$hook"
    [[ $(plutil -extract ITSAppUsesNonExemptEncryption raw "$root/ios/Info.plist") == false ]]
fi
echo "Cloud preparation checks passed."
