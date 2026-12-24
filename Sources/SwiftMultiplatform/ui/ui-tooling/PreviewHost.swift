/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Draws one preview: the preview function of `definition` with `settings`, one of `definition.previews`, and for a `parameter:` provider the
/// value at `parameterIndex`. Put it inside a composition:
///
///     func cardInXcode() -> ComposePreview { ComposePreview { PreviewHost(__preview_CardPreview(), __preview_CardPreview().previews[0]) } }
///     #Preview { cardInXcode() }      // `#Preview` can't name `__preview_CardPreview` itself
///
/// It changes composition locals for its content only: `LocalInspectionMode` is true, and `LocalConfiguration`, `LocalDensity`,
/// `LocalLayoutDirection`, `LocalWindowInfo`, the colour scheme and on Apple the text styles follow the settings. A preview has its own font
/// size (`fontScale`, 1 unless set); the other settings are the host's where the preview doesn't name one.
///
/// Not applied yet: `apiLevel`, `wallpaper`, `group`, `platform`, and the system bars of `showSystemUi`. Views UIKit or Android draws
/// themselves (native views, system menus) follow the device, not the preview.
@NonRestartableComposable
@Composable
public func PreviewHost(_ definition: PreviewDefinition, _ settings: PreviewSettings, _ parameterIndex: Int = 0) {
    let environment = settings.environment
    var configuration = LocalConfiguration.current
    var window = LocalWindowInfo.current
    if environment.screenWidthDp != nil || environment.screenHeightDp != nil {
        let width = environment.screenWidthDp.map { CGFloat($0) } ?? configuration.screenWidthDp
        let height = environment.screenHeightDp.map { CGFloat($0) } ?? configuration.screenHeightDp
        configuration.screenWidthDp = width
        configuration.screenHeightDp = height
        configuration.orientation = width > height ? .landscape : .portrait
        configuration.horizontalSizeClass = width < 600 ? .compact : .regular
        configuration.verticalSizeClass = height < 480 ? .compact : .regular
        window.containerSize = CGSize(width: width, height: height)
    }
    let fontScale = CGFloat(environment.fontScale)
    configuration.fontScale = fontScale
    if let identifier = environment.localeIdentifier { configuration.locale = Locale(identifier: identifier) }
    let density = Density(density: environment.density.map { CGFloat($0) } ?? LocalDensity.current.density, fontScale: fontScale)
    let direction: LayoutDirection = environment.isRightToLeft.map { $0 ? .rtl : .ltr } ?? LocalLayoutDirection.current
    let night = environment.isNightMode ?? configuration.isNightMode
    configuration.isNightMode = night

    var colors = LocalColorScheme.current
    var content = LocalContentColor.current
    var typography = LocalTypography.current
    #if canImport(UIKit)
    // Apple's text follows Dynamic Type, which has its sizes in steps.
    let category = previewContentSizeCategory(environment.fontScale)
    configuration.contentSizeCategory = category
    typography = Typography.resolve(UITraitCollection(preferredContentSizeCategory: category))
    #endif
    // A scheme of the app's own that already has the right lightness stays.
    if let asked = environment.isNightMode, asked != colors.isDark {
        #if canImport(UIKit)
        colors = ColorScheme.resolve(UITraitCollection(userInterfaceStyle: asked ? .dark : .light), elevated: false,
                                     highContrast: colors.isHighContrast, tint: LocalView.current?.tintColor ?? .systemBlue)
        content = colors.label
        #else
        colors = asked ? .dark : .light
        content = asked ? Color(1, 1, 1) : Color(0, 0, 0)
        #endif
    }

    var frame = Modifier.empty
    // Unbounded, so that a preview wider or higher than its host keeps its size and starts at the top left.
    if let width = environment.widthDp { frame = frame.wrapContentWidth(.start, unbounded: true).width(CGFloat(width)) }
    if let height = environment.heightDp { frame = frame.wrapContentHeight(.top, unbounded: true).height(CGFloat(height)) }
    if environment.showBackground {
        let argb = settings.backgroundColor
        func channel(_ shift: Int64) -> Float { Float((argb >> shift) & 0xFF) / 255 }
        frame = frame.background(argb == 0 ? colors.background : Color(channel(16), channel(8), channel(0), channel(24)))
    }

    CompositionLocalProvider(
        LocalInspectionMode.provides(true),
        LocalConfiguration.provides(configuration),
        LocalWindowInfo.provides(window),
        LocalDensity.provides(density),
        LocalLayoutDirection.provides(direction),
        LocalColorScheme.provides(colors),
        LocalContentColor.provides(content),
        LocalTypography.provides(typography)
    ) {
        Box(frame) { definition.content(parameterIndex) }
    }
}

#if canImport(UIKit)
/// The Dynamic Type size for a font scale: body text is 14, 15, 16, 17 (the normal one), 19, 21, 23 points and with the accessibility sizes
/// 28, 33, 40, 47, 53. The limits give each of `PreviewFontScale`'s seven values a size of its own.
func previewContentSizeCategory(_ fontScale: Float) -> UIContentSizeCategory {
    switch fontScale {
    case ...0.83: .extraSmall
    case ...0.87: .small
    case ...0.97: .medium
    case ...1.06: .large
    case ...1.18: .extraLarge
    case ...1.35: .extraExtraLarge
    case ...1.55: .extraExtraExtraLarge
    case ...1.85: .accessibilityMedium
    case ...2.15: .accessibilityLarge
    case ...2.55: .accessibilityExtraLarge
    case ...2.94: .accessibilityExtraExtraLarge
    default: .accessibilityExtraExtraExtraLarge
    }
}
#endif
#endif
