#!/bin/zsh
# usage: live.sh OUTDIR [SOURCE]   Builds Live.swift (or SOURCE) as an app, waits (up to an hour) until nobody uses the Mac, runs it and takes its pictures.
here=${0:a:h}; out=${1:a}; src=${2:-Live.swift}; a=$out/Live.app/Contents
mkdir -p $a/MacOS && swiftc -O $here/$src -o $a/MacOS/live 2>&1 | grep error: && exit 1
cat > $a/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>dev.metalcompose.live</string><key>CFBundleExecutable</key><string>live</string><key>CFBundlePackageType</key><string>APPL</string><key>NSHighResolutionCapable</key><true/></dict></plist>
P
end=$((SECONDS + 3600))
while (( SECONDS < end )); do
  idle=$(ioreg -c IOHIDSystem -r -k HIDIdleTime -d 1 | awk '/HIDIdleTime/{printf "%d", $NF/1e9; exit}')
  if (( idle < 50 )); then sleep 10; continue; fi
  rm -f $out/result $out/request $out/state; open -n $out/Live.app --args $out
  for i in {1..1500}; do
    [ -f $out/request ] && { read r n < $out/request; screencapture -x -R$r $out/$n; rm -f $out/request; }
    [ -f $out/result ] && break; sleep 0.05
  done
  cat $out/state $out/result 2>/dev/null; echo
  grep -q DONE $out/result && exit 0
done
echo "the Mac was in use all the time"
