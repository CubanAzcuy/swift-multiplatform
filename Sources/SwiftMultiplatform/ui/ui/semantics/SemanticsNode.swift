/*
 * Copyright 2019 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: translated from Kotlin; the tree is built when asked for, merged or unmerged.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// One node of the semantics tree (Compose's SemanticsNode).
public final class SemanticsNode {
    /// What this node says, with what its descendants say when it merges them.
    public let config: SemanticsConfiguration
    let unmergedConfig: SemanticsConfiguration
    public internal(set) var children: [SemanticsNode] = []
    public internal(set) weak var parent: SemanticsNode?
    public let mergingEnabled: Bool
    public let id: Int32
    @WeakNode var layoutNode: LayoutNode?
    private let placed: CGRect

    init(config: SemanticsConfiguration, bounds: CGRect, layoutNode: LayoutNode, unmergedConfig: SemanticsConfiguration? = nil, mergingEnabled: Bool = true) {
        self.config = config; self.unmergedConfig = unmergedConfig ?? config; placed = bounds
        self.layoutNode = layoutNode; id = layoutNode.semanticsId; self.mergingEnabled = mergingEnabled
    }

    public var isRoot: Bool { parent == nil }
    public var size: CGSize { placed.size }
    /// The part that shows: moved by layers, cut by clips and scroll containers.
    public var boundsInRoot: CGRect { layoutNode.map { $0.shownRect(placed, upTo: config.boundsElementIndex, clipBounds: true) } ?? placed }
    var unclippedBoundsInRoot: CGRect { layoutNode.map { $0.shownRect(placed, upTo: config.boundsElementIndex) } ?? placed }
    public var positionInRoot: CGPoint { unclippedBoundsInRoot.origin }
    private var windowOffset: CGPoint { layoutNode?.rootOwner?.rootOffsetInWindow ?? .zero }
    public var boundsInWindow: CGRect { boundsInRoot.applying(layoutNode?.rootOwner?.rootTransformInWindow ?? .identity).offsetBy(dx: windowOffset.x, dy: windowOffset.y) }
    public var positionInWindow: CGPoint {
        let p = positionInRoot.applying(layoutNode?.rootOwner?.rootTransformInWindow ?? .identity)
        return CGPoint(x: p.x + windowOffset.x, y: p.y + windowOffset.y)
    }
    public var positionOnScreen: CGPoint {
        let o = layoutNode?.rootOwner?.windowOffsetOnScreen ?? .zero, p = positionInWindow
        return CGPoint(x: p.x + o.x, y: p.y + o.y)
    }
    /// The view the node is in (Compose's RootForTest).
    public var root: ComposeView? { layoutNode?.rootOwner as? ComposeView }
    /// The node's LayoutInfo, while it is there.
    public var layoutInfo: LayoutInfo? { layoutNode.map { LayoutInfo(node: $0) } }
    /// Where the line is inside the node, or nil when nothing there provides it.
    public func getAlignmentLinePosition(_ line: AlignmentLine) -> CGFloat? {
        guard let n = layoutNode else { return nil }
        return n.chainAlignmentLine(from: config.boundsElementIndex ?? 0, line)
    }
    /// Where a finger finds it: with an onClick, grown to the minimum touch target.
    public var touchBoundsInRoot: CGRect {
        guard let n = layoutNode else { return placed }
        let k = config.boundsElementIndex ?? n.modifier.elements.count
        return SemanticsGeometry.touchBounds(placed, SemanticsGeometry.steps(to: n, before: k), grow: unmergedConfig.onClick != nil,
                                             minimum: ViewConfiguration().minimumTouchTargetSize.width)
    }
    var isTransparent: Bool { layoutNode.map { $0.isTransparentSemantics } ?? false }
    public func computeEffectiveAlpha() -> Float {
        var alpha: Float = 1, p = layoutNode
        while let x = p, alpha != 0 {
            x.forEachSemanticsAlpha { alpha *= $0 }
            p = x.parent
        }
        return alpha
    }
}

extension LayoutNode {
    /// Semantics declared on this node's chain (explicit modifiers and implicit ones: text, clickable,
    /// scroll, focus), or nil when it declares nothing.
    /// From the inside out, as Compose: what an outer modifier says counts, and `clearAndSetSemantics` clears what is inside it.
    func ownSemantics() -> SemanticsConfiguration? {
        var isTapOnly = false
        var c = SemanticsConfiguration()
        var any = false, outermost: Int?, merging: Int?
        if case .lazyColumn = kind, let host = lazyHost {
            c.collectionInfo = host.collectionInfo
            c.isTraversalGroup = true
            if let s = host.state {
                let vertical = host.vertical, count = host.itemCount
                c.scrollMirrored = s.isMirrored
                if host.userScrollEnabled {      // switched off, services can't move it either
                    c.scrollBy { dx, dy in s.scrollBy(vertical ? dy : dx); return true }
                    c.scrollToIndex { i in
                        guard i >= 0, i < count else { return false }
                        s.scrollToItem(i); return true
                    }
                }
                c.indexForKey = { [weak host] in host?.indexForKey($0) ?? -1 }
            }
            any = true
        }
        if case .text = kind, let t = text {
            outermost = modifier.elements.count
            c.set(SemanticsProperties.Text, [t.text])
            textNodeSemantics(c)
            any = true
        }
        for (k, e) in modifier.elements.enumerated().reversed() {
            switch e {
            case let .clickable(cb, enabled, label, role):
                outermost = k; merging = k
                c.onClick(label: label) { cb(); return true }
                if let role { c.role = role }
                // Google's tree assumes no role; VoiceOver's needs one.
                #if !(os(Android) || os(Linux))
                if role == nil, c.role == nil { c.role = .button }
                #endif
                if !enabled { c.disabled() }
                c.isMergingSemanticsOfDescendants = true
                any = true
            #if !(os(Android) || os(Linux))
            case .onTap(let l):
                outermost = k
                let r = elementRect(k)
                if c.onClick == nil { isTapOnly = true; c.onClick { l.fn(CGPoint(x: r.width / 2, y: r.height / 2)); return true } }
                any = true
            #endif
            case let .scroll(state, vertical):
                c.scrollMirrored = state.isMirrored
                c.isTraversalGroup = true
                c.scrollBy { dx, dy in state.scrollBy(vertical ? dy : dx); return true }
                any = true
            case .node:
                for m in (slots[k]?.custom?.flattened ?? []).reversed() {
                    if let s = m as? SemanticsModifierNode {
                        if s.isImportantForBounds { outermost = k }
                        if s.shouldClearDescendantSemantics { c = SemanticsConfiguration(); isTapOnly = false; c.isClearingSemantics = true; merging = nil }
                        if s.shouldMergeDescendantSemantics { c.isMergingSemanticsOfDescendants = true; if s.isImportantForBounds { merging = k } }
                        readingSemantics { s.applySemantics(c) }
                        any = true
                    }
                    if let f = m as? FocusTargetNode, f.canFocus {
                        c.focused = f.focusState.isFocused
                        c.requestFocus { f.requestFocus() }
                    }
                }
            default: break
            }
        }
        c.boundsElementIndex = merging ?? outermost
        if let p = parent, case .lazyColumn = p.kind, let info = p.lazyHost?.collectionItemInfo(for: self) {
            c.collectionItemInfo = info
            any = true
        }
        c.isTapTarget = isTapOnly && !c.isMergingSemanticsOfDescendants
        return any ? c : nil
    }

    /// Live bounds of this node's semantics in the view (follows placement-only moves).
    func semanticsRect(_ c: SemanticsPropertyReceiver) -> CGRect {
        guard let k = c.boundsElementIndex else { return frame }
        return elementRect(k)
    }

    /// The semantics nodes of this subtree: itself, or what its descendants have to say. With `mergingEnabled` a node
    /// that merges its descendants takes in what they say, and has as children only those that merge for themselves.
    func semanticsNodes(mergingEnabled: Bool = true) -> [SemanticsNode] {
        guard let own = ownSemantics() else {
            return drawOrder.flatMap { $0.semanticsNodes(mergingEnabled: mergingEnabled) }
        }
        return [semanticsNode(own, mergingEnabled: mergingEnabled)]
    }

    func semanticsNode(_ own: SemanticsConfiguration, mergingEnabled: Bool) -> SemanticsNode {
        let merges = mergingEnabled && own.isMergingSemanticsOfDescendants
        let config = merges ? own.copy() : own
        var children: [SemanticsNode] = []
        if merges {
            if !own.isClearingSemantics { mergeDescendants(into: config, &children) }
        } else if !(mergingEnabled && own.isClearingSemantics) {
            children = drawOrder.flatMap { $0.semanticsNodes(mergingEnabled: mergingEnabled) }
        }
        let node = SemanticsNode(config: config, bounds: semanticsRect(own), layoutNode: self, unmergedConfig: own, mergingEnabled: mergingEnabled)
        node.children = children
        for child in children { child.parent = node }
        return node
    }

    private func mergeDescendants(into config: SemanticsConfiguration, _ merging: inout [SemanticsNode]) {
        for child in drawOrder {
            guard let s = child.ownSemantics() else { child.mergeDescendants(into: config, &merging); continue }
            // (A tap gesture's element stays its own: VoiceOver could not reach its action otherwise.)
            if s.isMergingSemanticsOfDescendants || s.isTapTarget {
                merging.append(child.semanticsNode(s, mergingEnabled: true))
                continue
            }
            config.mergeChild(s)
            if !s.isClearingSemantics { child.mergeDescendants(into: config, &merging) }
        }
    }

    /// The layers' alphas of this node's own chain.
    func forEachSemanticsAlpha(_ body: (Float) -> Void) {
        if let p = isolationLayer?.resolvedProps() { body(Float(p.alpha)) }         // of `placeWithLayer`
        for (k, e) in modifier.elements.enumerated() {
            switch e {
            case .graphicsLayer(let g): body(Float(g.alpha))
            case .graphicsLayerBlock: if let a = slots[k]?.layer?.resolvedProps().alpha { body(Float(a)) }
            case .layout, .approachLayout, .node: if let a = placementLayer(at: k)?.resolvedProps().alpha { body(Float(a)) }
            default: break
            }
        }
    }
    /// Under alpha 0, its own or an ancestor's: services don't get it.
    var isTransparentSemantics: Bool {
        var p: LayoutNode? = self, hidden = false
        while let x = p, !hidden {
            x.forEachSemanticsAlpha { if $0 <= 0 { hidden = true } }
            p = x.parent
        }
        return hidden
    }
}

/// What lies between a node and the root, outermost first: clips, and layers that move, scale or turn their content.
/// Clips are in the coordinates inside the transforms before them.
enum SemanticsStep { case clip(CGRect), transform(CGAffineTransform) }

enum SemanticsGeometry {
    static func steps(_ n: LayoutNode, before limit: Int = .max) -> [SemanticsStep] {
        var out: [SemanticsStep] = []
        func layer(_ p: GraphicsLayerScope, _ r: CGRect) {
            if p.scaleX != 1 || p.scaleY != 1 || p.rotationZ != 0 || p.translationX != 0 || p.translationY != 0 {
                let x = r.minX + r.width * p.transformOrigin.pivotFractionX, y = r.minY + r.height * p.transformOrigin.pivotFractionY
                out.append(.transform(CGAffineTransform(translationX: -x, y: -y).concatenating(CGAffineTransform(scaleX: p.scaleX, y: p.scaleY))
                    .concatenating(CGAffineTransform(rotationAngle: p.rotationZ * .pi / 180)).concatenating(CGAffineTransform(translationX: x + p.translationX, y: y + p.translationY))))
            }
            if p.clip { out.append(.clip(r)) }
        }
        if let p = n.isolationLayer?.resolvedProps() { layer(p, n.frame) }
        for (k, e) in n.modifier.elements.enumerated() where k < limit {
            switch e {
            case .graphicsLayer(let p): layer(p, n.elementRect(k))
            case .graphicsLayerBlock: if let p = n.slots[k]?.layer?.resolvedProps() { layer(p, n.elementRect(k)) }
            case .layout, .approachLayout, .node: if let p = n.placementLayer(at: k)?.resolvedProps() { layer(p, n.elementRect(k + 1)) }
            case .scroll: out.append(.clip(n.elementRect(k)))
            default: break
            }
        }
        if limit == .max, case .lazyColumn = n.kind { out.append(.clip(n.contentRect)) }
        return out
    }
    /// The steps of the ancestors and of the node's own chain before `limit`.
    static func steps(to n: LayoutNode, before limit: Int) -> [SemanticsStep] {
        var out = steps(n, before: limit), p = n.isOverlay ? nil : n.parent
        while let x = p {
            out = steps(x) + out
            p = x.isOverlay ? nil : x.parent
        }
        return out
    }
    /// The part of the root that clips and scroll containers, its ancestors' and its own, leave to a node.
    static func clipInRoot(of n: LayoutNode) -> CGRect {
        var b = CGRect(x: -1e6, y: -1e6, width: 2e6, height: 2e6)
        for step in steps(to: n, before: n.modifier.elements.count).reversed() {
            switch step {
            case .clip(let c): b = b.intersection(c); if b.isNull { return .null }
            case .transform(let t): b = b.applying(t)
            }
        }
        return b
    }
    /// NodeCoordinator.touchBoundsInRoot: grown to the minimum, then clipped by ancestors, which leave small targets some room.
    static func touchBounds(_ r: CGRect, _ clips: [SemanticsStep], grow: Bool, minimum m: CGFloat) -> CGRect {
        var b = grow ? r.insetBy(dx: -max(0, (m - r.width) / 2), dy: -max(0, (m - r.height) / 2)) : r
        for step in clips.reversed() {
            guard case let .clip(c) = step else { if case let .transform(t) = step { b = b.applying(t) }; continue }
            guard grow else { b = b.intersection(c); if b.isNull || b.isEmpty { return .zero }; continue }
            func range(_ lo: CGFloat, _ hi: CGFloat, _ size: CGFloat) -> (CGFloat, CGFloat) {
                if hi < 0 || lo > size { return (0, min(size + m, max(size, m))) }
                let under = (m - (hi - lo)) / 2, start = under > 0 ? lo - under : max(lo, -m / 2)
                return (start, min(size + m, max(size, start + m)))
            }
            let x = range(b.minX - c.minX, b.maxX - c.minX, c.width), y = range(b.minY - c.minY, b.maxY - c.minY, c.height)
            b = b.intersection(CGRect(x: c.minX + x.0, y: c.minY + y.0, width: x.1 - x.0, height: y.1 - y.0))
            if b.isNull || b.isEmpty { return .zero }
        }
        return b
    }
}
#endif
