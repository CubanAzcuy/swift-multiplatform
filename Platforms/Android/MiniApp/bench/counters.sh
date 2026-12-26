#!/bin/zsh
# counters.sh <adb serial> [rounds] [screen]: processor cycles, instructions and time a frame of each app as a whole, five seconds a run,
# the two in turn; medians and the spread. Every thread counts. Keep the phone unlocked, cool and at the same brightness.
cd "$(dirname "$0")"; S=${3:-dashboard}; A=(${ANDROID_HOME:-~/Library/Android/sdk}/platform-tools/adb -s $1); T=$(mktemp)
# Both compiled first, see tv.sh.
for p in mini kt; do $A shell cmd package compile -m speed -f dev.swiftcompose.$p | grep -q Success || { echo "$p could not be compiled: not measured"; exit 2; }; done
for i in $(seq 1 ${2:-5}); do for p in mini/.MiniActivity kt/.KtActivity; do P=dev.swiftcompose.${p%%/*}
  $A shell "input keyevent WAKEUP; am force-stop $P; am start -W -n dev.swiftcompose.$p --es screen $S >/dev/null"; sleep 4
  $A shell "dumpsys gfxinfo $P reset >/dev/null; simpleperf stat --app $P -e cpu-cycles,instructions,task-clock --duration 5 2>&1 | grep -E 'cycles|instr|clock'; dumpsys gfxinfo $P | grep 'Total frames rendered'; am force-stop $P" | sed "s/^/${p%%/*}|/" >> $T; echo "${p%%/*}|END" >> $T
done; done
python3 -I counters.py $T; r=$?; rm $T; exit $r
