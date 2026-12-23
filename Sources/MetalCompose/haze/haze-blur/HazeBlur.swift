// Copyright 2026, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for MetalCompose: translated to Swift. One node does the work of HazeEffectNode, HazeSourceSelectionController, HazeGeometryCalculator and
// BlurVisualEffect; keeping captures and the software path are left out, because the platform's layers do that here.
#if canImport(UIKit)
import UIKit
#elseif os(Android)
import ComposeFoundation
#endif
#if canImport(UIKit) || os(Android)
import MetalComposeRuntime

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

final class HazeBlurNode: ModifierNode, DrawModifierNode, TraversableNode, GlobalPositionAwareModifierNode, CompositionLocalConsumerModifierNode {
    nonisolated(unsafe) private static var last: Int32 = 0
    var config: HazeBlurElement
    let version = mutableStateOf(0), id: Int32
    private let bounds = mutableStateOf(CGRect.null)
    var traverseKey: AnyHashable { hazeSourceKey }
    init(_ c: HazeBlurElement) { config = c; HazeBlurNode.last += 1; id = HazeBlurNode.last }
    func onGloballyPositioned(_ c: LayoutCoordinates) { if bounds.value != c.boundsInRoot { bounds.value = c.boundsInRoot } }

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
                let me = bounds.value
                let sources = me.isNull ? [] : select(state, selection).map { HazeBlurDraw.Source(layer: $0.layer.value, bounds: $0.bounds.value.offsetBy(dx: -me.minX, dy: -me.minY)) }
                let area = sources.dropFirst().reduce(sources.first?.bounds ?? .null) { $0.union($1.bounds) }
                if !area.isNull {
                    let layer = clip(expanded, to: area, always: style.backgroundColor.a > 0 && style.backgroundColor.a < 0.9, me)
                    if layer.width > 0, layer.height > 0, !layer.isNull {
                        scope.drawHazeBlur(HazeBlurDraw(id: id, size: scope.size, style: style, scale: scale, sources: sources, layerBounds: layer))
                    }
                }
            } else { scope.drawHazeScrim(style) }
        }
        scope.drawContent()
    }

    /// Behind: the nearest source around the effect sets the limit, and all sources around it are left out, because they hold the effect.
    private func select(_ state: HazeState, _ selection: HazeSourceSelection) -> [HazeArea] {
        var nearest: CGFloat?, around: [HazeArea] = []
        if !selection.all {
            traverseAncestors {
                if let s = $0 as? HazeSourceNode, s.state === state { nearest = nearest ?? s.area.zIndex.value; around.append(s.area) }
                return true
            }
        }
        let found = state.areas.filter { a in
            let z = a.zIndex.value
            return !a.bounds.value.isNull && (selection.all || !around.contains { $0 === a } && (nearest.map { z < $0 } ?? true))
                && selection.matches(HazeSourceMetadata(key: a.key.value, zIndex: z))
        }
        return found.enumerated().sorted { ($0.element.zIndex.value, $0.offset) < ($1.element.zIndex.value, $1.offset) }.map(\.element)
    }

    /// At the edge of the window there is nothing beyond the sources, so the blur repeats their last pixels instead of fading.
    private func clip(_ r: CGRect, to s: CGRect, always: Bool, _ me: CGRect) -> CGRect {
        var top = owner
        while let p = top?.parent { top = p }
        let size = top?.frame.size ?? .zero, root = CGRect(x: -me.minX, y: -me.minY, width: size.width, height: size.height)
        let x0 = always || s.minX <= root.minX ? max(r.minX, s.minX) : r.minX, y0 = always || s.minY <= root.minY ? max(r.minY, s.minY) : r.minY
        let x1 = always || s.maxX >= root.maxX ? min(r.maxX, s.maxX) : r.maxX, y1 = always || s.maxY >= root.maxY ? min(r.maxY, s.maxY) : r.maxY
        return x1 > x0 && y1 > y0 ? CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0) : .null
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
            drawRect(Brush(kind: mask.kind, start: shade(mask.start), end: shade(mask.end), from: mask.from, to: mask.to,
                           stops: mask.stops?.map { ColorStop($0.offset, shade($0.color)) }, tileMode: mask.tileMode), blendMode: mode)
        case .tintBrush(let b, let mode): drawRect(b, blendMode: mode)
        case .colorFilter: break
        }
    }
}
#endif
