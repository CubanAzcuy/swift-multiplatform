# Swift Multiplatform: an app and its folders

```
swift-multiplatform new MyApp --name "My App" --id com.example.myapp
swift-multiplatform module feature/search --platforms android,apple
```

In VS Code: "Swift Multiplatform: New Project…" and "New Module…" (once: `swift-multiplatform editor`).
`swift-multiplatform link` makes the command work in every folder, also as `swift multiplatform new MyApp`.

```
MyApp/
  Package.swift              the modules of all platforms
  compose.properties         the app's name and id, for the tools
  platform/                  each platform's own project, and its start of a few lines
    android/                   Gradle: manifest, icons, Kotlin, Maven libraries; swift/Entry.swift is the start
    ios/                       the Xcode project for iPhone, iPad and Mac
    linux/main.swift           the start on Linux
  source/                    the app
    app/App.swift              puts the features together
    feature/home/              a feature: its screens and what belongs to them
    core/                      logic without screens; its tests are in tests/core
      Counter.swift              shared
      android/Platform.swift     the same function, Android's way
      apple/Platform.swift       iPhone, iPad, Mac and Apple TV
      linux/Platform.swift
    data/                      network, database, files, behind protocols (the module is called AppData)
  assets/                    pictures, video and files for all platforms
  tests/
```

## One platform's code

A folder `android`, `apple`, `linux` or `windows` directly inside a module is compiled for that platform only. No `#if` is needed, and files in
two of them may have the same name. Shared code calls a function; each folder has its version. Forget one, and that platform's build says
"cannot find … in scope".

- iPhone, Apple TV and Mac share `apple`. Where they differ: `#if os(tvOS)`, `#if targetEnvironment(macCatalyst)`.
- Android phones and TVs are one platform. The app decides while it runs.
- Autocomplete follows one platform at a time: "Swift Multiplatform: Which Platform's Files Should the Editor Follow?"
- A file ending in `.android.swift` is only a name to Swift. The folder is what counts.

## Which place for native code?

| You have | Put it in |
|---|---|
| A screen | `source/feature/…` |
| Logic, models, network | `source/data`; what several modules share in `source/core` |
| Swift that calls Android (`JavaObject`, `AndroidView`) | the module's `android` folder |
| UIKit, AVFoundation and so on | the module's `apple` folder |
| Kotlin or Java: a service, a widget, an SDK with its own activity | `platform/android/app/src/main/java`; Swift reaches it by its class name with `JavaObject`, or through `SwiftMultiplatformPlatformBridge` |
| An Android library from Maven | `platform/android/app/build.gradle.kts` |
| A permission | `platform/android/app/src/main/AndroidManifest.xml`; for iPhone the Info settings of the Xcode project |
| Something several apps need | a package of its own |
| A service to swap in tests | a protocol in `core`, handed to `App(…)` by each platform's start |

## Modules

- One target for each module, not one for each platform. `module("FeatureSearch", "source/feature/search", ["Core", ui])` in `Package.swift`.
- Another module sees only what is `public`. Features don't import each other; `source/app` knows them all.
- On Android all Swift modules end up in one library file.
- `SwiftMultiplatform` is the core. Controls come from a product of their own, which the module lists and imports: `SwiftMultiplatformMaterial3`
  (Android, Linux), `SwiftMultiplatformCupertino` (Apple), `SwiftMultiplatformGlass` (haze and glass).
- A module with Kotlin has a second half: a Gradle library named in `platform/android/settings.gradle.kts` and in the app's dependencies, by hand today.
- In Xcode, a test bundle that the app hosts links nothing from the library: it gets the app's copy. Linking one of its
  products puts a second copy of the runtime into the app, which crashes on the first screen ("SwiftMultiplatformRuntime is
  loaded 2 times"), or the build fails on a framework that is missing.

## Apps made before `platform/` and `source/`

They keep working: the tools read the Gradle folder from `gradle=` in `compose.properties`, and `module` makes new modules where `source/` is, or
next to the old ones.

## State

- `swift-multiplatform test` runs the tests without screens on the Mac. Plain `swift test` does not work there: the screens need iOS, Android or Linux.
- The Xcode project builds for iPhone, iPad, Mac and Apple TV; the Android app also shows on an Android TV's home screen. Neither gives a page large text or a layout for a
  television by itself.
- Our own test app, `TestApp/`, has these folders but no `platform/ios`: the iPhone and Mac test app is still `MacTestApp/`. Eleven screens are shared, as links in
  `source/app/Screens`.
