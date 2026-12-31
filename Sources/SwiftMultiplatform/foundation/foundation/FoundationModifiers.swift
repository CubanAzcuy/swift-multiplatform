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

// androidx.compose.foundation: background, border, scroll, clickable
public extension Modifier {
    __consuming func background(_ color: Color, shape: Shape = .rectangle) -> Modifier { adding(.background(.solid(color), shape)) }
    __consuming func background(_ color: Color, cornerRadius: CGFloat) -> Modifier { background(color, shape: .rounded(cornerRadius)) }
    __consuming func background(_ brush: Brush, shape: Shape = .rectangle) -> Modifier { adding(.background(brush, shape)) }
    /// `alpha`: of the brush alone, not of the content.
    __consuming func background(_ brush: Brush, shape: Shape = .rectangle, alpha: CGFloat) -> Modifier {
        if alpha == 1 { return background(brush, shape: shape) }
        return drawBehind { s in
            let size = s.size, r = s.resolved(shape)
            s.drawOutline(r.createOutline(size: size), brush: brush, alpha: alpha)
        }
    }
    __consuming func border(_ width: CGFloat, _ color: Color, shape: Shape = .rectangle) -> Modifier {
        adding(.border(width: width, .solid(color), shape))
    }
    __consuming func border(_ width: CGFloat, _ brush: Brush, shape: Shape = .rectangle) -> Modifier { adding(.border(width: width, brush, shape)) }
    __consuming func border(_ border: BorderStroke, shape: Shape = .rectangle) -> Modifier { self.border(border.width, border.brush, shape: shape) }
}



/// T12: resolves the interaction visuals for a clickable at this site, capturing the values the draw
/// phase needs from the composition (the draw phase never reads `Local*.current`). The default
/// highlight gets the iPadOS/Catalyst hover platter alpha (0.06 light / 0.09 dark) and the system tint
/// for the keyboard focus ring. `hoverOnly` is for components that draw their own pressed state: no
/// overlay while pressed, but hover tint and focus ring still apply.
func captureInteractionVisuals(_ base: any Indication, hoverOnly: Bool = false) -> any Indication {
    var base = base
    if (base as? HighlightIndication) == HighlightIndication() { base = LocalIndication.current }        // what these functions have when none is given
    guard var h = base as? HighlightIndication else { return base }
    let colors = LocalColorScheme.current
    if hoverOnly || h == HighlightIndication() {
        h.hoveredAlpha = colors.isDark ? 0.09 : 0.06
        h.focusRingColor = colors.tint
    }
    if hoverOnly { h.pressedAlpha = 0 }
    return h
}

extension Modifier {
    /// The `pointerInput` key of an input that lights its element up under the finger.
    package static let selfLitInput = "self-lit"
    var isSelfLit: Bool {
        elements.contains {
            guard case .node(let n) = $0, let e = n.element(SuspendingPointerInputElement.self) else { return false }
            return e.keys == [Modifier.selfLitInput]
        }
    }
}

public extension Modifier {
    /// Inside composition the lambda is remembered at this call site, so the Modifier stays equal
    /// across recompositions and the latest closure is still the one invoked.
    __consuming func clickable(enabled: Bool = true, onClickLabel: String? = nil, role: Role? = nil,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   _ action: @escaping () -> Void) -> Modifier {
        // As in Compose: the default indication is LocalIndication.current (iOS highlight here).
        guard Composer.current != nil else {
            return adding(.clickable(Callback(action), enabled: enabled, label: onClickLabel, role: role))
        }
        #if os(Android) || os(Linux)
        let sound = LocalSoundEffect.current
        let cb = Composer.current!.rememberCallback(siteKey(file, line, column)) { sound.playClickSound(); action() }
        #else
        let cb = Composer.current!.rememberCallback(siteKey(file, line, column), action)
        #endif
        var visuals = captureInteractionVisuals(LocalIndication.current)
        // What lights up under the finger by itself (interactive glass) gets no highlight.
        if isSelfLit, var h = visuals as? HighlightIndication { h.pressedAlpha = 0; h.hoveredAlpha = 0; visuals = h }
        let m = enabled ? then(LazyIndicationElement(callback: cb, indication: visuals)) : self
        #if os(Android) || os(Linux)
        let touched = m.adding(.clickable(cb, enabled: enabled, label: onClickLabel, role: role))
        return enabled ? touched.then(ClickableFocusElement(callback: cb)) : touched
        #else
        return m.remoteTarget(cb, enabled: enabled).keyTarget(cb, enabled: enabled).adding(.clickable(cb, enabled: enabled, label: onClickLabel, role: role))
        #endif
    }
    __consuming func clickable(_ callback: Callback, enabled: Bool = true, onClickLabel: String? = nil, role: Role? = nil) -> Modifier {
        clickable(callback, enabled: enabled, onClickLabel: onClickLabel, role: role, pressIsBridged: false)
    }
    /// `pressIsBridged`: the presses go to a source of the caller's already, and the highlight here is only for hover and focus.
    internal __consuming func clickable(_ callback: Callback, enabled: Bool, onClickLabel: String?, role: Role?, pressIsBridged: Bool,
                                       focusSource: MutableInteractionSource? = nil) -> Modifier {
        guard Composer.current != nil else {
            return adding(.clickable(callback, enabled: enabled, label: onClickLabel, role: role))
        }
        // T12: components that read `callback.isPressed` draw their own pressed highlight (never an Android
        // dark gray overlay!), and mouse/trackpad hover uses a bright subtle white lift in dark mode. On the Mac nothing changes under the pointer.
        #if canImport(UIKit)
        let noHover = Mac.isOn || TV.isOn
        #else
        let noHover = false
        #endif
        var ind = HighlightIndication(color: LocalColorScheme.current.isDark ? Color(1, 1, 1) : Color(0, 0, 0),
                                      pressedAlpha: 0, hoveredAlpha: noHover ? 0 : LocalColorScheme.current.isDark ? 0.07 : 0.04)
        #if canImport(UIKit)
        if !TV.isOn { ind.focusRingColor = LocalColorScheme.current.tint }      // TV controls show the focus themselves
        #else
        ind.focusRingColor = LocalColorScheme.current.tint
        #endif
        let m = enabled ? then(LazyIndicationElement(callback: callback, indication: ind, pressIsBridged: pressIsBridged, focusSource: focusSource)) : self
        #if os(Android) || os(Linux)
        let touched = m.adding(.clickable(callback, enabled: enabled, label: onClickLabel, role: role))
        return enabled ? touched.then(ClickableFocusElement(callback: callback)) : touched
        #else
        return m.remoteTarget(callback, enabled: enabled).keyTarget(callback, enabled: enabled).adding(.clickable(callback, enabled: enabled, label: onClickLabel, role: role))
        #endif
    }
    /// Tap position in the node's coordinates (pointerInput { detectTapGestures }).
    __consuming func onTap(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
               _ action: @escaping (CGPoint) -> Void) -> Modifier {
        adding(.onTap(memoLambda(file, line, column, action)))
    }
}
#endif
