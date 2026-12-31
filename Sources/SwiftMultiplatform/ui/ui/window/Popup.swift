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

// androidx.compose.ui.window: Popup and Dialog. They are composed in place (same composition, so
// CompositionLocals and state flow in), but the owner lays them out against the whole view and draws
// them above everything else. Android uses separate windows; one Metal layer is cheaper and looks the same.

public struct PopupProperties: Equatable {
    public var focusable: Bool
    public var dismissOnBackPress: Bool
    public var dismissOnClickOutside: Bool
    public var clippingEnabled: Bool
    public var securePolicy: SecureFlagPolicy
    #if os(Android) || os(Linux)
    /// Set through Android's window flags in Compose (ExposedDropdownMenu).
    package var notTouchModal = false
    /// A touch outside goes no further, though the popup takes no focus.
    var keepsOutsideTouches = false
    /// Android: the popup keeps the system's edge gestures away from itself.
    public var excludeFromSystemGesture = true
    /// Android: the window is at most as wide as the platform's own popups, not the screen.
    public var usePlatformDefaultWidth = false
    /// Android: the WindowManager.LayoutParams type of the popup's window (TYPE_APPLICATION_SUB_PANEL).
    public var windowType = 1002
    #if os(Android)
    /// Compose's `windowToken`: the `android.os.IBinder` of the window the popup is attached to; nil: the view's own.
    public var windowToken: JavaObject?
    #endif
    /// Android 12: how far what is behind the popup is blurred, where the popup has a window of its own; NaN is none.
    public var blurBehindRadius = CGFloat.nan
    /// How dark it gets behind the popup, where it has a window of its own; NaN leaves it.
    public var scrimAlpha = Float.nan
    public static func == (a: PopupProperties, b: PopupProperties) -> Bool {
        func same<T: FloatingPoint>(_ x: T, _ y: T) -> Bool { x == y || x.isNaN && y.isNaN }
        #if os(Android)
        if a.windowToken !== b.windowToken { return false }
        #endif
        return a.focusable == b.focusable && a.dismissOnBackPress == b.dismissOnBackPress && a.dismissOnClickOutside == b.dismissOnClickOutside
            && a.clippingEnabled == b.clippingEnabled && a.securePolicy == b.securePolicy && a.notTouchModal == b.notTouchModal && a.keepsOutsideTouches == b.keepsOutsideTouches
            && a.excludeFromSystemGesture == b.excludeFromSystemGesture && a.usePlatformDefaultWidth == b.usePlatformDefaultWidth && a.windowType == b.windowType
            && same(a.blurBehindRadius, b.blurBehindRadius) && same(a.scrimAlpha, b.scrimAlpha)
    }
    /// Compose's Android constructor, with what only a window there has.
    public init(focusable: Bool = false, dismissOnBackPress: Bool = true, dismissOnClickOutside: Bool = true, securePolicy: SecureFlagPolicy = .inherit,
                excludeFromSystemGesture: Bool, clippingEnabled: Bool = true, usePlatformDefaultWidth: Bool = false,
                blurBehindRadius: CGFloat = .nan, scrimAlpha: Float = .nan, windowType: Int = 1002) {
        self.init(focusable: focusable, dismissOnBackPress: dismissOnBackPress, dismissOnClickOutside: dismissOnClickOutside, clippingEnabled: clippingEnabled, securePolicy: securePolicy)
        self.excludeFromSystemGesture = excludeFromSystemGesture; self.usePlatformDefaultWidth = usePlatformDefaultWidth
        self.blurBehindRadius = blurBehindRadius; self.scrimAlpha = scrimAlpha; self.windowType = windowType
    }
    #endif
    public init(focusable: Bool = false, dismissOnBackPress: Bool = true, dismissOnClickOutside: Bool = true,
                clippingEnabled: Bool = true, securePolicy: SecureFlagPolicy = .inherit) {
        self.securePolicy = securePolicy
        self.focusable = focusable; self.dismissOnBackPress = dismissOnBackPress
        self.dismissOnClickOutside = dismissOnClickOutside; self.clippingEnabled = clippingEnabled
    }
}

public struct DialogProperties: Equatable {
    public var dismissOnBackPress: Bool
    public var dismissOnClickOutside: Bool
    public var usePlatformDefaultWidth: Bool
    public var securePolicy: SecureFlagPolicy
    /// Android: false gives the content the whole window, under the system bars and the keyboard, to apply the insets itself.
    public var decorFitsSystemWindows: Bool
    /// What accessibility services call the window. Empty: "Dialog".
    public var windowTitle: String
    /// How dark it gets behind the dialog; NaN is the platform's own.
    public var scrimAlpha: Float
    /// Android 12: how far what is behind the dialog is blurred; NaN is none.
    public var blurBehindRadius = CGFloat.nan
    /// Clips the window's content.
    public var windowShape: Shape?
    #if os(Android) || os(Linux)
    /// Android: the WindowManager.LayoutParams type of the dialog's window (TYPE_APPLICATION).
    public var windowType = 2
    #if os(Android)
    /// Compose's `windowToken`: the `android.os.IBinder` of the window the dialog is attached to; nil: the view's own.
    public var windowToken: JavaObject?
    public static func == (a: DialogProperties, b: DialogProperties) -> Bool { a.windowType == b.windowType && a.windowToken === b.windowToken && a.sameEverywhere(as: b) }
    #else
    public static func == (a: DialogProperties, b: DialogProperties) -> Bool { a.windowType == b.windowType && a.sameEverywhere(as: b) }
    #endif
    #else
    public static func == (a: DialogProperties, b: DialogProperties) -> Bool { a.sameEverywhere(as: b) }
    #endif
    public init(dismissOnBackPress: Bool = true, dismissOnClickOutside: Bool = true, usePlatformDefaultWidth: Bool = true,
                securePolicy: SecureFlagPolicy = .inherit, decorFitsSystemWindows: Bool = true, windowTitle: String = "", scrimAlpha: Float = .nan,
                windowShape: Shape? = nil) {
        self.securePolicy = securePolicy; self.decorFitsSystemWindows = decorFitsSystemWindows
        self.windowTitle = windowTitle; self.scrimAlpha = scrimAlpha; self.windowShape = windowShape
        self.dismissOnBackPress = dismissOnBackPress; self.dismissOnClickOutside = dismissOnClickOutside
        self.usePlatformDefaultWidth = usePlatformDefaultWidth
    }
    private func sameEverywhere(as b: DialogProperties) -> Bool {
        let a = self
        return a.dismissOnBackPress == b.dismissOnBackPress && a.dismissOnClickOutside == b.dismissOnClickOutside && a.usePlatformDefaultWidth == b.usePlatformDefaultWidth
            && a.securePolicy == b.securePolicy && a.decorFitsSystemWindows == b.decorFitsSystemWindows && a.windowTitle == b.windowTitle && a.blurBehindRadius.bitPattern == b.blurBehindRadius.bitPattern
            && (a.scrimAlpha == b.scrimAlpha || a.scrimAlpha.isNaN && b.scrimAlpha.isNaN) && a.windowShape == b.windowShape
    }
}

/// Live overlay nodes (the owner looks for them only while there are any).
var liveOverlayCount = 0
/// Counts what is put into any tree of elements, taken out or moved in it, and what becomes an overlay.
var layoutTreeVersion = 0
#if os(Android) || os(Linux)
/// The focus goes back to where it was.
nonisolated(unsafe) var overlayClosed: () -> Void = {}
#endif

package final class OverlayMarker: RememberObserver {
    package init() {}
    package func onRemembered() { liveOverlayCount += 1 }
    package func onForgotten() {
        liveOverlayCount -= 1
        #if os(Android) || os(Linux)
        overlayClosed()
        #endif
    }
    package func onAbandoned() {}
}

/// Compose's `Popup(alignment, offset, onDismissRequest, properties) { }`: positioned relative to the
/// parent layout's bounds.
public func Popup(alignment: Alignment = .topStart, offset: CGPoint = .zero, onDismissRequest: (() -> Void)? = nil,
                  properties: PopupProperties = PopupProperties(),
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                  content: () -> Void) {
    let key = siteKey(file, line, column)
    guard let c = Composer.current else { return }
    _ = c.rememberImpl(key &+ 1, keys: []) { OverlayMarker() }
    let dismiss = onDismissRequest.map { c.rememberCallback(key &+ 2, $0) }
    var spec = OverlaySpec(kind: .popup(alignment, offset), onDismissRequest: dismiss,
                           dismissOnClickOutside: properties.dismissOnClickOutside,
                           dismissOnBackPress: properties.dismissOnBackPress, focusable: properties.focusable, clipping: properties.clippingEnabled)
    #if os(Android) || os(Linux)
    spec.notTouchModal = properties.notTouchModal
    spec.keepsOutsideTouches = properties.keepsOutsideTouches
    spec.window = AndroidWindowAttributes(properties)
    #endif
    emitNode(key, .box(.topStart), update: { node in
        node.setOverlay(spec)
        node.setModifier(popupModifier(properties))
    }, content: content)
}

/// Compose's PopupPositionProvider: where a popup goes, in the window's coordinates. Remember it: another one lays the popup out again.
public protocol PopupPositionProvider: AnyObject {
    func calculatePosition(anchorBounds: CGRect, windowSize: CGSize, layoutDirection: LayoutDirection, popupContentSize: CGSize) -> CGPoint
}
public func Popup(popupPositionProvider: PopupPositionProvider, onDismissRequest: (() -> Void)? = nil, properties: PopupProperties = PopupProperties(),
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
    let key = siteKey(file, line, column)
    guard let c = Composer.current else { return }
    _ = c.rememberImpl(key &+ 1, keys: []) { OverlayMarker() }
    let dismiss = onDismissRequest.map { c.rememberCallback(key &+ 2, $0) }
    var spec = OverlaySpec(kind: .popup(.topStart, .zero), onDismissRequest: dismiss, dismissOnClickOutside: properties.dismissOnClickOutside,
                           dismissOnBackPress: properties.dismissOnBackPress, focusable: properties.focusable, placing: .init(provider: popupPositionProvider, clipping: properties.clippingEnabled))
    #if os(Android) || os(Linux)
    spec.notTouchModal = properties.notTouchModal
    spec.keepsOutsideTouches = properties.keepsOutsideTouches
    spec.window = AndroidWindowAttributes(properties)
    #endif
    emitNode(key, .box(.topStart), update: { $0.setOverlay(spec); $0.setModifier(popupModifier(properties)) }, content: content)
}

private func popupModifier(_ properties: PopupProperties) -> Modifier {
    return Modifier.empty.secureWindow(properties.securePolicy).semantics { $0.popup() }
}

#if !(os(Android) || os(Linux))
private let dialogDim: Float = 0.4
private func dialogWindow(_ properties: DialogProperties, _ content: () -> Void) {
    // As AndroidDialog's window: clear of the bars and the keyboard, unless the content sees to that.
    let window = Modifier.empty.fillMaxSize()
    Box(properties.decorFitsSystemWindows ? window.windowInsetsPadding(WindowInsets.systemBars.union(.ime)) : window, contentAlignment: .center) {
        // Swallow taps on the dialog itself so they don't reach the scrim.
        Box(properties.usePlatformDefaultWidth ? Modifier.empty.widthIn(max: 560).padding(24) : .empty, contentAlignment: .center) {
            Box(properties.windowShape.map { Modifier.empty.clip($0) } ?? .empty) { Box(Modifier.empty.onTap { _ in }, content: content) }
        }
    }
}
#endif

/// Compose's `Dialog(onDismissRequest, properties) { }`: centered over a dimming scrim.
public func Dialog(onDismissRequest: @escaping () -> Void, properties: DialogProperties = DialogProperties(),
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   content: () -> Void) {
    let key = siteKey(file, line, column)
    guard let c = Composer.current else { return }
    _ = c.rememberImpl(key &+ 1, keys: []) { OverlayMarker() }
    let dismiss = c.rememberCallback(key &+ 2, onDismissRequest)
    var spec = OverlaySpec(kind: .dialog(usePlatformDefaultWidth: properties.usePlatformDefaultWidth),
                           onDismissRequest: dismiss, dismissOnClickOutside: properties.dismissOnClickOutside,
                           dismissOnBackPress: properties.dismissOnBackPress, focusable: true)
    #if os(Android) || os(Linux)
    spec.window = AndroidWindowAttributes(properties)
    #endif
    #if !(os(Android) || os(Linux))
    let outside = properties.dismissOnClickOutside
    #endif
    let scrim = Modifier.empty
        .background(Color(0, 0, 0, properties.scrimAlpha.isNaN ? dialogDim : min(max(properties.scrimAlpha, 0), 1)))
        #if !(os(Android) || os(Linux))
        .onTap { _ in if outside { dismiss() } }     // Android: AndroidDialog.android.swift
        #endif
        .semantics { $0.paneTitle = properties.windowTitle.isEmpty ? composeString("m3c_dialog", "Dialog") : properties.windowTitle
            // Only a dialog that Back may close can be dismissed through accessibility.
            if properties.dismissOnBackPress { $0.dismiss { dismiss(); return true } }
            $0.dialog()
        }
    emitNode(key, .box(.center), update: { node in
        node.setOverlay(spec)
        node.setModifier(scrim.secureWindow(properties.securePolicy))
    }, content: { dialogWindow(properties, content) })
}

/// Compose's AlignmentOffsetPositionProvider: `start` and a sideways offset follow the reading direction.
func alignmentOffsetPosition(_ alignment: Alignment, _ offset: CGPoint, anchor: CGRect, layoutDirection: LayoutDirection, content: CGSize) -> (CGFloat, CGFloat) {
    let rtl = layoutDirection == .rtl
    // Where the rule puts a point in the anchor and in the content (a rule of one's own too).
    let a = alignment.align(.zero, anchor.size, layoutDirection), c = alignment.align(.zero, content, layoutDirection)
    #if os(Android) || os(Linux)
    func px(_ x: CGFloat) -> CGFloat { (x * PixelGrid.scale).rounded() / PixelGrid.scale }     // Compose rounds each part before adding them
    #else
    func px(_ x: CGFloat) -> CGFloat { x }
    #endif
    return (anchor.minX + px(a.x) - px(c.x) + px(offset.x) * (rtl ? -1 : 1), anchor.minY + px(a.y) - px(c.y) + px(offset.y))
}

extension LayoutNode {
    package func setOverlay(_ spec: OverlaySpec) {
        let wasOverlay = overlay != nil
        if overlay != spec { overlay = spec; requestLayout() }
        if !wasOverlay {
            layoutTreeVersion &+= 1
            isolate(clip: false)
            parent?.hasOverlayChild = true
            parent?.requestLayout()
        }
    }

    /// Overlay nodes in this subtree (composition order).
    func collectOverlays(into out: inout [LayoutNode]) {
        for c in children {
            if c.isOverlay { out.append(c) }
            c.collectOverlays(into: &out)
        }
    }
}

extension ComposeView {
    package var overlayNodes: [LayoutNode] {
        guard liveOverlayCount > 0 else { foundOverlays = nil; return [] }
        // Asked several times in a frame and for every touch: the tree is searched again only when it has changed.
        if let f = foundOverlays, f.version == layoutTreeVersion { return f.nodes }
        var out: [LayoutNode] = []
        rootNode.collectOverlays(into: &out)
        foundOverlays = (layoutTreeVersion, out)
        return out
    }

    /// Lays out Popups (against their anchor) and Dialogs (centered, whole view).
    func layoutOverlayNodes(_ ctx: MeasureContext) {
        #if os(Android) || os(Linux)
        let view = overlayArea     // where popups and dialogs have windows of their own: the window they are attached to
        #else
        let view = CGRect(origin: .zero, size: bounds.size)
        #endif
        for o in overlayNodes {
            guard let spec = o.overlay else { continue }
            switch spec.kind {
            case let .popup(alignment, offset):
                #if os(Android) || os(Linux)
                let clips = spec.clipping && spec.placing?.clipping != false
                // PopupLayout: the visible display frame, or without clipping the whole window, is both the most its content
                // can be and what the position provider is told.
                let windowSize = windowsArea != nil && clips ? popupWindowSize : view.size
                let widest = spec.window.usePlatformDefaultWidth ? min(windowSize.width, platformDialogWidth) : windowSize.width
                #else
                let windowSize = view.size, widest = view.width
                #endif
                let size = o.measure(Constraints(minW: 0, maxW: widest, minH: 0, maxH: windowSize.height), ctx)
                // Compose: the layout the popup is in, without its padding, where it shows (its graphicsLayers count).
                let anchor = positionWatch.anchor(of: o) ?? view
                // Positions are worked out in the window: the view itself, unless the popup has a window of its own on Android.
                let inWindow = anchor.offsetBy(dx: -view.minX, dy: -view.minY)
                var (x, y) = alignmentOffsetPosition(alignment, offset, anchor: inWindow, layoutDirection: o.layoutDirection, content: size)
                if let p = spec.placing?.provider {
                    // What the provider reads moves the popup when it changes (PopupLayout.updatePosition).
                    let at = ctx.observer.popupPosition(o) { p.calculatePosition(anchorBounds: inWindow, windowSize: windowSize, layoutDirection: o.layoutDirection, popupContentSize: size) }
                    (x, y) = (at.x, at.y)
                }
                if spec.clipping && spec.placing?.clipping != false {
                    #if os(Android) || os(Linux)
                    // What the window manager does to the window: it is kept out from under the system bars.
                    let kept = windowsArea == nil ? CGRect(origin: .zero, size: view.size) : popupBounds.offsetBy(dx: -view.minX, dy: -view.minY)
                    #else
                    let kept = CGRect(origin: .zero, size: view.size)
                    #endif
                    x = min(max(kept.minX, x), max(kept.minX, kept.maxX - size.width))
                    y = min(max(kept.minY, y), max(kept.minY, kept.maxY - size.height))
                }
                o.place(at: CGPoint(x: ((x + view.minX) * ctx.scale).rounded() / ctx.scale, y: ((y + view.minY) * ctx.scale).rounded() / ctx.scale), ctx)     // whole pixels
            case .dialog, .fullscreen:
                _ = o.measure(Constraints(minW: view.width, maxW: view.width, minH: view.height, maxH: view.height), ctx)
                o.place(at: view.origin, ctx)
            }
        }
    }

    #if canImport(UIKit)
    /// A tap outside dismisses the popups it is outside of, from the topmost down to one with the focus: that one keeps the tap from
    /// what is under it, as a window of its own does.
    func dismissPopupIfOutside(_ p: CGPoint) -> Bool {
        for o in overlayNodes.reversed() {
            guard let spec = o.overlay, case .popup = spec.kind, !o.frame.contains(p) else { return false }
            if spec.dismissOnClickOutside { spec.onDismissRequest?() }
            if spec.focusable { return true }
        }
        return false
    }

    /// Escape / back gesture, as Android's windows: a popup without the focus never sees it, and what takes it keeps it,
    /// whether it goes or not.
    @discardableResult
    func dismissTopOverlay() -> Bool {
        let takes = overlayNodes.last { o in
            guard let spec = o.overlay else { return false }
            if case .popup = spec.kind { return spec.focusable }
            return true
        }
        guard let spec = takes?.overlay else { return false }
        if spec.dismissOnBackPress { spec.onDismissRequest?() }
        return true
    }

    public override func accessibilityPerformEscape() -> Bool { dismissTopOverlay() }
    #endif
}
#endif
