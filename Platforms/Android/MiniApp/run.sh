#!/bin/zsh
# run.sh <adb serial>: builds and installs the Swift app and the Compose app, and runs the Swift app's checks.
set -e
cd "$(dirname "$0")"; mkdir -p bench/assets; [ -f bench/assets/doc.md ] || python3 -I bench/doc.py bench/assets/doc.md
swift-multiplatform android run --device $1
export ANDROID_HOME=${ANDROID_HOME:-~/Library/Android/sdk} JAVA_HOME=${JAVA_HOME:-"/Applications/Android Studio.app/Contents/jbr/Contents/Home"}
A=($ANDROID_HOME/platform-tools/adb -s $1)
(cd kotlin-app && gradle -q :app:assembleDebug); K=kotlin-app/app/build/outputs/apk/debug/app-debug.apk
# The Compose app rarely changes: installed again only when it did.
if [ "$(md5 -q $K)" != "$($A shell 'p=$(pm path dev.swiftcompose.kt | cut -d: -f2); [ -n "$p" ] && md5sum $p | cut -d" " -f1')" ]; then
  $A install -r $K; $A shell cmd package compile -m speed -f dev.swiftcompose.kt
fi
$A shell cmd package compile -m speed -f dev.swiftcompose.mini
# am instrument exits 0 whatever the checks say.
$A shell am instrument -w dev.swiftcompose.mini/.MiniChecks | tee /dev/stderr | grep -q "ALL PASSED"
$A shell am instrument -w dev.swiftcompose.mini/.MiniResume
