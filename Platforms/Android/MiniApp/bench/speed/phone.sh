#!/bin/zsh
# phone.sh OUT SERIAL [rounds]: installs the two Android apps and measures every screen both have, in turn. Each run: 5 s of
# simpleperf (the whole app), frames and graphics time from gfxinfo, memory from meminfo; in round 1 a screenshot. "-scroll"
# screens are swiped up and down while they are measured. Keep the phone unlocked, cool and at the same brightness.
# controls, fields and opening stand still, so only their memory and picture are used. SCREENS="a b" measures just those.
[ -n "$2" ] || { echo "phone.sh OUT SERIAL [rounds]"; exit 1; }
OUT=$(cd $1 && pwd); W=$OUT/raw/phone; mkdir -p $W; M=${0:A:h:h:h}
A=(${ANDROID_HOME:-~/Library/Android/sdk}/platform-tools/adb -s $2)
rot=$($A shell settings get system accelerometer_rotation | tr -d '\r')
trap '$A shell "settings put system accelerometer_rotation $rot; am force-stop dev.swiftcompose.mini; am force-stop dev.swiftcompose.kt; input keyevent HOME"' EXIT
$A shell "input keyevent WAKEUP; settings put system accelerometer_rotation 0; settings put system user_rotation 0"
$A install -r $M/swift-app/app/build/outputs/apk/debug/app-debug.apk | tail -1
$A install -r $M/kotlin-app/app/build/outputs/apk/debug/app-debug.apk | tail -1
for p in mini kt; do $A shell cmd package compile -m speed -f dev.swiftcompose.$p | grep -q Success || { echo "$p could not be compiled: not measured"; exit 1; }; done
for r in $(seq 1 ${3:-3}); do for s in ${=SCREENS:-list list-scroll feed feed-scroll markdown markdown-scroll dashboard dashboardFull dashboardStill tv controls fields opening}; do for p in mini/.MiniActivity kt/.KtActivity; do
  P=dev.swiftcompose.${p%%/*}; n=$W/$s-${p%%/*}-$r; page=${s%-scroll}
  $A shell dumpsys power | grep -q 'mWakefulness=Awake' || { echo "the phone sleeps: stopped"; exit 1; }
  $A shell dumpsys window | grep -q 'mDreamingLockscreen=true' && { echo "locked: stopped"; exit 1; }
  $A shell "am force-stop dev.swiftcompose.mini; am force-stop dev.swiftcompose.kt; am start -W -n dev.swiftcompose.$p --es screen $page >/dev/null"; sleep 4
  $A shell dumpsys window | grep mCurrentFocus | grep -q $P || { echo "$P is not in front: stopped"; exit 1; }
  [ $r = 1 ] && [ $s = $page ] && $A exec-out screencap -p > $n.png
  swipes=':'
  [ $s != $page ] && swipes='while :; do input swipe 540 1700 540 700 150; sleep 0.5; input swipe 540 700 540 1700 150; sleep 0.5; done'
  $A shell "($swipes) >/dev/null 2>&1 & s=\$!; dumpsys gfxinfo $P reset >/dev/null; simpleperf stat --app $P -e cpu-cycles,instructions,task-clock --duration 5 2>&1 | grep -E 'cycles|instr|clock'; dumpsys gfxinfo $P | grep -E 'Total frames rendered|Janky frames:|th gpu percentile'; kill \$s 2>/dev/null; dumpsys meminfo $P | grep -E '^ *TOTAL' | head -1" > $n.txt
  $A shell dumpsys window | grep mCurrentFocus | grep -q $P || { echo "$P left the front during $s: stopped"; exit 1; }
  echo "$r $s ${p%%/*} $(grep -E 'Total frames' $n.txt | tr -dc '0-9') frames"
done; done; done
{ echo "phone: $($A shell getprop ro.product.model | tr -d '\r'), Android $($A shell getprop ro.build.version.release | tr -d '\r')"; echo "battery: $($A shell dumpsys battery | grep temperature | tr -dc 0-9) tenths C at the end"; } > $W/device.txt
echo PHONE-END
