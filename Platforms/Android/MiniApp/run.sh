#!/bin/zsh
# run.sh <adb serial>: builds the Swift library and both apps, installs them and runs the Swift app's checks.
set -e
cd "$(dirname "$0")"; ROOT=$PWD
export ANDROID_HOME=${ANDROID_HOME:-~/Library/Android/sdk} JAVA_HOME=${JAVA_HOME:-"/Applications/Android Studio.app/Contents/jbr/Contents/Home"}
export ANDROID_NDK_HOME=${ANDROID_NDK_HOME:-$ANDROID_HOME/ndk/30.0.16248370}
SWIFT=${SWIFT:-~/.swiftly/bin/swiftly}; T=$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/darwin-x86_64
[ -d swift/Sources ] || swift/prepare.sh
(cd swift && $SWIFT run swift build --product Mini -c release --static-swift-stdlib -Xswiftc -enable-testing \
  --swift-sdk swift-6.4.4-RELEASE_android --triple aarch64-unknown-linux-android29 +6.4.4)
mkdir -p bench/assets; python3 -I bench/doc.py bench/assets/doc.md
J=swift-app/app/src/main/jniLibs/arm64-v8a; mkdir -p $J
$T/bin/llvm-strip --strip-all -o $J/libMini.so "$(find swift/.build/out/Products -name libMini.so | head -1)"
$T/bin/llvm-strip --strip-unneeded -o $J/libc++_shared.so $T/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so
for a in swift-app kotlin-app; do (cd $a && gradle -q :app:assembleDebug); done
ls -l $J */app/build/outputs/apk/debug/*.apk
[ -n "$1" ] || exit 0
A=($ANDROID_HOME/platform-tools/adb -s $1)
for a in swift-app kotlin-app; do $A install -r $a/app/build/outputs/apk/debug/app-debug.apk; done
for p in mini kt; do $A shell cmd package compile -m speed -f dev.swiftcompose.$p; done
$A shell am instrument -w dev.swiftcompose.mini/.MiniChecks
$A shell am instrument -w dev.swiftcompose.mini/.MiniResume
