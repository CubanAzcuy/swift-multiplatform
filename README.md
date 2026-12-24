# Swift Multiplatform

> [!WARNING]
> **Vibe coded and highly experimental.** Almost all of this code was written by AI, directed by one person. It is not ready for real products:
> expect bugs, missing parts and changes that break your code without notice.

Jetpack Compose's model, written in Swift: one code base for iPhone, iPad, Mac, Apple TV, Android and Linux.

The runtime, layout, UI and navigation follow Google's Compose: the same names, the same behaviour and the same folders. If you know Compose, you
know this library.

```swift
import SwiftMultiplatform
import SwiftMultiplatformRuntime

@Composable
public func Counter() {
    let count = rememberSaveable { mutableStateOf(0) }, colors = LocalColorScheme.current
    Column(Modifier.empty.fillMaxSize().background(colors.background).safeDrawingPadding().padding(24), verticalArrangement: .spacedBy(16)) {
        BasicText("Tapped \(count.value) times", style: TextStyle(size: 32).copy(color: colors.label))
        Box(Modifier.empty.clip(.rounded(24)).background(Color(0xFF6650A4)).clickable { count.value += 1 }.padding(horizontal: 24, vertical: 14)) {
            BasicText("Tap", style: TextStyle(size: 16).copy(color: Color(0xFFFFFFFF)))
        }
    }
}
```

## State

Names and APIs still change, and there are no version tags yet.

| Platform | Drawn with | State |
|---|---|---|
| iPhone, iPad, Mac (Catalyst), Apple TV | Metal | Works |
| Android 10 and later | Android's own `RenderNode` and `Canvas` | Works, tested on real phones |
| Linux (arm64) | Skia in an SDL 3 window, on Wayland or X11 | Window, input, text and images work, mostly tried on KDE. Missing: scroll bars, system services, screen readers |
| Windows | | Not started |

## Make an app

You need Swift 6.4.4. Apple platforms need Xcode, with iOS 17, tvOS 17 or macOS 14 and later. `check` lists what else is missing and how to get it.

```
Platforms/swift-multiplatform check
Platforms/swift-multiplatform new ~/MyApp --name "My App" --id com.example.myapp
cd ~/MyApp
…/swift-multiplatform android run     Android
…/swift-multiplatform ios             opens the Xcode project, for iPhone and Mac
…/swift-multiplatform linux run       Linux
```

`swift-multiplatform link` makes the command work in every folder. `swift-multiplatform editor` adds new projects, a phone picker, Run and Debug to VS Code.

- [An app and its folders](docs/multiplatform/APP_FOLDERS.md)
- [Android](docs/multiplatform/ANDROID_APP.md): build, run, debug, profile
- [Linux](docs/multiplatform/LINUX_APP.md): build, test, screenshots, package

### In an existing iOS app

`ComposeView` is a `UIView`:

```swift
controller.view = ComposeView(frame: window.bounds) { Counter() }
```

## Modules

| Module | What it is |
|---|---|
| `SwiftMultiplatformRuntime` | `@Composable`, state, snapshots, recomposition, effects, saved state, lifecycle, Molecule-style presenters. No UI |
| `SwiftMultiplatform` | Layout, text, lists, gestures, animation, graphics, Material 3, Cupertino controls and blur |
| `SwiftMultiplatformNavigation`, `SwiftMultiplatformNavigationUI` | Navigation 3: back stack, entries, scenes and `NavDisplay`. Bars, back and events: [NAVIGATION.md](docs/multiplatform/NAVIGATION.md) |
| `SwiftMultiplatformPlatformBridge` | Permissions, and the platform's own services and screens |
| `SwiftMultiplatformStorage` | Folders, settings, secrets and encrypted files |
| `SwiftMultiplatformHttp` | HTTP over each platform's own client |
| `SwiftMultiplatformPlayer` | Video on Apple and Android |
| `SwiftMultiplatformLinuxStyles` | The looks of GNOME, KDE, COSMIC and Cinnamon. Linux only |
| `SwiftMultiplatformFoundation` | The few Foundation types the shared code needs on Android and Linux, without Foundation's size |

Packages of their own: `tile` loads images, `swift-multiplatform-database` is a typed SQLite database, and `swift-multiplatform-video` plays video on all platforms.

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
| `Sources/SwiftMultiplatform/material3` | `compose/material3` |
| `Sources/SwiftMultiplatform/haze` | [Haze](https://github.com/chrisbanes/haze) |
| `Sources/SwiftMultiplatform/cupertino`, `glass` | Our own: Apple's controls and Liquid Glass |

## Differences from Compose

- **Movable content** moves between the compositions of one screen (lazy items, `SubcomposeLayout` slots) as in Compose, with these differences: its bodies all run again after a move; where the new place is composed during layout before the old one has let go, it is filled after layout, in the same frame; a `SubcomposeLayout` slot kept for reuse gives its movable content up. Between two `ComposeView`s it starts fresh.
- **`LayoutCoordinates`** follows `graphicsLayer` (translation, scale, rotation), but its bounds are not clipped by clipping ancestors, and `SemanticsNode.boundsInRoot` in tests is still the laid-out rectangle.
- **Macros** can't be put on closures, and a function can have only one macro that rewrites its body. Inside a `@Composable` method, write `self.` in full.

## Tests

```
swift test -j 3
```

This runs the runtime, macro, navigation, storage and HTTP tests, and the UI tests that need no screen, on a Mac. Tests that draw run in the iPhone
simulator (`MacTestApp`) and on Linux (`TestApp`).

## License

Large parts are translated from the Android Open Source Project's Jetpack Compose, under the Apache License 2.0. `NOTICE` says which parts, and names the
other projects this one uses. The license texts are in `LICENSES`.
