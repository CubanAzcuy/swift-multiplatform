# Previews

Mark a `@Composable` function with `@Preview` to describe how it should be shown, as in Jetpack Compose.

## What works now

- `@Preview` with Compose's parameters and defaults, several on one function.
- `@PreviewLightDark`, `@PreviewFontScale`, `@PreviewScreenSizes`, `@PreviewDynamicColors` and `@PreviewPlatforms`.
- Sample data through `parameter:` and `limit:`.
- `PreviewHost`, which draws one preview inside a running app, a test or Xcode's `#Preview`. `LocalInspectionMode` is true inside it.

## Example

```swift
import MetalCompose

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
import MetalCompose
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

## Differences from Jetpack Compose

- Groups of your own are lists, not annotation classes: `let MyPreviews = [PreviewSettings(name: "Small", widthDp: 200)]`, then `@Previews(MyPreviews)`.
- Sample data is named on the preview attribute, since Swift has no annotations on parameters. One provider per function, for one parameter.
- The function is at file scope, or a `static` function of a type. Two preview functions can't share a name in the same scope.
- On Apple a font scale takes the nearest Dynamic Type size.
- `locale` sets `LocalConfiguration` and right to left. String resources still follow the device's language.
- An unknown or misspelled `device` is ignored.

## Not there yet

- No preview pane, and previews are not found or drawn by themselves.
- `apiLevel`, `wallpaper` and `group` are stored and have no effect.
- A `device` changes `LocalDensity`, but the preview is still drawn at your screen's scale. Code that works in real pixels can look off.
- `showSystemUi` takes the device's size but draws no status or navigation bar.
- `@PreviewPlatforms` gives each preview its platform's screen size; it is drawn with the look of the platform you run it on.
- Views that UIKit or Android draw themselves (native views, system menus) follow the device's settings.
