/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

// androidx.compose.ui.platform CompositionLocals, from what Android tells the view. ComposeView provides them all.

/// Compose's Density. Points are the layout unit here (dp ≈ pt), so `density` is the screen scale
/// (px per pt) and `fontScale` is the user's font size setting.
public struct Density: Equatable {
    public var density: CGFloat
    public var fontScale: CGFloat
    public init(density: CGFloat, fontScale: CGFloat = 1) { self.density = density; self.fontScale = fontScale }
    /// pt → px.
    public func toPx(_ dp: CGFloat) -> CGFloat { dp * density }
    /// px → pt.
    public func toDp(_ px: CGFloat) -> CGFloat { px / density }
    public func roundToPx(_ dp: CGFloat) -> Int { (dp * density).toPixels() }
    /// sp → pt.
    public func spToDp(_ sp: CGFloat) -> CGFloat { sp * fontScale }
}

/// Compose's Configuration (the parts that exist on iOS).
public struct Configuration: Equatable {
    public enum Orientation: Equatable { case portrait, landscape }
    public var screenWidthDp: CGFloat
    public var screenHeightDp: CGFloat
    public var orientation: Orientation
    public var isNightMode: Bool
    public var fontScale: CGFloat
    public var locale: Locale
    public var horizontalSizeClass: UIUserInterfaceSizeClass
    public var verticalSizeClass: UIUserInterfaceSizeClass
    /// Dynamic Type setting; `scaledFontSize` scales explicit sizes with it (Compose scales sp by fontScale).
    public var contentSizeCategory: UIContentSizeCategory = .large
    /// What Bold text adds to every weight (0 none); text gets it by itself.
    public var fontWeightAdjustment = 0
    /// All the user's languages; `locale` is the first of them.
    public var locales = LocaleList(tags: [])
    // android.content.res.Configuration's other fields, with Android's numbers (0 where unknown).
    public var uiMode = 0, densityDpi = 0, smallestScreenWidthDp = 0, screenLayout = 0
    public var keyboard = 0, keyboardHidden = 0, hardKeyboardHidden = 0
    public var navigation = 0, navigationHidden = 0, touchscreen = 0
    public var colorMode = 0, mcc = 0, mnc = 0
}

public enum UIUserInterfaceSizeClass { case unspecified, compact, regular }
public enum UIContentSizeCategory: String { case large }
public func scaledFontSize(_ size: CGFloat, category: UIContentSizeCategory) -> CGFloat { size }

/// Compose's WindowInfo.
public struct WindowInfo: Equatable {
    public var isWindowFocused: Bool
    public var containerSize: CGSize
    /// Folds and hinges in the window (Android); material3 adaptive's Posture is made from them.
    public var foldingFeatures: [FoldingFeature] = []
    /// In points, as all sizes here.
    public var containerDpSize: CGSize { containerSize }
    /// The keys held now, as of the last key or pointer event; reading them recomposes when they change.
    public var keyboardModifiers: PointerKeyboardModifiers { PointerKeyboardModifiers.global.value }
}

/// Compose's AccessibilityManager plus the iOS settings Compose apps read through it.
public struct AccessibilitySettings: Equatable {
    public var isVoiceOverRunning: Bool
    public var isSwitchControlRunning: Bool
    /// Android's Voice Access (Android 13 up). Apple's systems do not say whether Voice Control runs.
    public var isVoiceAccessRunning = false
    public var isReduceMotionEnabled: Bool
    public var isReduceTransparencyEnabled: Bool
    public var isBoldTextEnabled: Bool
    public var isInvertColorsEnabled: Bool
    public var isDarkerSystemColorsEnabled: Bool
    public var prefersCrossFadeTransitions: Bool
    public var shouldDifferentiateWithoutColor: Bool

    /// An app's own manager (`providing`); it answers in place of the system.
    var manager = AccessibilityManagerBox()

    /// These settings with `manager` answering `calculateRecommendedTimeoutMillis`: what an app that brings its own
    /// AccessibilityManager provides as `LocalAccessibilityManager`.
    public func providing(_ manager: AccessibilityManager) -> AccessibilitySettings {
        var settings = self
        settings.manager.value = manager
        return settings
    }

    static func current() -> AccessibilitySettings {
        AccessibilitySettings(isVoiceOverRunning: false, isSwitchControlRunning: false, isReduceMotionEnabled: false,
                              isReduceTransparencyEnabled: false, isBoldTextEnabled: false, isInvertColorsEnabled: false,
                              isDarkerSystemColorsEnabled: false, prefersCrossFadeTransitions: false, shouldDifferentiateWithoutColor: false)
    }

    func withVoiceAccess(_ on: Bool) -> AccessibilitySettings { var settings = self; settings.isVoiceAccessRunning = on; return settings }

    /// Compose's `calculateRecommendedTimeoutMillis`: Android knows what the user chose.
    public func calculateRecommendedTimeoutMillis(_ original: Int64, containsIcons: Bool = false,
                                                  containsText: Bool = false, containsControls: Bool = false) -> Int64 {
        if let own = manager.value { return own.calculateRecommendedTimeoutMillis(original, containsIcons: containsIcons, containsText: containsText, containsControls: containsControls) }
        return recommendedTimeout(original, icons: containsIcons, text: containsText, controls: containsControls)
    }
}

/// Compose's UriHandler.
public protocol UriHandler {
    /// Throws `UriNotOpened` when `uri` is invalid or nothing on the device opens it (Compose: IllegalArgumentException).
    func openUri(_ uri: String) throws
}

public protocol HapticFeedback { func performHapticFeedback(_ type: HapticFeedbackType) }

/// Compose's SoftwareKeyboardController.
public protocol SoftwareKeyboardController {
    func show()
    func hide()
}
struct PlatformKeyboard: SoftwareKeyboardController, Equatable {
    weak var view: ComposeView?
    static func == (a: Self, b: Self) -> Bool { a.view === b.view }        // the root provides a new one each pass: unequal, everything below would run
    func show() { if view?.inputRequest != nil { view?.ime(.showKeyboard) } }
    func hide() { view?.ime(.hideKeyboard) }
}
public let LocalDensity = staticCompositionLocalOf { Density(density: 2) }
extension Configuration {
    static let fallback = Configuration(screenWidthDp: 390, screenHeightDp: 844, orientation: .portrait,
                                        isNightMode: false, fontScale: 1, locale: .current,
                                        horizontalSizeClass: .compact, verticalSizeClass: .regular)
}
public let LocalConfiguration = compositionLocalOf { Configuration.fallback }
public let LocalWindowInfo = compositionLocalOf { WindowInfo(isWindowFocused: true, containerSize: .zero) }
public let LocalAccessibilityManager = compositionLocalOf { AccessibilitySettings.current() }
public let LocalUriHandler = staticCompositionLocalOf { AndroidUriHandler() as UriHandler }
public let LocalClipboardManager = staticCompositionLocalOf { AndroidClipboardManager() as ClipboardManager }
public let LocalClipboard = staticCompositionLocalOf { AndroidClipboard(manager: AndroidClipboardManager()) as Clipboard }
public let LocalHapticFeedback = staticCompositionLocalOf { PlatformHapticFeedback() as HapticFeedback }
public let LocalSoftwareKeyboardController = staticCompositionLocalOf { nil as SoftwareKeyboardController? }
/// Compose's `LocalInspectionMode`: true in previews and screenshot tests.
public let LocalInspectionMode = staticCompositionLocalOf { false }
/// The hosting view (Compose's LocalView).
public let LocalView = staticCompositionLocalOf { nil as ComposeView? }

/// Platform values ComposeView keeps in one state object so they recompose readers when they change.
struct PlatformValues: Equatable {
    var density: Density
    var configuration: Configuration
    var windowInfo: WindowInfo
    var accessibility: AccessibilitySettings
    var layoutDirection: LayoutDirection
    var viewConfiguration = ViewConfiguration()
}
#endif
