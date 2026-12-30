#!/bin/bash
# The runtime, Molecule and stand-in tests on WebAssembly, run under WasmKit.
#
#   Tools/test-wasm.sh [--release] [--build-dir DIR] [--build-only | --run-only]
#
# Needs a swift.org toolchain (swiftly) with its WebAssembly SDK; Xcode's compiler can't build for WebAssembly.
# The package's test targets also hold what can't build there, so this makes a package of its own that links the
# files that can. Tools/wasm-expected.txt lists the files left out and the tests that fail, each with its cause.
# Exits 1 on any other failure, on a listed test that passes or didn't run, and on a list entry that no longer fits.
#
# SWIFT, WASMKIT and SWIFT_WASM_SDK override what is found; SWIFT_MULTIPLATFORM_LOCAL works as for any build.
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
mode=debug
build=1 run=1
out="$root/.build/wasm-tests"
while [ $# -gt 0 ]; do
    case "$1" in
        --release) mode=release ;;
        --build-only) run=0 ;;
        --run-only) build=0 ;;
        --build-dir) mkdir -p "$2" && out="$(cd "$2" && pwd)"; shift ;;
        *) echo "usage: $0 [--release] [--build-dir DIR] [--build-only | --run-only]" >&2; exit 2 ;;
    esac
    shift
done
expected="$root/Tools/wasm-expected.txt"
targets="SwiftMultiplatformRuntimeTests SwiftMultiplatformMoleculeTests SwiftMultiplatformFoundationTests"

[ -x "$HOME/.swiftly/bin/swift" ] && PATH="$HOME/.swiftly/bin:$PATH"
swift="${SWIFT:-swift}"
wasmkit="${WASMKIT:-wasmkit}"
sdk="${SWIFT_WASM_SDK:-$("$swift" sdk list 2>/dev/null | grep -E '_wasm$' | tail -1)}"
[ -n "$sdk" ] || { echo "No WebAssembly SDK: see 'swift sdk list'" >&2; exit 2; }
command -v "$wasmkit" >/dev/null || { echo "No wasmkit (it comes with the swift.org toolchain)" >&2; exit 2; }

# The package: links, made anew each time so that new and removed files are seen. The build folder is kept.
package="$out/package"
rm -rf "$package"
problems=0
skipped_files="$(awk -v m="$mode" '$1 == "skip" && ($2 == m || $2 == "both") { print $3 }' "$expected")"
for file in $(awk '$1 == "skip" { print $3 }' "$expected"); do
    [ -e "$root/Tests/$file" ] || { echo "LIST: skipped file Tests/$file does not exist"; problems=1; }
done
link() {    # test target, file under Tests
    case " $(echo $skipped_files) " in *" $2 "*) return ;; esac
    ln -s "$root/Tests/$2" "$package/Tests/$1/$(basename "$2")"
}
for target in $targets; do
    mkdir -p "$package/Tests/$target"
    for file in "$root/Tests/$target"/*.swift; do link "$target" "$target/$(basename "$file")"; done
done
# Of the UI layer's tests, the one that needs the runtime alone.
link SwiftMultiplatformRuntimeTests SwiftMultiplatformTests/ClosureEqualityTests.swift
link SwiftMultiplatformMoleculeTests SwiftMultiplatformRuntimeTests/WasiXCTest.swift

name="$(basename "$root")"
runtime=".product(name: \"SwiftMultiplatformRuntime\", package: \"$name\")"
molecule=".product(name: \"SwiftMultiplatformMolecule\", package: \"$name\")"
# The targets have the package's own names, so that the macro gives the same keys.
cat > "$package/Package.swift" <<SWIFT
// swift-tools-version:6.0
import PackageDescription
let package = Package(
    name: "wasm-tests",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "$root")],
    targets: [
        .testTarget(name: "SwiftMultiplatformRuntimeTests", dependencies: [$runtime]),
        .testTarget(name: "SwiftMultiplatformMoleculeTests", dependencies: [$molecule, $runtime]),
        // The stand-in is a part of the runtime on WebAssembly and no product of its own.
        .testTarget(name: "SwiftMultiplatformFoundationTests", dependencies: [$runtime], swiftSettings: [.define("WASI_DISPATCH_TESTS")]),
    ],
    swiftLanguageModes: [.v5]
)
SWIFT

flags=(--build-tests --swift-sdk "$sdk" --package-path "$package" --scratch-path "$out/build")
[ $mode = release ] && flags+=(-c release -Xswiftc -enable-testing)
if [ $build = 1 ]; then
    echo "Building ($mode, $sdk)"
    if ! "$swift" build "${flags[@]}" -j "${JOBS:-3}" > "$out/build-$mode.log" 2>&1; then
        grep -E "error:" "$out/build-$mode.log" | head -20
        echo "BUILD FAILED: $out/build-$mode.log"
        exit 1
    fi
fi
[ $run = 1 ] || exit $problems
config=Debug
[ $mode = release ] && config=Release

# Runs a command, stopping its whole process group (`wasmkit` may be a shim of swiftly's) after so many seconds, or
# when its log has not grown for STALL seconds: a test that waits for what never comes would otherwise take all of them.
limit='use POSIX ":sys_wait_h"; ($total, $stall, $log) = splice @ARGV, 0, 3; unless ($p = fork) { setpgrp; exec @ARGV; exit 127 }
    sub stop { kill "KILL", -$p; print STDERR "stopped: @_\n"; exit 142 }
    $SIG{$_} = sub { stop "interrupted" } for qw(INT TERM HUP); $start = time;
    until (waitpid($p, WNOHANG) > 0) { sleep 1;
        stop "ran longer than $total s" if time - $start > $total;
        stop "no output for $stall s" if time - (-e $log ? (stat $log)[9] : $start) > $stall }
    exit($? & 127 ? 128 + ($? & 127) : $? >> 8)'
total_run=0 total_passed=0 total_expected=0 total_skipped=0 total_unexpected=0
for target in $targets; do
    runner="$(cd "$out" && find build -name "$target-test-runner.wasm" -path "*$config*" | head -1)"
    if [ -z "$runner" ]; then echo "$target: no test runner was built"; problems=1; continue; fi
    log="$out/$target-$mode.log"
    # A relative path: with an absolute one Bundle.main traps.
    (cd "$out" && perl -e "$limit" "${TIMEOUT:-3600}" "${STALL:-600}" "$log" "$wasmkit" run --dir . "$runner") > "$log" 2>&1
    status=$?
    sed -nE "s/^Test Case '([^']+)' (passed|failed|skipped) .*/\2 \1/p" "$log" | sort -u > "$log.cases"
    if ! grep -qE "Test Suite 'All tests' (passed|failed)" "$log"; then
        echo "$target: the run ended early (exit $status): $log"
        grep -E "Fatal error|Trap|^stopped:" "$log" | head -3
        grep -E "^Test Case .* started" "$log" | tail -1
        problems=1
    fi
    listed="$(awk -v t="$target" -v m="$mode" '$1 == "fail" && ($2 == m || $2 == "both") { split($3, p, "/"); if (p[1] == t) print p[2] }' "$expected")"
    failed="$(awk '$1 == "failed" { print $2 }' "$log.cases")"
    unexpected="$(comm -23 <(echo "$failed" | grep . | sort) <(echo "$listed" | grep . | sort))"
    for test in $listed; do
        grep -qxF "failed $test" "$log.cases" && continue
        if grep -qxF "passed $test" "$log.cases"; then echo "PASSES, though listed as failing: $target/$test"
        else echo "LISTED AS FAILING but didn't run: $target/$test"; fi
        problems=1
    done
    for test in $unexpected; do
        echo "UNEXPECTED FAILURE: $target/$test"
        grep -E "error: ${test/./[.]} " "$log" | head -3
        problems=1
    done
    run=$(grep -c . "$log.cases")
    passed=$(grep -c "^passed " "$log.cases")
    skips=$(grep -c "^skipped " "$log.cases")
    bad=$(echo "$unexpected" | grep -c .)
    known=$(($(echo "$failed" | grep -c .) - bad))
    echo "$target: $run tests, $passed passed, $known failed as listed, $bad failed unexpectedly, $skips skipped"
    total_run=$((total_run + run)) total_passed=$((total_passed + passed)) total_expected=$((total_expected + known))
    total_skipped=$((total_skipped + skips)) total_unexpected=$((total_unexpected + bad))
done
# Single tests a file leaves out on WebAssembly say why where they are: `#if !os(WASI)   // wasm: cause`.
echo "Compiled out on WebAssembly (tests, file, cause):"
out_of_it="$(cd "$package/Tests" && awk '
    /#if !os\(WASI\) +\/\/ wasm:/ { inside = 1; indent = index($0, "#"); cause = substr($0, index($0, "// wasm:") + 9); next }
    inside && /#endif/ && index($0, "#") == indent { inside = 0; next }
    inside && /func test/ { name = FILENAME; sub(".*/", "", name); n[name "\t" cause]++ }
    END { for (k in n) print n[k] "\t" k }' */*.swift | sort -k2)"
echo "$out_of_it" | sed 's/^/  /'
compiled_out=$(echo "$out_of_it" | awk '{ n += $1 } END { print n + 0 }')
echo "TOTAL ($mode): $total_run tests, $total_passed passed, $total_expected failed as listed, $total_unexpected failed unexpectedly, $total_skipped skipped;" \
    "$compiled_out compiled out, $(echo "$skipped_files" | grep -c .) files left out"
[ $problems = 0 ] && echo "OK" || echo "FAILED"
exit $problems
