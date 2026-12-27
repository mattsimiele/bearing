#!/bin/sh
# Apple manages signing and build numbering. Do not rewrite the Xcode project.
set -eu
case "${CI_BRANCH:-}" in
  main|refs/heads/main) ;;
  *) echo "error: Bearing distribution requires a main branch build." >&2; exit 2 ;;
esac
if [ -n "${CI_PULL_REQUEST_NUMBER:-}" ] || [ -n "${CI_TAG:-}" ]; then
  echo "error: This distribution workflow does not accept pull requests or tags." >&2
  exit 2
fi

# Opt in only after the account holder confirms export classification.
if [ "${BEARING_EXEMPT_ENCRYPTION_CONFIRMED:-}" = YES ]; then
  plist="${CI_PRIMARY_REPOSITORY_PATH:?Missing checkout}/ios/Info.plist"
  /usr/bin/plutil -replace ITSAppUsesNonExemptEncryption -bool NO "$plist"
fi
echo "Bearing: using Xcode Cloud automatic signing and build numbering."
