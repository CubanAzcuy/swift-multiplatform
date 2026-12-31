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

/// Geometry of a laid-out element (Compose's LayoutCoordinates).
///
/// Positions follow the `graphicsLayer`s above the element (translation, scale, rotation), as in Compose: those of its ancestors and
/// those before it in its own modifier chain. `size` is the laid-out size. Bounds are the box around the four mapped corners, cut to the
/// scrolling and clipping containers around the element; `clipBounds: false` leaves out the cut.
///
/// While the element is attached, positions are read from it as it is now; afterwards they are where it was last laid out.
public struct LayoutCoordinates: Equatable {
    /// Size of the element.
    public var size: CGSize { isLookahead ? rect(attachedNode).size : laidOutSize }
    private let laidOutSize: CGSize
    /// Where layout put the element in the root, without layers: for what is drawn or compared inside those same layers.
    package let layoutRect: CGRect
    private let parentOrigin: CGPoint
    /// Offset of the ComposeView in its window.
    public let rootOffsetInWindow: CGPoint
    #if os(Android) || os(Linux)
    package var parentSize = CGSize.zero
    #endif
    @WeakNode private(set) var node: LayoutNode?
    /// Layers of the node's own chain before this index move the element.
    private let element: Int
    /// The rectangle is the whole node's, not the one at `element`.
    private let wholeNode: Bool
    /// Where the lookahead pass put it (LookaheadLayoutCoordinates.swift).
    private(set) var isLookahead = false
    var lookahead: LayoutCoordinates { var c = self; c.isLookahead = true; return c }

    init(node: LayoutNode, element: Int, wholeNode: Bool = false, rect: CGRect, parentOrigin: CGPoint, rootOffsetInWindow: CGPoint) {
        self.node = node; self.element = element; self.wholeNode = wholeNode
        laidOutSize = rect.size; layoutRect = rect
        self.parentOrigin = parentOrigin; self.rootOffsetInWindow = rootOffsetInWindow
    }

    public static func == (a: LayoutCoordinates, b: LayoutCoordinates) -> Bool {
        #if os(Android) || os(Linux)
        if a.parentSize != b.parentSize { return false }
        #endif
        return a.node === b.node && a.element == b.element && a.wholeNode == b.wholeNode && a.isLookahead == b.isLookahead && a.layoutRect == b.layoutRect
            && a.parentOrigin == b.parentOrigin && a.rootOffsetInWindow == b.rootOffsetInWindow
    }

    /// `layoutRect` relative to the parent node's origin.
    package var layoutBoundsInParent: CGRect { layoutRect.offsetBy(dx: -parentOrigin.x, dy: -parentOrigin.y) }

    private var attachedNode: LayoutNode? { node.flatMap { $0.rootOwner == nil ? nil : $0 } }
    public var isAttached: Bool { attachedNode != nil }
    private func rect(_ n: LayoutNode?) -> CGRect {
        guard let n else { return layoutRect }
        if isLookahead { return n.lookaheadRect(wholeNode ? nil : element) }
        return wholeNode ? n.frame : n.elementRect(element)
    }

    /// Whose layers move it, up to which part of its chain: for a lookahead those of its scope.
    private var moving: (node: LayoutNode?, upTo: Int?) { moving(attachedNode) }
    /// `n` is `attachedNode`, which walks to the root: a caller that has it already passes it.
    private func moving(_ n: LayoutNode?) -> (node: LayoutNode?, upTo: Int?) {
        if isLookahead, let root = n?.lookaheadScopeNode { return (root, nil) }
        return (n, element)
    }
    /// Where a point of the root, as laid out, shows. The same point when no layer moves it.
    func shown(_ p: CGPoint) -> CGPoint { let m = moving; return m.node?.shownPoint(p, upTo: m.upTo) ?? p }
    /// The box around where a rectangle of the root, as laid out, shows.
    func shown(_ r: CGRect) -> CGRect { let m = moving; return m.node?.shownRect(r, upTo: m.upTo) ?? r }
    /// The point of the root, as laid out, that shows at `p`: `shown` backwards.
    func unshown(_ p: CGPoint) -> CGPoint { let m = moving; return m.node?.layoutPoint(p, upTo: m.upTo) ?? p }
    /// The box in root coordinates around a rectangle local to this element.
    func boxInRoot(local r: CGRect) -> CGRect {
        let o = rect(attachedNode).origin
        return shown(r.offsetBy(dx: o.x, dy: o.y))
    }

    /// What can be seen of the element, in the root. Zero when it is all cut away.
    public var boundsInRoot: CGRect { boundsInRoot(clipBounds: true) }
    public func boundsInRoot(clipBounds: Bool) -> CGRect {
        let n = attachedNode, r = rect(n), m = moving(n)
        return m.node?.shownRect(r, upTo: m.upTo, clipBounds: clipBounds) ?? r
    }
    public var positionInRoot: CGPoint { localToRoot(CGPoint.zero) }
    public var positionInWindow: CGPoint { localToWindow(.zero) }
    /// What can be seen of the element inside the ComposeView, in the window. Zero when there is nothing.
    public var boundsInWindow: CGRect { boundsInWindow(clipBounds: true) }
    public func boundsInWindow(clipBounds: Bool) -> CGRect {
        var r = boundsInRoot(clipBounds: clipBounds)
        if clipBounds, var top = attachedNode {
            while let p = top.parent { top = p }
            r = r.intersection(top.frame)
            if r.isNull || r.isEmpty { return .zero }
        }
        return r.applying(rootTransform).offsetBy(dx: rootOffsetInWindow.x, dy: rootOffsetInWindow.y)
    }
    private var rootTransform: CGAffineTransform { attachedNode?.rootOwner?.rootTransformInWindow ?? .identity }

    /// Where the parent's content starts, inside all its modifiers (Compose's `parentLayoutCoordinates`).
    private func insideParent(_ n: LayoutNode?) -> CGPoint {
        guard let q = n?.parent else { return parentOrigin }
        if isLookahead { return q.lookaheadRect(q.modifier.elements.count).origin }
        let o = q.chainOffsets.last ?? .zero
        return CGPoint(x: q.frame.minX + o.x, y: q.frame.minY + o.y)
    }
    /// Relative to the parent's content, inside its padding, offset and scroll, in the parent's own space: its layers and those above don't count.
    public var positionInParent: CGPoint {
        let n = attachedNode, p = insideParent(n)
        var q = rect(n).origin
        if !isLookahead { n?.forEachOwnLayer(upTo: element) { q = $0.transform(q) } }
        return CGPoint(x: q.x - p.x, y: q.y - p.y)
    }
    public var boundsInParent: CGRect {
        let n = attachedNode, p = insideParent(n)
        var r = rect(n)
        if !isLookahead, let n, n.ownLayersMove(upTo: element) {
            var corners = r.corners
            n.forEachOwnLayer(upTo: element) { layer in corners = corners.map(layer.transform) }
            r = CGRect(boxing: corners)
        }
        return r.offsetBy(dx: -p.x, dy: -p.y)
    }

    /// Converts a point local to this element into root coordinates.
    public func localToRoot(_ p: CGPoint) -> CGPoint {
        let n = attachedNode, o = rect(n).origin, q = CGPoint(x: p.x + o.x, y: p.y + o.y), m = moving(n)
        return m.node?.shownPoint(q, upTo: m.upTo) ?? q
    }
    /// Converts a root-coordinate point into this element's local coordinates.
    public func rootToLocal(_ p: CGPoint) -> CGPoint {
        let n = attachedNode, o = rect(n).origin, m = moving(n)
        let q = m.node?.layoutPoint(p, upTo: m.upTo) ?? p
        return CGPoint(x: q.x - o.x, y: q.y - o.y)
    }
    public func localToWindow(_ p: CGPoint) -> CGPoint {
        let q = localToRoot(p).applying(rootTransform)
        return CGPoint(x: q.x + rootOffsetInWindow.x, y: q.y + rootOffsetInWindow.y)
    }
    public func windowToLocal(_ p: CGPoint) -> CGPoint {
        rootToLocal(CGPoint(x: p.x - rootOffsetInWindow.x, y: p.y - rootOffsetInWindow.y).applying(rootTransform.inverted()))
    }
    /// Converts a point local to `source` into this element's local coordinates.
    public func localPositionOf(_ source: LayoutCoordinates, _ p: CGPoint) -> CGPoint { rootToLocal(source.localToRoot(p)) }
    /// The box around `source`, in this element's local coordinates. With `clipBounds` it is cut to the containers between the two.
    public func localBoundingBoxOf(_ source: LayoutCoordinates, clipBounds: Bool = true) -> CGRect {
        guard clipBounds, !isLookahead, !source.isLookahead, let to = attachedNode, let from = source.attachedNode else {
            return CGRect(boxing: CGRect(origin: .zero, size: source.size).corners.map { rootToLocal(source.localToRoot($0)) })
        }
        var own: [RenderNode] = [], theirs: [RenderNode] = []
        to.forEachLayer(upTo: element) { own.append($0) }
        from.forEachLayer(upTo: source.element) { theirs.append($0) }
        let ownIds = Set(own.map(ObjectIdentifier.init)), theirIds = Set(theirs.map(ObjectIdentifier.init))
        var corners = source.rect(from).corners
        for layer in theirs {
            if !ownIds.contains(ObjectIdentifier(layer)), !layer.cut(&corners) { return .zero }
            corners = corners.map(layer.transform)
        }
        for layer in own.reversed() {
            corners = corners.map(layer.untransform)
            if !theirIds.contains(ObjectIdentifier(layer)), !layer.cut(&corners) { return .zero }
        }
        let o = rect(to).origin
        return CGRect(boxing: corners).offsetBy(dx: -o.x, dy: -o.y)
    }
}

public extension LayoutCoordinates {
    /// Inside all modifiers of the parent: what this element was placed in. Nil at the root.
    var parentLayoutCoordinates: LayoutCoordinates? { attachedNode?.parent.map { $0.insideCoordinates } }
    /// The next one out: the modifier around this one, or what the parent gives its children.
    var parentCoordinates: LayoutCoordinates? {
        guard let n = attachedNode else { return nil }
        return element > 0 && !wholeNode ? n.chainCoordinates(element - 1) : parentLayoutCoordinates
    }
    /// The ComposeView's own, or those of the popup or dialog it is in.
    func findRootCoordinates() -> LayoutCoordinates {
        guard var n = attachedNode else { return self }
        while let p = n.parent { n = p }
        return n.coordinates(upTo: 0)
    }
    /// The lines this element has for `alignBy`. Nil when it doesn't give `line`.
    subscript(line: AlignmentLine) -> CGFloat? { attachedNode?.chainAlignmentLine(from: wholeNode ? 0 : element, line) }
    /// Turns `matrix`, column by column, into what takes a point of `source` to one of this element. In points.
    func transformFrom(_ source: LayoutCoordinates, _ matrix: inout CGAffineTransform) {
        let o = localPositionOf(source, .zero), x = localPositionOf(source, CGPoint(x: 1, y: 0)), y = localPositionOf(source, CGPoint(x: 0, y: 1))
        matrix = CGAffineTransform(a: x.x - o.x, b: x.y - o.y, c: y.x - o.x, d: y.y - o.y, tx: o.x, ty: o.y)
    }
    /// On the screen, which is more than the window where apps share it.
    func localToScreen(_ p: CGPoint) -> CGPoint {
        let q = localToWindow(p), o = attachedNode?.rootOwner?.windowOffsetOnScreen ?? .zero
        return CGPoint(x: q.x + o.x, y: q.y + o.y)
    }
    func screenToLocal(_ p: CGPoint) -> CGPoint {
        let o = attachedNode?.rootOwner?.windowOffsetOnScreen ?? .zero
        return windowToLocal(CGPoint(x: p.x - o.x, y: p.y - o.y))
    }
    var positionOnScreen: CGPoint { localToScreen(.zero) }
}

extension LayoutNode {
    func chainCoordinates(_ k: Int) -> LayoutCoordinates {
        LayoutCoordinates(node: self, element: k, rect: elementRect(k), parentOrigin: parent?.frame.origin ?? .zero, rootOffsetInWindow: rootOwner?.rootOffsetInWindow ?? .zero)
    }
    /// Inside all its modifiers.
    var insideCoordinates: LayoutCoordinates { chainCoordinates(modifier.elements.count) }
}

extension CGRect {
    var corners: [CGPoint] {
        [CGPoint(x: minX, y: minY), CGPoint(x: maxX, y: minY), CGPoint(x: minX, y: maxY), CGPoint(x: maxX, y: maxY)]
    }
    /// The smallest rectangle around the points.
    init(boxing points: [CGPoint]) {
        // A point of a layer scaled to nothing is infinitely far away: nothing of it is anywhere (Compose's empty bounds).
        if points.contains(where: { !$0.x.isFinite || !$0.y.isFinite }) { self = .zero; return }
        let xs = points.map(\.x), ys = points.map(\.y)
        self.init(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }
}

extension GraphicsLayerScope {
    /// Shows its content elsewhere than laid out.
    var moves: Bool { scaleX != 1 || scaleY != 1 || rotationZ != 0 || rotationX != 0 || rotationY != 0 || translationX != 0 || translationY != 0 }
    /// Differs in what decides where the content shows.
    func movesDifferently(from o: GraphicsLayerScope) -> Bool {
        scaleX != o.scaleX || scaleY != o.scaleY || rotationZ != o.rotationZ || rotationX != o.rotationX || rotationY != o.rotationY
            || translationX != o.translationX || translationY != o.translationY || transformOrigin != o.transformOrigin
            || cameraDistance != o.cameraDistance
    }
}

extension RenderNode {
    var clips: Bool { propsBlock == nil ? props.clip : resolvedProps().clip }
    /// Cuts what is inside to the layer, if it clips. False: nothing is left.
    func cut(_ corners: inout [CGPoint]) -> Bool {
        guard clips else { return true }
        let r = CGRect(boxing: corners).intersection(bounds)
        if r.isNull || r.isEmpty { return false }
        corners = r.corners
        return true
    }
    var moves: Bool { propsBlock == nil ? props.moves : resolvedProps().moves }
    /// A new size or place moves what is inside only when it is scaled or turned about a point of the layer.
    var movesWithBounds: Bool {
        propsBlock != nil || props.scaleX != 1 || props.scaleY != 1 || props.rotationZ != 0 || props.rotationX != 0 || props.rotationY != 0
    }
}

extension LayoutNode {
    /// The layers of this node's own chain that move its element `k` (nil: its content), innermost first.
    func forEachOwnLayer(upTo k: Int?, _ body: (RenderNode) -> Void) {
        for i in stride(from: min(k ?? slots.count, slots.count) - 1, through: 0, by: -1) {
            if let layer = slots[i]?.layer { body(layer) }
        }
        if let layer = isolationLayer { body(layer) }
        if let layer = placementGraphics?[-1]?.render { body(layer) }
    }

    /// The same for this node and all above it, up to the root or to the popup or dialog it is in (those are drawn on their own).
    func forEachLayer(upTo k: Int?, _ body: (RenderNode) -> Void) {
        var node: LayoutNode? = self, end = k
        while let n = node {
            n.forEachOwnLayer(upTo: end, body)
            if n.isOverlay { return }
            node = n.parent; end = nil
        }
    }

    func ownLayersMove(upTo k: Int?) -> Bool {
        var moves = false
        forEachOwnLayer(upTo: k) { if !moves { moves = $0.moves } }
        return moves
    }
    func layersMove(upTo k: Int?) -> Bool {
        var moves = false
        forEachLayer(upTo: k) { if !moves { moves = $0.moves } }
        return moves
    }

    /// Where a point of the root, as laid out, shows.
    func shownPoint(_ p: CGPoint, upTo k: Int? = nil) -> CGPoint {
        var q = p
        forEachLayer(upTo: k) { q = $0.transform(q) }
        return q
    }

    /// `shownPoint` backwards: through the layers from the outside in.
    func layoutPoint(_ p: CGPoint, upTo k: Int? = nil) -> CGPoint {
        guard layersMove(upTo: k) else { return p }
        var layers: [RenderNode] = []
        forEachLayer(upTo: k) { layers.append($0) }
        return layers.reversed().reduce(p) { $1.untransform($0) }
    }

    /// `rect` of this node as it shows on screen, moved and scaled by its own and its ancestors' layers. With `clipBounds` only
    /// what those leave visible, and zero if that is nothing.
    package func shownRect(_ rect: CGRect, upTo k: Int? = nil, clipBounds: Bool = false) -> CGRect {
        var acts = false
        forEachLayer(upTo: k) { if !acts { acts = $0.moves || (clipBounds && $0.clips) } }
        guard acts else { return rect }
        var corners = rect.corners, left = true
        forEachLayer(upTo: k) { layer in
            if clipBounds, left { left = layer.cut(&corners) }
            corners = corners.map(layer.transform)
        }
        return left ? CGRect(boxing: corners) : .zero
    }

    /// Coordinates of the whole node, moved by the layers before chain element `k` (nil: all of them).
    package func coordinates(upTo k: Int?) -> LayoutCoordinates {
        LayoutCoordinates(node: self, element: k ?? modifier.elements.count, wholeNode: true, rect: frame,
                          parentOrigin: parent?.frame.origin ?? .zero, rootOffsetInWindow: rootOwner?.rootOffsetInWindow ?? .zero)
    }
}

/// Tells global position callbacks and popups when a `graphicsLayer` moves them without their layout changing.
/// Does nothing on frames where no layer changed, and next to nothing when nothing asks for positions.
package final class PositionWatch: Linked {
    package let link = NodeLink()
    deinit { link.own = nil }
    private let observer: OwnerObserver
    private let requestFrame: () -> Void
    private var nodes: [ObjectIdentifier: LinkedNode] = [:]
    /// Popups and the place of what each hangs from, as last laid out.
    private var popups: [ObjectIdentifier: (node: LinkedNode, anchor: CGRect)] = [:]
    /// The elements with `onLayoutRectChanged` and `onVisibilityChanged`.
    let rects = RectWatch()
    var hasRects: Bool { !rects.isEmpty }
    func dispatchRects(_ root: LayoutNode, window: RectWindow) {
        guard !rects.isEmpty else { return }
        rects.dispatch(root, window: window) { shown($0, of: $1, upTo: $2) }
    }
    /// A layer moved since the last `report`.
    private(set) var changed = false

    init(_ observer: OwnerObserver, requestFrame: @escaping () -> Void) {
        self.observer = observer
        self.requestFrame = requestFrame
        link.own = self
    }

    func add(_ node: LayoutNode) { nodes[ObjectIdentifier(node)] = LinkedNode(node) }

    /// Someone asked where an element is: a moved host view matters.
    var hasListeners: Bool { !nodes.isEmpty || !rects.isEmpty }

    /// The host view moved, though nothing moved in it: every global position is told again (Compose's forced dispatch).
    func reportViewMoved(_ owner: LayoutOwner, _ queue: PostLayoutQueue) {
        for (id, weak) in nodes {
            guard let n = weak.value else { nodes[id] = nil; continue }
            if n.rootOwner === owner, n.isPlaced { n.reportPositionsAgain(queue) }
        }
    }

    func layerMoved() {
        guard !changed, !nodes.isEmpty || !popups.isEmpty || !rects.isEmpty else { return }
        changed = true
        requestFrame()
    }

    /// `rect` as it shows. States read by layer blocks on the way are watched.
    func shown(_ rect: CGRect, of node: LayoutNode, upTo k: Int?) -> CGRect {
        var watched = false
        node.forEachLayer(upTo: k) { if !watched { watched = $0.propsBlock != nil || $0.props.moves } }
        guard watched else { return rect }
        return observer.observe(self, action: { ($0 as? PositionWatch)?.layerMoved() }) { node.shownRect(rect, upTo: k) }
    }

    /// Where the popup `node` hangs: its parent's content, as it shows.
    func anchor(of node: LayoutNode) -> CGRect? {
        guard let p = node.parent else { return nil }
        let r = shown(p.contentRect, of: p, upTo: nil)
        popups[ObjectIdentifier(node)] = (LinkedNode(node), r)
        return r
    }

    /// After a layout: what is inside something that changed its size hears its position again (Compose's OnPositionedDispatcher
    /// dispatches the whole subtree).
    func reportResized(_ owner: LayoutOwner, _ queue: PostLayoutQueue) {
        if LayoutNode.resizedInThisPass {
            for (id, weak) in nodes {
                guard let n = weak.value else { nodes[id] = nil; continue }
                if n.rootOwner === owner, n.isPlaced, n.sitsInResized { n.reportPositionsAgain(queue) }
            }
            LayoutNode.resizedInThisPass = false
        }
        LayoutNode.layoutPass &+= 1
    }

    /// Queues the callbacks of what moved and lays out popups whose anchor did.
    func report(_ owner: LayoutOwner, _ queue: PostLayoutQueue) {
        changed = false
        for (id, weak) in nodes {
            guard let n = weak.value else { nodes[id] = nil; continue }
            if n.rootOwner === owner, n.isPlaced { n.reportMovedPositions(queue) }
        }
        for (id, popup) in popups {
            guard let n = popup.node.value, n.isOverlay, n.rootOwner === owner, let p = n.parent else { popups[id] = nil; continue }
            if shown(p.contentRect, of: p, upTo: nil) != popup.anchor { n.requestLayout() }
        }
    }
}

/// Layout callbacks are collected during placement and run after the layout pass, so they can write
/// state (which schedules the next frame) without re-entering layout.
final class PostLayoutQueue {
    private var pending: [(CGPoint) -> Void] = [], sizes: [() -> Void] = []
    /// Sizes are known before anything is placed.
    func addSize(_ f: @escaping () -> Void) { sizes.append(f) }
    func add(_ f: @escaping (CGPoint) -> Void) { pending.append(f) }
    var isEmpty: Bool { pending.isEmpty && sizes.isEmpty }
    func flush(rootOffsetInWindow: CGPoint) {
        let work = pending, first = sizes
        pending.removeAll(); sizes.removeAll()
        for f in first { f() }
        for f in work { f(rootOffsetInWindow) }
    }
}

/// Accessibility role of an interactive element (Compose's Role), read by the semantics tree.
public enum Role: Equatable {
    case button, checkbox, `switch`, radioButton, tab, image, dropdownList, valuePicker, carousel
}
#endif
