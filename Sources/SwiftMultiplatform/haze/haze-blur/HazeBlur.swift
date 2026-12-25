// Copyright 2026, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: translated to Swift. The node does the work of BlurVisualEffect (what all effects share is in HazeEffect.swift); keeping captures and the software path are left out, because the platform's layers do that here.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime

public extension Modifier {
    /// Draws `input` blurred behind this element's content, or with `.content` the content itself.
    ///
    /// - Parameter expandLayerBounds: takes in what lies just outside too, so that the blur is right at the edges.
    func hazeBlur(_ input: HazeInput, style: HazeBlurStyle = HazeBlurStyle(), performanceMode: HazePerformanceMode? = nil, expandLayerBounds: Bool = true) -> Modifier {
        let m = then(HazeBlurElement(input: input, style: style, mode: performanceMode, expand: expandLayerBounds))
        if case .content = input { return m.graphicsLayer(GraphicsLayerScope()) }
        return m
    }
    func hazeBlur(_ state: HazeState, style: HazeBlurStyle = HazeBlurStyle(), performanceMode: HazePerformanceMode? = nil) -> Modifier {
        hazeBlur(.sources(state), style: style, performanceMode: performanceMode)
    }
}

struct HazeBlurElement: ModifierNodeElement {
    let input: HazeInput, style: HazeBlurStyle, mode: HazePerformanceMode?, expand: Bool
    static func == (a: Self, b: Self) -> Bool {
        guard a.style == b.style, a.mode == b.mode, a.expand == b.expand else { return false }
        if case .content = a.input, case .content = b.input { return true }
        return false        // a selection holds a closure, which can't be compared
    }
    func create() -> HazeBlurNode { HazeBlurNode(self) }
    func update(_ n: HazeBlurNode) { n.config = self; n.version.value += 1 }
}

/// What a platform needs for one blur. Everything is in points, relative to the effect's own corner.
struct HazeBlurDraw {
    struct Source { let layer: Int32, bounds: CGRect }
    let id: Int32, size: CGSize, style: ResolvedHazeBlurStyle, scale: CGFloat
    /// From behind to front. Empty when the effect's own content is what is blurred.
    let sources: [Source]
    /// The part that is computed.
    let layerBounds: CGRect
}

final class HazeBlurNode: HazeEffectNode, DrawModifierNode {
    var config: HazeBlurElement
    init(_ c: HazeBlurElement) { config = c }

    func draw(_ scope: ContentDrawScope) {
        _ = version.value
        let style = ResolvedHazeBlurStyle.resolve(local: currentValueOf(LocalHazeBlurStyle), explicit: config.style)
        let scale = (config.mode ?? currentValueOf(LocalHazePerformanceMode)).resolveBlurInputScale()
        let own = CGRect(origin: .zero, size: scope.size)
        let expanded = config.expand && style.blurRadius * PixelGrid.scale >= 1 ? own.insetBy(dx: -style.blurRadius, dy: -style.blurRadius) : own
        guard case .sources(let state, let selection) = config.input else {
            if style.alpha > 0, style.blurEnabled {
                scope.drawHazeContent(HazeBlurDraw(id: id, size: scope.size, style: style, scale: scale, sources: [], layerBounds: style.isBounded ? own : expanded))
            } else { scope.drawContent(); if style.alpha > 0 { scope.drawHazeScrim(style) } }
            return
        }
        if style.alpha > 0 {
            if style.blurEnabled {
                if let b = behind(state, selection, expanded: expanded, always: style.backgroundColor.a > 0 && style.backgroundColor.a < 0.9) {
                    scope.drawHazeBlur(HazeBlurDraw(id: id, size: scope.size, style: style, scale: scale, sources: b.sources, layerBounds: b.layer))
                }
            } else { scope.drawHazeScrim(style) }
        }
        scope.drawContent()
    }
}

extension DrawScope {
    /// ScrimBlurVisualEffectDelegate: a tint in place of the blur.
    func drawHazeScrim(_ s: ResolvedHazeBlurStyle) {
        guard let effect = s.fallbackColorEffect ?? s.colorEffects.first?.boostForFallback(s.blurRadius) else { return }
        let mask = s.mask ?? s.progressive?.asBrush(size)
        switch effect {
        case .tint(let c, let mode):
            guard let mask else { drawRect(c.copy(alpha: c.a * Float(s.alpha)), blendMode: mode); return }
            func shade(_ m: Color) -> Color { c.copy(alpha: c.a * m.a * Float(s.alpha)) }
            var tinted = Brush(kind: mask.kind, start: shade(mask.start), end: shade(mask.end), from: mask.from, to: mask.to,
                               stops: mask.stops?.map { ColorStop($0.offset, shade($0.color)) }, tileMode: mask.tileMode)
            // The places keep their meaning: an app's mask counts in points, the progressive one in fractions.
            tinted.absolute = mask.absolute; tinted.open = mask.open; tinted.extra = mask.extra
            drawRect(tinted, blendMode: mode)
        case .tintBrush(let b, let mode): drawRect(b, alpha: s.alpha, blendMode: mode)
        case .colorFilter: break
        }
    }
}
#endif
