#!/bin/zsh
# a11y.sh <adb serial> [list|feed|markdown|controls]...: what a screen reader sees in both apps, and the difference.
# On `controls` it also performs actions and lists the events. Left out: the box that always turns in the header.
A=(${ANDROID_HOME:-~/Library/Android/sdk}/platform-tools/adb -s $1); shift; D=$(dirname "$0")/results/a11y; mkdir -p $D
clean() { tr -d '\r' | sed -E '/^    View notImportant \[[0-9]+,[0-9]+ 1[0-9]{2}x1[0-9]{2}\]$/{/\[[0-9]{1,2},[0-9]{1,2} /d;}' }
for x in ${@:-list feed markdown controls}; do
  $A shell am instrument -w -e screen $x dev.swiftcompose.kt/.KtAccess | clean > $D/kt-$x.txt
  $A shell am instrument -w -e screen $x dev.swiftcompose.mini/.MiniAccess | clean > $D/swift-$x.txt
  echo "== $x: $(wc -l < $D/kt-$x.txt) lines, $(diff $D/kt-$x.txt $D/swift-$x.txt | tee $D/diff-$x.txt | grep -c '^[<>]') different"
done
