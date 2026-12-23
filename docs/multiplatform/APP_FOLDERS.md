# Where things go in an app

One folder, one Swift package, one native project for each platform that needs one. `TestApp/` and every app made with `compose-android new` or
`compose-linux new` look like this.

```
MyApp/
  Package.swift              the Swift code of all platforms
  compose.properties         the app's name and id, for compose-android and compose-linux
  Sources/
    Shared/                  the screens and the logic: nearly everything
      Camera.swift             what screens call, the same everywhere
      Camera.android.swift     how Android does it (#if os(Android))
      Camera.apple.swift       how iPhone, iPad, Mac and Apple TV do it (#if canImport(UIKit))
      Camera.linux.swift       how Linux does it (#if os(Linux))
    Android/Entry.swift      the start on Android, a few lines
    Linux/main.swift         the start on Linux, a few lines
  Tests/SharedTests/         tests of Shared, run on the computer
  assets/                    pictures, video and files for all platforms
  android/                   the Android project (Gradle)
    app/src/main/java/         the app's own Kotlin and Java
    app/src/main/res/          icons, themes, notification pictures
    app/src/main/AndroidManifest.xml   permissions, activities, services
    app/build.gradle.kts       Android libraries (Maven)
  ios/                       the Xcode project: Info.plist, permissions, widgets, the app's icon
```

## Which place for native code?

| You have | Put it in |
|---|---|
| A screen or logic | `Sources/Shared` |
| A few calls to Android from Swift (`JavaObject`, `AndroidView`) | `Sources/Shared/X.android.swift`, next to the shared `X.swift` |
| UIKit, AVFoundation and so on | `Sources/Shared/X.apple.swift` |
| Kotlin or Java: a service, a widget, an SDK that wants its own activity | `android/app/src/main/java`; Swift reaches it by its class name with `JavaObject`, or through `ComposePlatformBridge` |
| An Android library from Maven | `android/app/build.gradle.kts` |
| A permission | `AndroidManifest.xml` in `android/`, `Info.plist` in `ios/` |
| Something several apps need | a package of its own, with the same `.android`, `.apple`, `.linux` files (as `ComposePlayer`) |

A shared screen never names a platform. It calls a function that has one file for each platform; a platform that can't do it says so in its file.

## State

- `android/` and Linux are in place. A new app has no `assets/` yet; make the folder and add the line from `TestApp/android/app/build.gradle.kts`.
- `ios/` is not: the iPhone, iPad and Mac test app is still `MacTestApp/`. Eleven screens are shared with it today, as links in `Sources/Shared/Screens`.
