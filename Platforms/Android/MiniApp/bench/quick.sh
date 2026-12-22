#!/bin/zsh
# quick.sh <serial> <rounds>: GPU time just after a cold start; without the hold, with it, and Kotlin, in turn
A=(${ANDROID_HOME:-~/Library/Android/sdk}/platform-tools/adb -s $1)
one() { $A shell am force-stop dev.swiftcompose.${1%%/*}; $A shell am instrument -w -e quick 1 ${=2} dev.swiftcompose.$1 | grep -oE 'gpu50=[0-9.]+|total50=[0-9.]+|rror.*|crash.*' | tr '\n' ' '; }
for i in $(seq 1 $2); do echo "$i off: $(one mini/.MiniBench '-e hold 0') | on: $(one mini/.MiniBench '') | kt: $(one kt/.KtBench '')"; done
