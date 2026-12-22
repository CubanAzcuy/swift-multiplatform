/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

// androidx.compose.ui.platform CompositionLocals, backed by UIKit. ComposeView provides them all.

/// Compose's Density. Points are the layout unit here (dp ≈ pt), so `density` is the screen scale
/// (px per pt) and `fontScale` is Dynamic Type's scale for body text.
public struct Density: Equatable {
    public var density: CGFloat
    public var fontScale: CGFloat
    public init(density: CGFloat, fontScale: CGFloat = 1) { self.density = density; self.fontScale = fontScale }
    /// pt → px.
    public func toPx(_ dp: CGFloat) -> CGFloat { dp * density }
    /// px → pt.
    public func toDp(_ px: CGFloat) -> CGFloat { px / density }
    public func roundToPx(_ dp: CGFloat) -> Int { Int((dp * density).rounded()) }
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
}

public enum UIUserInterfaceSizeClass { case unspecified, compact, regular }
public enum UIContentSizeCategory: String { case large }
public func scaledFontSize(_ size: CGFloat, category: UIContentSizeCategory) -> CGFloat { size }

/// Compose's WindowInfo.
public struct WindowInfo: Equatable {
    public var isWindowFocused: Bool
    public var containerSize: CGSize
}

/// Compose's AccessibilityManager plus the iOS settings Compose apps read through it.
public struct AccessibilitySettings: Equatable {
    public var isVoiceOverRunning: Bool
    public var isSwitchControlRunning: Bool
    public var isReduceMotionEnabled: Bool
    public var isReduceTransparencyEnabled: Bool
    public var isBoldTextEnabled: Bool
    public var isInvertColorsEnabled: Bool
    public var isDarkerSystemColorsEnabled: Bool
    public var prefersCrossFadeTransitions: Bool
    public var shouldDifferentiateWithoutColor: Bool

    static func current() -> AccessibilitySettings {
        AccessibilitySettings(isVoiceOverRunning: false, isSwitchControlRunning: false, isReduceMotionEnabled: false,
                              isReduceTransparencyEnabled: false, isBoldTextEnabled: false, isInvertColorsEnabled: false,
                              isDarkerSystemColorsEnabled: false, prefersCrossFadeTransitions: false, shouldDifferentiateWithoutColor: false)
    }

    /// Compose's `calculateRecommendedTimeoutMillis`: longer for assistive tech.
    public func calculateRecommendedTimeoutMillis(_ original: Int64, containsIcons: Bool = false,
                                                  containsText: Bool = true, containsControls: Bool = false) -> Int64 {
        if containsControls && (isVoiceOverRunning || isSwitchControlRunning) { return .max }
        return isVoiceOverRunning ? original * 2 : original
    }
}

/// Compose's UriHandler.
public protocol UriHandler { func openUri(_ uri: String) }
struct PlatformUriHandler: UriHandler {
    func openUri(_ uri: String) {
    }
}

/// Compose's Clipboard (ClipboardManager): plain text and URLs.
public protocol ClipboardManager {
    func setText(_ text: String)
    func getText() -> String?
    func hasText() -> Bool
}
struct PlatformClipboard: ClipboardManager {
    func setText(_ text: String) {  }
    func getText() -> String? { nil }
    func hasText() -> Bool { false }
}

/// Compose's HapticFeedbackType, plus iOS feedback styles.
public enum HapticFeedbackType: Equatable {
    case longPress, textHandleMove, confirm, reject, contextClick, segmentTick, toggleOn, toggleOff, virtualKey
    case gestureThresholdActivate
    public static let LongPress = HapticFeedbackType.longPress, TextHandleMove = HapticFeedbackType.textHandleMove
    public static let Confirm = HapticFeedbackType.confirm, Reject = HapticFeedbackType.reject
}

public protocol HapticFeedback { func performHapticFeedback(_ type: HapticFeedbackType) }
struct PlatformHapticFeedback: HapticFeedback {
    func performHapticFeedback(_ type: HapticFeedbackType) {
    }
}

/// Compose's SoftwareKeyboardController.
public protocol SoftwareKeyboardController {
    func show()
    func hide()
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
public let LocalUriHandler = staticCompositionLocalOf { PlatformUriHandler() as UriHandler }
public let LocalClipboardManager = staticCompositionLocalOf { PlatformClipboard() as ClipboardManager }
public let LocalClipboard = LocalClipboardManager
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

}
#endif
