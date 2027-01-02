#!/bin/sh
# Runs ComposeLint on the fixtures and compares what it reports with expected.txt; then the baseline, and the
# .swiftlint.yml rules where SwiftLint is installed.
#   sh Tools/ComposeLintTests/run.sh
cd "$(dirname "$0")" || exit 2
out=$(mktemp -d) || exit 2
trap 'rm -rf "$out" baseline.tmp' EXIT
failed=0

lint() { swift ../ComposeLint.swift --allow-locals LocalAllowed "$@" Clean.swift Defaults.swift IgnoredFile.swift Loops.swift Rules.swift SwiftUIFile.swift; }

lint > "$out/findings.txt" 2>/dev/null
status=$?
[ "$status" = 1 ] || { echo "FAIL: exit status $status, expected 1"; failed=1; }
diff -u expected.txt "$out/findings.txt" || { echo "FAIL: findings differ"; failed=1; }

# The baseline names files from its own folder, without line numbers, and hides everything it lists.
lint --write-baseline baseline.tmp >/dev/null 2>&1 || { echo "FAIL: --write-baseline"; failed=1; }
grep -q '^Rules.swift:ModifierNaming:' baseline.tmp || { echo "FAIL: baseline paths"; failed=1; }
left=$(lint --baseline baseline.tmp 2>/dev/null) || { echo "FAIL: --baseline exit status"; failed=1; }
[ -z "$left" ] || { echo "FAIL: reported despite the baseline:"; echo "$left"; failed=1; }

if command -v swiftlint >/dev/null 2>&1; then
    swiftlint lint --quiet --no-cache --config ../../.swiftlint.yml Defaults.swift 2>/dev/null |
        sed -nE 's/^.*:([0-9]+):[0-9]+: .*\((compose_[a-z_]+)\)$/\1 \2/p' | sort -n > "$out/swiftlint.txt"
    diff -u swiftlint-expected.txt "$out/swiftlint.txt" || { echo "FAIL: .swiftlint.yml rules differ"; failed=1; }
else
    echo "SwiftLint not installed: its rules were not checked"
fi

[ "$failed" = 0 ] && echo "ComposeLint tests passed"
exit "$failed"
