#!/bin/zsh
# ipad.sh OUT UDID [rounds]: installs the four apps build.sh left in OUT and measures every page they all have, in turn.
# Each run: the app's own line (15 s to warm up, 10 s measured), 12 s of Activity Monitor
# and 3 s of Metal System Trace. Keep the iPad unlocked, upright and cool. About 70 minutes for three rounds.
[ -n "$2" ] || { echo "ipad.sh OUT UDID [rounds]"; exit 1; }
OUT=$(cd $1 && pwd); D=$2; W=$OUT/raw/ipad; mkdir -p $W
mkdir $W/.lock 2>/dev/null || { echo "another run is using $W (or left $W/.lock behind): stopped"; exit 1; }; trap 'rmdir $W/.lock' EXIT
typeset -A ID
ID=(ours dev.swiftmultiplatform.lab compose dev.swiftcompose.mini.kt swiftui dev.swiftcompose.mini.swiftui flutter dev.swiftcompose.miniFlutter)
for a in $OUT/dd-lab/Build/Products/Release-iphoneos/SwiftMultiplatformLab.app $OUT/dd-mini/Release-iphoneos/MiniCompose.app $OUT/dd-mini/Release-iphoneos/MiniSwiftUI.app $OUT/flutter/build/ios/iphoneos/Runner.app; do
  xcrun devicectl device install app --device $D $a > $W/install.log 2>&1 || { echo "could not install $a"; tail -5 $W/install.log; exit 1; }; done
xcrun devicectl device info details --device $D 2>/dev/null | grep -m1 'OS Version:' | awk -F': *' '{print "ipados: "$2}' > $W/device.txt
unlocked() { xcrun devicectl device info lockState --device $D 2>/dev/null | grep -q 'passcodeRequired: false'; }
export1() { xcrun xctrace export --input $1 --xpath "/trace-toc/run[@number=\"1\"]/data/table[@schema=\"$2\"]" > $3 2>/dev/null; }
for r in $(seq 1 ${3:-3}); do for page in dashboard dashboardFull dashboardStill document; do for app in ours compose swiftui flutter; do
  n=$W/$page-$app-$r
  unlocked || { echo "the iPad is locked: stopped"; exit 1; }
  xcrun devicectl device process launch --console --terminate-existing --environment-variables "{\"MC_SPEED\":\"$page\"}" --device $D $ID[$app] > $n.txt 2>&1 & p=$!
  for i in $(seq 1 60); do grep -q '^measured' $n.txt && break; kill -0 $p 2>/dev/null || break; sleep 1; done
  rm -rf $n.am.trace $n.gpu.trace
  xcrun xctrace record --instrument 'Activity Monitor' --device $D --all-processes --time-limit 12s --output $n.am.trace > $n.am.log 2>&1
  xcrun xctrace record --template 'Metal System Trace' --device $D --all-processes --time-limit 3s --output $n.gpu.trace > $n.gpu.log 2>&1
  kill $p 2>/dev/null; wait $p 2>/dev/null
  export1 $n.am.trace activity-monitor-process-live $n.am.xml
  export1 $n.gpu.trace metal-gpu-intervals $n.gpu.xml
  export1 $n.gpu.trace gpu-performance-state-intervals $n.states.xml
  rm -rf $n.am.trace $n.gpu.trace
  echo "$r $page $app $(grep -h '^document' $n.txt) $(grep -h '^measured' $n.txt || echo 'NO LINE')"
done; done; done
echo IPAD-END
