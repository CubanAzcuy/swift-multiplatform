// Copyright 2026, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: translated to Swift: what the effects share of HazeEffectNode, HazeSourceSelectionController and HazeGeometryCalculator.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Finds what lies behind an element. The kinds of effect (blur, glass) draw it.
class HazeEffectNode: ModifierNode, TraversableNode, GlobalPositionAwareModifierNode, CompositionLocalConsumerModifierNode {
    nonisolated(unsafe) private static var last: Int32 = 0
    let version = mutableStateOf(0), id: Int32
    let bounds = mutableStateOf(CGRect.null)
    var traverseKey: AnyHashable { hazeSourceKey }
    override init() { HazeEffectNode.last += 1; id = HazeEffectNode.last }
    func onGloballyPositioned(_ c: LayoutCoordinates) { if bounds.value != c.layoutRect { bounds.value = c.layoutRect } }

    /// The sources behind this element from back to front, and the part of `expanded` to compute. Nil when there is nothing behind.
    func behind(_ state: HazeState, _ selection: HazeSourceSelection, expanded: CGRect, always: Bool) -> (sources: [HazeBlurDraw.Source], layer: CGRect)? {
        let me = bounds.value
        let sources = me.isNull ? [] : select(state, selection).map { HazeBlurDraw.Source(layer: $0.layer.value, bounds: $0.bounds.value.offsetBy(dx: -me.minX, dy: -me.minY)) }
        let area = sources.dropFirst().reduce(sources.first?.bounds ?? .null) { $0.union($1.bounds) }
        guard !area.isNull else { return nil }
        let layer = clip(expanded, to: area, always: always, me)
        return layer.isNull || layer.width <= 0 || layer.height <= 0 ? nil : (sources, layer)
    }

    /// Behind: the nearest source around the effect sets the limit, and all sources around it are left out, because they hold the effect.
    private func select(_ state: HazeState, _ selection: HazeSourceSelection) -> [HazeArea] {
        var nearest: CGFloat?, around: [HazeArea] = []
        if !selection.all {
            traverseAncestors(hazeSourceKey) {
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
#endif
