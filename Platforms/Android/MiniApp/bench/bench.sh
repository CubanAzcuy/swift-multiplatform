#!/bin/zsh
# bench.sh <adb serial> [rounds]: alternates the two apps with the same gestures, then prints medians. About 30 s a round.
cd "$(dirname "$0")"; A=(${ANDROID_HOME:-~/Library/Android/sdk}/platform-tools/adb -s $1); N=${2:-5}; D=results/$1; rm -rf $D; mkdir -p $D
for i in $(seq 1 $N); do
  o=(mini/.MiniBench kt/.KtBench); [ $((i % 2)) = 0 ] && o=(kt/.KtBench mini/.MiniBench)
  for p in $o; do $A shell am instrument -w dev.swiftcompose.$p > $D/${p%%/*}-$i.txt 2>&1; done
done
for i in 1 2 3 4 5; do for p in mini/.MiniActivity kt/.KtActivity; do
  $A shell am force-stop dev.swiftcompose.${p%%/*}; sleep 0.6
  echo "${p%%/*} $($A shell am start -W -n dev.swiftcompose.$p | grep TotalTime)"; sleep 0.8
done; done > $D/start.txt
python3 -I sum.py $D
