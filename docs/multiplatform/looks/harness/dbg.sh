cd ~/work/look/lib/SwiftMultiplatform; export PATH=$HOME/.local/share/swiftly/bin:$PATH SKIA_DIR=$HOME/dl/skia/current SDL_DIR=$HOME/dl/sdl/current COMPOSE_PLATFORM=linux TMPDIR=$HOME/work/look/tmp DBUS_SESSION_BUS_ADDRESS=disabled:
swift build --build-tests -j 2 >~/work/look/test-build.log 2>&1 && timeout 120 swift test --skip-build --filter 'SwiftMultiplatformLinuxStylesTests|LinuxWindowTests' >~/work/look/test.log 2>&1; echo "rc $?"; grep -E "error:|Executed .* tests" ~/work/look/test.log | grep -v "Executed 0" | cut -c1-300
echo DONE
