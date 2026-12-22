# Mini app: Swift Compose against Jetpack Compose

The same screens twice: `swift-app` runs this library's real runtime, layout, `LazyColumn` and animation code and
draws through Android's `RenderNode`; `kotlin-app` is Jetpack Compose 1.12.1. A trial, not the Android port.

- `./run.sh <adb serial>` builds both, installs them and runs the Swift app's checks. The first build takes about 10 minutes.
- `bench/bench.sh <adb serial> [rounds] [feed|markdown]` runs the same gestures in both and prints the medians.
- `bench/pixels.sh <adb serial> [feed|markdown]` counts the pixels that differ between the two.
- `bench/quick.sh <adb serial> <rounds>` checks GPU time just after a cold start. About 15 seconds a round.

Three screens: the simple list, `feed` (shadows, gradients, charts, sideways rows) and `markdown` (a long file from
`bench/doc.py`). To open one by hand: `adb shell am start -n dev.swiftcompose.mini/.MiniActivity --es screen markdown`.

Keep the phone unlocked with the app in front: the checks send touches, and stop if something covers the app.

`swift/prepare.sh` builds `swift/Sources` from the library at commit `5c9a0e6`, without the files in `left-out.txt`, plus
`library.patch` and `new/`. The library itself is unchanged. `new/droid` replaces the Metal recorder and Core Text;
`new/Shim` stands in for the few Apple and Foundation types used.

Left out: text fields, text selection, accessibility, images, blur, glass and the Cupertino components.

Results and what they mean for the port: `docs/multiplatform/ANDROID_PORT.md`.
