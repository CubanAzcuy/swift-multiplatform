# Unit tests on an Android phone

Runs the unit tests of `MacTestApp/UnitTests` on a phone. The files are compiled in place (`tests.txt` names them).

    export SWIFT_MULTIPLATFORM_LOCAL=/folder/with/the/repositories
    export SWIFT_FLAGS="-j 3"
    ./run.sh -s SERIAL                                   # generate, build, install, run everything
    ./run.sh -s SERIAL -n                                # without building (build first with compose-android)
    ./run.sh -s SERIAL -n CompareTextTests               # one class
    ./run.sh -s SERIAL -n CompareTextTests.testLineHeightMode

`-d` sets the density in dpi (480 by default). The phone must be unlocked. `UITESTS_LOCK=file` takes that lock for each
stretch of up to 75 s, for a phone that others use too.

The exit status is 1 if a test failed or crashed, or fewer ran than were selected. `.build/results.txt` has a line per test.
A test that stops the app is marked crashed and the run goes on after it.

The library is built optimized, the tests are not and have `DEBUG` set (as Xcode builds them).

- `generate.py` lists the tests: there is no Objective-C runtime to find them. A test inside `#if canImport(UIKit)` is
  reported as skipped, with the condition.
- `xctest/` is a small module named XCTest: the Android SDK has no static XCTest.
- `CompareMetricsTests` is left out: it needs SwiftMultiplatformLab.

## Picture tests

`try node.assertAgainstGolden("name")` compares the node's picture with `__goldens__/name.android.png` beside the test files
(here `MacTestApp/UnitTests/__goldens__`). The goldens go into the test app, and what the tests write comes back: a golden that
was missing (its test fails once), and for a picture that differs `name.android.actual.png` and `name.android.diff.png`.
`MC_RECORD_GOLDENS=1 ./run.sh -s SERIAL` writes all of them anew. The pictures depend on the phone's graphics and screen and on
`-d`, so record and compare on the same kind of phone or emulator.

An app's tests run the same way with `swift-multiplatform android test`.

## The packages' tests

The tests of `http`, `storage` and `platform` need an app too: they talk to Kotlin. The same app takes them in place of the unit tests:

    export UITESTS_PACKAGES="http storage platform"
    ./run.sh -s SERIAL

## On Linux

The same tests run on a Linux computer, without a window: `runComposeUiTest` draws with Skia into memory.

    export SWIFT_MULTIPLATFORM_LOCAL=/folder/with/the/repositories
    ./run-linux.sh                                       # generate, build, run everything
    ./run-linux.sh -n CompareTextTests                   # one class, without building

A test for Android alone (`#if os(Android)`) is reported as skipped. A test that ends the program is marked crashed and the run
goes on after it.
