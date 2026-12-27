#!/bin/bash
# Xcode Cloud runs this hook in a disposable checkout before resolving signing.
set -euo pipefail
fail() { echo "Bearing: $*" >&2; exit 1; }
[[ "${CI_XCODE_CLOUD:-}" == TRUE ]] || fail "Run only in Xcode Cloud."
[[ "${CI_BRANCH:-}" == main && -z "${CI_PULL_REQUEST_NUMBER:-}" && -z "${CI_TAG:-}" ]] ||
    fail "This internal distribution workflow accepts main branch builds only."
[[ "${CI_TEAM_ID:-}" =~ ^[A-Z0-9]{10}$ ]] || fail "Select your paid development team."
[[ "${CI_BUILD_NUMBER:-}" =~ ^[1-9][0-9]*$ ]] || fail "Missing Cloud build number."
[[ "${CI_BUNDLE_ID:-net.simiele.bearing}" == net.simiele.bearing ]] || fail "Check the Bearing app record."
cd "${CI_PRIMARY_REPOSITORY_PATH:?Missing checkout}/ios"
project=Bearing.xcodeproj/project.pbxproj
grep -q 'PRODUCT_BUNDLE_IDENTIFIER = net.simiele.bearing;' "$project" || fail "Incorrect bundle identifier."
# The team and sequential number come from Apple. No developer account credentials in Git.
[[ $(grep -c 'CODE_SIGN_STYLE = Automatic;' "$project") == 2 ]] || fail "Check signing in Debug and Release."
temp=$(mktemp)
trap 'rm -f "$temp"' EXIT
sed -E "s/DEVELOPMENT_TEAM = [^;]*;[ ]*//g; s/CODE_SIGN_STYLE = Automatic;/CODE_SIGN_STYLE = Automatic; DEVELOPMENT_TEAM = $CI_TEAM_ID;/g; s/CURRENT_PROJECT_VERSION = [0-9]+;/CURRENT_PROJECT_VERSION = $CI_BUILD_NUMBER;/g" "$project" > "$temp"
[[ $(grep -c "CURRENT_PROJECT_VERSION = $CI_BUILD_NUMBER;" "$temp") == 2 ]] || fail "Check build settings."
cat "$temp" > "$project"
# Set only after the account holder confirms the Apple export classification.
if [[ "${BEARING_EXEMPT_ENCRYPTION_CONFIRMED:-}" == YES ]]; then
    /usr/libexec/PlistBuddy -c 'Add :ITSAppUsesNonExemptEncryption bool false' Info.plist
fi
echo "Prepared Bearing internal build $CI_BUILD_NUMBER."
