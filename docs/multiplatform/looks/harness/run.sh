# Builds the pictures' app and draws the screens given (name scale name scale ...) into shots.
set -u
cd ~/work/look; export PATH=$HOME/.local/share/swiftly/bin:$PATH
rm -f app/source/app/App.swift app/source/app/Looks.swift
cp main.swift app/platform/linux/main.swift
cp Shots.swift app/source/app/Shots.swift
cp lib/SwiftMultiplatform/TestApp/source/app/linux/LinuxStylesScreen.swift app/source/app/
grep -q SwiftMultiplatformLinuxStyles app/Package.swift || sed -i 's|module("SharedApp", "source/app", \["Core", "AppData", "FeatureHome", ui\]),|module("SharedApp", "source/app", ["Core", "AppData", "FeatureHome", ui, .product(name: "SwiftMultiplatformLinuxStyles", package: "SwiftMultiplatform")]),|' app/Package.swift
export SKIA_DIR=$HOME/dl/skia/current COMPOSE_PLATFORM=linux
if swift build --package-path app --product app-linux --scratch-path app/.build/styles -j 2 >build.log 2>&1; then
  bin=$(swift build --package-path app --scratch-path app/.build/styles --show-bin-path)/app-linux
  mkdir -p shots
  # A screen "name:400x900" is drawn in that size.
  while [ $# -ge 2 ]; do
    name=${1%:*}; size=1100x1400; [ "$1" != "$name" ] && size=${1#*:}
    DBUS_SESSION_BUS_ADDRESS=disabled: XDG_CONFIG_HOME=$HOME/work/look/tmp/config timeout 60 "$bin" shot "$name" ${size%x*} ${size#*x} "$2" "shots/$name-${size%x*}@$2x.png" || echo "failed $1"; shift 2
  done
  echo DONE
else
  echo FAILED
fi
