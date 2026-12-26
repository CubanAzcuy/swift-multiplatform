#!/bin/zsh
# tv.sh <adb serial> [rounds] [screen]: for a television without simpleperf: processor time of each app as a whole (every thread, from /proc),
# frames drawn, late frames and memory, eight seconds a run, the two in turn. Stops while something plays on it.
cd "$(dirname "$0")"; S=${3:-tv}; A=(${ANDROID_HOME:-~/Library/Android/sdk}/platform-tools/adb -s $1); T=$(mktemp)
plays() { $A shell 'dumpsys media_session' | grep -q 'state=PlaybackState {state=3' }
# Both compiled as a phone does by itself after some days: just installed, Kotlin is still being compiled while it is measured.
for p in mini kt; do $A shell cmd package compile -m speed -f dev.swiftcompose.$p | grep -q Success || { echo "$p could not be compiled: not measured"; exit 2; }; done
for i in $(seq 1 ${2:-3}); do for p in mini/.MiniActivity kt/.KtActivity; do P=dev.swiftcompose.${p%%/*}
  if plays; then echo "something plays there: not measured"; exit 2; fi
  $A shell "am force-stop $P; am start -W -n dev.swiftcompose.$p --es screen $S >/dev/null; sleep 4
    I=\$(pidof $P); dumpsys gfxinfo $P reset >/dev/null; cat /proc/\$I/stat; cat /proc/uptime; sleep 8; cat /proc/\$I/stat; cat /proc/uptime
    dumpsys gfxinfo $P | grep -E 'Total frames|Janky frames:|th percentile|Missed Vsync'; dumpsys meminfo $P | grep -E '^ *TOTAL' | head -1; am force-stop $P" | sed "s/^/${p%%/*}|/" >> $T; echo "${p%%/*}|END" >> $T
done; done
python3 -I tv.py $T; r=$?; rm $T; exit $r
