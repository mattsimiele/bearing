#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
mkdir -p "$root/ios/ci_scripts"
cp Info.plist "$root/ios/"
cp ci_scripts/ci_post_clone.sh "$root/ios/ci_scripts/"
hook="$root/ios/ci_scripts/ci_post_clone.sh"
export CI_PRIMARY_REPOSITORY_PATH="$root" CI_BRANCH=main
unset CI_TAG CI_PULL_REQUEST_NUMBER BEARING_EXEMPT_ENCRYPTION_CONFIRMED
for input in CI_BRANCH=feature CI_BRANCH= CI_PULL_REQUEST_NUMBER=7 CI_TAG=release; do
    if env "$input" "$hook" >/dev/null 2>&1; then echo "Unexpectedly accepted $input"; exit 1; fi
done
# Metadata available during cloning varies by action. Neither invocation should
# require a team ID, build number or a particular spelling of the Cloud flag.
env -i PATH=/usr/bin:/bin CI_BRANCH=main "$hook"
CI_XCODE_CLOUD=true CI_BRANCH=refs/heads/main "$hook"
cmp Info.plist "$root/ios/Info.plist"
if [[ $(uname -s) == Darwin ]]; then
    plutil -lint Bearing.xcodeproj/project.pbxproj
    BEARING_EXEMPT_ENCRYPTION_CONFIRMED=YES "$hook"
    [[ $(plutil -extract ITSAppUsesNonExemptEncryption raw "$root/ios/Info.plist") == false ]]
fi
echo "Cloud preparation checks passed."
