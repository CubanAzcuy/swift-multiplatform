# Porting Compose's Android side

Compose's Android code is open source (AOSP, Apache 2.0) and is already split by platform: `commonMain` and
`androidMain`. This plan keeps the same split, folders and file names, so each file can be compared with its
original. Line counts are from the 1.12.1 `ui-android` sources.

## Where the code goes

| Compose | Here | Language |
|---|---|---|
| `ui/ui/src/commonMain/...` | `Sources/MetalCompose/ui/ui/...` (as today) | Swift |
| `ui/ui/src/androidMain/...`, parts that need no Android classes | `Sources/MetalComposeAndroid/ui/ui/...` | Swift |
| `ui/ui/src/androidMain/...`, parts that extend or call Android classes | `Platforms/Android/compose/ui/ui/src/main/java/...` | Kotlin |

Swift can't subclass `View`, `InputConnection` or `AccessibilityNodeProvider`, so those files stay Kotlin.

**Building only where it belongs:**
- `MetalComposeAndroid` is its own SwiftPM target. Others depend on it with `condition: .when(platforms: [.android])`.
- Its files are also wrapped in `#if os(Android)`, so opening the package in Xcode never compiles them for iOS.
- The Kotlin files are in a Gradle module that Apple builds never see.
- Apple-only folders (`cupertino`, the Metal renderer) get the same treatment the other way round.

**Rules for copied files:** keep the AOSP header, state that the file was changed, and add it to `NOTICE`. Use our own
Kotlin package, never `androidx.compose.*`: an app may contain the real Compose too, and the classes would clash.

## Not a straight copy

The Kotlin files call Compose's own Kotlin classes (`LayoutNode`, `SemanticsNode`, `Modifier`), which in our case live in
Swift. Each file needs those calls replaced by a small bridge. That is the real work; the Android half can stay as it is.

| File | Lines | Plan |
|---|---|---|
| `viewinterop/AndroidViewHolder` | 782 | Keep the view half (measuring, insets, nested scrolling, focus). Its `LayoutNode` half becomes Swift. |
| `viewinterop/AndroidView` | 391 | Swift: `factory`, `update`, `onReset`, `onRelease`, view reuse in lazy lists. |
| `viewinterop/FocusGroupNode` | 345 | Split: focus search in Swift, `FocusFinder` calls in Kotlin. |
| `platform/NestedScrollInteropConnection` | 284 | Split the same way. |
| `platform/AndroidComposeView` | 4142 | Port in pieces: touch and key input, frame loop, window info. Our small host view replaces most of it. |
| `platform/AndroidComposeViewAccessibilityDelegateCompat` | 3670 | Kotlin, reading the semantics tree from a snapshot written by Swift. |
| `foundation/text/input/internal/*InputConnection`, `ImeEditCommand` | about 1900 | Kotlin connection, edit commands applied in Swift. |
| `window/AndroidPopup`, `window/AndroidDialog` | 1969 | Kotlin windows, each hosting its own Swift root. |
| `autofill/*`, `contentcapture/*`, `scrollcapture/*` | about 2850 | After accessibility: they read the same semantics. |
| `platform/RenderNodeApi29`, `RenderNodeLayer`, `ViewLayer` | about 1260 | Not needed: the shared list replays into `RenderNode` directly. Android 6 to 9 needs `RenderNodeApi23`. |

## Order

1. `AndroidViewHolder` and `AndroidView`, replacing the trial's `ViewHolder`.
2. Input connection, so text fields work.
3. Accessibility.
4. Popups and dialogs.
5. Autofill, content capture, scroll capture, drag and drop.

Each step gets a screen in `Platforms/Android/MiniApp` built twice, in Swift and in real Compose, and compared for pixels
and time.

## What the mini app showed

One list screen, the same in both, Galaxy S25 at 120 Hz against Jetpack Compose 1.12.1. Medians of five alternating
rounds, UI-thread time per frame. Measured before whole-pixel layout was added.

| | Swift, first version | Swift, now | Kotlin |
|---|---|---|---|
| Slow drag, typical | 2.1 ms | 0.96 ms | 0.97 ms |
| Slow drag, 95% under | 3.0 ms | 1.53 ms | 1.54 ms |
| Fling, typical | 2.3 ms | 1.01 ms | 0.92 ms |
| Fling, 95% under | 3.5 ms | 1.51 ms | 1.54 ms |
| App size | 68 MB | 12 MB | 1.7 MB |

With whole-pixel layout, every pixel of the list matches real Compose at rest.

What made the difference, all to be brought into the shared code after the iOS tests pass on it:
- Scrolling with the same rows visible skips measuring (Compose's `copyWithScrollDeltaWithoutRemeasure`).
- A moved row is shifted, not placed again. Compose stores positions relative to the parent, which is better still.
- The next row is measured between frames, not only built.
- Layer properties are kept until a state they read changes.
- Exclusivity checks are off in release builds: they were about 13% of main-thread time on Android.
- No full `Foundation`: it brings 36 MB of ICU data.
- Android discards a `RenderNode`'s drawing once it leaves the tree. The host must record it again when it returns.

### One list per frame, or a call per drawing command

Why Swift writes one list that Kotlin replays. Median µs, direct calls / list:

| | Shield TV Pro (Android 9) | Google TV Streamer (Android 14, 32-bit) |
|---|---|---|
| 100 rectangles | 92 / 34 | 149 / 212 |
| 1000 rectangles | 813 / 345 | 1468 / 725 |
| 500 layers, 5 properties each | 884 / 134 | 1282 / 147 |
| 100 strings | 1063 / 895 | 1813 / 1632 |
