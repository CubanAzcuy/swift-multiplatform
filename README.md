# Swift Multiplatform

[![License: Apache 2.0](https://img.shields.io/badge/license-Apache_2.0-blue)](LICENSE)
![Follows Compose 1.13.1](https://img.shields.io/badge/follows-Compose_1.13.1-4285F4)
![Platforms: iOS, iPadOS, macOS, tvOS, Android, Linux](https://img.shields.io/badge/platforms-iOS_|_iPadOS_|_macOS_|_tvOS_|_Android_|_Linux-lightgrey)
![State: experimental](https://img.shields.io/badge/state-experimental-orange)

Build apps for iPhone, iPad, Mac, Apple TV, Android, Android TV and Linux from one Swift code base, with Jetpack Compose's way of writing UI. There is a web UI too, as [swift-multiplatform-web](https://github.com/CubanAzcuy/swift-multiplatform-web).

> [!WARNING]
> **Vibe coded and highly experimental.** Almost all of this code was written by AI, directed by one person. It is not ready for real products:
> expect bugs, missing parts and changes that break your code without notice.

- **Compose, in Swift.** `@Composable`, `remember`, `Modifier`, `LazyColumn`, `LaunchedEffect`: Google's names, behaviour and folders. If you know Compose, you know this library.
- **At home on each platform.** Material 3 on Android, Apple's controls and Liquid Glass on Apple, the looks of four desktops on Linux.
- **Drawn natively.** Metal on Apple, Android's own `RenderNode` and text on Android, Skia on Linux. No web view and no JVM code of yours.
- **More than UI.** Navigation, storage, HTTP, permissions and video, each with one API.

[Why](#why) • [Quick start](#quick-start) • [Platforms](#platforms) • [Modules](#modules) • [Guides](#guides) • [How it works](#how-it-works) • [License](#license)

```swift
import SwiftMultiplatform
import SwiftMultiplatformRuntime

@Composable
public func Counter() {
    let count = rememberSaveable { mutableStateOf(0) }
    let colors = LocalColorScheme.current

    Column(
        Modifier.empty
            .fillMaxSize()
            .background(colors.background)
            .safeDrawingPadding()
            .padding(24),
        verticalArrangement: .spacedBy(16)
    ) {
        BasicText(
            "Tapped \(count.value) times",
            style: TextStyle(size: 32).copy(color: colors.label)
        )
        Box(
            Modifier.empty
                .clip(.rounded(24))
                .background(Color(0xFF6650A4))
                .clickable { count.value += 1 }
                .padding(horizontal: 24, vertical: 14)
        ) {
            BasicText(
                "Tap",
                style: TextStyle(size: 16).copy(color: Color(0xFFFFFFFF))
            )
        }
    }
}
```

## Why

I kept starting apps for several platforms, and before AI they were always half done. I wanted one toolkit that made them easy to finish.

- **[Flutter](https://flutter.dev)** works everywhere, but to me it never felt native. It draws its own take on each platform and didn't seem to try to match.
- **[Compose Multiplatform](https://www.jetbrains.com/compose-multiplatform/)** is the approach I like best. But support differs between platforms, and I didn't want to ship Java for desktop apps or bring a garbage collector to the Mac.
- **[SwiftUI](https://developer.apple.com/swiftui/)** is good, but it isn't open source. Projects like [OpenSwiftUI](https://github.com/OpenSwiftUIProject/OpenSwiftUI) are closing that gap, but I wanted the core ideas open, and Apple's rendering is tied to its own libraries.

Google and JetBrains rewrote UI from the ground up with **[Jetpack Compose](https://developer.android.com/compose)** and **[Compose Multiplatform](https://www.jetbrains.com/compose-multiplatform/)** and published the source, so its behavior can be matched closely. So I reimplemented Compose in Swift: a modern language without the JVM. Most of it is Compose. The Apple-style controls come from my own timing of the real ones and from what's published online.

The goal is a Swift toolkit for building apps across native platforms, with tools written in Swift where possible, and a [terminal version](https://github.com/CubanAzcuy/swift-multiplatform-terminal) to help with tooling. The web has its own UI package, [swift-multiplatform-web](https://github.com/CubanAzcuy/swift-multiplatform-web), which draws with real HTML and CSS and is earlier than the rest.

### Should you use it?

**This is for hobbyists and tooling, not for full apps that people depend on.** For real work, use and support the projects above: [SwiftUI](https://developer.apple.com/swiftui/), [Jetpack Compose](https://developer.android.com/compose), [Compose Multiplatform](https://www.jetbrains.com/compose-multiplatform/) or [Flutter](https://flutter.dev). They have teams behind them, and this has one person and AI.

### Speed so far

Measured 2027-01-01, release builds, median of three rounds taken in turn. Lower is better. "Ours" is commit `f9953fc2`; there is no release yet. Every screen, with screenshots: [docs/BENCHMARKS.md](docs/BENCHMARKS.md).

**iPad Air (4th generation), iPadOS 26.6.1, live dashboard**

| | Version | Processor time per frame | App memory |
|---|---|---|---|
| SwiftUI | iPadOS 26.6.1 | 11.3 ms | 13 MB |
| **Ours** | `f9953fc2` | **11.6 ms** | **68 MB** |
| Compose Multiplatform | 1.13.0 | 12.3 ms | 80 MB |
| Flutter | 3.50.4 | 13.0 ms | 128 MB |

Processor time here includes the system's drawing process. Slightly behind SwiftUI on processor time, slightly ahead of Compose Multiplatform and Flutter, and well behind SwiftUI on memory.

**Android, against Google's own Compose** (foundation 1.13.1, Material 3 1.5.0, Kotlin 2.4.20), processor time of the app per frame

| Device | Screen | Ours | Google's Compose | Ours takes |
|---|---|---|---|---|
| Pixel 3, Android 14 | Dashboard | 11.9 ms | 11.5 ms | 3% longer |
| Pixel 3, Android 14 | Full dashboard | 12.9 ms | 11.8 ms | 9% longer |
| Pixel 3, Android 14 | Feed | 6.6 ms | 6.1 ms | 8% longer |
| Pixel 3, Android 14 | List | 5.8 ms | 5.4 ms | 7% longer |
| Pixel 3, Android 14 | Long document (markdown) | 6.9 ms | 6.5 ms | 6% longer |
| Pixel 3, Android 14 | TV page | 8.8 ms | 8.9 ms | about the same |
| NVIDIA SHIELD TV, Android 9 (2026-12-31, `e5f358dd`) | TV page | 8.9 ms | 7.4 to 7.8 ms | 14 to 20% longer |

At rest, Google's Compose is faster on every screen measured except the TV page on the Pixel 3. While scrolling it goes both ways. On the SHIELD this library also used more memory: 93 MB against 76 MB.

## Screenshots

The app that `swift-multiplatform new` makes, unchanged:

| Android phone (Pixel 3) | Linux | Apple TV (simulator) |
|---|---|---|
| <img src="docs/screenshots/phone.jpg" width="180" alt="The starter app on an Android phone"> | <img src="docs/screenshots/linux.jpg" width="180" alt="The starter app on Linux"> | <img src="docs/screenshots/appletv.jpg" width="420" alt="The starter app on Apple TV"> |

| iPad (iPad Air 4) | Mac | Android TV (emulator) |
|---|---|---|
| <img src="docs/screenshots/tablet.jpg" width="180" alt="The starter app on an iPad"> | <img src="docs/screenshots/mac.jpg" width="320" alt="The starter app on a Mac"> | <img src="docs/screenshots/androidtv.jpg" width="420" alt="The starter app on Android TV"> |

## Quick start

The [tools](https://github.com/CubanAzcuy/swift-multiplatform-tools) set up your computer and make an app:

```sh
git clone https://github.com/CubanAzcuy/swift-multiplatform-tools.git && swift-multiplatform-tools/setup

swift-multiplatform new MyApp --name "My App" --id com.example.myapp && cd MyApp
swift-multiplatform android run             # Android and Android TV
swift-multiplatform ios                     # opens the Xcode project, for iPhone, iPad, Mac and Apple TV
swift-multiplatform linux run               # Linux
```

They also add new projects, a phone picker, Run and Debug to VS Code.

**In an iOS app you already have**, `ComposeView` is a `UIView`:

```swift
controller.view = ComposeView(frame: window.bounds) { Counter() }
```

## Platforms

| Platform | Drawn with | State |
|---|---|---|
| iPhone, iPad, Mac (Catalyst), Apple TV | Metal | Works |
| Android 9 and later, Android TV | Android's own `RenderNode` and `Canvas` | Works, tested on real phones and a SHIELD TV. On Android 9 there is no live blur, and some blend modes draw as the usual one |
| Linux (arm64) | Skia in an SDL 3 window, on Wayland or X11 | Window, input, text and images work, mostly tried on KDE. Scroll bars are there to add (`VerticalScrollbar`). Screen readers through AccessKit (`Tools/get-accesskit.sh`), not tried with Orca yet. Missing: system services |
| Web | Real HTML and CSS, through [swift-multiplatform-web](https://github.com/CubanAzcuy/swift-multiplatform-web) | Early: it has UI of its own, and what differs is [listed](https://github.com/CubanAzcuy/swift-multiplatform-web/blob/main/docs/DIFFERS_ON_WEB.md) |
| Windows | | Not started |

Apple platforms start at iOS 17, tvOS 17 and macOS 14. There are no version tags yet: an app follows each library's `main`, so an update can change it.

**One app on all of them.** On 2026-12-29 one new app from `swift-multiplatform new` ran on Android, iPhone, iPad, Apple TV, Android TV and Linux, with navigation,
a list, pictures, a text field, stored text, network and a playing video. Android TV was a real SHIELD; the others were simulators, an emulator and a virtual
screen. Sound was not checked.

## Modules

In this repo:

| Module | What it is |
|---|---|
| `SwiftMultiplatform` | Layout, text, lists, gestures, animation and graphics. No controls of a design library |
| `SwiftMultiplatformMaterial3` | Material 3, on Android and Linux |
| `SwiftMultiplatformCupertino` | SwiftUI's controls and containers, on Apple |
| `SwiftMultiplatformGlass` | Blur (Haze) and glass controls |
| `SwiftMultiplatformTvMaterial` | Google's design for Android TV (`androidx.tv:tv-material` 1.1.0): cards, tabs, drawers and buttons that grow and glow with the focus. Import it in place of `SwiftMultiplatform`; Material 3 comes behind it |
| `SwiftMultiplatformRuntime` | `@Composable`, state, snapshots, recomposition, effects, saved state and lifecycle. `DataClass` gives a struct Kotlin's `copy`. No UI |
| `SwiftMultiplatformMolecule` | Optional: runs a presenter without a screen, for tests, as [Molecule](https://github.com/cashapp/molecule) does |
| `SwiftMultiplatformLinuxStyles` | The looks of GNOME, KDE, COSMIC and Cinnamon. Linux only |
| `SwiftMultiplatformFoundation` | The few Foundation types the shared code needs on Android and Linux, without Foundation's size |

Packages of their own; take the ones you need:

| Package | What it is |
|---|---|
| [swift-multiplatform-navigation](https://github.com/CubanAzcuy/swift-multiplatform-navigation) | Navigation 3: back stack, entries, scenes and `NavDisplay` |
| [swift-multiplatform-http](https://github.com/CubanAzcuy/swift-multiplatform-http) | HTTP over each platform's own client |
| [swift-multiplatform-storage](https://github.com/CubanAzcuy/swift-multiplatform-storage) | Folders, settings, secrets and encrypted files |
| [swift-multiplatform-platform](https://github.com/CubanAzcuy/swift-multiplatform-platform) | Permissions, and the phone's own services and screens |
| [grdb-sq](https://github.com/CubanAzcuy/grdb-sq) | `.sq` files for GRDB: SQL in, typed Swift out |
| [swift-multiplatform-video](https://github.com/CubanAzcuy/swift-multiplatform-video) | Video: AetherEngine on Apple, Media3 on Android, libmpv on Linux |
| [swift-multiplatform-web](https://github.com/CubanAzcuy/swift-multiplatform-web) | The app on a web page, as WebAssembly drawing real HTML and CSS |
| [tile](https://github.com/CubanAzcuy/tile) | Loads and caches images |
| [swift-multiplatform-android](https://github.com/CubanAzcuy/swift-multiplatform-android) | The Kotlin an Android app needs. Comes along by itself |
| [swift-multiplatform-tools](https://github.com/CubanAzcuy/swift-multiplatform-tools) | The command, setup and the VS Code extension |

## Guides

- [If you know Compose](docs/multiplatform/FROM_COMPOSE.md): what is different, and what may confuse you
- [An app and its folders](docs/multiplatform/APP_FOLDERS.md)
- [Android](https://github.com/CubanAzcuy/swift-multiplatform-tools/blob/main/docs/ANDROID_APP.md): build, run, debug, profile
- [Linux](https://github.com/CubanAzcuy/swift-multiplatform-tools/blob/main/docs/LINUX_APP.md): build, test, screenshots, package
- [Navigation](https://github.com/CubanAzcuy/swift-multiplatform-navigation/blob/main/docs/NAVIGATION.md): bars, back, events, two panes
- [Previews](docs/multiplatform/PREVIEWS.md): pictures of `@Preview` functions while you edit

## How it works

- **`@Composable`** is a Swift macro in place of Kotlin's compiler plugin. It rewrites the function's body so that it can be skipped and restarted.
- **The runtime** has Compose's parts: slot table, composer, recomposer and MVCC snapshots. Parameters are compared with `==` when they are `Equatable`,
  and by identity when they are objects. Closure parameters are remembered.
- **Phases** are separate. Reading state in layout only lays out again, reading it while drawing only draws again, and moving a layer draws nothing again.
- **Platforms** are chosen by the build. A file or folder for one platform is compiled for that platform only, behind an interface all of them share.

| Folder | Port of |
|---|---|
| `Sources/SwiftMultiplatformRuntime/runtime` | `compose/runtime` |
| `Sources/SwiftMultiplatform/ui` | `compose/ui` |
| `Sources/SwiftMultiplatform/foundation` | `compose/foundation` |
| `Sources/SwiftMultiplatform/animation` | `compose/animation` |
| `Sources/SwiftMultiplatformMaterial3` | `compose/material3` |
| `Sources/SwiftMultiplatformGlass/haze` | [Haze](https://github.com/chrisbanes/haze) |
| `Sources/SwiftMultiplatformCupertino`, `SwiftMultiplatformGlass/glass` | Our own: Apple's controls and Liquid Glass |

Each design library is a product of its own, and each import brings the core with it:

| Import | What it gives |
|---|---|
| `SwiftMultiplatform` | The core: runtime, ui, foundation, animation. No design library. |
| `SwiftMultiplatformMaterial3` | Material 3, on Android and Linux. On Apple only its adaptive layouts, window size classes and colour maths. |
| `SwiftMultiplatformCupertino` | SwiftUI's controls and containers, on Apple, with Material 3's window size classes and `NavigationSuiteScaffold` types. On Android and Linux only `containerShape` and concentric corners. |
| `SwiftMultiplatformGlass` | Haze and the glass controls. |
| `SwiftMultiplatformTvMaterial` | Android TV's Material, with Material 3 behind it. |

## Differences from Compose

Coming from Kotlin, know these first. The full list, with examples: [If you know Compose](docs/multiplatform/FROM_COMPOSE.md).

- **Give rows of a plain `for` loop a `key(id)`**, more than in Kotlin. An `if` needs nothing.
- **`var x by remember { … }` is `@Remembered var x = …`**, or `let x = remember { mutableStateOf(…) }` and `x.value`.
- **A class that changes inside looks unchanged**, and its composable is skipped. Use structs or `mutableStateOf`.
- **`Color(0x112233)` is see-through**, as in Compose: `Color(0xFF112233)`.
- **`@Composable` goes on functions, not on closures**, and inside a method you write `self.` in full.
- **On Apple platforms, controls and scrolling feel like Apple's.** On Android they follow Google.

## Tests

```sh
swift test -j 3
```

This runs the runtime and macro tests, and the UI tests that need no screen, on a Mac. Tests that draw run in the iPhone
simulator (`MacTestApp`) and on Linux (`TestApp`).

### Picture tests

`try t.onNodeWithTag("card").assertAgainstGolden("card")` compares what is drawn with a golden picture in `__goldens__` beside
the test file: `card.png` on Apple platforms, `card.android.png` on Android. A missing golden is written and the test fails once;
a picture that differs is written next to it, with the changed pixels marked in `.diff.png`. `GoldenOptions` says how far apart
pixels may be.

On Android, `swift-multiplatform android test` runs an app's tests on a phone or emulator, and `--record` writes the goldens
anew. The app's `Package.swift` names the tests in its Android case, as for Linux:

```swift
package.targets.append(.testTarget(name: "AndroidScreenTests", dependencies: [...], path: "tests/screens-android"))
```

Record and compare on the same kind of device: graphics and screen size change the pictures. On Linux,
`swift-multiplatform linux test` compares whole screens instead.

## Contributing

[How to help](CONTRIBUTING.md) • [Code of conduct](CODE_OF_CONDUCT.md) • [Reporting a security problem](SECURITY.md) • [Changelog](CHANGELOG.md)

## License

[Apache License 2.0](LICENSE). Large parts are translated from the Android Open Source Project's Jetpack Compose, under the Apache License 2.0. [NOTICE](NOTICE) says which parts, and names
the other projects this one uses. The license texts are in [LICENSES](LICENSES).
