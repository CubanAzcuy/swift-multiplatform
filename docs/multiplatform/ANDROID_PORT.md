# Porting Compose's Android side

Compose's Android code is open source (AOSP, Apache 2.0) and is already split by platform: `commonMain` and
`androidMain`. This plan keeps the same split, folders and file names, so each file can be compared with its
original. Line counts are from the 1.12.1 `ui-android` sources.

## Where the code goes

| Compose | Here | Language |
|---|---|---|
| `ui/ui/src/commonMain/...` | `Sources/SwiftMultiplatform/ui/ui/...` (as today) | Swift |
| `ui/ui/src/androidMain/...`, parts that need no Android classes | `Sources/SwiftMultiplatformAndroid/ui/ui/...` | Swift |
| `ui/ui/src/androidMain/...`, parts that extend or call Android classes | `Platforms/Android/compose/ui/ui/src/main/java/...` | Kotlin |

Swift can't subclass `View`, `InputConnection` or `AccessibilityNodeProvider`, so those files stay Kotlin.

**Building only where it belongs** (in place since 22 December 2026):
- One `SwiftMultiplatform` target. A shared file imports UIKit on Apple and `SwiftMultiplatformFoundation` on Android, and is wrapped in
  `#if canImport(UIKit) || os(Android)`.
- Platform code sits beside the code it belongs to: `X.apple.swift` (`#if canImport(UIKit)`) and `X.android.swift`
  (`#if os(Android)`), named as in Compose. Older Apple-only files keep their names.
- `SwiftMultiplatformFoundation` has the few Foundation, CoreGraphics and simd types the shared code uses. Foundation itself would add
  36 MB. On other systems it is empty.
- The Kotlin files are a Gradle library that Apple builds never see.

The tree, with folders still to come marked `+`:

```
Sources/
  SwiftMultiplatformRuntime/            shared
  SwiftMultiplatformFoundation/              Android: small stand-ins for Apple's types
  SwiftMultiplatform/
    ui/ foundation/ animation/    shared, with .apple.swift and .android.swift files
    cupertino/                    Apple only so far
+ SwiftMultiplatformHaze/               translated from Haze, same file names
Platforms/Android/
  compose-android                 checks, makes, builds and runs apps, see ANDROID_APP.md
  template/                       what a new app starts as
  host/                           Kotlin library: ComposeView, ComposeActivity, same folders as androidMain
  MiniApp/                        test app, and the same screens in real Compose
  ViewTrial/                      the first trial
LICENSES/Apache-2.0.txt           licence of the translated code
NOTICE                            who it came from
```

## Selection handles, menu and magnifier

As in Compose, each handle is a small window of its own (`AndroidSelectionHandles.android.kt`), the menu is Android's floating
toolbar (`AndroidTextContextMenuToolbarProvider.android.kt`) and the magnifier is Android's. Swift decides everything about them
(`TextFieldSelectionState.swift`): once a frame it works out where they are and tells Kotlin only when something changed.

`bench/handles.sh <serial>` touches the handles and the menu in both apps and compares text, positions, menu items and pictures.
On the S25, with the real keyboard up: 181 of 183 lines the same. The other two are a drag read one step early or late, at another
place in every run and in either app. The pictures are the same but for the system's "Copied" message fading and:
- Compose's menu also had Autofill, which fields here didn't offer at the time of that run. They do now.
- After Paste and Select all the keyboard's own strip offers the clipboard here and not in Compose. Not looked into.

Selecting text outside fields (`SelectionContainer`) is translated file by file in `foundation/text/selection`. A row with a
selection stays composed when a lazy list scrolls it away, as with Compose's `PinnableContainer`.

Fields also take a mouse, autofill, their own fonts and a stylus. On the Pixel 3 the mouse (click, drag, double click, wheel) and
the fonts were tried; autofill and the stylus weren't. Left out: handwriting gestures (select, delete, insert), scrolling on when a
mouse drag passes the edge, and the older `Autofill`/`AutofillTree` interface.

### One interface, separate code per platform

Where platforms really differ, the shared code calls one interface and each platform has its own code behind it, as
Compose does with `expect` and `actual`. Decided on 22 December 2026. Text fields are the first example:

| Part | Shared | Apple | Android |
|---|---|---|---|
| Text, selection, undo, transformations | `TextFieldState.swift` | | |
| `BasicTextField(...)`, the call an app makes | one signature | | |
| Taps, handles, cursor look, menus | | as UIKit | as Compose |
| Keyboard | | `UITextInput` (`TextInputHost.swift`) | `InputConnection` (`ImeEditCommand.swift` and Kotlin) |
| Measuring and drawing text | `TextLayoutResult` functions | CoreText and Metal | `BoringLayout`, `StaticLayout` |
| Checked against | | a real `UITextView` | real Compose |

The files are named as in Compose, with the platform before the extension:

| Shared | Apple | Android |
|---|---|---|
| `TextLayout.swift`: `TextLayoutInput`, `TextLayoutResult`, `TextMeasurer` | `TextLayout.apple.swift` | `TextLayout.android.swift` |
| `BasicTextField.swift`: the public calls | `BasicTextField.apple.swift` | `BasicTextField.android.swift` |

A platform's text layout file has `LayoutLine`, `RenderedText` (what drawing keeps), `TextLayouter`, and an extension of
`TextLayoutResult` that answers where a character, a word or a selection is. Its text field file has `CoreTextField`.

**Rules for copied files:** keep the AOSP header, state that the file was changed, and add it to `NOTICE`. Use our own
Kotlin package, never `androidx.compose.*`: an app may contain the real Compose too, and the classes would clash.

**Headers for translated files:** `Sources` uses the short AOSP header with `SPDX-License-Identifier: Apache-2.0`. Every
file translated from Compose has one. Original work (Metal renderer, UIKit bridges, `cupertino`) doesn't. Files
translated from Haze keep Haze's own two lines, with the year of the original file:

```
// Copyright 2025, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0
```

Add Haze to `NOTICE` in the same commit as its first translated file.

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

## Haze: blur and glass

[Haze](https://github.com/chrisbanes/haze) by Chris Banes, Apache 2.0. Version 2.3.0 (December 2026) has blur
(`haze-blur`), ready-made iOS, Windows and Material looks (`haze-blur-materials`) and a glass effect (`haze-glass`).

It can't be used as a library: it is built on Compose's own Kotlin modifiers. So it is translated, like Compose itself. What
is shared and what isn't:

| Part | Where | Shared |
|---|---|---|
| `hazeSource`, which layers are behind, their order and place | `haze/haze/` | Yes |
| Styles and settings of blur (`hazeBlur`) and glass (`hazeGlass`) | `haze/haze-blur/`, `haze/haze-glass/` | Yes |
| Shader text of the glass | `GlassShaders.swift` | Yes, SkSL. Android compiles it as AGSL; Skia on Linux and Windows takes the same text |
| Drawing on Android | `Platforms/Android/host/.../haze/` | Kotlin, `RenderEffect` and `RuntimeShader` |
| Drawing on Apple | `*.apple.swift` | The Metal renderer's own blur and `GlassSpec`. The glass hasn't been looked at on a screen |

| Android | Blur | Glass |
|---|---|---|
| 13 and newer | `RenderEffect` with shaders | Full |
| 12 | `RenderEffect` | An even colour and an edge line |
| 11 and older | Tint only | An even colour and an edge line |

Left out: glass shapes that flow together (`hazeGlassContainer`), touch lighting, continuous corners, the extra sharp detail in
clear glass, RenderScript, and Haze's ready-made material looks for glass.

Two differences from Haze, both for speed. Glass that only bends at its edge doesn't ask for more of what is behind it than its
own size, and `GlassCard`, `GlassSheet` and `SidePanel` compute at half resolution (under a strong blur it doesn't show).
Pixel 3, ten pieces of glass over a moving picture: 60 fps, no late frames. A side sheet on top of that: about 52 fps.

## Glass controls

Material 3 is the look on Android. For apps that want glass there is a small set in `Sources/SwiftMultiplatform/glass/`, modelled on
the KmpTv app: `GlassButton`, `CircleGlassButton`, `GlassCard`, `GlassSheet`, `SidePanel`, `GlassTextField`, `GlassSearchField`,
`GlassSlider` and `GlassTabTray`, with colours in `LocalGlassColors`. They are drawn with `hazeGlass` over anything marked with
`hazeSource`. Test page: "Glass". The `cupertino` components stay on Apple.

## Order

1. `AndroidViewHolder` and `AndroidView`, replacing the trial's `ViewHolder`.
2. Input connection, so text fields work. Typing done in the mini app, see below.
3. Accessibility. Done in the mini app, see below; what is missing is listed there.
4. Popups and dialogs.
5. Autofill, content capture, scroll capture, drag and drop.
6. Haze blur, then the iOS-style components, then Haze glass.

Each step gets a screen in `Platforms/Android/MiniApp` built twice, in Swift and in real Compose, and compared for pixels
and time.

## What the mini app showed

One list screen, the same in both, Galaxy S25 at 120 Hz against Jetpack Compose 1.12.1. Medians of four alternating
rounds, UI-thread time per frame. "First version" was three rounds, before the speed work.

| | Swift, first version | Swift, now | Kotlin |
|---|---|---|---|
| Slow drag, typical | 2.1 ms | 0.96 ms | 0.98 ms |
| Slow drag, 95% under | 3.0 ms | 1.50 ms | 1.51 ms |
| Fling, typical | 2.3 ms | 1.04 ms | 0.94 ms |
| Fling, 95% under | 3.5 ms | 1.39 ms | 1.49 ms |
| Memory | | 71 MB | 84 MB |
| Cold start | | 98 ms | 96 ms |
| App size | 68 MB | 12 MB | 1.7 MB |

Again on 2026-12-23, after Material 3, text input, selection and glass: Pixel 3 at 60 Hz, Compose 1.12.1, medians of three
alternating rounds. UI-thread time per frame, Swift / Kotlin:

| | List | Feed | Markdown |
|---|---|---|---|
| Slow drag, typical | 1.07 / 1.47 ms | 1.08 / 1.29 ms | 1.00 / 1.38 ms |
| Fling, typical | 1.51 / 1.80 ms | 1.03 / 1.26 ms | 1.33 / 1.71 ms |
| Fling, 95% under | 3.32 / 4.09 ms | 2.30 / 2.40 ms | 3.98 / 4.68 ms |
| Small animation, typical | 0.38 / 0.30 ms | 0.40 / 0.30 ms | 0.38 / 0.34 ms |
| Memory | 60 / 80 MB | 66 / 105 MB | 62 / 77 MB |
| Cold start | 159 / 212 ms | 152 / 205 ms | 162 / 206 ms |

The app file is 16.7 MB against 3.6 MB. Pixels that differ: none on list, feed, markdown, controls, fields and Material; 674 on
the images screen, all in the smoothed edge of vector circles and at most 18 of 255 levels.

### Harder screens

Same phone, four alternating rounds each, UI-thread time per frame, Swift / Kotlin:

| | Feed | Long markdown file |
|---|---|---|
| Slow drag, typical | 0.86 / 0.95 ms | 0.81 / 0.96 ms |
| Slow drag, 95% under | 1.23 / 1.45 ms | 1.21 / 1.42 ms |
| Fling, typical | 0.67 / 0.66 ms | 0.73 / 0.76 ms |
| Fling, 95% under | 1.65 / 1.50 ms | 1.54 / 1.65 ms |
| Sideways row, typical | 0.58 / 0.54 ms | |
| Sideways row, 95% under | 1.10 / 1.17 ms | |
| Memory | 87 / 105 MB | 75 / 81 MB |
| Different pixels at rest, header left out | 0 | 0 |

- **Feed:** rows that scroll sideways, shadows, gradients, clipped shapes, drawn charts, wrapping chips, endless animations.
- **Markdown:** 338 KB with bold, italic, code, links, code blocks, quotes and tables. Android lays out the text in both
  apps, with the same span classes.

The first sideways number (0.39 / 0.51 ms) was wrong: the Swift host only passed on vertical drags, so its row stood
still. The benchmark now fails if the row didn't move. Total main-thread CPU per frame is still higher for Swift: 1.13
against 0.91 ms sideways, 1.42 against 1.23 ms in the feed drag.

Each app missed at most one frame in a phase. Rare longest frames: 4.0 ms for Swift and 2.8 ms for Kotlin in the markdown drag. The markdown timing
was taken just before the last shadow and gradient fixes, which that screen hardly uses.

Measured again after moving to the merged library and adding text input and accessibility, two rounds each, UI-thread
time per frame, Swift / Kotlin:

| | List | Feed | Markdown |
|---|---|---|---|
| Slow drag, typical | 0.92 / 1.07 ms | 0.91 / 1.04 ms | 0.86 / 1.01 ms |
| Slow drag, 95% under | 1.44 / 1.71 ms | 1.19 / 1.46 ms | 1.28 / 1.46 ms |
| Fling, typical | 1.03 / 1.04 ms | 0.67 / 0.68 ms | 0.76 / 0.79 ms |
| Fling, 95% under | 1.40 / 1.48 ms | 1.63 / 1.58 ms | 1.54 / 1.76 ms |
| Sideways row, typical | | 0.61 / 0.50 ms | |
| Memory | 74 / 90 MB | 79 / 104 MB | 74 / 83 MB |

The list had become about 25% slower with the accessibility work. Two causes, both fixed:
- Any custom modifier stopped a row from being shifted instead of placed again, also one that only describes it to a
  screen reader. Now only modifiers that lay out or ask for positions do (`updateCanShift`).
- The host looked for accessibility changes ten times a second for test tools too. Compose does so only while a real
  service is on.

What the Android host has to do for these to match:
- Set `Outline.alpha` to 1, and call `enableZ` around a child with a shadow. Without both, shadows are silently missing.
- Clip scroll containers along the scroll axis only, with 30 dp at the sides (`clipScrollableContainer`).
- Draw with `DITHER_FLAG`, or gradients differ slightly.
- Turn on `setUseLineSpacingFromFallbacks` for text.

Not covered yet: gradients on free-form paths, images, blur, nested text styles from links.

### Accessibility

`AndroidComposeViewAccessibilityDelegateCompat` is translated. Swift writes the unmerged semantics tree as one list
(`SemanticsSnapshot.swift`), only when someone asks for it. Kotlin turns it into `AccessibilityNodeInfo`s, events, reading
order, touch exploration and moving through text.

`bench/a11y.sh` prints what a service can read in each app, performs the same actions in both and compares. Galaxy S25,
Android 17:

| Screen | Lines compared | Different |
|---|---|---|
| Controls: toggles, radio buttons, slider, progress, live region, custom actions, turned and hidden items, lists | 229 | 1 |
| List, with a native `EditText` | 210 | 6, all scroll events: see below |
| Feed | 85 | 1 bar that was moving at the time |
| Markdown | 29 | 0 |

The one on the controls screen is an event about a row that had already scrolled away. Compose itself sends events only
when a service is on; the test turns that on with `forceAccessibilityForTesting`.

First TalkBack try (S25) led to three changes. The list row is now one stop, with its button after it, in both apps; it
had no grouping, so Compose's order put the button between title and message. The native `EditText` opens the keyboard:
the trial had turned that off. A reused lazy row gets a new semantics id, as in Compose's `onReuse`; before, a service
could take a recycled row for the one it was on. With the extra events now listed for the list screen, its remaining
differences are the row an event names while scrolling and the class name of the native view's wrapper.

Not done: a full TalkBack pass. The state words ("On", "Partially checked") are English only; Compose
ships them translated. Also missing: links in text, page up and down, test tags as resource ids,
right-to-left checks. The shared `ownSemantics()` still calls every clickable a button; the Android tree doesn't use it.

### Text input

As in Compose 1.12.1, Kotlin's `InputConnection` holds no text: every call goes to `ImeEditCommandScope` in Swift, which
edits the shared `TextFieldState`. Keys, taps, double taps, long press and drag, Android's own suggestion for what to
select, the cursor and scrolling are there too.

`bench/typing.sh` makes the same calls in both apps, first a fixed script and then random ones, and prints text,
selection, capitals mode and result after each. Galaxy S25, Android 17: 974 of 974 lines the same with 400 random steps,
and none of ten pictures differs in a pixel. The accessibility of the fields screen is the same too (18 lines). iOS has
the same kind of test, `TypingParityTests`: 400 edits in our field and a `UITextView`.

What it found:
- Swift's `==` calls "é" and "e" with a combining accent equal. A change from one to the other was dropped while the
  selection moved. That was also wrong on iOS; compare text with `sameCharacters`.
- Text that is one simple line must use `BoringLayout`, as in Compose. Its line is a whole number of pixels wide.
- JNI's own string functions break emoji. Strings cross as UTF-16.

Not done: selection and cursor handles, the copy and paste menu, the magnifier, dragging to scroll a field, moving the
field above the real keyboard, handwriting, images from the keyboard, autofill. The test doesn't use a real keyboard app.

### Coming back to the app

Android throws away every `RenderNode`'s drawing while the window is hidden. The host only recorded again when Swift had
something new, so the screen stayed white until a scroll. It now records again when the window becomes visible.
`MiniResume` checks it: away and back twice, hidden and shown, closed and opened again. All four differed before the fix
(2,526,006 pixels, the whole screen, for the first three) and are identical after it, on the feed, markdown and controls
screens.

### One frame ahead of the screen

In some runs GPU time per frame showed 4 to 5 ms instead of 0.8. A system trace shows Android's "buffer stuffing": after
one late frame the app stays a frame ahead of the screen for as long as something animates. The GPU does no extra work,
but touch lags by one frame (8 ms at 120 Hz). Real Compose can get into it too.

The usual cause here was the first frame, which is late while Android sets up the GPU. The host now asks for the second
frame only once the first has been handed over (`registerFrameCommitCallback`, Android 10 and newer). Cold starts that
ended up a frame or more ahead, on the S25:

| Swift, before | Swift, now | Kotlin |
|---|---|---|
| 18 of 30 | 3 of 30 | 2 of 30 |

A late frame during scrolling can still cause it; that is not handled.

With whole-pixel layout, every pixel of the list matches real Compose at rest; the header's rotating icon differs slightly.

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
