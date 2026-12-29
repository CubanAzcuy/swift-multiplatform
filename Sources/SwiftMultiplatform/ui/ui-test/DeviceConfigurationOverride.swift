/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift (with DeviceConfigurationOverride.android.kt); the overrides change composition locals. A type and a function cannot share a name, so content goes to `override.Override { }`.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

/// Compose's DeviceConfigurationOverride: shows the content under test as on another device.
///
///     DeviceConfigurationOverride.FontScale(1.5).then(.DarkMode(true)).Override { Screen() }
///
/// Native views and system menus still follow the device.
public struct DeviceConfigurationOverride {
    private let body: (@escaping () -> Void) -> Void
    public init(_ override: @escaping (_ contentUnderTest: @escaping () -> Void) -> Void) { body = override }
    public func Override(_ contentUnderTest: @escaping () -> Void) { body(contentUnderTest) }

    /// `self` outside, `other` inside it.
    public func then(_ other: DeviceConfigurationOverride) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in self.Override { other.Override(content) } }
    }

    private static func configured(_ change: @escaping (inout Configuration) -> Void, _ content: @escaping () -> Void) {
        var configuration = LocalConfiguration.current
        change(&configuration)
        CompositionLocalProvider(LocalConfiguration.provides(configuration), content: content)
    }

    public static func ForcedSize(_ size: CGSize) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in DensityForcedSize(size, content: content) }
    }

    /// The window's size as `LocalWindowInfo` and `LocalConfiguration` tell it, and the content laid out at it.
    public static func WindowSize(_ size: CGSize) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in
            DensityForcedSize(size) {
                var window = LocalWindowInfo.current
                window.containerSize = size
                CompositionLocalProvider(LocalWindowInfo.provides(window)) {
                    configured({
                        $0.screenWidthDp = size.width.rounded()
                        $0.screenHeightDp = size.height.rounded()
                        $0.orientation = size.width <= size.height ? .portrait : .landscape
                        $0.horizontalSizeClass = size.width < 600 ? .compact : .regular
                        $0.verticalSizeClass = size.height < 480 ? .compact : .regular
                        #if os(Android) || os(Linux)
                        let short = Int(min(size.width, size.height).rounded()), long = Int(max(size.width, size.height).rounded())
                        $0.smallestScreenWidthDp = short
                        // Compose's calculateScreenLayout: the size (1 small to 4 extra large) and whether it is long (32) or not (16).
                        let layout = long < 470 ? 1 : long >= 960 && short >= 720 ? 4 : long >= 640 && short >= 480 ? 3 : 2
                        $0.screenLayout = ($0.screenLayout & ~0x3f) | layout | (long >= 470 && long * 3 / 5 >= short - 1 ? 32 : 16)
                        #endif
                    }, content)
                }
            }
        }
    }

    #if canImport(UIKit)
    /// Text follows Apple's Dynamic Type, which has its sizes in steps.
    public static func FontScale(_ fontScale: CGFloat) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in
            let category = previewContentSizeCategory(Float(fontScale))
            var configuration = LocalConfiguration.current
            configuration.fontScale = fontScale
            configuration.contentSizeCategory = category
            CompositionLocalProvider(
                LocalConfiguration.provides(configuration),
                LocalDensity.provides(Density(density: LocalDensity.current.density, fontScale: fontScale)),
                LocalTypography.provides(Typography.resolve(UITraitCollection(preferredContentSizeCategory: category))),
                content: content)
        }
    }
    #else
    public static func FontScale(_ fontScale: CGFloat) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in
            var configuration = LocalConfiguration.current
            configuration.fontScale = fontScale
            CompositionLocalProvider(LocalConfiguration.provides(configuration),
                                     LocalDensity.provides(Density(density: LocalDensity.current.density, fontScale: fontScale)), content: content)
        }
    }
    #endif

    public static func LayoutDirection(_ layoutDirection: SwiftMultiplatform.LayoutDirection) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in
            CompositionLocalProvider(LocalLayoutDirection.provides(layoutDirection), content: content)
        }
    }

    public static func Locales(_ locales: LocaleList) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in
            configured({ c in if let tag = locales.tags.first { c.locale = Locale(identifier: tag) } }, content)
        }
    }

    public static func DarkMode(_ isDarkMode: Bool) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in
            var configuration = LocalConfiguration.current
            configuration.isNightMode = isDarkMode
            #if os(Android) || os(Linux)
            let colors: ColorScheme = isDarkMode ? .dark : .light
            let contentColor = isDarkMode ? Color(1, 1, 1) : Color(0, 0, 0)     // what a ComposeView provides
            #else
            var colors = LocalColorScheme.current, contentColor = LocalContentColor.current
            // A scheme of the app's own that already has the right lightness stays.
            if isDarkMode != colors.isDark {
                colors = ColorScheme.resolve(UITraitCollection(userInterfaceStyle: isDarkMode ? .dark : .light), elevated: false,
                                             highContrast: colors.isHighContrast, tint: LocalView.current?.tintColor ?? .systemBlue)
                contentColor = colors.label
            }
            #endif
            CompositionLocalProvider(LocalConfiguration.provides(configuration), LocalColorScheme.provides(colors),
                                     LocalContentColor.provides(contentColor), content: content)
        }
    }

    /// What `LocalConfiguration` reports (200 and up: bold text), and the content's text turns bold with it.
    public static func FontWeightAdjustment(_ fontWeightAdjustment: Int) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in
            CompositionLocalProvider(LocalFontWeightAdjustment.provides(fontWeightAdjustment)) {
                configured({ $0.fontWeightAdjustment = fontWeightAdjustment }, content)
            }
        }
    }

    /// `keyboardType`: Android's Configuration numbers (1 none, 2 qwerty, 3 twelve keys).
    public static func Keyboard(_ keyboardType: Int, isHardKeyboardHidden: Bool = false, isHidden: Bool = false) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in
            configured({
                $0.keyboard = keyboardType
                $0.hardKeyboardHidden = isHardKeyboardHidden ? 2 : 1
                $0.keyboardHidden = isHidden ? 2 : 1
            }, content)
        }
    }

    /// `navigationType`: 1 none, 2 d-pad, 3 trackball, 4 wheel.
    public static func Navigation(_ navigationType: Int, isHidden: Bool = false) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in
            configured({ $0.navigation = navigationType; $0.navigationHidden = isHidden ? 2 : 1 }, content)
        }
    }

    public static func Touchscreen(_ isTouchScreen: Bool) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in configured({ $0.touchscreen = isTouchScreen ? 3 : 1 }, content) }
    }

    /// The kind of device: `uiModeType` is Android's UI_MODE_TYPE_ number (4 television, 6 watch). The night bits stay.
    public static func UiMode(_ uiModeType: Int) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in configured({ $0.uiMode = ($0.uiMode & ~0x0f) | uiModeType }, content) }
    }

    public static func RoundScreen(_ isScreenRound: Bool) -> DeviceConfigurationOverride {
        #if os(Android) || os(Linux)
        // SCREENLAYOUT_ROUND_YES and _NO.
        DeviceConfigurationOverride { content in configured({ $0.screenLayout = ($0.screenLayout & ~0x300) | (isScreenRound ? 0x200 : 0x100) }, content) }
        #else
        DeviceConfigurationOverride { content in configured({ $0.isScreenRound = isScreenRound }, content) }
        #endif
    }

    /// The content sees these insets instead of the window's (`WindowInsets.safeDrawing` and the rest).
    public static func WindowInsets(_ windowInsets: SwiftMultiplatform.WindowInsets, statusBars: SwiftMultiplatform.WindowInsets? = nil,
                                    imeHeight: CGFloat = 0) -> DeviceConfigurationOverride {
        DeviceConfigurationOverride { content in
            let status = statusBars ?? windowInsets.only(.top)
            let holder = remember("\(windowInsets) \(status) \(imeHeight)") { () -> WindowInsetsHolder in
                #if canImport(UIKit)
                let h = WindowInsetsHolder(imeHeight: imeHeight)
                h.safeArea.value = windowInsets
                h.statusBar.value = status
                return h
                #else
                let ime = SwiftMultiplatform.WindowInsets(bottom: imeHeight), rest = windowInsets.only([.horizontal, .bottom])
                return WindowInsetsHolder([.systemBars: windowInsets, .systemBarsIgnoringVisibility: windowInsets, .statusBars: status, .statusBarsIgnoringVisibility: status,
                                           .navigationBars: rest, .navigationBarsIgnoringVisibility: rest, .ime: ime, .imeAnimationSource: ime, .imeAnimationTarget: ime])
                #endif
            }
            CompositionLocalProvider(LocalWindowInsetsHolder.provides(holder), content: content)
        }
    }
}
#endif
