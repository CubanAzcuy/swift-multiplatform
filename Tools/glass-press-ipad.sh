#!/bin/sh
# Films SwiftUI's glass press beside ours on an iPad and measures every frame: Tools/glass-press-ipad.sh DEVICE_UDID OUTDIR
# The page is `MC_IPAD=glass-press`, the touches are `CompareGlassUITests.testGlassPress` (dark) and `testGlassPressLight`.
set -eu
device=$1
mkdir -p "$2"
out=$(cd "$2" && pwd)
tools=$(cd "$(dirname "$0")" && pwd)
rm -rf "$out/press.xcresult" "$out/attachments"
set -- -destination "id=$device" -derivedDataPath "$out/derived"
xcodebuild build-for-testing -project "$tools/../MacTestApp/SwiftMultiplatformLab.xcodeproj" -scheme SwiftMultiplatformLab "$@" \
    -configuration Release ENABLE_TESTABILITY=YES
run=$(find "$out/derived/Build/Products" -name '*.xctestrun' ! -name 'film.xctestrun' | head -1)
film=$(dirname "$run")/film.xctestrun
python3 -I "$tools/glass-press-xctestrun.py" "$run" "$film"
TEST_RUNNER_MC_FILM=1 xcodebuild test-without-building -xctestrun "$film" -destination "id=$device" -resultBundlePath "$out/press.xcresult" \
    -only-testing:SwiftMultiplatformLabUITests/CompareGlassUITests/testGlassPress \
    -only-testing:SwiftMultiplatformLabUITests/CompareGlassUITests/testGlassPressLight
xcrun xcresulttool export attachments --path "$out/press.xcresult" --output-path "$out/attachments"
found=0
for movie in "$out"/attachments/*.mp4 "$out"/attachments/*.mov; do
    [ -f "$movie" ] || continue
    found=1
    swift "$tools/glass-press-frames.swift" "$movie" > "${movie%.*}.csv"
    echo "${movie%.*}.csv"
done
[ $found = 1 ] || { echo "no screen recording among the attachments in $out/attachments" >&2; exit 1; }
