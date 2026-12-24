/*
 * Copyright 2019 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. The annotation's parameters are a value, `PreviewSettings`, and `@Preview` is a macro
// that hands a list of them to a `PreviewDefinition`. `PreviewParameter` is its `parameter:` and `limit:` arguments.

/// What one preview asks for: the parameters of Compose's `@Preview`, with its names and defaults. Plain data, the same on every platform.
/// `PreviewHost` applies it to the content; where a setting has no effect yet, its comment says so.
public struct PreviewSettings: Hashable, Sendable {
    /// Display name of this preview.
    public var name: String
    /// Group name of this preview, to show only some of them. Stored for the tools; nothing reads it yet.
    public var group: String
    /// Android API level to draw with; -1 not set. Stored only, no effect yet.
    public var apiLevel: Int
    /// Width of the preview in dp (on Apple: points). -1: as wide as the content, or as the device with `showSystemUi`.
    public var widthDp: Int
    /// Height of the preview in dp. -1: as high as the content, or as the device with `showSystemUi`.
    public var heightDp: Int
    /// The user's language and region, as `"fr"`, `"fr-rFR"` or `"ar"`; empty not set. A right-to-left language (`"ar"`, `"ar-rXB"`) lays the
    /// content out right to left. It sets `LocalConfiguration` and the direction; string resources still follow the device's language.
    public var locale: String
    /// The user's font size setting, 1 the normal one. On Apple text takes the nearest Dynamic Type size.
    public var fontScale: Float
    /// Draw the preview as a whole screen. It takes the device's size; the status and navigation bars are not drawn yet.
    public var showSystemUi: Bool
    /// Draw a background behind the content.
    public var showBackground: Bool
    /// The background's colour as 32-bit ARGB, such as `0xFFFF0000`; 0 not set (the theme's background). Used with `showBackground` or `showSystemUi`.
    public var backgroundColor: Int64
    /// Android's `Configuration.uiMode` bits. Only the night bits have an effect: without them the preview keeps the host's light or dark.
    public var uiMode: UiMode
    /// The device to imitate: a `Devices` constant, `"id:…"`, `"name:…"` or `"spec:width=…,height=…,dpi=…,orientation=…"`. It sets the screen size
    /// and density in the composition. Empty, or a device that isn't known: the host's own.
    public var device: String
    /// A `Wallpapers` constant for dynamic colours. Stored only, no effect yet.
    public var wallpaper: Int
    /// The platform look to draw (`@PreviewPlatforms`, ours). Stored only: the host draws with the platform it runs on.
    public var platform: PreviewPlatform?

    public init(name: String = "", group: String = "", apiLevel: Int = -1, widthDp: Int = -1, heightDp: Int = -1, locale: String = "",
                fontScale: Float = 1, showSystemUi: Bool = false, showBackground: Bool = false, backgroundColor: Int64 = 0,
                uiMode: UiMode = UiMode(), device: String = Devices.DEFAULT, wallpaper: Int = Wallpapers.NONE, platform: PreviewPlatform? = nil) {
        self.name = name; self.group = group; self.apiLevel = apiLevel; self.widthDp = widthDp; self.heightDp = heightDp; self.locale = locale
        self.fontScale = fontScale; self.showSystemUi = showSystemUi; self.showBackground = showBackground; self.backgroundColor = backgroundColor
        self.uiMode = uiMode; self.device = device; self.wallpaper = wallpaper; self.platform = platform
    }
}

/// The platform looks of `@PreviewPlatforms` (ours).
public enum PreviewPlatform: String, CaseIterable, Sendable { case iPhone, iPad, mac, appleTv, android, linux }

// MARK: - Macros

// A function may carry several of these. The first one writes `__preview_<function name>()`, a `PreviewDefinition` with the settings of all
// of them, in debug builds only. The function must be `@Composable` and take no parameters, unless one of the attributes names a `parameter:`
// provider, whose values are passed in, one preview each, at most `limit` of them.

/// Compose's `@Preview`: shows a `@Composable` function as a preview.
///
///     @Preview(name: "Dark", showBackground: true, uiMode: .UI_MODE_NIGHT_YES)
///     @Composable
///     func GreetingPreview() { Greeting("Android") }
@attached(peer, names: prefixed(__preview_))
public macro Preview(name: String = "", group: String = "", apiLevel: Int = -1, widthDp: Int = -1, heightDp: Int = -1, locale: String = "",
                     fontScale: Float = 1, showSystemUi: Bool = false, showBackground: Bool = false, backgroundColor: Int64 = 0,
                     uiMode: UiMode = UiMode(), device: String = Devices.DEFAULT, wallpaper: Int = Wallpapers.NONE,
                     parameter: (any PreviewParameterProvider.Type)? = nil, limit: Int = .max)
    = #externalMacro(module: "SwiftMultiplatformMacros", type: "PreviewMacro")

/// Previews from a list of your own: Swift has no annotation classes, so what Compose groups in one is an array here.
///
///     let MyPreviews = [PreviewSettings(name: "Small", widthDp: 200), PreviewSettings(name: "Wide", widthDp: 600)]
///     @Previews(MyPreviews) @Composable func CardPreview() { Card() }
@attached(peer, names: prefixed(__preview_))
public macro Previews(_ previews: [PreviewSettings], parameter: (any PreviewParameterProvider.Type)? = nil, limit: Int = .max)
    = #externalMacro(module: "SwiftMultiplatformMacros", type: "PreviewMacro")
