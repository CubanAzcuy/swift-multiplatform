# live.sh <xin commands...>: the test app's Linux styles page in weston inside a virtual X server, driven by real X input.
# Nothing is shown on the desktop of this machine. Stops what it starts.
cd ~/work/look; mkdir -p live tmp/rt tmp/state; chmod 700 tmp/rt
gcc -O1 -o live/xin xin.c -lX11 -lXtst || exit 1
bin=$(find lib/SwiftMultiplatform/TestApp/.build -name TestApp-linux -type f -perm -u+x | head -1)
export XDG_RUNTIME_DIR=$HOME/work/look/tmp/rt XDG_STATE_HOME=$HOME/work/look/tmp/state XDG_CONFIG_HOME=$HOME/work/look/tmp/config XDG_CURRENT_DESKTOP=${DESK:-KDE} DBUS_SESSION_BUS_ADDRESS=disabled: TMPDIR=$HOME/work/look/tmp
rm -rf tmp/state/*
timeout 200 Xvfb :87 -screen 0 1100x900x24 -nolisten tcp >live/xvfb.log 2>&1 9>&- & x=$!; sleep 2
DISPLAY=:87 timeout 190 weston --backend=x11-backend.so --shell=kiosk-shell.so --width=1100 --height=900 --socket=look-wl >live/weston.log 2>&1 9>&- & w=$!; sleep 4
env -u DISPLAY WAYLAND_DISPLAY=look-wl timeout 180 "$bin" window linuxstyles >live/app.log 2>&1 9>&- & a=$!; sleep ${START:-8}
DISPLAY=:87 live/xin "$@"; echo "xin $?"
kill $a $w $x 2>/dev/null; wait 2>/dev/null
echo DONE
