#!/bin/bash
set -euo pipefail
[[ "${CI_XCODE_CLOUD:-}" == TRUE && "${CI_BRANCH:-}" == main && -z "${CI_PULL_REQUEST_NUMBER:-}" ]] || exit 1
cd "${CI_PRIMARY_REPOSITORY_PATH:?Missing checkout}/ios"
export SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"
./test-session.sh
./test-model.sh
