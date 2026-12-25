#!/bin/zsh
# usage: [LIVE_ARGS=...] live.sh OUTDIR [SOURCE]   Builds Live.swift (or SOURCE) as an app, waits (up to an hour) until nobody uses the Mac, runs it and takes its pictures.
here=${0:a:h}; out=${1:a}; src=${2:-Live.swift}; a=$out/Live.app/Contents
mkdir -p $a/MacOS && xcrun swiftc -target arm64-apple-macosx26.0 -O $here/$src -o $a/MacOS/live 2>&1 | grep error: && exit 1
cat > $a/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>dev.swiftmultiplatform.live</string><key>CFBundleExecutable</key><string>live</string><key>CFBundlePackageType</key><string>APPL</string><key>NSHighResolutionCapable</key><true/></dict></plist>
P
end=$((SECONDS + ${WAIT:-3600}))
while (( SECONDS < end )); do
  idle=$(ioreg -c IOHIDSystem -r -k HIDIdleTime -d 1 | awk '/HIDIdleTime/{printf "%d", $NF/1e9; exit}')
  # Behind a locked screen nothing can be photographed.
  if (( idle < ${IDLE:-300} )) || ioreg -n Root -d1 -a | grep -A1 CGSSessionScreenIsLocked | grep -q true; then sleep 10; continue; fi
  rm -f $out/result $out/request $out/state; open -n $out/Live.app --args $out ${=LIVE_ARGS}
  film=; name=
  # LivePress waits out a late start before it presses.
  [[ $src == LivePress.swift ]] && : ${FILM:=5}
  for i in {1..2400}; do
    [ -f $out/request ] && { read r n < $out/request
      # A film runs beside the app for three seconds, or FILM.
      if [[ $n == *.mov.png ]]; then rm -f $out/${n%.png}; screencapture -x -v -V${FILM:-3} -R$r $out/${n%.png} & film=$!; name=$out/${n%.png}; else screencapture -x -R$r $out/$n; fi
      rm -f $out/request; }
    [ -f $out/result ] && break; sleep 0.05
  done
  # The window is gone: a film still running would show the screen of whoever uses the Mac. Stop it and throw it away.
  if [ -n "$film" ] && kill -0 $film 2>/dev/null; then kill -INT $film; wait $film; rm -f $name; echo "threw away $name"; fi
  cat $out/state $out/result 2>/dev/null; echo
  grep -q DONE $out/result && exit 0
done
echo "the Mac was in use all the time"
