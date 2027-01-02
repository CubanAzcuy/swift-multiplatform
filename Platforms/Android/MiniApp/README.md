# Mini app: Swift Compose against Jetpack Compose

The same screens twice: `swift-app` runs this library's real runtime, layout, `LazyColumn` and animation code and
draws through Android's `RenderNode`; `kotlin-app` is Jetpack Compose 1.13.1.

- `./run.sh <adb serial>` builds both, installs them and runs the Swift app's checks.
- `bench/bench.sh <adb serial> [rounds] [feed|markdown]` runs the same gestures in both and prints the medians.
- `bench/counters.sh <adb serial> [rounds] [screen]` gives processor cycles, instructions and time a frame of both (`simpleperf`).
- `bench/pixels.sh <adb serial> [feed|markdown]` counts the pixels that differ between the two.
- `desktop-app`: the dashboard in Compose Multiplatform on the Mac: `gradle run --args dashboard` prints frames and processor time per frame.
- `bench/quick.sh <adb serial> <rounds>` checks GPU time just after a cold start. About 15 seconds a round.
- `bench/speed` measures every screen against the other toolkits and makes [docs/BENCHMARKS.md](../../../docs/BENCHMARKS.md).

`dashboard` (only the charts move), `dashboardFull` (every card runs again each frame) and `dashboardStill` (300 cards) are the Lab app's complex dashboard.

Other screens: the simple list, `feed` (shadows, gradients, charts, sideways rows), `markdown` (a long file from
`bench/doc.py`), `controls` and `fields`. To open one by hand: `adb shell am start -n dev.swiftcompose.mini/.MiniActivity --es screen markdown`.

Keep the phone unlocked with the app in front: the checks send touches, and stop if something covers the app.

The Swift app is an ordinary app on the library: `swift/Sources/Mini` has its screens, `swift-app` its activity and tests.

Left out: images, blur, glass and the Cupertino components.
