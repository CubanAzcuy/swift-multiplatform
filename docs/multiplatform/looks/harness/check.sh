# Tests of the styles module and a build of the whole test app for Linux.
cd ~/work/look/lib/SwiftMultiplatform; export PATH=$HOME/.local/share/swiftly/bin:$PATH SKIA_DIR=$HOME/dl/skia/current SDL_DIR=$HOME/dl/sdl/current COMPOSE_PLATFORM=linux TMPDIR=$HOME/work/look/tmp
export DBUS_SESSION_BUS_ADDRESS=disabled:
swift build --build-tests -j 2 >~/work/look/test-build.log 2>&1 && echo TESTS-BUILT || echo TESTS-FAILED-BUILD
timeout 600 swift test --skip-build --filter 'SwiftMultiplatformLinuxStylesTests|LinuxWindowTests' >~/work/look/test.log 2>&1; echo "tests rc $?"
cd TestApp && swift build --product TestApp-linux -j 2 >~/work/look/app-build.log 2>&1 && echo APP-BUILT || echo APP-FAILED
echo DONE
