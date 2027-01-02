#!/bin/zsh
# build.sh OUT [flutter]: release builds of every app the speed page measures, into OUT. Needs Xcode, xcodegen, Flutter, Gradle,
# swift-multiplatform (with its Android SDK and NDK) and a signing team that can install on your iPad.
# With "flutter", only the Flutter app is built again.
[ -n "$1" ] || { echo "build.sh OUT [flutter]"; exit 1; }
mkdir -p $1 || exit 1; OUT=$(cd $1 && pwd)
M=${0:A:h:h:h}; R=${M:h:h:h}
export JAVA_HOME=${JAVA_HOME:-"/Applications/Android Studio.app/Contents/jbr/Contents/Home"} ANDROID_HOME=${ANDROID_HOME:-~/Library/Android/sdk}
command -v flutter >/dev/null || export PATH=~/flutter/bin:$PATH
command -v flutter >/dev/null || { echo "flutter is not on the PATH"; exit 1; }
step() { local n=$1; shift; echo "== $n"; "$@" > $OUT/$n.log 2>&1 || { echo "$n FAILED"; grep -E 'error:|^e: |FAILURE|Provisioning' $OUT/$n.log | sort -u | cut -c1-250 | head -15; tail -5 $OUT/$n.log | cut -c1-250; exit 1; }; }

if [ "$2" != flutter ]; then
[ -f $M/bench/assets/doc.md ] || python3 -I $M/bench/doc.py $M/bench/assets/doc.md

# Android: ours, then Google's. Both apps' debug build type is not debuggable and is minified; the Swift code is built for release.
cd $M && step android-ours swift-multiplatform android build
cd $M/kotlin-app && step android-google gradle -q :app:assembleDebug

# iPad: ours
cd $R/MacTestApp && step lab-project xcodegen generate
step lab xcodebuild -project SwiftMultiplatformLab.xcodeproj -scheme SwiftMultiplatformLab -configuration Release -destination generic/platform=iOS -derivedDataPath $OUT/dd-lab -jobs 3 -allowProvisioningUpdates build

# iPad: Compose Multiplatform and SwiftUI
cd $M/ios-app && step kotlin-framework gradle -q linkReleaseFrameworkIosArm64
step mini-project xcodegen generate
for t in MiniCompose MiniSwiftUI; do step $t xcodebuild -project MiniIos.xcodeproj -target $t -configuration Release -sdk iphoneos -jobs 3 -allowProvisioningUpdates ARCHS=arm64 SYMROOT=$OUT/dd-mini OBJROOT=$OUT/dd-mini-obj build; done
fi

# iPad: Flutter. Only its Dart file and assets are kept here; the iOS runner is made fresh.
F=$OUT/flutter; rm -rf $F
cd $OUT && step flutter-create flutter create --platforms ios --org dev.swiftcompose --project-name mini_flutter $F
cp $M/ios-app/flutter/main.dart $F/lib/main.dart; cp $M/ios-app/flutter/pubspec.yaml $F/pubspec.yaml; cp -RL $M/ios-app/flutter/assets $F/assets; rm -rf $F/test
TEAM=$(grep -m1 'DEVELOPMENT_TEAM' $R/MacTestApp/project.yml | awk '{print $2}')
sed -i '' "s/PRODUCT_BUNDLE_IDENTIFIER = \(.*\);/PRODUCT_BUNDLE_IDENTIFIER = \1; DEVELOPMENT_TEAM = $TEAM;/" $F/ios/Runner.xcodeproj/project.pbxproj
cd $F && step flutter flutter build ios --release

{
  echo "commit: $(git -C $R rev-parse --short HEAD)"
  flutter --version | head -1
  xcodebuild -version | tr '\n' ' '; echo
  xcrun swift --version 2>/dev/null | head -1
  grep -m1 -E 'org.jetbrains.compose"\) version' $M/ios-app/build.gradle.kts
  grep -m1 'compose.foundation:foundation' $M/kotlin-app/app/build.gradle.kts
  echo "packages (iPad Lab):"; python3 -I -c 'import json,sys
for d in json.load(open(sys.argv[1]))["object"]["dependencies"]: print(" ",d["packageRef"]["identity"],d["state"].get("checkoutState",{}).get("revision","local")[:8])' $OUT/dd-lab/SourcePackages/workspace-state.json
} > $OUT/versions.txt 2>&1
cat $OUT/versions.txt; git -C $R status --short; echo BUILD-END
