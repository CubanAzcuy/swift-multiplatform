/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Each annotation class is a macro and a list in `MultiPreviews`; `PreviewPlatforms` is ours.

/// The lists behind the multi-preview macros, to combine into lists of your own (`MultiPreviews.PreviewLightDark + […]`).
public enum MultiPreviews {
    public static let PreviewScreenSizes: [PreviewSettings] = [
        PreviewSettings(name: "Phone", showSystemUi: true, device: Devices.PHONE),
        PreviewSettings(name: "Phone - Landscape", showSystemUi: true,
                        device: "spec:width=411dp,height=891dp,orientation=landscape,dpi=420,windowPosture=flat,pointerPrecision=coarse,keyboardKind=none,hasCamera=true,hasMicrophone=true,viewingDistance=near"),
        PreviewSettings(name: "Unfolded Foldable", showSystemUi: true, device: Devices.FOLDABLE),
        PreviewSettings(name: "Tablet", showSystemUi: true,
                        device: "spec:width=1280dp,height=800dp,dpi=240,orientation=portrait,windowPosture=flat,pointerPrecision=coarse,keyboardKind=none,hasCamera=true,hasMicrophone=true,viewingDistance=medium"),
        PreviewSettings(name: "Tablet - Landscape", showSystemUi: true, device: Devices.TABLET),
        PreviewSettings(name: "Desktop", showSystemUi: true, device: Devices.DESKTOP),
    ]
    public static let PreviewFontScale: [PreviewSettings] = [
        PreviewSettings(name: "85%", fontScale: 0.85), PreviewSettings(name: "100%", fontScale: 1), PreviewSettings(name: "115%", fontScale: 1.15),
        PreviewSettings(name: "130%", fontScale: 1.3), PreviewSettings(name: "150%", fontScale: 1.5), PreviewSettings(name: "180%", fontScale: 1.8),
        PreviewSettings(name: "200%", fontScale: 2),
    ]
    public static let PreviewLightDark: [PreviewSettings] = [
        PreviewSettings(name: "Light"),
        PreviewSettings(name: "Dark", uiMode: [.UI_MODE_NIGHT_YES, .UI_MODE_TYPE_NORMAL]),
    ]
    public static let PreviewDynamicColors: [PreviewSettings] = [
        PreviewSettings(name: "Red", wallpaper: Wallpapers.RED_DOMINATED_EXAMPLE),
        PreviewSettings(name: "Blue", wallpaper: Wallpapers.BLUE_DOMINATED_EXAMPLE),
        PreviewSettings(name: "Green", wallpaper: Wallpapers.GREEN_DOMINATED_EXAMPLE),
        PreviewSettings(name: "Yellow", wallpaper: Wallpapers.YELLOW_DOMINATED_EXAMPLE),
    ]
    public static let PreviewPlatforms: [PreviewSettings] = [
        PreviewSettings(name: "iPhone", showSystemUi: true, device: Devices.IPHONE, platform: .iPhone),
        PreviewSettings(name: "iPad", showSystemUi: true, device: Devices.IPAD, platform: .iPad),
        PreviewSettings(name: "Mac", showSystemUi: true, device: Devices.MAC, platform: .mac),
        PreviewSettings(name: "Apple TV", showSystemUi: true, device: Devices.APPLE_TV, platform: .appleTv),
        PreviewSettings(name: "Android", showSystemUi: true, device: Devices.PHONE, platform: .android),
        PreviewSettings(name: "Linux", showSystemUi: true, device: Devices.LINUX, platform: .linux),
    ]
}

/// The screen sizes of four reference devices (phone, foldable, tablet, desktop), the phone and the tablet also turned: six previews.
@attached(peer, names: prefixed(__preview_))
public macro PreviewScreenSizes(parameter: (any PreviewParameterProvider.Type)? = nil, limit: Int = .max)
    = #externalMacro(module: "SwiftMultiplatformMacros", type: "PreviewMacro")

/// Seven standard font sizes. On Apple each takes its own Dynamic Type size.
@attached(peer, names: prefixed(__preview_))
public macro PreviewFontScale(parameter: (any PreviewParameterProvider.Type)? = nil, limit: Int = .max)
    = #externalMacro(module: "SwiftMultiplatformMacros", type: "PreviewMacro")

/// Light and dark. The app's theme has to support both for them to differ.
@attached(peer, names: prefixed(__preview_))
public macro PreviewLightDark(parameter: (any PreviewParameterProvider.Type)? = nil, limit: Int = .max)
    = #externalMacro(module: "SwiftMultiplatformMacros", type: "PreviewMacro")

/// Four wallpaper colours for dynamic themes. The wallpaper is stored only, so for now the four look the same.
@attached(peer, names: prefixed(__preview_))
public macro PreviewDynamicColors(parameter: (any PreviewParameterProvider.Type)? = nil, limit: Int = .max)
    = #externalMacro(module: "SwiftMultiplatformMacros", type: "PreviewMacro")

/// Ours: one preview for each platform look (iPhone, iPad, Mac, Apple TV, Android, Linux). For now each only has that platform's screen
/// size: the host draws with the platform it runs on.
@attached(peer, names: prefixed(__preview_))
public macro PreviewPlatforms(parameter: (any PreviewParameterProvider.Type)? = nil, limit: Int = .max)
    = #externalMacro(module: "SwiftMultiplatformMacros", type: "PreviewMacro")
