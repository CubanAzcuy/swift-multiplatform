#!/bin/bash
# Builds the program of the unit tests and runs them on this Linux computer, without a window. README.md says how.
#   run-linux.sh [-n] [Class or Class.test ...]       -n: no build.     SWIFT_FLAGS: more for swift build
set -uo pipefail
cd "$(dirname "$0")"; BUILD=1
[ "${1:-}" != -n ] || { BUILD=0; shift; }
export COMPOSE_PLATFORM=linux; SCRATCH=${SCRATCH:-$PWD/.build/linux}; OUT=$SCRATCH/results.txt
if [ $BUILD = 1 ]; then
  python3 -I generate.py linux || exit 1
  swift build --product UiTests --scratch-path "$SCRATCH" -Xswiftc -enable-testing ${SWIFT_FLAGS:-} || exit 1
fi
PROGRAM=$(swift build --scratch-path "$SCRATCH" --show-bin-path)/UiTests
: >"$OUT"; AFTER=()
while :; do
  "$PROGRAM" ${AFTER[@]+"${AFTER[@]}"} "$@" >>"$OUT" 2>&1 && break
  # It ended in the middle of a test: that one crashed (or hung), the rest goes on.
  LAST=$(grep -a '^MCTEST RUN' "$OUT" | tail -1 | cut -d' ' -f3)
  [ -n "$LAST" ] && [ "${AFTER[1]:-}" != "$LAST" ] || break
  echo "MCTEST CRASH $LAST" >>"$OUT"; AFTER=(--after "$LAST")
done
grep -aE '^MCTEST (WHY|FAIL|CRASH)' "$OUT" | cut -c1-400
count() { grep -ac "^MCTEST $1 " "$OUT"; }
echo "$(count RUN) ran: $(count PASS) passed, $(count FAIL) failed, $(count CRASH) crashed; $(count SKIP) skipped. All lines: $OUT"
grep -q '^MCTEST DONE' "$OUT" && [ "$(count FAIL)" = 0 ] && [ "$(count CRASH)" = 0 ]
