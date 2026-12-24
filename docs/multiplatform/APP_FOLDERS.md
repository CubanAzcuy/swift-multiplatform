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
  core/                      logic without screens; its tests are in tests/core
    Counter.swift              shared
    android/Platform.swift     the same function, Android's way
    apple/Platform.swift       iPhone, iPad, Mac and Apple TV
    linux/Platform.swift
  feature/home/              a feature: its screens and what belongs to them
  app/
    shared/App.swift           puts the features together
    android/Entry.swift        the start on Android, a few lines
    linux/main.swift           the start on Linux, a few lines
  assets/                    pictures, video and files for all platforms
  android/                   the Android project (Gradle): manifest, icons, Kotlin, Maven libraries
  ios/                       the Xcode project for iPhone, iPad and Mac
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
| A screen | `feature/…` |
| Logic, models, network | `core`, or a module of its own |
| Swift that calls Android (`JavaObject`, `AndroidView`) | the module's `android` folder |
| UIKit, AVFoundation and so on | the module's `apple` folder |
| Kotlin or Java: a service, a widget, an SDK with its own activity | `android/app/src/main/java`; Swift reaches it by its class name with `JavaObject`, or through `ComposePlatformBridge` |
| An Android library from Maven | `android/app/build.gradle.kts` |
| A permission | `android/app/src/main/AndroidManifest.xml`; for iPhone the Info settings of the Xcode project |
| Something several apps need | a package of its own |
| A service to swap in tests | a protocol in `core`, handed to `App(…)` by each platform's start |

## Modules

- One target for each module, not one for each platform. `module("FeatureSearch", "feature/search", ["Core", ui])` in `Package.swift`.
- Another module sees only what is `public`. Features don't import each other; `app/shared` knows them all.
- On Android all Swift modules end up in one library file.
- A module with Kotlin has a second half: a Gradle library named in `android/settings.gradle.kts` and in the app's dependencies, by hand today.
- In Xcode, an app and its test bundle should link the same one product of a package, or the app gets two copies of the library.

## State

- `swift test` on the Mac itself does not work: the UI needs iOS, Android or Linux. Run the tests with `swift-multiplatform linux test`.
- The Xcode project has no Apple TV app yet.
- Our own test app, `TestApp/`, has these folders but no `ios/`: the iPhone and Mac test app is still `MacTestApp/`. Eleven screens are shared, as links in
  `app/shared/Screens`.
