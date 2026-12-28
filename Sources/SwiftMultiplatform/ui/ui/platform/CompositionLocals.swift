/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import UniformTypeIdentifiers
import os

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
    /// Compose's `fontWeightAdjustment`: 200 with Bold Text, else 0. Text gets it by itself.
    public var fontWeightAdjustment = 0
    /// Compose's `isScreenRound`: no Apple screen here is round; a test can say otherwise.
    public var isScreenRound = false
    /// android.content.res.Configuration's fields about input and the kind of device, with Android's numbers: 0, unknown, unless
    /// a test says otherwise.
    public var uiMode = 0
    public var keyboard = 0, keyboardHidden = 0, hardKeyboardHidden = 0
    public var navigation = 0, navigationHidden = 0, touchscreen = 0
}

private struct ScaledSizeKey: Hashable { var size: CGFloat, category: String, style: String }
// Keyed by value: no string is made for each text at a large text size.
private let scaledSizeCache = OSAllocatedUnfairLock(initialState: [ScaledSizeKey: CGFloat]())

/// Dynamic Type for an explicit size (Compose: sp × fontScale; iOS: `UIFontMetrics.scaledValue`, which
/// scales non-linearly like the system text styles, including the accessibility sizes).
public func scaledFontSize(_ size: CGFloat, category: UIContentSizeCategory, textStyle: UIFont.TextStyle = .body) -> CGFloat {
    if category == .large { return size }
    let key = ScaledSizeKey(size: size, category: category.rawValue, style: textStyle.rawValue)
    if let v = scaledSizeCache.withLock({ $0[key] }) { return v }
    let v = UIFontMetrics(forTextStyle: textStyle)
        .scaledValue(for: size, compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
    scaledSizeCache.withLock { $0[key] = v }
    return v
}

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
    /// iOS's Button Shapes and On/Off Labels.
    public var isButtonShapesEnabled: Bool
    public var isOnOffSwitchLabelsEnabled: Bool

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
        #if os(tvOS)
        let shapes = false
        #else
        let shapes = UIAccessibility.buttonShapesEnabled
        #endif
        return AccessibilitySettings(isVoiceOverRunning: UIAccessibility.isVoiceOverRunning,
                              isSwitchControlRunning: UIAccessibility.isSwitchControlRunning,
                              isReduceMotionEnabled: UIAccessibility.isReduceMotionEnabled,
                              isReduceTransparencyEnabled: UIAccessibility.isReduceTransparencyEnabled,
                              isBoldTextEnabled: UIAccessibility.isBoldTextEnabled,
                              isInvertColorsEnabled: UIAccessibility.isInvertColorsEnabled,
                              isDarkerSystemColorsEnabled: UIAccessibility.isDarkerSystemColorsEnabled,
                              prefersCrossFadeTransitions: UIAccessibility.prefersCrossFadeTransitions,
                              shouldDifferentiateWithoutColor: UIAccessibility.shouldDifferentiateWithoutColor,
                              isButtonShapesEnabled: shapes, isOnOffSwitchLabelsEnabled: UIAccessibility.isOnOffSwitchLabelsEnabled)
    }

    /// Compose's `calculateRecommendedTimeoutMillis`: longer for assistive tech.
    public func calculateRecommendedTimeoutMillis(_ original: Int64, containsIcons: Bool = false,
                                                  containsText: Bool = false, containsControls: Bool = false) -> Int64 {
        if let own = manager.value { return own.calculateRecommendedTimeoutMillis(original, containsIcons: containsIcons, containsText: containsText, containsControls: containsControls) }
        if containsControls && (isVoiceOverRunning || isSwitchControlRunning) { return .max }
        // (An endless timeout stays endless.)
        return isVoiceOverRunning ? (original > .max / 2 ? .max : original * 2) : original
    }
}

/// Compose's UriHandler.
public protocol UriHandler {
    /// Throws `UriNotOpened` when `uri` is invalid or nothing on the device opens it (Compose: IllegalArgumentException).
    func openUri(_ uri: String) throws
}
struct PlatformUriHandler: UriHandler {
    func openUri(_ uri: String) throws {
        // Whether an app takes a link of its own kind is known only afterwards: that is logged.
        guard let url = URL(string: uri), url.scheme != nil else { throw UriNotOpened(uri: uri) }
        UIApplication.shared.open(url) { opened in if !opened { NSLog("Can't open %@.", uri) } }
    }
}

struct PlatformClipboard: ClipboardManager {
    #if os(tvOS)
    // A TV has no pasteboard: what is copied stays in the app.
    private static let kept = OSAllocatedUnfairLock(uncheckedState: AnnotatedString?.none)
    func setText(_ text: String) { setText(AnnotatedString(text)) }
    func setText(_ annotatedString: AnnotatedString) { Self.kept.withLockUnchecked { $0 = annotatedString } }
    func getText() -> String? { getAnnotatedText()?.text }
    func getAnnotatedText() -> AnnotatedString? { Self.kept.withLockUnchecked { $0 } }
    func hasText() -> Bool { getText() != nil }
    func getClip() -> ClipEntry? { getText().map(ClipEntry.withPlainText) }
    func setClip(_ clipEntry: ClipEntry?) {
        guard let clipEntry else { Self.kept.withLockUnchecked { $0 = nil }; return }
        Task { if let t = await clipEntry.getPlainText() { setText(t) } }
    }
    #else
    func setText(_ text: String) { UIPasteboard.general.string = text }
    func setText(_ annotatedString: AnnotatedString) {
        guard !annotatedString.spanStyles.isEmpty else { return setText(annotatedString.text) }
        UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier: annotatedString.text,
                                        ClipboardUtils.spansType: ClipboardUtils.data(annotatedString.clipSpans)]])
    }
    func getAnnotatedText() -> AnnotatedString? {
        getText().map { AnnotatedString($0, clipSpans: UIPasteboard.general.data(forPasteboardType: ClipboardUtils.spansType).map(ClipboardUtils.spans) ?? []) }
    }
    func getText() -> String? { UIPasteboard.general.string }
    func hasText() -> Bool { UIPasteboard.general.hasStrings }
    func getClip() -> ClipEntry? { let p = UIPasteboard.general.itemProviders; return p.isEmpty ? nil : ClipEntry(p) }
    func setClip(_ clipEntry: ClipEntry?) { UIPasteboard.general.itemProviders = clipEntry?.itemProviders ?? [] }
    #endif
}

/// Compose's HapticFeedbackType, plus iOS feedback styles.
public enum HapticFeedbackType: Equatable, CaseIterable {
    case longPress, textHandleMove, confirm, reject, contextClick, segmentTick, toggleOn, toggleOff, virtualKey
    case gestureThresholdActivate, gestureEnd, keyboardTap, segmentFrequentTick
    /// Nothing is felt.
    case none
    public static let LongPress = HapticFeedbackType.longPress, TextHandleMove = HapticFeedbackType.textHandleMove
    public static let Confirm = HapticFeedbackType.confirm, Reject = HapticFeedbackType.reject
    public static let ContextClick = HapticFeedbackType.contextClick, GestureEnd = HapticFeedbackType.gestureEnd, GestureThresholdActivate = HapticFeedbackType.gestureThresholdActivate
    public static let KeyboardTap = HapticFeedbackType.keyboardTap, SegmentFrequentTick = HapticFeedbackType.segmentFrequentTick, SegmentTick = HapticFeedbackType.segmentTick
    public static let ToggleOn = HapticFeedbackType.toggleOn, ToggleOff = HapticFeedbackType.toggleOff, VirtualKey = HapticFeedbackType.virtualKey
    public static let None = HapticFeedbackType.none
}

public protocol HapticFeedback { func performHapticFeedback(_ type: HapticFeedbackType) }
struct PlatformHapticFeedback: HapticFeedback {
    func performHapticFeedback(_ type: HapticFeedbackType) {
        switch type {
        case .longPress, .contextClick, .gestureThresholdActivate:
            MainActor.assumeIsolated { Haptics.impact(.medium) }
        case .none: break
        case .textHandleMove, .segmentTick, .segmentFrequentTick, .virtualKey, .keyboardTap:
            MainActor.assumeIsolated { Haptics.selection() }
        case .confirm, .toggleOn:
            MainActor.assumeIsolated { Haptics.notify(.success) }
        case .reject:
            MainActor.assumeIsolated { Haptics.notify(.error) }
        case .toggleOff, .gestureEnd:
            MainActor.assumeIsolated { Haptics.impact(.light) }
        }
    }
}

/// Compose's SoftwareKeyboardController.
public protocol SoftwareKeyboardController {
    func show()
    func hide()
}
final class PlatformKeyboardController: SoftwareKeyboardController {
    weak var view: UIView?
    init(_ v: UIView) { view = v }
    /// For the text field that has the focus; without one there is nothing to type into.
    func show() { (view as? ComposeView)?.textInputService.show() }
    func hide() { view?.window?.endEditing(true) }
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
public let LocalClipboard = staticCompositionLocalOf { ClipboardOfManager(manager: PlatformClipboard()) as Clipboard }
public let LocalHapticFeedback = staticCompositionLocalOf { PlatformHapticFeedback() as HapticFeedback }
public let LocalSoftwareKeyboardController = staticCompositionLocalOf { nil as SoftwareKeyboardController? }
/// Compose's `LocalInspectionMode`: true in previews and screenshot tests.
public let LocalInspectionMode = staticCompositionLocalOf { false }
/// The hosting view (Compose's LocalView).
public let LocalView = staticCompositionLocalOf { nil as UIView? }

/// Platform values ComposeView keeps in one state object so they recompose readers when they change.
struct PlatformValues: Equatable {
    var density: Density
    var configuration: Configuration
    var windowInfo: WindowInfo
    var accessibility: AccessibilitySettings
    var layoutDirection: LayoutDirection

    static func resolve(_ view: UIView) -> PlatformValues {
        let t = view.traitCollection
        let scale = view.window?.screen.scale ?? t.displayScale
        let body = UIFont.preferredFont(forTextStyle: .body, compatibleWith: t).pointSize
        #if targetEnvironment(macCatalyst) || os(tvOS)
        let fontScale = body / UIFont.preferredFont(forTextStyle: .body, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)).pointSize      // 13 pt is the Mac's normal size, 29 the Apple TV's
        #else
        let fontScale = body / 17
        #endif
        let size = view.window?.bounds.size ?? view.bounds.size
        let config = Configuration(screenWidthDp: size.width, screenHeightDp: size.height,
                                   orientation: size.width > size.height ? .landscape : .portrait,
                                   isNightMode: t.userInterfaceStyle == .dark, fontScale: fontScale,
                                   locale: .current, horizontalSizeClass: t.horizontalSizeClass,
                                   verticalSizeClass: t.verticalSizeClass,
                                   contentSizeCategory: t.preferredContentSizeCategory,
                                   fontWeightAdjustment: t.legibilityWeight == .bold ? 200 : 0)
        #if targetEnvironment(macCatalyst)
        let focused = t.activeAppearance != .inactive           // the window's gray or coloured state
        #else
        let focused = view.window?.isKeyWindow ?? false
        #endif
        return PlatformValues(density: Density(density: max(1, scale), fontScale: fontScale),
                              configuration: config,
                              windowInfo: WindowInfo(isWindowFocused: focused, containerSize: size),
                              accessibility: .current(),
                              layoutDirection: t.layoutDirection == .rightToLeft ? .rtl : .ltr)
    }
}

/// Compose's `LocalFontWeightAdjustment` (ui-text): set where only some content's text is to follow a weight adjustment, as
/// `DeviceConfigurationOverride` does; nil where the view's traits say it.
let LocalFontWeightAdjustment = staticCompositionLocalOf { nil as Int? }

/// The weights of `text` and `style` a step bolder where the adjustment asks for bold text and the view itself has none. (Where
/// the view's text is bold already it stays so: Apple has no lighter form to go back to.)
func locallyAdjustedWeights(_ text: AnnotatedString, _ style: TextStyle) -> (AnnotatedString, TextStyle) {
    guard let local = LocalFontWeightAdjustment.current, local >= 200, LocalView.current?.traitCollection.legibilityWeight != .bold
    else { return (text, style) }
    var text = text, style = style
    style.role.weight = style.role.weight.bolder
    text.spanStyles = text.spanStyles.map { r in
        guard let w = r.item.fontWeight else { return r }
        var item = r.item
        item.fontWeight = w.bolder
        return AnnotatedString.Range(item, start: r.start, end: r.end, tag: r.tag)
    }
    return (text, style)
}
#endif
