#!/bin/sh
# Builds the Swift library and the app, then runs the checks on the connected device or emulator.
set -e
cd "$(dirname "$0")"
SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export ANDROID_HOME="$SDK"
export ANDROID_NDK_HOME="${ANDROID_NDK_HOME:-$SDK/ndk/30.0.16248370}"
export JAVA_HOME="${TRIAL_JAVA_HOME:-/Applications/Android Studio.app/Contents/jbr/Contents/Home}"
(cd swift && "$HOME/.swiftly/bin/swiftly" run swift build -c release --swift-sdk swift-6.4.4-RELEASE_android \
    --triple aarch64-unknown-linux-android29 --static-swift-stdlib +6.4.4)
mkdir -p app/src/main/jniLibs/arm64-v8a
cp "$(find swift/.build/out/Products -name libTrial.so | grep -i release | head -1)" app/src/main/jniLibs/arm64-v8a/
cp "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so app/src/main/jniLibs/arm64-v8a/
"${GRADLE:-gradle}" -q :app:assembleDebug
"$SDK/platform-tools/adb" install -r app/build/outputs/apk/debug/app-debug.apk
# am instrument exits 0 whatever the checks say.
"$SDK/platform-tools/adb" shell am instrument -w dev.swiftcompose.trial/.TrialChecks | tee /dev/stderr | grep -q "ALL PASSED"
