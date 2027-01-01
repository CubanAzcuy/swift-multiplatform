/*
 * Values ported from microsoft-ui-xaml (https://github.com/microsoft/microsoft-ui-xaml),
 * controls/dev/CommonStyles and controls/dev/ProgressBar, ProgressRing.
 *
 * Copyright (c) Microsoft Corporation. All rights reserved.
 * Licensed under the MIT License. See LICENSES/MIT-microsoft-ui-xaml.txt.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime

/// Windows' accent colour and its six shades. Windows hands these out; they are not computed from the base.
public struct FluentAccent: Equatable {
    public var base: Color, light1: Color, light2: Color, light3: Color, dark1: Color, dark2: Color, dark3: Color
    public init(base: Color, light1: Color, light2: Color, light3: Color, dark1: Color, dark2: Color, dark3: Color) {
        self.base = base; self.light1 = light1; self.light2 = light2; self.light3 = light3
        self.dark1 = dark1; self.dark2 = dark2; self.dark3 = dark3
    }
    /// The blue a new Windows 11 has. A system value, not part of microsoft-ui-xaml.
    public static let windowsDefault = FluentAccent(base: Color(0xFF0078D4), light1: Color(0xFF0093F9), light2: Color(0xFF60CDFF), light3: Color(0xFF99EBFF),
                                                    dark1: Color(0xFF005FB8), dark2: Color(0xFF004A83), dark3: Color(0xFF002642))
}

/// The user's colours under a Windows contrast theme. They replace the whole palette.
public struct FluentContrast: Equatable {
    public var window: Color, windowText: Color, buttonFace: Color, buttonText: Color
    public var highlight: Color, highlightText: Color, grayText: Color, hotlight: Color
    public init(window: Color, windowText: Color, buttonFace: Color, buttonText: Color, highlight: Color, highlightText: Color, grayText: Color, hotlight: Color) {
        self.window = window; self.windowText = windowText; self.buttonFace = buttonFace; self.buttonText = buttonText
        self.highlight = highlight; self.highlightText = highlightText; self.grayText = grayText; self.hotlight = hotlight
    }
}

private func themed(_ dark: Bool, _ light: UInt32, _ darkValue: UInt32) -> Color { Color(dark ? darkValue : light) }

/// The palette, with the names of WinUI's colour resources.
public struct FluentColors: Equatable {
    public var textPrimary, textSecondary, textDisabled: Color
    public var textOnAccentPrimary, textOnAccentSecondary, textOnAccentDisabled: Color
    public var controlFillDefault, controlFillSecondary, controlFillTertiary, controlFillDisabled, controlFillInputActive: Color
    public var controlStrongFillDefault, controlStrongFillDisabled, controlSolidFillDefault: Color
    public var subtleFillTransparent, subtleFillSecondary, subtleFillTertiary: Color
    public var controlAltFillSecondary, controlAltFillTertiary, controlAltFillQuarternary, controlAltFillDisabled: Color
    public var controlStrokeDefault, controlStrokeSecondary, controlStrokeOnAccentDefault, controlStrokeOnAccentSecondary: Color
    public var controlStrongStrokeDefault, controlStrongStrokeDisabled: Color
    public var focusOuter, focusInner: Color
    public var solidBackgroundBase, cardBackground, cardStroke, divider: Color
    public var accentDefault, accentSecondary, accentTertiary, accentDisabled: Color
    public var textControlDisabled: Color
    public var isDark: Bool

    public init(dark: Bool, accent: FluentAccent = .windowsDefault) {
        isDark = dark
        textPrimary = themed(dark, 0xE4000000, 0xFFFFFFFF); textSecondary = themed(dark, 0x9E000000, 0xC5FFFFFF); textDisabled = themed(dark, 0x5C000000, 0x5DFFFFFF)
        textOnAccentPrimary = themed(dark, 0xFFFFFFFF, 0xFF000000); textOnAccentSecondary = themed(dark, 0xB3FFFFFF, 0x80000000); textOnAccentDisabled = themed(dark, 0xFFFFFFFF, 0x87FFFFFF)
        controlFillDefault = themed(dark, 0xB3FFFFFF, 0x0FFFFFFF); controlFillSecondary = themed(dark, 0x80F9F9F9, 0x15FFFFFF); controlFillTertiary = themed(dark, 0x4DF9F9F9, 0x08FFFFFF)
        controlFillDisabled = themed(dark, 0x4DF9F9F9, 0x0BFFFFFF); controlFillInputActive = themed(dark, 0xFFFFFFFF, 0xB31E1E1E)
        controlStrongFillDefault = themed(dark, 0x72000000, 0x8BFFFFFF); controlStrongFillDisabled = themed(dark, 0x51000000, 0x3FFFFFFF); controlSolidFillDefault = themed(dark, 0xFFFFFFFF, 0xFF454545)
        subtleFillTransparent = themed(dark, 0x00FFFFFF, 0x00FFFFFF); subtleFillSecondary = themed(dark, 0x09000000, 0x0FFFFFFF); subtleFillTertiary = themed(dark, 0x06000000, 0x0AFFFFFF)
        controlAltFillSecondary = themed(dark, 0x06000000, 0x19000000); controlAltFillTertiary = themed(dark, 0x0F000000, 0x0BFFFFFF)
        controlAltFillQuarternary = themed(dark, 0x18000000, 0x12FFFFFF); controlAltFillDisabled = themed(dark, 0x00FFFFFF, 0x00FFFFFF)
        controlStrokeDefault = themed(dark, 0x0F000000, 0x12FFFFFF); controlStrokeSecondary = themed(dark, 0x29000000, 0x18FFFFFF)
        controlStrokeOnAccentDefault = themed(dark, 0x14FFFFFF, 0x14FFFFFF); controlStrokeOnAccentSecondary = themed(dark, 0x66000000, 0x23000000)
        controlStrongStrokeDefault = themed(dark, 0x72000000, 0x8BFFFFFF); controlStrongStrokeDisabled = themed(dark, 0x37000000, 0x28FFFFFF)
        focusOuter = themed(dark, 0xE4000000, 0xFFFFFFFF); focusInner = themed(dark, 0xB3FFFFFF, 0xB3000000)
        solidBackgroundBase = themed(dark, 0xFFF3F3F3, 0xFF202020); cardBackground = themed(dark, 0xB3FFFFFF, 0x0DFFFFFF); cardStroke = themed(dark, 0x0F000000, 0x19000000)
        divider = themed(dark, 0x0F000000, 0x15FFFFFF)
        // Light themes fill with the accent's first dark shade, dark themes with its second light one.
        let fill = dark ? accent.light2 : accent.dark1
        accentDefault = fill; accentSecondary = fill.copy(alpha: 0.9); accentTertiary = fill.copy(alpha: 0.8)
        accentDisabled = themed(dark, 0x37000000, 0x28FFFFFF)
        textControlDisabled = themed(dark, 0x5C000000, 0x5DFEFEFE)
    }

    /// Every token from the user's eight system colours.
    public init(contrast s: FluentContrast, dark: Bool) {
        self.init(dark: dark)
        textPrimary = s.buttonText; textSecondary = s.buttonText; textDisabled = s.grayText
        textOnAccentPrimary = s.highlightText; textOnAccentSecondary = s.highlightText; textOnAccentDisabled = s.grayText
        controlFillDefault = s.buttonFace; controlFillSecondary = s.buttonFace; controlFillTertiary = s.buttonFace
        controlFillDisabled = s.buttonFace; controlFillInputActive = s.window
        controlStrongFillDefault = s.buttonText; controlStrongFillDisabled = s.grayText; controlSolidFillDefault = s.window
        subtleFillTransparent = .transparent; subtleFillSecondary = s.buttonFace; subtleFillTertiary = s.buttonFace
        controlAltFillSecondary = s.buttonFace; controlAltFillTertiary = s.buttonFace; controlAltFillQuarternary = s.buttonFace; controlAltFillDisabled = s.window
        controlStrokeDefault = s.buttonText; controlStrokeSecondary = s.buttonText
        controlStrokeOnAccentDefault = s.buttonText; controlStrokeOnAccentSecondary = s.buttonText
        controlStrongStrokeDefault = s.buttonText; controlStrongStrokeDisabled = s.grayText
        focusOuter = s.windowText; focusInner = s.window
        solidBackgroundBase = s.window; cardBackground = s.window; cardStroke = s.windowText; divider = s.windowText
        accentDefault = s.highlight; accentSecondary = s.highlight; accentTertiary = s.highlight; accentDisabled = s.grayText
        textControlDisabled = s.grayText
    }
}

/// One step of the type ramp. `family` is the optical size of Segoe UI Variable that Windows uses for it.
public struct FluentTextStyle: Equatable {
    public var size: CGFloat, lineHeight: CGFloat, semiBold: Bool, family: String
    public init(size: CGFloat, lineHeight: CGFloat, semiBold: Bool = false, family: String = "Segoe UI Variable Text") {
        self.size = size; self.lineHeight = lineHeight; self.semiBold = semiBold; self.family = family
    }
    /// Sizes and weights are TextBlock_themeresources.xaml's; line heights are those of Windows' published type ramp.
    public static let caption = FluentTextStyle(size: 12, lineHeight: 16, family: "Segoe UI Variable Small")
    public static let body = FluentTextStyle(size: 14, lineHeight: 20)
    public static let bodyStrong = FluentTextStyle(size: 14, lineHeight: 20, semiBold: true)
    public static let bodyLarge = FluentTextStyle(size: 18, lineHeight: 24)
    public static let subtitle = FluentTextStyle(size: 20, lineHeight: 28, semiBold: true, family: "Segoe UI Variable Display")
    public static let title = FluentTextStyle(size: 28, lineHeight: 36, semiBold: true, family: "Segoe UI Variable Display")
    public static let titleLarge = FluentTextStyle(size: 40, lineHeight: 52, semiBold: true, family: "Segoe UI Variable Display")
    public static let display = FluentTextStyle(size: 68, lineHeight: 92, semiBold: true, family: "Segoe UI Variable Display")

    public func textStyle(_ color: Color) -> TextStyle {
        // Segoe is used only where Windows has it; elsewhere the system's own face.
        #if os(Windows)
        let face: FontFamily? = FontFamily(Font(family, weight: semiBold ? .SemiBold : .Normal))
        #else
        let face: FontFamily? = nil
        #endif
        return TextStyle(color: color, fontSize: size.sp, fontWeight: semiBold ? .SemiBold : .Normal, fontFamily: face, lineHeight: lineHeight.sp)
    }
}

/// Sizes in dp and times in milliseconds.
public enum FluentMetrics {
    public static let controlCornerRadius: CGFloat = 4, overlayCornerRadius: CGFloat = 8
    public static let controlHeight: CGFloat = 32, borderWidth: CGFloat = 1
    public static let buttonPadding: CGFloat = 11
    public static let toggleWidth: CGFloat = 40, toggleHeight: CGFloat = 20, toggleKnobArea: CGFloat = 20
    public static let checkSize: CGFloat = 20, checkGlyphSize: CGFloat = 12, checkSpacing: CGFloat = 8, checkMinWidth: CGFloat = 120
    public static let sliderTrack: CGFloat = 4, sliderThumb: CGFloat = 18, sliderOuterThumb: CGFloat = 22, sliderInnerThumb: CGFloat = 12
    public static let textBoxMinWidth: CGFloat = 64
    public static let progressBarHeight: CGFloat = 3, progressBarTrackHeight: CGFloat = 1
    public static let progressRingSize: CGFloat = 32, progressRingMinSize: CGFloat = 16
    public static let fasterMillis = 83, fastMillis = 167, normalMillis = 250
    public static let progressLoopMillis = 2000
}

public struct FluentLook: Equatable {
    public var colors: FluentColors
    /// Set under a contrast theme.
    public var contrast: FluentContrast?
    public init(dark: Bool = false, accent: FluentAccent = .windowsDefault, contrast: FluentContrast? = nil) {
        self.contrast = contrast
        colors = contrast.map { FluentColors(contrast: $0, dark: dark) } ?? FluentColors(dark: dark, accent: accent)
    }
}

public let LocalFluentTheme = compositionLocalOf { FluentLook() }

/// The Windows 11 look for the Fluent controls in `content`. `dark` follows the system unless given.
@Composable
public func FluentTheme(dark: Bool? = nil, accent: FluentAccent = .windowsDefault, contrast: FluentContrast? = nil, content: @escaping () -> Void) {
    let system = isSystemInDarkTheme()
    CompositionLocalProvider(LocalFluentTheme.provides(FluentLook(dark: dark ?? system, accent: accent, contrast: contrast))) { content() }
}
#endif
