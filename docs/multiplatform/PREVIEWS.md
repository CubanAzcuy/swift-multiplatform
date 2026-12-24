# Previews

Mark a `@Composable` function with `@Preview` to describe how it should be shown, as in Jetpack Compose.

## What works now

- `@Preview` with Compose's parameters and defaults, several on one function.
- `@PreviewLightDark`, `@PreviewFontScale`, `@PreviewScreenSizes`, `@PreviewDynamicColors` and `@PreviewPlatforms`.
- Sample data through `parameter:` and `limit:`.
- `PreviewHost`, which draws one preview inside a running app, a test or Xcode's `#Preview`. `LocalInspectionMode` is true inside it.

## Example

```swift
import SwiftMultiplatform

struct UserProvider: PreviewParameterProvider {
    var values: [String] { ["Ada", "Alan"] }
}

@PreviewLightDark
@Preview(name: "Large text", fontScale: 1.5, showBackground: true, parameter: UserProvider.self)
@Composable
func ProfilePreview(name: String) {
    Text("Hello, \(name)")
}
```

To see it in Xcode (Apple only), add a second file. It imports SwiftUI for `#Preview`; keeping that apart avoids clashes with names both have,
such as `Text`.

```swift
import SwiftMultiplatform
import SwiftUI

#if DEBUG
// `#Preview` can't name `__preview_ProfilePreview` itself, so a function stands between.
func profileInXcode() -> ComposePreview {
    ComposePreview {
        let preview = __preview_ProfilePreview()
        // The third setting ("Large text") with the second value ("Alan").
        PreviewHost(preview, preview.previews[2], 1)
    }
}
#Preview { profileInXcode() }
#endif
```

The attributes produce `__preview_ProfilePreview()` in debug builds. It returns a `PreviewDefinition`: the function's name, file and line, the list of
previews, and the call.

## The preview tool (iPhone and iPad simulators)

`Tools/Preview` is a command line tool for the Mac. It builds the library once for the iOS simulator, together with a small preview
program that stays open in a simulator you already have. After a save only that file is compiled, into a dynamic library the program loads,
and a PNG is written for each preview. It needs Xcode. It never creates, clones, erases or deletes a simulator; it starts the one you name
if it is not running.

```sh
cd Tools/Preview
swift build                                    # once; the tool is .build/debug/preview
.build/debug/preview once Example/Card.swift --out /tmp/pictures --device "<simulator name or id>"
.build/debug/preview watch Example/Card.swift --out /tmp/pictures --device "<simulator name or id>"
.build/debug/preview stop --device "<simulator name or id>"
```

`SM_PREVIEW_DEVICE` can stand for `--device`; with exactly one simulator running neither is needed. The first run builds the preview program
(about a minute and a half) in `.build/preview` of the package (`--build-dir` or `SM_PREVIEW_BUILD_DIR` for another place). Run
`preview build` after changing the library or your own modules: a change to them is not noticed.

A picture is named `<function>_<preview number>[_<name>][_p<value number>].png`. It is as large as the preview's content, at the simulator's
scale; a preview without a size or device is laid out in 402 x 874 points (`--size`). Without `showBackground` the background is white, or
black in a dark preview. The picture is taken after one second of virtual time, so effects have run and short animations have ended.

A file that uses another module of yours needs that module built for the simulator:

```sh
preview watch Screen.swift --module-path <folder with Models.swiftmodule> --import Models --link <Models.o or libModels.a>
```

`--link` puts the code into the preview program (it is built again when the list changes). Only what is `public` there can be used.
`--import` adds an `import` of the module to the file.

**Errors** are printed as `file:line:column: error: message` and the last good pictures stay. An error inside a `@Composable` body is moved
from the macro's text back to your line by looking for the same text; where that fails, the message names the macro's text and the note under
it the function. A crash in preview code stops the preview program; the tool says so and starts it again with the next change.

**What `remember` holds** stays over a reload while the calls keep their places. It starts over when the function moves to another line (a line
added or removed above it), when text is added or removed in the function before the `remember`, when the remembered value's type is declared
in the file, after a crash, and when a preview's size, device or light and dark setting changes.

**Not there, or not working:**

- Only the file you name is compiled. Other files of the same module are not, and `@testable` or internal things of a module can't be used.
- No clicks, scrolling or typing: pictures only.
- No Mac, Apple TV (no tvOS simulator is used), Android or Linux previews.
- The preview program has none of your app's resources: asset catalog images and colours, strings files and bundled fonts are not found.
- Views UIKit draws itself (maps, web views, video, native menus) are missing from the pictures.
- A change to a file-level `let` or `static let` shows, since each load has its own; a module given by `--link` does not change until `preview build`.
- A preview function that is `private static` inside a `private` type nested in another type does not compile.
- The preview program takes the simulator's screen. Don't run tests of an app on the same simulator meanwhile: in the background UIKit stops
  animations and puts off colour changes, and such tests fail.
- One simulator run by two tools at once works for different files; building (`preview build`) while another one watches does not.

## Differences from Jetpack Compose

- Groups of your own are lists, not annotation classes: `let MyPreviews = [PreviewSettings(name: "Small", widthDp: 200)]`, then `@Previews(MyPreviews)`.
- Sample data is named on the preview attribute, since Swift has no annotations on parameters. One provider per function, for one parameter.
- The function is at file scope, or a `static` function of a type. Two preview functions can't share a name in the same scope.
- On Apple a font scale takes the nearest Dynamic Type size.
- `locale` sets `LocalConfiguration` and right to left. String resources still follow the device's language.
- An unknown or misspelled `device` is ignored.

## Not there yet

- No preview pane in an editor. Previews are drawn by the command line tool above.
- `apiLevel`, `wallpaper` and `group` are stored and have no effect.
- A `device` changes `LocalDensity`, but the preview is still drawn at your screen's scale. Code that works in real pixels can look off.
- `showSystemUi` takes the device's size but draws no status or navigation bar.
- `@PreviewPlatforms` gives each preview its platform's screen size; it is drawn with the look of the platform you run it on.
- Views that UIKit or Android draw themselves (native views, system menus) follow the device's settings.
