#!/bin/zsh
# run.sh <adb serial>: builds and installs the Swift app and the Compose app, and runs the Swift app's checks.
set -e
cd "$(dirname "$0")"; mkdir -p bench/assets; [ -f bench/assets/doc.md ] || python3 -I bench/doc.py bench/assets/doc.md
../compose-android run --device $1
export ANDROID_HOME=${ANDROID_HOME:-~/Library/Android/sdk} JAVA_HOME=${JAVA_HOME:-"/Applications/Android Studio.app/Contents/jbr/Contents/Home"}
A=($ANDROID_HOME/platform-tools/adb -s $1)
(cd kotlin-app && gradle -q :app:assembleDebug); $A install -r kotlin-app/app/build/outputs/apk/debug/app-debug.apk
for p in mini kt; do $A shell cmd package compile -m speed -f dev.swiftcompose.$p; done
$A shell am instrument -w dev.swiftcompose.mini/.MiniChecks
$A shell am instrument -w dev.swiftcompose.mini/.MiniResume
