#!/bin/bash
# Builds the app of the unit tests and runs them on a phone. README.md says how.
#   run.sh [-s serial] [-d dpi] [-n] [filter]        filter: classes or Class.test, comma separated; -n: no build
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); cd "$HERE"
SERIAL=${ANDROID_SERIAL:-}; DPI=480; BUILD=1
while getopts s:d:n o; do case $o in s) SERIAL=$OPTARG ;; d) DPI=$OPTARG ;; n) BUILD=0 ;; *) exit 2 ;; esac; done
shift $((OPTIND - 1))
[ -n "$SERIAL" ] || { echo "Which phone? -s <serial> or ANDROID_SERIAL (adb devices)."; exit 2; }
python3 -I generate.py
if [ $BUILD = 1 ]; then
  export SWIFT_FLAGS="${SWIFT_FLAGS:-} -Xswiftc -enable-testing"
  COMPOSE=${SWIFT_MULTIPLATFORM:-}
  [ -n "$COMPOSE" ] || COMPOSE=${SWIFT_MULTIPLATFORM_LOCAL:+$SWIFT_MULTIPLATFORM_LOCAL/swift-multiplatform-tools/Android/compose-android}
  ${COMPOSE:-swift-multiplatform android} build
fi
exec python3 -I host.py "$SERIAL" "$DPI" "${1:-}"
