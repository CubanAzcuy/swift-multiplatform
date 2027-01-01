/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import simd
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public enum NodeKind: Equatable {
    case box(Alignment, propagateMin: Bool = false)
    case row(Arrangement, align: VAlign)
    case column(Arrangement, align: HAlign)
    case text
    case spacer
    case lazyColumn
    /// `Layout(measurePolicy)`: a custom measure policy.
    case layout(MeasurePolicyHolder)
    /// One content lambda of a multi-content `Layout`, or a SubcomposeLayout slot root: not measured
    /// itself, its children are measured and placed by the parent's policy.
    case layoutGroup
    /// `SubcomposeLayout`.
    case subcompose(SubcomposeHost)
}

struct TextPayload: Equatable {
    var text: AnnotatedString
    var style: TextStyle
    /// Resolved draw colour (style colour, else LocalContentColor).
    var color: Color
    /// Compose's ColorProducer: asked while drawing, and it wins over `color`.
    var colorProducer: ColorProducer? = nil
    var maxLines: Int = .max
    var minLines: Int = 1
    var softWrap: Bool = true
    var overflow: TextOverflow = .clip
    var autoSize: TextAutoSize? = nil
    /// Called with each new layout (identity is ignored for equality).
    var onTextLayout: ((TextLayoutResult) -> Void)? = nil
#if os(Android) || os(Linux)
    /// TextLayoutInput.fontScale.
    var fontScale: Float = 0
#endif

    var string: String { text.text }
    /// What to fill the letters with, asked for while drawing (TextAnnotatedStringNode.draw): the style's brush wins over
    /// the producer's colour, and that over the style's.
    func drawColor() -> Color {
        guard style.brush == nil, let c = colorProducer?(), c.isSpecified else { return color }
        return c
    }

    static func == (a: TextPayload, b: TextPayload) -> Bool {
        a.text == b.text && a.style == b.style && a.color == b.color && closuresEqual(in: HeldColor(producer: a.colorProducer), HeldColor(producer: b.colorProducer)) && a.maxLines == b.maxLines
            && a.minLines == b.minLines && a.softWrap == b.softWrap && a.overflow == b.overflow && a.autoSize == b.autoSize && a.sameScale(b)
    }
    private struct HeldColor { let producer: ColorProducer? }
    private func sameScale(_ o: TextPayload) -> Bool {
#if os(Android) || os(Linux)
        fontScale == o.fontScale
#else
        true
#endif
    }
    func layoutEquals(_ o: TextPayload?) -> Bool {
        guard let o else { return false }
#if os(Android) || os(Linux)
        if fontScale != o.fontScale { return false }
#endif
        return text == o.text && style.layoutEquals(o.style) && maxLines == o.maxLines && minLines == o.minLines
            && softWrap == o.softWrap && overflow == o.overflow && autoSize == o.autoSize
    }
    func input(_ c: Constraints, _ dir: LayoutDirection) -> TextLayoutInput {
        var i = TextLayoutInput(text: text, style: style, maxLines: maxLines, minLines: minLines, softWrap: softWrap,
                                overflow: overflow, constraints: c, layoutDirection: dir)
#if os(Android) || os(Linux)
        i.fontScale = fontScale
#endif
        return i
    }
}

package protocol LayoutOwner: AnyObject {
    func onLayoutRequested()
    func onDrawRequested()
    /// A relayout boundary (fixed constraints) needs measuring without its ancestors.
    func onRelayoutBoundaryRequested(_ node: LayoutNode)
    func onSemanticsChanged()
    func measureAndLayout()
    var positionWatch: PositionWatch { get }
    var modifierLocalManager: ModifierLocalManager { get }
    /// Taken out of the tree, for good or on the way to another place in it.
    func onNodesRemoved(_ nodes: [LayoutNode])
    var rootOffsetInWindow: CGPoint { get }
    /// How a scaled or turned host view shows the content in the window: the linear part, about the root's corner.
    var rootTransformInWindow: CGAffineTransform { get }
    var windowOffsetOnScreen: CGPoint { get }
    /// Frame clock driving layout animations (animateBounds, approachLayout).
    var frameClock: FrameClock? { get }
    var dragAndDropManager: DragAndDropManager? { get }
}

struct MeasureContext {
    let atlas: GlyphAtlas
    let scale: CGFloat
    let observer: OwnerObserver
    var postLayout: PostLayoutQueue? = nil
    /// Lookahead pass (LookaheadScope): approach modifiers are transparent; sizes and positions are
    /// recorded as the targets the following (approach) pass animates toward.
    var lookahead = false
    /// Only asked how big something would like to be (no limit given): what scrolls doesn't stop the app for that.
    var sizing = false
}

/// Persistent state for one modifier chain position (Compose keeps a Modifier.Node per element).
package final class ChainSlot {
    /// graphicsLayer, or the clip layer of a scroll container
    var layer: RenderNode? { didSet { LayoutNode.treeVersion &+= 1 } }
    var inner: RenderNode? { didSet { LayoutNode.treeVersion &+= 1 } }          // scroll content layer (moves with the scroll offset)
    var cache: DrawCacheState?
    package var custom: ModifierNode?
    /// What `custom` or `cache` last had: an element that is equal to it updates nothing (Compose's NodeChain).
    var element: Modifier.Element?
    /// `layer` comes from `placeWithLayer` in this element's placement block: it holds what the element wraps.
    var placed = false
    /// The zIndex this element's placement block gave.
    var zIndex: CGFloat = 0
}

/// UI node driven by the composer through `LayoutNodeApplier`.
///
/// Three independent invalidations, as in Compose:
///  - `requestLayout`: re-measure/re-place (cached per node by constraints);
///  - `invalidateDrawContent`: re-record the layer that holds this node's drawing;
///  - `requestDraw`: just produce a new frame (layer transforms/alpha changed).
/// Ownership: parent -> children strong, child -> parent weak.
public final class LayoutNode: Linked {
    package let link = NodeLink()
    public private(set) var kind: NodeKind
    @WeakNode private var above: LayoutNode?
    public internal(set) var parent: LayoutNode? {
        get { above }
        set { above = newValue; LayoutNode.treeVersion &+= 1 }
    }
    public private(set) var children: [LayoutNode] = []
    weak var owner: LayoutOwner? { didSet { LayoutNode.treeVersion &+= 1 } }

    /// Counts the changes of parents, owners and layers. `rootOwner`, `depth` and `containingLayer` hold as long as it is the same, so that they don't climb the
    /// tree each time (Compose's nodes are told theirs when they are attached).
    @exclusivity(unchecked) nonisolated(unsafe) fileprivate static var treeVersion = 0
    @exclusivity(unchecked) private var knownIn = -1, knownDepth = 0
    private var knownRoot: ObjectIdentifier?
    /// Not counted: a layer that goes changes `treeVersion`.
    @exclusivity(unchecked) private var knownLayer: Unmanaged<RenderNode>?, knownLayerIn = -1
    /// The owner says when it goes (`ownerGone`).
    private unowned(unsafe) var knownOwner: LayoutOwner?
    static func ownerGone() { treeVersion &+= 1 }
    deinit {
        assert(Thread.isMainThread, "an element went off the main thread")
        link.own = nil; LayoutNode.treeVersion &+= 1
    }

    package private(set) var modifier = Modifier.empty
    package var slots: [ChainSlot?] = []
    private(set) var text: TextPayload? {
        get { textBox?.payload }
        set { textBox = newValue.map(TextBox.init) }
    }
    /// The payload is large: drawing reads it where it is, without a copy, which only a `let` allows.
    private final class TextBox { let payload: TextPayload; init(_ p: TextPayload) { payload = p } }
    private var textBox: TextBox?
    /// TextSubstitutionValue: text shown in the place of the node's own while `showing`.
    private(set) var textSubstitution: (text: AnnotatedString, showing: Bool)?
    /// Lines from the last measure (word wrap + maxLines).
    private(set) var textLayout: TextLayoutResult?
    /// A plain text's last layout.
    private var paragraphCache: ParagraphLayoutCache?
    var lazyHost: LazyListHost?
    /// Of a lazy layout: a list around it that prepares the item this is in has it prepare its own (Compose's traversablePrefetchState).
    var prefetchState: LazyLayoutPrefetchState?
    /// Layer wrapping this whole node (root, lazy list, lazy items): isolates its recording.
    package var isolationLayer: RenderNode? { didSet { LayoutNode.treeVersion &+= 1 } }
    /// The layers of `placeWithLayer(GraphicsLayer)`, by the chain element whose block placed with one; -1: this node, by its parent.
    private(set) var placementGraphics: [Int: GraphicsLayer]?
    /// The layer whose transform and clip a press on this node goes through.
    package var transformLayer: RenderNode? { isolationLayer ?? placementGraphics?[-1]?.render }

    // `@exclusivity(unchecked)` on what is plain numbers: read and written many times for every element in every pass.
    @exclusivity(unchecked) package private(set) var frame: CGRect = .zero
    @exclusivity(unchecked) private(set) var measured: CGSize = .zero
    /// What the outermost part that measures came to, before it was held to its constraints (Compose's `measuredSize`).
    @exclusivity(unchecked) private(set) var measuredRaw: CGSize = .zero
    @exclusivity(unchecked) var lastConstraints: Constraints?
    @exclusivity(unchecked) private(set) var needsMeasure = true
    /// Counts this node's measures; a child that hears two different constraints in one of them can't be measured again on its own.
    @exclusivity(unchecked) private var measureRun: UInt32 = 0, askedInRun: UInt32 = .max, measuredTwice = false
    nonisolated(unsafe) static var policyRuns: UInt = 0
    @exclusivity(unchecked) private var measuredByPolicyRun: UInt = 0
    /// False when the measure policy that runs has measured this node before. Asked in an `assert` only.
    func firstMeasure(in run: UInt) -> Bool {
        guard run != 0 else { return true }
        guard measuredByPolicyRun != run else { return false }
        measuredByPolicyRun = run
        return true
    }
    /// A parent used its intrinsic sizes or alignment lines (Compose's intrinsicsUsageByParent and AlignmentLines.queried).
    @exclusivity(unchecked) var askedForMore = false
    @exclusivity(unchecked) var chainSizes: [CGSize] = []
    /// The lazy layout this holds an item of.
    weak var lazyItemOf: LazyListHost?
    /// The layout this node was made for: a list's row, or the root of a slot. It is composed before that layout takes it in.
    @WeakNode var madeFor: LayoutNode?
    @exclusivity(unchecked) var childOffsets: [CGPoint] = []     // from measure (content offset per chain level)
    var chainLines: [Int: [AlignmentLine: CGFloat]]?    // lines that `layout { }` modifiers give, by chain level
    var chainOffsets: [CGPoint] = []     // from place (accumulated, includes offset{} and scroll)
    @exclusivity(unchecked) var blockOffsets: [CGPoint] = []
    @exclusivity(unchecked) var lastOuterKey = 0
    @exclusivity(unchecked) private var lastMovedKey: UInt64 = 1
    @exclusivity(unchecked) var lastInnerKey = 0
    /// Last value reported to onSizeChanged / onGloballyPositioned, per chain index.
    var reportedRects: [Int: CGRect] = [:]
    /// Where the last global position report showed it, per chain index; only where layers make that differ from `reportedRects`.
    private var reportedShown: [Int: CGRect] = [:]
    /// The owner's watch, once this node has a global position callback.
    private weak var positionWatch: PositionWatch?
    /// Concentric shapes this node has drawn, per chain index (Concentric.swift).
    package var concentricUses: [Int: ConcentricUse] = [:]

    var measuredSize: CGSize { measured }

    /// Layout direction from LocalLayoutDirection at the node's call site.
    @exclusivity(unchecked) package private(set) var layoutDirection: LayoutDirection = .ltr
    /// Composition locals at the node's call site (CompositionLocalConsumerModifierNode).
    var compositionLocals: LocalMap = [:]
    /// Dialogs and popups: composed in place, laid out and drawn by the owner above everything else.
    var overlay: OverlaySpec?
    var isOverlay: Bool { overlay != nil }
    /// zIndex given by the parent's `place(zIndex:)`.
    @exclusivity(unchecked) var placementZIndex: CGFloat = 0
    /// What its own modifiers gave in their placement blocks, together. Compose's LayoutNode adds up its coordinators' zIndex the same way.
    @exclusivity(unchecked) var chainZIndex: CGFloat = 0
    private func setChainZIndex(_ z: CGFloat, at k: Int) {
        guard z != 0 || chainZIndex != 0, k < slots.count, let slot = slots[k], slot.zIndex != z else { return }
        slot.zIndex = z
        sumChainZIndex()
    }
    private func sumChainZIndex() {
        var sum: CGFloat = 0
        for s in slots { if let s { sum += s.zIndex } }
        guard sum != chainZIndex else { return }
        chainZIndex = sum
        invalidateDrawOrder()
    }
    /// Its zIndex changed. A slot's contents are ordered among the other slots', by the layout around the slots.
    private func invalidateDrawOrder() {
        var next = parent
        while let p = next {
            p.invalidateDrawContent()
            guard case .layoutGroup = p.kind else { return }
            next = p.parent
        }
    }
    /// Its place in the order its parent's block placed the children in; 0: placed by a container of our own, in order.
    @exclusivity(unchecked) var placeOrder = 0
    /// Where it was placed under `withMotionFrameOfReferencePlacement`.
    @exclusivity(unchecked) var motionOffset: CGPoint?
    /// Result of a `.layout` policy (placement block, alignment lines).
    var layoutResult: MeasureResult?
    /// Context of the last measure (precompose premeasure).
    var lastMeasureContext: MeasureContext?
    /// Bounds animations (`animateBounds`), per chain index.
    var boundsAnimations: [Int: BoundsAnimation] = [:]

    // Lookahead (LookaheadScope). Positions are relative to the scope root's origin.
    /// This node is a LookaheadScope root: it runs a lookahead pass over its subtree before measuring, unless it is inside another.
    var isLookaheadRoot = false
    /// Nil outside a scope: a node there holds nothing of the lookahead.
    private(set) var look: LookaheadPassDelegate?
    var lookaheadScopeNode: LayoutNode? { look?.scope }
    /// The subtree has an approach modifier (animateBounds / approachLayout): its lookahead and approach results differ.
    var approachInSubtree: Bool { look?.approachInSubtree ?? false }
    /// Lookahead size / position (relative to the scope root). In a scope where nothing approaches, where the node is.
    public var lookaheadSize: CGSize? { look.flatMap { l in l.top.map { $0.approachInSubtree ? l.size : measured } ?? nil } }
    public var lookaheadPosition: CGPoint? {
        guard let l = look, let root = l.scope else { return nil }
        return l.top?.approachInSubtree == true ? l.position : CGPoint(x: frame.minX - root.frame.minX, y: frame.minY - root.frame.minY)
    }
    var lookaheadElements: [Int: CGRect] { look?.elements ?? [:] }
    var lookaheadOffsets: [CGPoint] { look?.offsets ?? [] }
    var lookaheadSizes: [CGSize] { look?.sizes ?? [] }
    var isLookingAhead: Bool { look?.isLookingAhead ?? false }
    private func lookaheadState() -> LookaheadPassDelegate {
        if let l = look { return l }
        let l = LookaheadPassDelegate(self)
        look = l
        return l
    }
    /// Element `k` where the lookahead pass put it, in the coordinates of `root`, which is this node's scope root or one inside it.
    func lookaheadElement(_ k: Int, in root: LayoutNode?) -> CGRect? {
        guard let r = look?.elements[k] else { return nil }
        guard let at = root?.look?.position else { return r }
        return r.offsetBy(dx: -at.x, dy: -at.y)
    }

    /// Puts the other pass's results in the node's fields, and these aside (Compose's two pass delegates).
    private func swapPass() {
        guard let l = look else { return }
        swap(&measured, &l.parked.measured); swap(&measuredRaw, &l.parked.measuredRaw); swap(&frame, &l.parked.frame)
        swap(&lastConstraints, &l.parked.lastConstraints)
        swap(&needsMeasure, &l.parked.needsMeasure); swap(&needsPlacement, &l.parked.needsPlacement)
        swap(&chainSizes, &l.parked.chainSizes); swap(&childOffsets, &l.parked.childOffsets)
        swap(&blockOffsets, &l.parked.blockOffsets); swap(&chainOffsets, &l.parked.chainOffsets)
        swap(&chainLines, &l.parked.chainLines); swap(&layoutResult, &l.parked.layoutResult); swap(&textLayout, &l.parked.textLayout)
        swap(&placeLater, &l.parked.placeLater); swap(&unplacedMask, &l.parked.unplacedMask); swap(&offsetsToAsk, &l.parked.offsetsToAsk)
        swap(&lastMeasureContext, &l.parked.lastMeasureContext)
        l.swapped.toggle()
    }

    /// Shared transitions: drawn normally, hidden (the other element of a sharedElement pair is shown), or
    /// in the SharedTransitionLayout overlay.
    package var sharedRender: SharedRender = .normal
    /// Set on a SharedTransitionLayout root: records the overlay after its children.
    weak var sharedOverlayScope: SharedTransitionScope?
    /// Children that take part in layout (overlays are laid out by the owner).
    var layoutChildren: [LayoutNode] {
        let list = hasOverlayChild ? children.filter { !$0.isOverlay } : children
        return hasVirtualChild ? list.flatMap { $0.isVirtualScope ? $0.layoutChildren : [$0] } : list
    }
    /// A `LookaheadScope` (Compose's virtual node): the layout around it has its children as its own.
    var isVirtualScope = false { didSet { if isVirtualScope { parent?.hasVirtualChild = true } } }
    private var hasVirtualChild = false
    /// A virtual node is where the content of the layout around it is.
    private func frameVirtualScope() {
        var around = parent
        while let p = around, case .layoutGroup = p.kind { around = p.parent }
        if let r = around?.contentRect, r != frame { placeAsGroup(r) }
    }
    private func shiftVirtualScope(_ dx: CGFloat, _ dy: CGFloat) {
        frame.origin.x += dx; frame.origin.y += dy
        if hasVirtualChild { for c in children where c.isVirtualScope { c.shiftVirtualScope(dx, dy) } }
    }
    /// Set when a child becomes a Popup/Dialog (cleared lazily: filtering is still correct).
    var hasOverlayChild = false
    /// False while the parent's `Layout` doesn't place this node: it isn't drawn, touched or read out (as in Compose).
    @exclusivity(unchecked) private(set) var isPlaced = true
    /// The composition key of its group, the same after a restart.
    var compositeKeyHash = 0
    /// Set by `place`, so a parent sees which children its placement block placed.
    @exclusivity(unchecked) private var placeMark = false
    /// Modifier elements (one bit each) whose `layout { }` didn't place what they wrap.
    @exclusivity(unchecked) private var unplacedMask: UInt64 = 0, drawnUnplacedMask: UInt64 = 0
    /// Elements after this one, and the content, are not on screen.
    var unplacedAt: Int? { unplacedMask == 0 ? nil : unplacedMask.trailingZeroBitCount }
    /// Set by a real (non-cached) measure; cleared by `place`.
    @exclusivity(unchecked) var needsPlacement = true
    // Rulers (RulerSource.swift): what the layout and its modifiers provide; `windowRulers`: the root's.
    var rulerSources: [Int: RulerSource]?, windowRulers: RulerSource?
    /// A placement block here asks where it is: it runs whenever that changes.
    @exclusivity(unchecked) var placesByPosition = false
    /// Placement blocks of modifiers. They run after measuring, for alignment lines, and again when this is placed, as Compose's do:
    /// what a sibling placed before wrote in `onPlaced` is known then.
    private var placeLater: [Int: MeasureResult]?
    /// Which of those haven't run since they were measured (bit k): their offsets are still the results' own.
    @exclusivity(unchecked) private var offsetsToAsk: UInt64 = 0
    @exclusivity(unchecked) private var canShift = true, hasSlots = false
    /// A child uses `alignBy` (Row baseline alignment): computed per pass only then.
    var hasAlignByChild: Bool { layoutChildren.contains { $0.modifier.alignByLine != nil } }

    func setLayoutDirection(_ d: LayoutDirection) {
        guard d != layoutDirection else { return }
        layoutDirection = d
        if hasSlots { for m in allModifierNodes { m.onLayoutDirectionChange() } }
        requestLayout()
        invalidateAllDrawing()          // onDensityOrLayoutDirectionChanged: what draws may go by it with the same size
    }

    /// Every custom modifier node in chain order, delegates included.
    package var allModifierNodes: [ModifierNode] {
        var out: [ModifierNode] = []
        for s in slots { s?.custom?.appendFlattened(to: &out) }
        return out
    }

    /// Innermost node carrying modifier node T under `p0` (root coordinates), with its owner.
    func innermostNode<T: ModifierNode>(_ t: T.Type, at p0: CGPoint, where fits: (T) -> Bool = { _ in true }) -> (T, LayoutNode)? {
        if transformLayer?.props.clip == true, !frame.contains(p0) { return nil }
        let p = transformLayer.map { $0.untransform(p0) } ?? p0
        let inner = mapThroughLayers(p, upTo: modifier.elements.count)
        if !clippedOut(p) { for ch in drawOrder.reversed() { if let r = ch.innermostNode(t, at: inner, where: fits) { return r } } }
        let elems = modifier.elements
        for k in elems.indices.reversed() {
            if case .node = elems[k], let n = slots[k]?.custom?.firstNode(T.self), fits(n),
               elementRect(k).contains(mapThroughLayers(p, upTo: k)) { return (n, self) }
        }
        return nil
    }

    /// A clip of the chain doesn't show `p`: what is inside isn't found there.
    private func clippedOut(_ p: CGPoint) -> Bool {
        if !hasSlots { return false }
        for k in modifier.elements.indices where modifier.elements[k].isLayer {
            if k < slots.count, let l = slots[k]?.layer, !l.takes(l.untransform(mapThroughLayers(p, upTo: k))) { return true }
        }
        return false
    }

    /// Every node carrying modifier node T in the tree.
    func allNodes<T: ModifierNode>(_ t: T.Type, into out: inout [T]) {
        for k in slots.indices { if let n = slots[k]?.custom?.firstNode(T.self) { out.append(n) } }
        for c in children { c.allNodes(t, into: &out) }
    }

    /// Parent data seen by the parent layout: ParentDataModifierNodes folded from inner to outer.
    var parentDataValue: Any? {
        // Innermost first, as Compose; no allocation when there are no custom nodes (the common case).
        var data: Any? = nil
        for s in slots.reversed() {
            guard let c = s?.custom, c.kinds.contains(.parentData) else { continue }
            if c is DelegatingNode {
                for m in c.flattened.reversed() { if let p = m as? ParentDataModifierNode { data = p.modifyParentData(data) } }
            } else if let p = c as? ParentDataModifierNode {
                data = p.modifyParentData(data)
            }
        }
        return data
    }

    var coordinates: LayoutCoordinates { coordinates(upTo: nil) }

    /// Set by the view that records, from its `showLayoutBounds`.
    nonisolated(unsafe) static var showsBounds = false

    /// Where `m` sits in the chain (0 when it isn't a modifier of this node's own).
    /// In the tree below `root`, and every parent on the way placed it.
    func isInPlace(below root: LayoutNode) -> Bool {
        var n = self
        while n.isPlaced { guard let p = n.parent else { return n === root }; n = p }
        return false
    }

    package func chainIndex(of m: ModifierNode) -> Int {
        slots.firstIndex { s in s?.custom.map { $0 === m || $0 is DelegatingNode && $0.anyFlattened { $0 === m } } ?? false } ?? 0
    }

    package var rootOwner: LayoutOwner? {
        lookUp()
        if let o = knownOwner { return o }
        if let joining = LayoutNode.joining, joining.top == knownRoot { return joining.owner }
        guard let leaving = LayoutNode.leaving, isAttached(to: leaving.node), leaving.node.parent == nil else { return nil }
        return leaving.owner
    }
    /// How many nodes are above it.
    var depth: Int { lookUp(); return knownDepth }
    /// `root` is the top of the tree it is in: `isAttached(to:)` without climbing.
    func isIn(treeOf root: LayoutNode) -> Bool { lookUp(); return knownRoot == ObjectIdentifier(root) }

    private func lookUp() {
        let version = LayoutNode.treeVersion
        if knownIn == version { return }
        var x = self, steps = 0
        while let p = x.parent {
            x = p; steps += 1
            if x.knownIn == version { knownDepth = x.knownDepth + steps; knownOwner = x.knownOwner; knownRoot = x.knownRoot; knownIn = version; return }
        }
        knownDepth = steps; knownOwner = x.owner; knownRoot = ObjectIdentifier(x); knownIn = version
    }

    /// Set while a modifier hears `onAttach` in a list's row or a slot, which is composed and only then taken in: in Compose it is in the tree already.
    private static var joining: (top: ObjectIdentifier, owner: LayoutOwner)?
    /// Runs `attach` with the owner the node will have.
    func reachingOwner(_ attach: () -> Void) {
        guard rootOwner == nil, let owner = ownerToBe, let top = knownRoot else { return attach() }
        LayoutNode.joining = (top, owner)
        defer { LayoutNode.joining = nil }
        attach()
    }
    private var ownerToBe: LayoutOwner? {
        var x = self
        while let p = x.parent { x = p }
        return x.owner ?? x.madeFor?.rootOwner ?? x.madeFor?.ownerToBe
    }

    /// Set while a removed subtree hears `onDetach`: its nodes can still reach the owner, as in Compose.
    private static var leaving: (node: LayoutNode, owner: LayoutOwner?)?
    private var modifiersDetached = false

    /// Compose's `Modifier.Node.onDetach` for everything in a subtree that left the tree.
    func detachModifiers(from owner: LayoutOwner?) {
        LayoutNode.leaving = (self, owner)
        defer { LayoutNode.leaving = nil }
        let flings = assumeMainActor { !ScrollChain.running.isEmpty }
        func visit(_ n: LayoutNode) {
            // Movable content may already live elsewhere while the list it left still names it.
            for c in n.children where c.parent === n { visit(c) }
            guard !n.modifiersDetached else { return }
            n.modifiersDetached = true
            if flings { assumeMainActor { ScrollChain.left(n) } }
            for s in n.slots.reversed() { if let m = s?.custom, m.isAttached { m.detach() } }
            for case .sharedBounds(let spec) in n.modifier.elements { spec.state.scope.left(n, spec.state.entry) }
        }
        visit(self)
    }

    /// The row or slot this is the root of was put aside to be used again: its modifiers are reset and let go of what they hold (LayoutNode.onDeactivate).
    /// `resetModifierNodes` attaches them again.
    func deactivateModifiers(from owner: LayoutOwner?) {
        func reset(_ n: LayoutNode) {
            for c in n.children where c.parent === n { reset(c) }
            for s in n.slots.reversed() { if let m = s?.custom, m.isAttached { m.reset() } }
        }
        reset(self)
        detachModifiers(from: owner)
    }

    /// Movable content that comes back later than it left.
    private func reattachModifiers() {
        if modifiersDetached {
            modifiersDetached = false
            for s in slots { if let m = s?.custom, !m.isAttached { m.attach(to: self) } }
        }
        for c in children { c.reattachModifiers() }
    }

    /// Marks semantics dirty without walking to the root (the owner checks the flag each frame and
    /// rebuilds only while assistive tech is running).
    func invalidateSemantics() {
        LayoutNode.semanticsInvalidated = true
        LayoutNode.semanticsChanges &+= 1
    }
    /// How often semantics changed, for those that have to know since when they last looked.
    static var semanticsChanges: Int32 = 0
    func readingSemantics(_ block: () -> Void) {
        if let o = lastMeasureContext?.observer { o.semantics(self, block) } else { block() }
    }
    static var semanticsInvalidated = true
    /// Set while a list asks for a layout only because it scrolls: its size, and so the size of the content, stays.
    nonisolated(unsafe) static var onlyScrolls = false
    /// Stable number for accessibility services (Compose's LayoutNode.semanticsId).
    var semanticsId: Int32 {
        if ownSemanticsId == 0 { LayoutNode.lastSemanticsId += 1; ownSemanticsId = LayoutNode.lastSemanticsId }
        return ownSemanticsId
    }
    private var ownSemanticsId: Int32 = 0
    private static var lastSemanticsId: Int32 = 0

    /// Placement layer from `placeWithLayer`: drawn through this node's isolation layer.
    func setPlacementLayer(_ block: ((inout GraphicsLayerScope) -> Void)?) {
        guard let block else {
            if placedWithLayer { isolationLayer?.propsBlock = nil; isolationLayer?.props = GraphicsLayerScope() }
            return
        }
        if isolationLayer == nil {
            isolationLayer = RenderNode(role: .isolation, node: self)
            containingLayer?.markDirty()
        }
        placedWithLayer = true
        isolationLayer?.propsBlock = LambdaBox(block)
        requestDraw()
    }
    @exclusivity(unchecked) private var placedWithLayer = false
    func setPlacementGraphics(_ layer: GraphicsLayer?, at k: Int = -1) {
        guard placementGraphics?[k] !== layer else { return }
        if let layer { placementGraphics = placementGraphics ?? [:]; placementGraphics![k] = layer }
        else { placementGraphics?[k] = nil; if placementGraphics?.isEmpty == true { placementGraphics = nil } }
        containingLayer?.markDirty()
        invalidateAllDrawing()
        requestDraw()
    }
    /// What `draw` records goes into `layer`, which is then drawn where it was (`rect`, in the recorder's points).
    private func record(through layer: GraphicsLayer, _ r: Recorder, _ rect: CGRect, _ draw: () -> Void) {
        let scope = DrawScope(recorder: r, origin: rect.origin, size: rect.size)
        if layer.recordNow(scope, draw) { layer.draw(into: scope) }
    }
    /// The layout passes, and the one this last changed its size in or last told of its position.
    static var layoutPass: UInt32 = 1, resizedInThisPass = false
    #if os(Android) || os(Linux)
    /// A node moved since the last frame: Compose votes for the high frame rate then (NodeCoordinator.placeSelf).
    static var movedSinceFrame = false
    #endif
    @exclusivity(unchecked) private var resizedInPass: UInt32 = 0, toldInPass: UInt32 = 0

    /// Whether something above changed its size in this pass, and this one hasn't told of its position since.
    var sitsInResized: Bool {
        guard toldInPass != LayoutNode.layoutPass else { return false }
        var n = parent
        while let x = n { if x.resizedInPass == LayoutNode.layoutPass { return true }; n = x.parent }
        return false
    }
    private func setPlacementLayer(_ block: ((inout GraphicsLayerScope) -> Void)?, at k: Int) {
        guard k < slots.count, let slot = slots[k] else { return }
        if let block {
            if slot.layer == nil {
                slot.layer = RenderNode(role: .element(k), node: self)
                slot.placed = true
                invalidateAllDrawing()
            }
            slot.layer?.propsBlock = LambdaBox(block)
            requestDraw()
        } else if slot.placed {
            slot.layer = nil
            slot.placed = false
            invalidateAllDrawing()
        }
    }
    func placementLayer(at k: Int) -> RenderNode? { slots[k].flatMap { $0.placed ? $0.layer : nil } }

    /// The layer around what `m` wraps: its own element's in the chain before it, or the node's for the outermost.
    private func layer(around m: ModifierNode) -> (Int, RenderNode)? {
        let k = chainIndex(of: m)
        if k == 0 { return placedWithLayer ? isolationLayer.map { (-1, $0) } : nil }
        return placementLayer(at: k - 1).map { (k - 1, $0) }
    }
    func invalidateLayer(of m: ModifierNode) {
        guard let (_, l) = layer(around: m) else { return }
        l.markDirty()
        requestDraw()
    }
    func updateLayerBlock(_ block: ((inout GraphicsLayerScope) -> Void)?, of m: ModifierNode) {
        guard m.isAttached, let (k, _) = layer(around: m) else { return }
        if k < 0 { setPlacementLayer(block) } else { setPlacementLayer(block, at: k) }
    }

    /// Frames a group node (multi-content Layout, subcompose slot) without measuring it.
    func placeAsGroup(_ rect: CGRect) {
        measured = rect.size
        measuredRaw = rect.size
        frame = rect
        lastConstraints = Constraints.fixed(width: rect.width, height: rect.height)
        needsMeasure = false
        if chainSizes.count != modifier.elements.count + 1 { chainSizes = Array(repeating: rect.size, count: modifier.elements.count + 1) }
        if chainOffsets.count != modifier.elements.count + 1 { chainOffsets = Array(repeating: .zero, count: modifier.elements.count + 1) }
        guard look?.swapped != true else { return }
        updateLayerBounds()
        checkRecordingKeys()
    }

    /// All of its zIndex: the modifiers', what they gave in their placement and the parent's.
    var zIndex: CGFloat {
        let own = modifier.zIndex + placementZIndex + chainZIndex
        #if os(Android) || os(Linux)
        // In Compose a slot's contents are siblings of the other slots', so their zIndex orders them across slots.
        if case .layoutGroup = kind { return own + (children.lazy.filter { !$0.isOverlay }.map(\.zIndex).max() ?? 0) }
        #endif
        return own
    }
    /// Children in draw order: zIndex ascending, then as they were placed (Compose's ZComparator), then as composed.
    package var drawOrder: [LayoutNode] {
        guard unplacedMask == 0 else { return [] }
        var list = layoutChildren
        if list.contains(where: { !$0.isPlaced }) { list = list.filter(\.isPlaced) }
        var plain = true, last = 0
        for n in list {
            if n.zIndex != 0 || n.placeOrder < last { plain = false; break }
            last = n.placeOrder
        }
        if plain { return list }
        return list.enumerated()
            .sorted { ($0.element.zIndex, $0.element.placeOrder, $0.offset) < ($1.element.zIndex, $1.element.placeOrder, $1.offset) }
            .map(\.element)
    }

    /// Nodes that read composition locals measure and draw again when those change (Compose's `compositionLocalMap` setter).
    func setLocals(_ new: LocalMap) {
        let old = compositionLocals
        if isSameLocalMap(old, new) { return }
        compositionLocals = new
        if hasSlots, !old.isEmpty, slots.contains(where: { $0?.custom != nil || $0?.cache != nil }), LocalDensity.value(in: old) != LocalDensity.value(in: new) {
            for m in allModifierNodes { m.onDensityChange() }
            requestLayout()
            invalidateAllDrawing()
        }
        if hasSlots, !old.isEmpty, slots.contains(where: { $0?.custom != nil }), LocalViewConfiguration.value(in: old) != LocalViewConfiguration.value(in: new) {
            for case let m as PointerInputModifierNode in allModifierNodes { m.onViewConfigurationChange() }
        }
        guard hasSlots, slots.contains(where: { $0?.custom?.kinds.contains(.locals) == true }),
              old.count != new.count || old.contains(where: { k, v in new[k].map { !areEqual(v, $0) } ?? true }) else { return }
        requestLayout()
        invalidateAllDrawing()
    }

    /// Lazy item reuse: tells every custom modifier node in this subtree it is being reset.
    func resetModifierNodes() {
        ownSemanticsId = 0      // a reused row is a new row to accessibility services (Compose's onReuse)
        askedForMore = false; measuredTwice = false
        reportedRects.removeAll(); reportedShown.removeAll()      // the new item hears where it is, also at the same place
        needsPlacement = true
        modifiersDetached = false
        for s in slots {
            guard let n = s?.custom else { continue }
            if n.isAttached { n.reset(); n.detach() }       // not put aside before: its tasks and registrations belong to the item before
            n.attach(to: self)
        }
        // Shared bounds are told of again when they are measured (Compose's onReuse asks for that of every node).
        if modifier.elements.contains(where: { if case .sharedBounds = $0 { true } else { false } }) { requestLayout() }
        for c in children { c.resetModifierNodes() }
    }

    init(kind: NodeKind) { self.kind = kind; link.own = self; updateCanShift() }

    // MARK: Layers

    /// Compose's `clipScrollableContainer` leaves 30 dp beside the scrolling direction for shadows. Only on a TV, where the focused row
    /// grows beyond its list; elsewhere the edge is UIScrollView's.
    static func scrollClipReach(vertical: Bool) -> CGSize {
        #if os(tvOS)
        return vertical ? CGSize(width: 40, height: 0) : CGSize(width: 0, height: 60)
        #else
        return .zero
        #endif
    }

    package func isolate(clip: Bool = false, scrollVertical: Bool? = nil) {
        if isolationLayer == nil { isolationLayer = RenderNode(role: .isolation, node: self) }
        isolationLayer?.props.clip = clip
        isolationLayer?.props.scrollClipVertical = scrollVertical
    }

    /// This node's layers, outermost first.
    package var layers: [RenderNode] {
        var out: [RenderNode] = []
        if let iso = isolationLayer { out.append(iso) }
        if hasSlots { for s in slots {
            if let l = s?.layer { out.append(l) }
            if let l = s?.inner { out.append(l) }
        } }
        return out
    }

    /// Another number when `layers` is another list, with no list made.
    private var layerSignature: UInt {
        var h = Self.signature(0, isolationLayer)
        if hasSlots { for s in slots { h = Self.signature(Self.signature(h, s?.layer), s?.inner) } }
        return h
    }
    private static func signature(_ h: UInt, _ l: RenderNode?) -> UInt {
        guard let l else { return h }
        return h &* 0x100_0193 &+ UInt(bitPattern: Unmanaged.passUnretained(l).toOpaque())
    }

    /// Layer holding this node's children and text.
    var innermostLayer: RenderNode? {
        if hasSlots { for s in slots.reversed() { if let s, let l = s.inner ?? s.layer { return l } } }
        return isolationLayer
    }

    /// Layer holding this node's drawing that comes before its own first layer.
    package var containingLayer: RenderNode? {
        let version = LayoutNode.treeVersion
        if knownLayerIn != version {
            knownLayer = parent.flatMap { p in (p.innermostLayer ?? p.containingLayer).map(Unmanaged.passUnretained) }
            knownLayerIn = version
        }
        return knownLayer?.takeUnretainedValue()
    }

    /// Does anything get drawn into the containing layer (vs. only into this node's own layers)?
    var hasPreLayerDrawing: Bool {
        if isolationLayer != nil { return false }
        for e in modifier.elements {
            if e.isLayer { return false }
            if e.isDraw { return true }
            if case .node = e { return true }
        }
        return true   // no layer at all: everything, including content, is in the containing layer
    }

    package func invalidateDrawContent() {
        (innermostLayer ?? containingLayer)?.markDirty()
    }

    /// What a modifier draws belongs to the layer around it: one that stands before a clip or a graphicsLayer isn't in the innermost one.
    func invalidateDraw(of m: ModifierNode) {
        invalidateDrawContent()
        guard let inner = innermostLayer, let k = slots.firstIndex(where: { $0?.custom?.anyFlattened { $0 === m } == true ?? false }) else { return }
        let around = slots[..<k].last { $0?.layer != nil }??.layer ?? containingLayer
        if around !== inner { around?.markDirty() }
    }

    // MARK: Property updates (run from the change list during apply)

    func setKind(_ k: NodeKind) {
        guard k != kind else { return }
        kind = k
        updateCanShift()
        requestLayout()
        invalidateDrawContent()
    }

    /// How often the chain's closures were replaced. Their boxes keep their identity, so the modifiers compare equal while
    /// a closure may have captured new values: measure or draw again, as Compose does for a new lambda.
    private var layoutLambdas = 0, drawLambdas = 0, layerLambdas = 0
    private var sizeLambdas = 0

    package func setModifier(_ m: Modifier) {
        // A new onSizeChanged (one that captured other values) is told the size, also the one the last was told (OnSizeChangedNode).
        var sizes = 0
        if m.hasPlacementCallbacks { for e in m.elements { if case .onSizeChanged(let l) = e { sizes &+= l.generation } } }
        if sizes != sizeLambdas {
            sizeLambdas = sizes
            var told = false
            for (k, e) in m.elements.enumerated() { if case .onSizeChanged = e, reportedRects.removeValue(forKey: k) != nil { told = true } }
            if told { requestLayout() }
        }
        var layout = 0, draw = 0, layer = 0
        if m.hasLambdas {
            for e in m.elements {
                switch e {
                case .layout(let l): layout &+= l.generation
                case .offsetBlock(let l), .absoluteOffsetBlock(let l): layout &+= l.generation
                case .drawBehind(let l): draw &+= l.generation
                case .drawWithContent(let l): draw &+= l.generation
                case .drawWithCache(let l): draw &+= l.generation
                case .graphicsLayerBlock(let l): layer &+= l.generation
                default: break
                }
            }
        }
        let newLayout = layout != layoutLambdas, newDraw = draw != drawLambdas, newLayer = layer != layerLambdas
        layoutLambdas = layout; drawLambdas = draw; layerLambdas = layer
        guard m != modifier else {
            if newDraw {
                for s in slots { s?.cache?.valid = false }
                invalidateAllDrawing()
            }
            if newLayout { requestLayout() } else if newDraw || newLayer { requestDraw() }
            if newLayer { rootOwner?.positionWatch.layerMoved() }
            return
        }
        let old = modifier
        modifier = m
        concentricUses.removeAll()      // recorded again below
        let layersBefore = layerSignature
        diffSlots(old: old.elements, new: m.elements, newDraw: newDraw)
        let layersChanged = layerSignature != layersBefore
        let countChanged = old.elements.count != m.elements.count
        if countChanged {   // what is kept by place in the chain moves with its element
            boundsAnimations = remapped(boundsAnimations, old.elements, m.elements)
            reportedRects = remapped(reportedRects, old.elements, m.elements)
            reportedShown = remapped(reportedShown, old.elements, m.elements)
        }
        // New or removed layers get their bounds in `place`, which is skipped for unmoved nodes.
        // Compose invalidates by what the changed node does (autoInvalidateNodeSelf).
        var layoutChanged = countChanged || layersChanged, recordingChanged = newDraw || countChanged || layersChanged
        // A changed node that gives parent data says nothing in the signature: ask for it, as Compose's autoInvalidate.
        var dataNodeChanged = false
        // What the parent reads can only differ where an element that gives it changed: the rest needn't be hashed.
        var dataChanged = countChanged
        if !countChanged {
            for k in m.elements.indices {
                let e = (old.elements[k], m.elements[k])
                if e.0 == e.1 { continue }
                var custom: ModifierNode?, isKept = false
                if case .node = e.1 {
                    custom = k < slots.count ? slots[k]?.custom : nil
                    if case .node = e.0 { isKept = custom != nil && e.0.sameKind(e.1) }
                }
                if !layoutChanged, e.0.affectsLayout || e.1.affectsLayout { layoutChanged = isKept ? custom!.updateMeasures : true }
                if !recordingChanged, !e.0.keepsRecording || !e.1.keepsRecording { recordingChanged = isKept ? custom!.kinds.contains(.draw) : true }
                if !dataChanged, !e.0.keepsParentData(e.1) { dataChanged = true }
                if !dataNodeChanged, parent != nil, let custom, custom.shouldAutoInvalidate {
                    dataNodeChanged = custom.anyFlattened { $0 is ParentDataModifierNode }
                }
            }
        }
        if recordingChanged {
            containingLayer?.markDirty()
            markLayersDirty()
        }
        // A layer that came or went moves what is inside, also what no layout places again.
        if newLayer || layersChanged { rootOwner?.positionWatch.layerMoved() }
        // A new color keeps the sizes: no layout follows that would compute them again, and without them everything in
        // the chain would draw over the node's whole frame.
        if layoutChanged { chainLines = nil }
        if layoutChanged { chainSizes.removeAll(keepingCapacity: true); requestLayout() } else if newLayout { requestLayout() } else { requestDraw() }
        // Parent data (weight, align, layoutId, alignBy, zIndex, custom) is read by the parent's measure.
        if dataNodeChanged || layoutChanged && dataChanged && parent != nil && old.parentDataSignature != m.parentDataSignature { parent?.requestLayout() }
        if (dataNodeChanged || layoutChanged && dataChanged), old.zIndex != m.zIndex { invalidateDrawOrder() }
        invalidateSemantics()
    }

    private func remapped<V>(_ d: [Int: V], _ old: [Modifier.Element], _ new: [Modifier.Element]) -> [Int: V] {
        if d.isEmpty { return d }
        var out: [Int: V] = [:]
        let by = new.count - old.count
        for (k, v) in d where k < old.count {
            if k < new.count, old[k].sameKind(new[k]) || new[k] == old[k] { out[k] = v }
            else if k + by >= 0, k + by < new.count, new[k + by] == old[k] { out[k + by] = v }
        }
        return out
    }

    /// Compose's node-chain diff: same element kind at the same position keeps its node.
    func diffSlots(old: [Modifier.Element], new: [Modifier.Element], newDraw: Bool) {
        // Nothing kept and nothing to keep: colours, sizes, padding.
        if !hasSlots, !new.contains(where: \.needsState) {
            if slots.count != new.count { slots = Array(repeating: nil, count: new.count) }
            updateCanShift()
            return
        }
        // As Compose's NodeChain.updateFrom: while every place keeps its kind, each node is updated where it is, and no lists are made.
        if keepsPlaces(old, new) {
            for (k, e) in new.enumerated() { if let s = slots[k] { updateSlot(s, e, newDraw: newDraw) } }
            if chainZIndex != 0 { sumChainZIndex() }
            attachNewSlots(new)
            return
        }
        // Compose's chain diff: match unchanged kinds from the head, then from the tail, so inserting a
        // modifier at the front or back keeps the stateful nodes on the other side.
        var reuse: [Int: ChainSlot] = [:]
        var head = 0
        while head < new.count, head < old.count, head < slots.count, old[head].sameKind(new[head]) || (!old[head].needsState && !new[head].needsState) {
            if let sl = slots[head] { reuse[head] = sl }
            head += 1
        }
        var oi = min(old.count, slots.count) - 1, ni = new.count - 1
        while oi >= head, ni >= head, old[oi].sameKind(new[ni]) || (!old[oi].needsState && !new[ni].needsState) {
            if let sl = slots[oi] { reuse[ni] = sl }
            oi -= 1; ni -= 1
        }
        // What lies between two changes keeps its node too: the longest run of same kinds in both (Compose's MyersDiff).
        if oi >= head, ni >= head {
            let a = (head...oi).filter { old[$0].needsState }, b = (head...ni).filter { new[$0].needsState }
            var best = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
            for i in a.indices.reversed() { for j in b.indices.reversed() {
                best[i][j] = old[a[i]].sameKind(new[b[j]]) ? best[i + 1][j + 1] + 1 : max(best[i + 1][j], best[i][j + 1])
            } }
            var i = 0, j = 0
            while i < a.count, j < b.count {
                if old[a[i]].sameKind(new[b[j]]), best[i][j] == best[i + 1][j + 1] + 1 { if let sl = slots[a[i]] { reuse[b[j]] = sl }; i += 1; j += 1 }
                else if best[i + 1][j] >= best[i][j + 1] { i += 1 } else { j += 1 }
            }
        }
        var newSlots: [ChainSlot?] = [], layersMoved = false
        for (k, e) in new.enumerated() {
            guard e.needsState else { newSlots.append(nil); continue }
            let slot: ChainSlot
            if let existing = reuse[k] {
                slot = existing
            } else {
                slot = ChainSlot()
                if e.isLayer { layersMoved = true }
                switch e {
                case .graphicsLayer, .graphicsLayerBlock:
                    slot.layer = RenderNode(role: .element(k), node: self)
                case .scroll(_, let vertical):
                    slot.layer = RenderNode(role: .element(k), node: self)
                    slot.inner = RenderNode(role: .scrollContent(k), node: self)
                    slot.layer?.props.clip = true
                    if case .scroll(_, let vertical) = e { slot.layer?.props.scrollClipVertical = vertical }
                    slot.layer?.props.clipReach = Self.scrollClipReach(vertical: vertical)
                case .drawWithCache:
                    slot.cache = DrawCacheState()
                case .node(let el):
                    slot.custom = el.create()      // attached below, when what it replaces is gone
                default: break
                }
            }
            updateSlot(slot, e, newDraw: newDraw)
            newSlots.append(slot)
        }
        for (k, sl) in newSlots.enumerated() {
            guard let sl else { continue }
            if let l = sl.layer, case .element(let old) = l.role, old != k { l.role = .element(k) }
            if let l = sl.inner, case .scrollContent(let old) = l.role, old != k { l.role = .scrollContent(k) }
        }
        let kept = Set(newSlots.compactMap { $0.map(ObjectIdentifier.init) })
        for s in slots.reversed() {                // tail first, and before the new ones attach (Compose's NodeChain)
            guard let s, !kept.contains(ObjectIdentifier(s)) else { continue }
            if let c = s.custom, c.isAttached { c.detach() }
            if s.layer != nil { layersMoved = true }
        }
        slots = newSlots
        if chainZIndex != 0 { sumChainZIndex() }
        hasSlots = newSlots.contains { $0 != nil }
        if layersMoved { LayoutNode.treeVersion &+= 1 }
        attachNewSlots(new)
    }

    /// Nothing comes, goes or moves: each place has a node before and after of the same kind, or none.
    private func keepsPlaces(_ old: [Modifier.Element], _ new: [Modifier.Element]) -> Bool {
        guard old.count == new.count, slots.count == new.count else { return false }
        for k in new.indices {
            let needs = new[k].needsState
            guard needs == (slots[k] != nil), old[k].sameKind(new[k]) || (!needs && !old[k].needsState) else { return false }
        }
        return true
    }

    /// What the element at a slot's place says now goes into what the slot holds.
    private func updateSlot(_ slot: ChainSlot, _ e: Modifier.Element, newDraw: Bool) {
        switch e {
        case .graphicsLayer(let p):
            slot.layer?.props = p
            slot.layer?.propsBlock = nil
        case .graphicsLayerBlock(let block):
            slot.layer?.propsBlock = block
        case .scroll(let state, _):
            state.node = self
        case .drawWithCache:
            if newDraw || slot.element != e { slot.cache?.valid = false; slot.element = e }
        case .node(let el):
            if let n = slot.custom, let was = slot.element, was != e { el.update(n); slot.element = e }
        default: break
        }
    }

    private func attachNewSlots(_ new: [Modifier.Element]) {
        for (k, s) in slots.enumerated() {
            guard let s, s.element == nil, let n = s.custom, case .node(let el) = new[k] else { continue }
            n.attach(to: self)
            s.element = new[k]
            el.update(n)
        }
        updateCanShift()
    }

    func setText(_ t: TextPayload) {
#if os(Android) || os(Linux)
        var t = t
        t.fontScale = TextLayouter.shared.override(LocalDensity.value(in: compositionLocals))
#endif
        guard t != text else {
            if t.onTextLayout != nil || textBox?.payload.onTextLayout != nil { text = t }     // equal but for who hears of the layout
            return
        }
        // Other text takes the substitution of the old one with it.
        if text?.text != t.text { textSubstitution = nil }
        let layoutChanged = !t.layoutEquals(text)
        let contentChanged = text.map { $0.text.text != t.text.text } ?? true
        text = t
        paragraphCache?.markDirty()
        invalidateDrawContent()
        if contentChanged { invalidateSemantics() }   // the text is the node's accessibility label
        if layoutChanged { requestLayout() }
    }

    /// What is laid out and drawn: the text, or what stands in its place.
    var shownText: TextPayload? {
        guard var t = text, let s = textSubstitution, s.showing else { return text }
        t.text = s.text
        return t
    }

    /// TextAnnotatedStringNode.applySemantics: what a text answers besides being read.
    func textNodeSemantics(_ c: SemanticsPropertyReceiver) {
        c.getTextLayoutResult { [link] results in
            guard let node = link.node, let layout = node.textLayout, let t = node.shownText else { return false }
            // With the colour it is drawn with now.
            var input = layout.layoutInput
            input.style.foreground = TextForegroundStyle(color: input.style.color, brush: input.style.brush, alpha: input.style.alpha)
                .merge(TextForegroundStyle(color: t.drawColor()))
            results.append(layout.copy(layoutInput: input))
            return true
        }
        if let s = textSubstitution { c.textSubstitution = s.text; c.isShowingTextSubstitution = s.showing }
        c.setTextSubstitution { [link] new in link.node.map { $0.substituteText((new, $0.textSubstitution?.showing ?? false)) }; return true }
        c.showTextSubstitution { [link] show in
            guard let node = link.node, let s = node.textSubstitution else { return false }
            node.substituteText((s.text, show)); return true
        }
        c.clearTextSubstitution { [link] in link.node?.substituteText(nil); return true }
    }

    private func substituteText(_ s: (text: AnnotatedString, showing: Bool)?) {
        textSubstitution = s
        paragraphCache?.markDirty()
        invalidateSemantics()
        requestLayout()
        invalidateDrawContent()
    }

    // MARK: Tree edits (applier)

    func insertChild(_ c: LayoutNode, at i: Int) {
        c.parent = self
        if !c.isPlaced { c.isPlaced = true; c.needsPlacement = true }   // left out by the parent before, not by this one
        if c.isOverlay { hasOverlayChild = true }
        if c.isVirtualScope { hasVirtualChild = true }
        children.insert(c, at: i); layoutTreeVersion &+= 1
        if c.modifiersDetached { c.reattachModifiers() }
        RootWait.admit()
        childrenChanged()
    }

    func removeChildren(at i: Int, count: Int) {
        guard count > 0 else { return }
        let removed = children[i..<(i + count)]
        children.removeSubrange(i..<(i + count)); layoutTreeVersion &+= 1
        // A node moved within this parent (movable content) is still a child: keep its parent link.
        var gone: [LayoutNode] = []
        for c in removed where c.parent === self && !children.contains(where: { $0 === c }) { c.parent = nil; gone.append(c) }
        if let owner = rootOwner { owner.onNodesRemoved(gone) } else { for c in gone { c.detachModifiers(from: nil) } }
        childrenChanged()
    }

    /// Children on their way to another composition: out of this list, without hearing that they left.
    func unlinkChildren(at i: Int, count: Int) {
        let removed = children[i..<(i + count)]
        children.removeSubrange(i..<(i + count)); layoutTreeVersion &+= 1
        for c in removed where c.parent === self && !children.contains(where: { $0 === c }) { c.parent = nil }
        childrenChanged()
    }

    func moveChildren(from: Int, to: Int, count: Int) {
        let chunk = Array(children[from..<(from + count)])
        children.removeSubrange(from..<(from + count))
        children.insert(contentsOf: chunk, at: to <= from ? to : to - count); layoutTreeVersion &+= 1
        childrenChanged()
    }

    /// Lazy lists place subcomposed item roots directly (they are not part of the parent's slot table).
    func setLazyChildren(_ nodes: [LayoutNode]) {
        if nodes.count == children.count, zip(nodes, children).allSatisfy({ $0 === $1 }) { return }
        for c in children where c.parent === self { c.parent = nil }
        for n in nodes {
            n.parent = self
            if !n.isPlaced { n.isPlaced = true; n.needsPlacement = true }
            if n.modifiersDetached { n.reattachModifiers() }
        }
        children = nodes; layoutTreeVersion &+= 1
        RootWait.admit()
        invalidateDrawContent()
    }

    func childrenChanged() {
        requestLayout()
        invalidateDrawContent()
        invalidateSemantics()   // inserted/removed content must enter/leave the accessibility tree
    }

    public func requestLayout() { requestLayout(approachOnly: false) }

    /// Compose's `forceRemeasure`: measures and places now, for what reads the result on its next line. While a layout runs it
    /// can only be asked for again.
    public func forceRemeasure() {
        requestLayout()
        rootOwner?.measureAndLayout()
    }

    /// `approachOnly`: an approach animation frame; the lookahead targets are unchanged, so the scope's
    /// lookahead pass is skipped.
    func requestLayout(approachOnly: Bool) {
        var n: LayoutNode? = self
        while let x = n {
            let wasDirty = x.needsMeasure
            if let l = x.look {
                // `approachOnly` is for the approach pass's results, which are parked while the lookahead runs.
                if !approachOnly { x.needsMeasure = true; l.dirty = true; l.parked.needsMeasure = true }
                else if l.swapped { l.parked.needsMeasure = true } else { x.needsMeasure = true }
            } else {
                x.needsMeasure = true
            }
            guard let p = x.parent else { x.owner?.onLayoutRequested(); return }
            // Relayout boundary (Compose): measured with fixed constraints, so its size can't change and
            // its ancestors needn't measure again. The owner measures and places it on its own.
            // Not inside a LookaheadScope: the scope root must run its lookahead pass first.
            // Any other node is tried on its own too, and its parent only asked if its size changed (Compose's
            // MeasureAndLayoutDelegate), unless the parent used more of it than its size.
            if x.frame != .zero, x.overlay == nil, x.lookaheadScopeNode == nil, x.isRelayoutBoundary(parent: p) || (!approachOnly && x.standsAlone(in: p)) {
                if !wasDirty || x === self { x.rootOwner?.onRelayoutBoundaryRequested(x) }
                return
            }
            n = p
        }
    }

    /// Compose's requestRelayout: places what is inside again, with the sizes it has. Where that could change what the parent does
    /// (its alignment lines, a lookahead), all of it is measured.
    func requestPlacement() {
        guard !needsMeasure else { return requestLayout() }
        guard frame != .zero, overlay == nil, look == nil, let p = parent, isRelayoutBoundary(parent: p) || standsAlone(in: p),
              let owner = rootOwner else { return requestLayout() }
        if needsPlacement { return }
        needsPlacement = true
        owner.onRelayoutBoundaryRequested(self)
    }

    /// Fixed incoming constraints and no parent data the parent reads (weight, alignBy): changes inside
    /// can't change this node's size.
    var isRelayoutBoundary: Bool {
        guard let p = parent else { return false }
        return isRelayoutBoundary(parent: p)
    }

    func isRelayoutBoundary(parent p: LayoutNode) -> Bool {
        guard let c = lastConstraints, c.minW == c.maxW, c.minH == c.maxH else { return false }
        if case .layoutGroup = kind { return false }
        if case .layoutGroup = p.kind { return false }
        return modifier.parentDataSignature == 0
    }

    /// The parent measured it once, placed it, and asked for nothing but its size: no intrinsics, no alignment lines. Its parent data may be
    /// anything: when that changes, `setModifier` asks the parent.
    private func standsAlone(in p: LayoutNode) -> Bool {
        guard !askedForMore, !measuredTwice, isPlaced, lastConstraints != nil, rootOwner != nil else { return false }
        // What a slot or a content lambda holds is the child of the layout around it, as far as Compose is concerned.
        switch kind { case .layoutGroup: return false; default: break }
        switch p.kind { case .lazyColumn, .subcompose: return false; default: return true }
    }

    /// Re-measures a relayout boundary at its last constraints and places it where it was. True if its size changed, so that its parent
    /// has to be measured too.
    func remeasureAsBoundary(_ ctx: MeasureContext) -> Bool { var asked: LayoutNode?; return remeasureAsBoundary(ctx, &asked) }
    /// `asked`: the parent asked last. As long as it waits to be measured, its other children needn't ask it again.
    private func remeasureAsBoundary(_ ctx: MeasureContext, _ asked: inout LayoutNode?) -> Bool {
        guard needsMeasure, let c = lastConstraints else {
            if needsPlacement, isPlaced, lastConstraints != nil { place(at: frame.origin, ctx) }
            return false
        }
        let old = frame.size, oldRaw = measuredRaw
        if measure(c, ctx) != old || measuredRaw != oldRaw, let p = parent, !isRelayoutBoundary(parent: p) {
            if asked !== p || !p.needsMeasure || p.look != nil { p.requestLayout(); asked = p }
            return true
        }
        if isPlaced, parent?.isPlaced != false { place(at: frame.origin, ctx) }
        return false
    }

    /// Measures what asked for it, shallowest first, and the parents of what changed its size. `pending` hands over the requests.
    static func remeasureBoundaries(under root: LayoutNode, _ ctx: MeasureContext, pending: () -> [LayoutNode], root pass: () -> Void) {
        var list = pending()
        for _ in 0..<64 {
            pass()
            var grew = false, asked: LayoutNode?
            // In order as they come more often than not: things of one kind, side by side.
            let depths = list.map(\.depth)
            if zip(depths, depths.dropFirst()).contains(where: { $0 > $1 }) { list = zip(list, depths).sorted { $0.1 < $1.1 }.map(\.0) }
            for b in list {
                if b.isIn(treeOf: root) || b.isAttached(to: root) { if b.remeasureAsBoundary(ctx, &asked) { grew = true } }
                else { b.markParentsDirty() }      // measured when it is back
            }
            guard grew else { return }
            list = pending()
        }
    }

    /// The nodes above are measured in any case (this one waits to be, and they don't know).
    func markParentsDirty() {
        guard needsMeasure else { return }
        var n = parent
        while let x = n { x.needsMeasure = true; n = x.parent }
    }

    func requestDraw() {
        var n: LayoutNode? = self
        while let x = n {
            if x.parent == nil { x.owner?.onDrawRequested() }
            n = x.parent
        }
    }

    // MARK: Measure (modifier chain outer -> inner, then content)

    @discardableResult
    /// `count` zeros in the memory the array has: a modifier that changes every frame (a bar's height) would make new arrays each time.
    private static func clear(_ a: inout [CGSize], _ count: Int, _ zero: CGSize) {
        for k in a.indices.prefix(count) { a[k] = zero }
        while a.count > count { a.removeLast() }
        while a.count < count { a.append(zero) }
    }
    private static func clear(_ a: inout [CGPoint], _ count: Int, _ zero: CGPoint) {
        for k in a.indices.prefix(count) { a[k] = zero }
        while a.count > count { a.removeLast() }
        while a.count < count { a.append(zero) }
    }

    func measure(_ c: Constraints, _ ctx: MeasureContext) -> CGSize {
        if var p = parent {
            // A group isn't measured itself: the runs that count are those of the layout around it.
            while case .layoutGroup = p.kind, let around = p.parent { p = around }
            if askedInRun == p.measureRun, lastConstraints != c { measuredTwice = true }
            askedInRun = p.measureRun
        }
        if !ctx.lookahead, look?.dirty ?? true || look?.constraints != c {
            if let v = outermostVirtualScope { runLookahead(c, ctx, in: v) }
            else if isLookaheadRoot, lookaheadScopeNode.map({ $0 === self }) ?? true { runLookahead(c, ctx) }
        }
        if !needsMeasure, let last = lastConstraints, last == c { return measured }
        let n = modifier.elements.count
        if chainSizes.count != n + 1 {
            LayoutNode.clear(&chainSizes, n + 1, .zero)
            LayoutNode.clear(&childOffsets, n, .zero)
            LayoutNode.clear(&blockOffsets, n, .zero)
        }
        lastMeasureContext = ctx
        measureRun &+= 1
        if placeLater != nil { placeLater!.removeAll(keepingCapacity: true) }
        offsetsToAsk = 0
        measured = ctx.observer.layout(self) { measureChain(0, c, ctx) }
        lastConstraints = c
        needsMeasure = false
        needsPlacement = true
        if ctx.lookahead, let l = look {
            l.measuredInPass = true
            if l.twoPass { return measured }
        }
        if let queue = ctx.postLayout { reportSizes(queue) }       // placed or not, as Compose
        if modifier.kinds.contains(.node) {
            // Each hears the size at its place in the chain, when that changes and once when it is new.
            for k in slots.indices {
                guard k < chainSizes.count, let custom = slots[k]?.custom, !custom.kinds.isDisjoint(with: [.measuredSize, .draw]) else { continue }
                for m in custom.flattened where m.remeasuredSize != chainSizes[k] {
                    m.remeasuredSize = chainSizes[k]
                    (m as? MeasuredSizeAwareModifierNode)?.onRemeasured(chainSizes[k])
                    (m as? DrawModifierNode)?.onMeasureResultChanged()
                }
            }
        }
        return measured
    }

    /// Compose's lookahead pass: measures and places the scope's subtree with approach modifiers
    /// transparent and records each node's target size and position (relative to this root). Each node that can be asked something
    /// else by the approach pass keeps the results of the two apart, so what didn't ask for layout isn't measured again.
    /// The children of a `LookaheadScope`, whose node is virtual, each run their own when the layout around measures them (Compose's
    /// `isOutMostLookaheadRoot`); it places them in the approach pass, and `followScope` moves the targets there.
    private func runLookahead(_ c: Constraints, _ ctx: MeasureContext, in virtual: LayoutNode? = nil) {
        let l = lookaheadState(), root = virtual ?? self
        l.dirty = false
        l.constraints = c
        var twoPass: [LayoutNode] = []
        markScope(root, top: self, below: false, into: &twoPass)
        if let v = virtual {
            let s = v.lookaheadState()
            s.scope = v; s.top = v
            s.approachInSubtree = v.layoutChildren.contains { $0.approachInSubtree }
        }
        guard l.approachInSubtree else { return }       // nothing animates: lookahead == approach
        var lc = ctx
        lc.lookahead = true
        root.look?.isLookingAhead = true
        defer { root.look?.isLookingAhead = false }
        let base = root.frame.origin, at = frame.origin
        for n in twoPass { n.swapPass() }
        measure(c, lc)
        needsPlacement = true
        place(at: at, lc)
        recordLookahead(base, root, top: self)
        for n in twoPass {
            n.swapPass()
            // What was measured again for the lookahead is measured again for the approach, and placed in any case (the targets may
            // have moved).
            if n.look?.measuredInPass == true { n.needsMeasure = true }
            n.needsPlacement = true
        }
        for n in twoPass { n.look?.measuredInPass = false }
    }

    /// The outermost of the `LookaheadScope`s right around this node, when no other scope is around that.
    private var outermostVirtualScope: LayoutNode? {
        guard let v = parent, v.isVirtualScope else { return nil }
        var scope = v, next: LayoutNode? = v
        while let p = next, case .layoutGroup = p.kind {
            if p.isVirtualScope { scope = p } else if p.look?.scope != nil { return nil }
            next = p.parent
        }
        if let marked = scope.look?.scope, marked !== scope { return nil }
        return scope
    }
    /// The layout around places this child of a `LookaheadScope`: that is where its lookahead pass has it too.
    private func followScope(_ origin: CGPoint) {
        var next = parent
        while let p = next, case .layoutGroup = p.kind { if p.isVirtualScope { p.frameVirtualScope() }; next = p.parent }
        guard let l = look, l.top === self, l.approachInSubtree, let scope = l.scope, let p = l.position else { return }
        let dx = origin.x - scope.frame.minX - p.x, dy = origin.y - scope.frame.minY - p.y
        guard abs(dx) > 1e-6 || abs(dy) > 1e-6 else { return }
        moveLookahead(dx, dy)
    }
    private func moveLookahead(_ dx: CGFloat, _ dy: CGFloat) {
        needsPlacement = true
        if let l = look {
            if let p = l.position { l.position = CGPoint(x: p.x + dx, y: p.y + dy) }
            for k in l.elements.keys { l.elements[k] = l.elements[k]!.offsetBy(dx: dx, dy: dy) }
        }
        for c in children where !c.isOverlay { c.moveLookahead(dx, dy) }
    }

    private var hasApproachModifier: Bool {
        if modifier.elements.contains(where: {
            switch $0 { case .animateBounds, .approachLayout, .sharedBounds, .skipToLookaheadSize: return true; default: return false }
        }) { return true }
        return modifier.kinds.contains(.node) && slots.contains { slot in
            guard let node = slot?.custom else { return false }
            return node.kinds.contains(.lookaheadAware) || node.firstNode(ApproachLayoutModifierNode.self, .approach) != nil
        }
    }

    /// Sets scope membership, `approachInSubtree` and `twoPass` (post-order). A LookaheadScope inside this one is part of it, as in
    /// Compose; a dialog or popup is not.
    @discardableResult
    private func markScope(_ root: LayoutNode, top: LayoutNode, below: Bool, into twoPass: inout [LayoutNode]) -> Bool {
        let l = lookaheadState()
        l.scope = root; l.top = top
        let own = hasApproachModifier
        var any = own
        for ch in children where !ch.isOverlay { if ch.markScope(root, top: top, below: below || own, into: &twoPass) { any = true } }
        l.approachInSubtree = any
        l.twoPass = any || below
        if l.twoPass { twoPass.append(self) }
        return any
    }

    private func recordLookahead(_ base: CGPoint, _ root: LayoutNode, top: LayoutNode) {
        needsPlacement = true
        let l = lookaheadState()
        l.scope = root; l.top = top     // also for what was composed during this pass
        l.size = measured
        l.position = CGPoint(x: frame.minX - base.x, y: frame.minY - base.y)
        l.offsets = chainOffsets; l.sizes = chainSizes
        if l.approachInSubtree {
            for (k, e) in modifier.elements.enumerated() {
                switch e {
                case .animateBounds, .approachLayout, .sharedBounds, .skipToLookaheadSize:
                    l.elements[k] = elementRect(k).offsetBy(dx: -base.x, dy: -base.y)
                case .node where slots[k]?.custom?.firstNode(ApproachLayoutModifierNode.self, .approach) != nil:
                    l.elements[k] = elementRect(k).offsetBy(dx: -base.x, dy: -base.y)
                default: break
                }
            }
        }
        for ch in children where !ch.isOverlay { ch.recordLookahead(base, root, top: top) }
    }

    /// Asks for an approach-only layout on the next frame (running layout animations).
    func requestApproachFrame() {
        guard !awaitingApproachFrame else { return }
        guard let clock = rootOwner?.frameClock else { requestLayoutNextFrame(); return }
        awaitingApproachFrame = true
        clock.withFrameNanos { [weak self] _ in
            guard let self else { return }
            self.awaitingApproachFrame = false
            self.requestLayout(approachOnly: true)
        }
    }
    private var awaitingApproachFrame = false

    /// Frame time for layout animations: the frame clock's (virtual in tests), else media time.
    var animationTime: CFTimeInterval {
        if let clock = rootOwner?.frameClock, clock.lastFrameNanos > 0 { return Double(clock.lastFrameNanos) / 1e9 }
        return CACurrentMediaTime()
    }

    struct ChainMeasurable: Measurable {
        unowned let node: LayoutNode
        let index: Int
        let ctx: MeasureContext
        func measure(_ constraints: Constraints) -> Placeable {
            let s = node.measureChain(index, constraints, ctx)
            return Placeable(width: s.width, height: s.height, target: .chain(Placeable.Chain(node: node), index), measured: node.measuredRaw)
        }
        func minIntrinsicWidth(_ height: CGFloat) -> CGFloat { node.intrinsic(.minWidth, from: index, height, ctx) }
        func maxIntrinsicWidth(_ height: CGFloat) -> CGFloat { node.intrinsic(.maxWidth, from: index, height, ctx) }
        func minIntrinsicHeight(_ width: CGFloat) -> CGFloat { node.intrinsic(.minHeight, from: index, width, ctx) }
        func maxIntrinsicHeight(_ width: CGFloat) -> CGFloat { node.intrinsic(.maxHeight, from: index, width, ctx) }
    }

    /// Runs a chain element's placement block (Compose style `layout(w, h) { p.place(x, y) }`) to get the
    /// offset of the wrapped content.
    private func chainOffset(_ r: MeasureResult, _ k: Int, placing ctx: MeasureContext? = nil) -> CGPoint {
        guard let block = r.placement else { if ctx == nil, placeLater != nil { placeLater![k] = nil }; return r.contentOffset }
        // As Compose: measuring keeps the result; the block runs when the element is placed (or `askOffsets`).
        if ctx == nil {
            placeLater = placeLater ?? [:]; placeLater![k] = r
            if k < 64 { offsetsToAsk |= 1 << UInt64(k); return r.contentOffset }
        }
        if k < 64 { offsetsToAsk &= ~(1 << UInt64(k)) }
        let scope = PlacementScope(origin: .zero, parentWidth: r.width, layoutDirection: layoutDirection, ctx: ctx,
                                   dryRun: true, parent: self, level: k, isMeasuring: ctx == nil)
        scope.run(block)
        if ctx != nil, k < 64 { unplacedMask &= ~(1 << UInt64(k)) }
        if scope.chainOffset == nil, k < 64 { unplacedMask |= 1 << UInt64(k) }
        if look?.swapped != true {
            setPlacementLayer(scope.chainLayer, at: k)
            setChainZIndex(scope.chainZIndex, at: k)
            if placementGraphics != nil || scope.chainGraphics != nil { setPlacementGraphics(scope.chainGraphics, at: k) }
        }
        return scope.chainOffset ?? r.contentOffset
    }

    /// Runs the placement blocks from `k` inward that were only measured, for the offsets an alignment line goes through
    /// (Compose runs `placeChildren` for such a question too).
    func askOffsets(from k: Int) {
        guard offsetsToAsk >> UInt64(min(k, 63)) != 0, let results = placeLater else { return }
        for i in k..<min(64, childOffsets.count) where offsetsToAsk & (1 << UInt64(i)) != 0 {
            guard let r = results[i], let block = r.placement else { continue }
            offsetsToAsk &= ~(1 << UInt64(i))
            let scope = PlacementScope(origin: .zero, parentWidth: r.width, layoutDirection: layoutDirection, ctx: nil,
                                       dryRun: true, parent: self, level: i, isMeasuring: true)
            scope.run(block)
            childOffsets[i] = scope.chainOffset ?? r.contentOffset
            centreOversize(i, r, chainSizes[i])
        }
    }

    /// Compose's Placeable.apparentToRealOffset: a result that breaks its constraints sits centred on the size its parent sees.
    /// Bounds of the chain at `k` as coordinates (`k` == count: the content).
    func levelCoordinates(_ k: Int) -> LayoutCoordinates {
        LayoutCoordinates(node: self, element: k, rect: elementRect(k), parentOrigin: parent?.frame.origin ?? .zero, rootOffsetInWindow: rootOwner?.rootOffsetInWindow ?? .zero)
    }
    private func keepRulers(_ k: Int, _ r: MeasureResult) {
        if r.rulers == nil, r.rulerProvider == nil {
            if let s = rulerSources?.removeValue(forKey: k) { s.gone(); if rulerSources!.isEmpty { rulerSources = nil } }
            return
        }
        let s = rulerSources?[k] ?? RulerSource(self, k)
        s.update(r)
        rulerSources = rulerSources ?? [:]; rulerSources![k] = s
    }
    @inline(__always) private func keepLines(_ k: Int, _ r: MeasureResult) {
        if rulerSources != nil || r.rulers != nil || r.rulerProvider != nil { keepRulers(k, r) }
        if !r.alignmentLines.isEmpty { chainLines = chainLines ?? [:]; chainLines![k] = r.alignmentLines } else if chainLines != nil { chainLines![k] = nil }
    }
    @inline(__always) private func centreOversize(_ k: Int, _ r: MeasureResult, _ size: CGSize) { centreOversize(k, CGSize(width: r.width, height: r.height), size) }
    private func centreOversize(_ k: Int, _ r: CGSize, _ size: CGSize) {
        if size == r { return }
        func half(_ v: CGFloat) -> CGFloat { ((v * PixelGrid.scale).rounded() / 2).rounded(.towardZero) / PixelGrid.scale }
        childOffsets[k].x += half(size.width - r.width); childOffsets[k].y += half(size.height - r.height)
    }

    /// An element that approaches the lookahead's size (approachLayout, ApproachLayoutModifierNode), in the approach pass.
    private func measureApproach(_ k: Int, _ c: Constraints, _ ctx: MeasureContext, _ lookahead: CGSize, inProgress: (CGSize) -> Bool,
                                 _ block: (ApproachMeasureScope, Measurable, Constraints) -> MeasureResult) -> CGSize {
        let state = lookaheadState()
        let theirs = state.approachConstraints[k] ?? c, moving = inProgress(lookahead), needed = moving || c != theirs
        if needed { state.arrived.remove(k) } else { state.arrived.insert(k); state.forced = k + 1 }
        var approachScope = ApproachMeasureScope(lookaheadSize: lookahead, lookaheadConstraints: theirs, layoutDirection: layoutDirection,
                                                 density: ctx.scale, scopeRoot: lookaheadScopeNode)
        approachScope.locals = compositionLocals
        var r = block(approachScope,
                      ChainMeasurable(node: self, index: k + 1, ctx: ctx), c)
        state.forced = nil
        if !needed, lookaheadSizes.indices.contains(k + 1), chainSizes[k + 1] == lookaheadSizes[k + 1], CGSize(width: r.width, height: r.height) != lookahead {
            r.width = lookahead.width; r.height = lookahead.height
        }
        keepLines(k, r)
        childOffsets[k] = chainOffset(r, k)
        let size = c.constrain(CGSize(width: r.width, height: r.height))
        centreOversize(k, r, size)
        if moving { requestApproachFrame() }
        return size
    }
    /// Asked when an approach element is placed: whether it still moves. One that has arrived has its content where the lookahead put it.
    private func placeApproach(_ k: Int, _ ctx: MeasureContext, _ placing: (PlacementScope, LayoutCoordinates) -> Bool) {
        let scope = PlacementScope(origin: .zero, parentWidth: chainSizes[k].width, layoutDirection: layoutDirection, ctx: ctx, dryRun: true, parent: self, level: k)
        if ctx.observer.layout(self, { placing(scope, levelCoordinates(k).lookahead) }) { requestApproachFrame(); return }
        guard look?.arrived.contains(k) == true, lookaheadOffsets.indices.contains(k + 1), lookaheadSizes.indices.contains(k + 1), chainSizes.indices.contains(k + 1),
              chainSizes[k] == lookaheadSizes[k], chainSizes[k + 1] == lookaheadSizes[k + 1] else { return }
        childOffsets[k] = CGPoint(x: lookaheadOffsets[k + 1].x - lookaheadOffsets[k].x, y: lookaheadOffsets[k + 1].y - lookaheadOffsets[k].y)
    }

    func measureChain(_ k: Int, _ given: Constraints, _ ctx: MeasureContext) -> CGSize {
        var c = given
        if ctx.lookahead { if k > 0, look?.approachInSubtree == true { look?.approachInner[k] = given } }
        else if let l = look, l.forced == k { l.forced = nil; c = l.approachInner[k] ?? given }
        let elems = modifier.elements
        var size: CGSize
        if k == elems.count {
            let raw = measureContent(c, ctx)
            size = c.constrain(raw)
            // Only a policy of one's own reports a size past its constraints; Compose's Box, Row and Column hold theirs to them.
            switch kind { case .layout, .subcompose: measuredRaw = raw; default: measuredRaw = size }
            chainSizes[k] = size
            if k < 64 { unplacedMask &= (1 << UInt64(k)) - 1 }
            return size
        }
        childOffsets[k] = .zero
        if k < 64 { unplacedMask &= ~(1 << UInt64(k)) }
        // For `measuredRaw`: an element that only wraps leaves what is inside it standing.
        var raw: CGSize?, measures = true
        switch elems[k] {
        case .padding(let dp):
            let p = PixelGrid.dimension(dp)
            let s = measureChain(k + 1, c.deflated(by: p), ctx)
            childOffsets[k] = CGPoint(x: p.left, y: p.top)
            size = c.constrain(CGSize(width: s.width + p.left + p.right, height: s.height + p.top + p.bottom))
        case .offset(let x, let y):
            size = measureChain(k + 1, c, ctx)
            childOffsets[k] = CGPoint(x: layoutDirection == .rtl ? -x : x, y: y)     // offset is RTL-aware
        case .absoluteOffset(let x, let y):
            size = measureChain(k + 1, c, ctx)
            childOffsets[k] = CGPoint(x: x, y: y)
        case .paddingRelative(let dp):
            let p0 = PixelGrid.dimension(dp)
            let p = layoutDirection == .rtl ? EdgeInsets(left: p0.right, top: p0.top, right: p0.left, bottom: p0.bottom) : p0
            let s = measureChain(k + 1, c.deflated(by: p), ctx)
            childOffsets[k] = CGPoint(x: p.left, y: p.top)
            size = c.constrain(CGSize(width: s.width + p.left + p.right, height: s.height + p.top + p.bottom))
        case let .intrinsicSize(iw, ih, required):
            var cc = c
            if let iw {
                let w = intrinsic(iw == .min ? .minWidth : .maxWidth, from: k + 1, c.maxH, ctx)
                let v = required ? w : c.constrainWidth(w)
                cc.minW = v; cc.maxW = v
            }
            if let ih {
                let h = intrinsic(ih == .min ? .minHeight : .maxHeight, from: k + 1, cc.maxW, ctx)
                let v = required ? h : c.constrainHeight(h)
                cc.minH = v; cc.maxH = v
            }
            // The required forms leave the other axis free (Constraints.fixedWidth), and what breaks the parent's
            // constraints is centred, as any layout's size is coerced.
            if required {
                if iw == nil { cc.minW = 0; cc.maxW = .infinity }
                if ih == nil { cc.minH = 0; cc.maxH = .infinity }
                let s = measureChain(k + 1, cc, ctx)
                size = c.constrain(s)
                raw = s
                centreOversize(k, s, size)
            } else {
                size = measureChain(k + 1, cc, ctx)
            }
        case let .paddingFrom(line, before, after):
            // Compose's alignmentLineOffsetMeasure. 0 stands for unspecified.
            let s = measureChain(k + 1, line.isHorizontal ? c.copy(minHeight: 0) : c.copy(minWidth: 0), ctx)
            let b = chainAlignmentLine(from: k + 1, line) ?? 0, axis = line.isHorizontal ? s.height : s.width
            let room = (line.isHorizontal ? c.maxH : c.maxW) - axis
            #if os(Android) || os(Linux)
            let wantBefore = PixelGrid.dimension(before), wantAfter = PixelGrid.dimension(after)
            #else
            let wantBefore = before, wantAfter = after
            #endif
            let top = max(0, min(wantBefore - b, room)), bottom = max(0, min(wantAfter - (axis - b), room - top))
            let total = max(top + axis + bottom, line.isHorizontal ? c.minH : c.minW)
            size = c.constrain(line.isHorizontal ? CGSize(width: s.width, height: total) : CGSize(width: total, height: s.height))
            var at = before != 0 || after == 0 ? top : (line.isHorizontal ? size.height : size.width) - bottom - axis
            if line.isHorizontal { childOffsets[k] = CGPoint(x: 0, y: at) }
            else {
                if layoutDirection == .rtl { at = size.width - at - axis }
                childOffsets[k] = CGPoint(x: at, y: 0)
            }
        case .animateBounds(let transform):
            if ctx.lookahead {                       // transparent: the target size
                size = measureChain(k + 1, c, ctx)
                break
            }
            // Target: the lookahead size inside a LookaheadScope; outside one (compat), the size the
            // content measures to now.
            let target = (lookaheadScopeNode != nil ? lookaheadElements[k]?.size : nil) ?? measureChain(k + 1, c, ctx)
            let anim = boundsAnimations[k] ?? BoundsAnimation()
            boundsAnimations[k] = anim
            if anim.size == nil { anim.size = target }
            anim.targetSize = target
            // Compose: content is measured with constraints fixed to the animated size.
            size = c.constrain(anim.size ?? target)
            if transform.passesConstraints {
                _ = measureChain(k + 1, c, ctx)
            } else if size != target || lookaheadScopeNode != nil {
                _ = measureChain(k + 1, Constraints.fixed(width: size.width, height: size.height), ctx)
            }
        case .sharedBounds(let spec):
            size = ctx.lookahead ? measureChain(k + 1, c, ctx) : measureShared(k, spec, c, ctx)
        case .sharedOverlay(let spec):
            if !ctx.lookahead { spec.scope.watchOverlay(self) }          // drawn there or not is asked when placing
            size = measureChain(k + 1, c, ctx)
            measures = false
        case .skipToLookaheadSize(let spec):
            if ctx.lookahead {
                size = measureChain(k + 1, c, ctx)
                look?.approachConstraints[k] = c
            } else if spec.enabled(), let la = lookaheadElements[k]?.size {
                // Compose: measured as the lookahead did.
                size = c.constrain(la)
                _ = measureChain(k + 1, look?.approachConstraints[k] ?? Constraints.fixed(width: la.width, height: la.height), ctx)
            } else {
                size = measureChain(k + 1, c, ctx)
            }
        case .approachLayout(let spec):
            if ctx.lookahead {
                size = measureChain(k + 1, c, ctx)
                look?.approachConstraints[k] = c
                break
            }
            // Outside a LookaheadScope it does nothing, as in Compose.
            if lookaheadScopeNode != nil, let r = lookaheadElements[k] { size = measureApproach(k, c, ctx, r.size, inProgress: spec.inProgress, spec.measure) }
            else { size = measureChain(k + 1, c, ctx) }
        case let .sizeIn(minW, maxW, minH, maxH, enforce):
            var cc = c
            // Compose's SizeNode: a minimum gives way to the maximum; a required side that isn't given keeps the
            // incoming one, coerced to agree with the other.
            func resolve(_ lo: CGFloat?, _ hi: CGFloat?, _ cMin: CGFloat, _ cMax: CGFloat) -> (CGFloat, CGFloat) {
                let top = hi.map { max(0, PixelGrid.dimension($0)) } ?? .infinity
                let bottom = lo.map { max(0, min(PixelGrid.dimension($0), top)) } ?? 0
                if enforce { return (min(max(bottom, cMin), cMax), min(max(top, cMin), cMax)) }
                return (lo != nil ? bottom : min(cMin, top), hi != nil ? top : max(cMax, bottom))
            }
            (cc.minW, cc.maxW) = resolve(minW, maxW, c.minW, c.maxW)
            (cc.minH, cc.maxH) = resolve(minH, maxH, c.minH, c.maxH)
            let s = measureChain(k + 1, cc, ctx)
            if enforce {
                size = s
            } else {
                size = c.constrain(s)          // requiredSize: center content that breaks the constraints
                raw = s
                childOffsets[k] = CGPoint(x: PixelGrid.round((size.width - s.width) / 2), y: PixelGrid.round((size.height - s.height) / 2))
            }
        case let .fillMax(fw, fh):
            var cc = c
            if let fw, c.maxW.isFinite { let v = min(max(PixelGrid.round(c.maxW * fw), c.minW), c.maxW); cc.minW = v; cc.maxW = v }
            if let fh, c.maxH.isFinite { let v = min(max(PixelGrid.round(c.maxH * fh), c.minH), c.maxH); cc.minH = v; cc.maxH = v }
            size = measureChain(k + 1, cc, ctx)
        case let .wrapContent(align, unbounded, wrapW, wrapH):
            var cc = c
            if wrapW { cc.minW = 0; if unbounded { cc.maxW = .infinity } }
            if wrapH { cc.minH = 0; if unbounded { cc.maxH = .infinity } }
            let s = measureChain(k + 1, cc, ctx)
            size = c.constrain(s)
            let at = align.align(s, size, layoutDirection)
            childOffsets[k] = CGPoint(x: wrapW ? at.x : 0, y: wrapH ? at.y : 0)
        case let .aspectRatio(r, heightFirst):
            if let fixed = Self.aspectRatioSize(r, heightFirst: heightFirst, c) {
                let s = measureChain(k + 1, Constraints.fixed(width: fixed.width, height: fixed.height), ctx)
                size = c.constrain(s)
                raw = s
                centreOversize(k, s, size)
            } else {
                size = measureChain(k + 1, c, ctx)          // no size satisfies the ratio: ignore it
            }
        case let .defaultMinSize(wide, high):
            var cc = c
            #if os(Android) || os(Linux)
            let w = wide.map { PixelGrid.dimension($0) }, h = high.map { PixelGrid.dimension($0) }
            #else
            let w = wide, h = high
            #endif
            if let w, c.minW == 0 { cc.minW = min(w, c.maxW) }
            if let h, c.minH == 0 { cc.minH = min(h, c.maxH) }
            size = measureChain(k + 1, cc, ctx)
        case let .scroll(state, vertical):
            if !ctx.sizing { checkScrollableContainerConstraints(c, vertical ? .vertical : .horizontal) }
            var cc = c
            if vertical { cc.maxH = .infinity } else { cc.maxW = .infinity }      // the least size stays: short content fills what is shown
            let s = measureChain(k + 1, cc, ctx)
            size = c.constrain(s)
            // A measure that only asks for a size leaves the scroll position alone.
            if !ctx.sizing {
                state.setMax(vertical ? max(0, s.height - size.height) : max(0, s.width - size.width),
                             viewport: vertical ? size.height : size.width)
            }
        case .layout(let block):
            let r = block.fn(ChainMeasurable(node: self, index: k + 1, ctx: ctx), c)
            keepLines(k, r)
            childOffsets[k] = chainOffset(r, k)
            size = c.constrain(CGSize(width: r.width, height: r.height))
            raw = CGSize(width: r.width, height: r.height)
            centreOversize(k, r, size)
        case .node:
            if let a = slots[k]?.custom?.firstNode(ApproachLayoutModifierNode.self, .approach), ctx.lookahead || lookaheadElements[k] != nil {
                if !ctx.lookahead, lookaheadScopeNode != nil { size = measureApproach(k, c, ctx, lookaheadElements[k]!.size, inProgress: a.isMeasurementApproachInProgress, a.approachMeasure); break }
                look?.approachConstraints[k] = c
            }
            if let lm = slots[k]?.custom?.firstNode(LayoutModifierNode.self, .layout) {
                let r = lm.measure(ChainMeasurable(node: self, index: k + 1, ctx: ctx), c)
                keepLines(k, r)
                childOffsets[k] = chainOffset(r, k)
                size = c.constrain(CGSize(width: r.width, height: r.height))
                raw = CGSize(width: r.width, height: r.height)
                centreOversize(k, r, size)
            } else {
                size = measureChain(k + 1, c, ctx)
                measures = false
            }
        default:
            size = measureChain(k + 1, c, ctx)
            measures = false
        }
        if measures { measuredRaw = raw ?? size }
        chainSizes[k] = size
        return size
    }

    /// Its own function: `measureChain` runs for every element, and what a closure in it captures is put on the heap each time, also for
    /// elements that never get there.
    private static func aspectRatioSize(_ r: CGFloat, heightFirst: Bool, _ c: Constraints) -> CGSize? {
        // Compose's AspectRatioNode: try the max, then the min, bounds of one axis, then the other.
        func fitsW(_ w: CGFloat) -> CGSize? {
            guard w.isFinite, w > 0 else { return nil }
            let h = PixelGrid.round(w / r)
            return h >= c.minH && h <= c.maxH ? CGSize(width: w, height: h) : nil
        }
        func fitsH(_ h: CGFloat) -> CGSize? {
            guard h.isFinite, h > 0 else { return nil }
            let w = PixelGrid.round(h * r)
            return w >= c.minW && w <= c.maxW ? CGSize(width: w, height: h) : nil
        }
        let attempts: [() -> CGSize?] = heightFirst
            ? [{ fitsH(c.maxH) }, { fitsW(c.maxW) }, { fitsH(c.minH) }, { fitsW(c.minW) }]
            : [{ fitsW(c.maxW) }, { fitsH(c.maxH) }, { fitsW(c.minW) }, { fitsH(c.minH) }]
        var found: CGSize?
        for a in attempts { if let s = a() { found = s; break } }
        // Nothing keeps to both: the ratio goes first (AspectRatioNode.findSize without enforceConstraints).
        if found == nil {
            func byW(_ w: CGFloat) -> CGSize? { let h = w.isFinite ? PixelGrid.round(w / r) : 0; return h > 0 ? CGSize(width: w, height: h) : nil }
            func byH(_ h: CGFloat) -> CGSize? { let w = h.isFinite ? PixelGrid.round(h * r) : 0; return w > 0 ? CGSize(width: w, height: h) : nil }
            found = heightFirst ? byH(c.maxH) ?? byW(c.maxW) ?? byH(c.minH) ?? byW(c.minW) : byW(c.maxW) ?? byH(c.maxH) ?? byW(c.minW) ?? byH(c.minH)
        }
        return found
    }

    func measureContent(_ c: Constraints, _ ctx: MeasureContext) -> CGSize {
        switch kind {
        case .text:
            guard let t = shownText else { return .zero }
            let layout: TextLayoutResult
            if look == nil, ParagraphLayoutCache.takes(t) {
                let cache = paragraphCache ?? ParagraphLayoutCache()
                paragraphCache = cache
                layout = cache.layoutWithConstraints(t, c, layoutDirection)
            } else {
                layout = t.autoSize.map { TextLayouter.shared.layout(t.input(c, layoutDirection), autoSize: $0) }
                    ?? TextLayouter.shared.layout(t.input(c, layoutDirection))
            }
            if ctx.lookahead, look?.twoPass == true { return layout.size }
            if layout !== textLayout {
                textLayout = layout
                invalidateDrawContent()        // re-laid out: re-record even if the string didn't change
                t.onTextLayout?(layout)
            }
            for ch in layoutChildren {      // a link's box over its range (BasicText's LinksTextMeasurePolicy)
                let r = linkBounds(ch, layout) ?? .zero
                _ = ch.measure(.fixed(width: r.width, height: r.height), ctx)
            }
            return layout.size
        case .spacer:
            return .zero
        case .layout(let holder):
            var scope = MeasureScope(layoutDirection: layoutDirection, density: ctx.scale, isLookingAhead: ctx.lookahead)
            scope.locals = compositionLocals
            let r: MeasureResult
            // One run of the measure policy: each of its Measurables may be measured once in it.
            LayoutNode.policyRuns &+= 1
            let run = LayoutNode.policyRuns, shared = SharedMeasureContext(ctx)
            if let multi = holder.multi {
                let groups = layoutChildren.map { g in g.layoutChildren.map { NodeMeasurable(node: $0, shared: shared, run: run) as Measurable } }
                r = multi.measure(scope, groups, c)
            } else if let policy = holder.policy {
                r = policy.measure(scope, layoutChildren.map { NodeMeasurable(node: $0, shared: shared, run: run) }, c)
            } else {
                r = MeasureResult(width: 0, height: 0)
            }
            layoutResult = r
            if rulerSources != nil || r.rulers != nil || r.rulerProvider != nil { keepRulers(modifier.elements.count, r) }
            return CGSize(width: r.width, height: r.height)
        case .layoutGroup:
            return .zero
        case .subcompose(let host):
            return host.measure(c, ctx, node: self)
        case .box(_, let propagateMin):
            if let list = lazyItemOf { return list.measureItem(layoutChildren, c, ctx) }
            var s = CGSize.zero
            for ch in layoutChildren where !ch.modifier.matchesParentSize {
                let m = ch.measure(propagateMin ? c : c.loosened, ctx)
                s.width = max(s.width, m.width)
                s.height = max(s.height, m.height)
            }
            let boxSize = c.constrain(s)
            for ch in layoutChildren where ch.modifier.matchesParentSize {
                ch.measure(Constraints(minW: boxSize.width, maxW: boxSize.width, minH: boxSize.height, maxH: boxSize.height), ctx)
            }
            return s
        case .row(let arrangement, _):
            return measureStack(c, ctx, horizontal: true, spacing: arrangement.pixelSpacing)
        case .column(let arrangement, _):
            return measureStack(c, ctx, horizontal: false, spacing: arrangement.pixelSpacing)
        case .lazyColumn:
            return lazyHost?.measure(c, ctx) ?? .zero
        }
    }

    func measureStack(_ c: Constraints, _ ctx: MeasureContext, horizontal: Bool, spacing: CGFloat) -> CGSize {
        let children = layoutChildren
        let mainMax = horizontal ? c.maxW : c.maxH
        let crossMax = horizontal ? c.maxH : c.maxW
        var cross: CGFloat = 0
        var totalWeight: CGFloat = 0
        // As Compose's RowColumnMeasurePolicy: a child gets what the ones before it left, and the gap after it only what is left then.
        var used: CGFloat = 0, gap: CGFloat = 0, weightCount = 0
        for ch in children {
            let w = ch.modifier.weight
            if w > 0 { totalWeight += w; weightCount += 1; continue }
            let avail = mainMax.isFinite ? max(0, mainMax - used) : .infinity
            let s = ch.measure(horizontal ? Constraints(maxW: avail, maxH: crossMax) : Constraints(maxW: crossMax, maxH: avail), ctx)
            let main = horizontal ? s.width : s.height
            gap = min(spacing, max(0, avail - main)); used += main + gap
            cross = max(cross, horizontal ? s.height : s.width)
        }
        if weightCount == 0 { used -= gap } else { used += spacing * CGFloat(weightCount - 1) }
        if totalWeight > 0 {
            // With no maximum, the minimum is what there is to share (RowColumnMeasurePolicy's targetSpace).
            let target = mainMax.isFinite ? mainMax : (horizontal ? c.minW : c.minH)
            let remaining = max(0, target - used)
            let weighted = children.filter { $0.modifier.weight > 0 }
            var taken: CGFloat = 0
            for (ch, share) in zip(weighted, PixelGrid.split(remaining, weighted.map(\.modifier.weight))) {
                let fill = ch.modifier.elements.contains { if case .weight(_, let f) = $0 { return f } else { return false } }
                let cc = horizontal
                    ? Constraints(minW: fill ? share : 0, maxW: share, minH: 0, maxH: crossMax)
                    : Constraints(minW: 0, maxW: crossMax, minH: fill ? share : 0, maxH: share)
                let s = ch.measure(cc, ctx)
                cross = max(cross, horizontal ? s.height : s.width); taken += horizontal ? s.width : s.height
            }
            used = min(mainMax, used + taken)       // a child that doesn't fill its share leaves the rest unused
        }
        if hasAlignByChild, let (above, below) = baselineExtent(children, horizontal: horizontal) { cross = max(cross, above + below) }
        return horizontal ? CGSize(width: used, height: cross) : CGSize(width: cross, height: used)
    }

    // MARK: Place

    /// No longer placed: what is inside is placed anew when it comes back, and hears `onPlaced` again (as Compose).
    private func forgetPlacement() {
        needsPlacement = true
        for c in children { c.forgetPlacement() }
    }

    func place(at origin: CGPoint, _ ctx: MeasureContext) {
        // Compose skips placement when nothing moved: same position, not re-measured since the last
        // place. Positions are absolute, so a moved parent still re-places its subtree.
        placeMark = true
        // In its own lookahead pass the scope stays where it is; in that of a scope around, it moves along.
        if let v = parent, v.isVirtualScope, !ctx.lookahead || look?.top !== self { followScope(origin) }
        if !needsPlacement, frame.size == measured {
            // Compose tells onPlaced every time the parent places it, moved or not.
            if frame.origin == origin { if !ctx.lookahead, modifier.hasPlacementCallbacks { reportPlacedAgain() }; return }
            // Only the position changed (a scrolled row, a card below one that grew): everything inside moves with it, with its own
            // layer or else drawn again by the one that holds it.
            if canShift, !placesByPosition, rulerSources == nil, !ctx.lookahead, lookaheadScopeNode == nil {
                if isolationLayer == nil { containingLayer?.markDirty() }
                shift(origin.x - frame.minX, origin.y - frame.minY, ctx)
                return
            }
        }
        needsPlacement = false
        #if os(Android) || os(Linux)
        if !ctx.lookahead, frame.origin != origin { LayoutNode.movedSinceFrame = true }
        #endif
        if !ctx.lookahead, frame.size != measured, frame.size != .zero { resizedInPass = LayoutNode.layoutPass; LayoutNode.resizedInThisPass = true }
        frame = CGRect(origin: origin, size: measured)
        let elems = modifier.elements
        let n = elems.count
        if chainSizes.count != n + 1 { chainSizes = Array(repeating: measured, count: n + 1) }
        if chainOffsets.count != n + 1 { chainOffsets = Array(repeating: .zero, count: n + 1) }
        if childOffsets.count != n { childOffsets = Array(repeating: .zero, count: n) }
        if blockOffsets.count != n { blockOffsets = Array(repeating: .zero, count: n) }
        var o = CGPoint.zero
        for k in 0..<n {
            chainOffsets[k] = o
            if rulerSources != nil { rulerSources?[k]?.placed(ctx) }
            if placeLater != nil, let r = placeLater?[k] {
                childOffsets[k] = ctx.observer.placement(self) { chainOffset(r, k, placing: ctx) }
                centreOversize(k, r, chainSizes[k])
            }
            if approachInSubtree, !ctx.lookahead, lookaheadElements[k] != nil {
                if case .approachLayout(let spec) = elems[k] { placeApproach(k, ctx, spec.placing) }
                else if case .node = elems[k], let a = slots[k]?.custom?.firstNode(ApproachLayoutModifierNode.self, .approach) { placeApproach(k, ctx, a.isPlacementApproachInProgress) }
            }
            o.x += childOffsets[k].x
            o.y += childOffsets[k].y
            switch elems[k] {
            case .offsetBlock(let block), .absoluteOffsetBlock(let block):
                var d = ctx.observer.placement(self) { block.fn() }
                #if os(Android) || os(Linux)
                d = CGPoint(x: PixelGrid.round(d.x), y: PixelGrid.round(d.y))
                #endif
                // Only `offset` follows the layout direction, as placeRelative.
                if layoutDirection == .rtl, case .offsetBlock = elems[k] { d.x = -d.x }
                blockOffsets[k] = d
                o.x += d.x; o.y += d.y
            case let .scroll(state, vertical):
                // Compose: reversed content sits at value - max; plus the iOS rubber-band displacement.
                let v = ctx.observer.placement(self) {
                    (state.isMirrored ? (state.limit.isFinite ? state.limit : 0) - state.value : state.value) - state.overscrollDisplacement
                }
                // On whole pixels, as UIScrollView: every row then steps in the same frame, or a slow scroll trembles.
                if vertical { o.y -= PixelGrid.round(v) } else { o.x -= PixelGrid.round(v) }
            case .sharedOverlay(let spec) where !ctx.lookahead:
                ctx.observer.layout(self) { spec.scope.trackOverlay(self, spec) }
            case .sharedBounds(let spec) where !ctx.lookahead:
                let base = spec.state.scope.root?.frame.origin ?? .zero
                let d = placeShared(k, spec, current: CGPoint(x: origin.x + o.x - base.x, y: origin.y + o.y - base.y), inNode: o)
                blockOffsets[k] = d
                o.x += d.x; o.y += d.y
            case .animateBounds(let spec) where !ctx.lookahead:
                // Positions in the scope's coordinates (Compose: lookaheadScopeCoordinates), so moving
                // the whole scope (scrolling) doesn't animate. Target: the lookahead position. In the scope asked for, what moves
                // one inside it is animated too.
                let scopeNode = spec.scope?.root ?? lookaheadScopeNode
                let given = scopeNode?.frame.origin ?? .zero
                var current = CGPoint(x: origin.x + o.x - given.x, y: origin.y + o.y - given.y)
                var target = lookaheadElement(k, in: scopeNode)?.origin ?? current
                // What scrolling moved is taken out of both, so it isn't animated.
                if !spec.motionFrame {
                    let scrolled = scrollMotion(to: scopeNode)
                    current.x -= scrolled.x; current.y -= scrolled.y
                    target.x -= scrolled.x; target.y -= scrolled.y
                }
                let anim = boundsAnimations[k] ?? BoundsAnimation()
                boundsAnimations[k] = anim
                if anim.position == nil { anim.position = target }
                anim.targetPosition = target
                // Measure used last step's size: if the step changed it (including the final snap), measure
                // once more.
                if anim.step(spec, now: animationTime) || anim.size != chainSizes[k] { requestApproachFrame() }
                if let p = anim.position {
                    let d = CGPoint(x: p.x - current.x, y: p.y - current.y)
                    blockOffsets[k] = d
                    o.x += d.x; o.y += d.y
                }
            default: break
            }
        }
        chainOffsets[n] = o
        if rulerSources != nil { rulerSources?[n]?.placed(ctx) }
        windowRulers?.placed(ctx)

        // Lookahead placement is only a measurement: positions are absolute, so any node may move in the
        // approach pass, which re-places the whole scope (recordLookahead marks it) for real.
        let real = !ctx.lookahead
        if real {
            updateLayerBounds()
            checkRecordingKeys()
            if unplacedMask != drawnUnplacedMask { drawnUnplacedMask = unplacedMask; invalidateAllDrawing() }
        }
        if real, let queue = ctx.postLayout { reportPlacement(queue) }      // before its children, as Compose
        placeContent(CGPoint(x: origin.x + o.x, y: origin.y + o.y), chainSizes[n], ctx)
    }

    /// Queues onSizeChanged / onGloballyPositioned / onPlaced callbacks for elements of this node.
    /// Nothing in this node depends on its absolute position: no placement callbacks or bounds animations, and
    /// its children are placed by plain arrangement.
    func updateCanShift() {
        // A node that gets a delegate while the modifiers change: `diffSlots` asks again at its end.
        guard slots.isEmpty || slots.count == modifier.elements.count else { return }
        for (k, e) in modifier.elements.enumerated() {
            switch e {
            case .onSizeChanged, .onGloballyPositioned, .onPlaced: canShift = false; return
            case .node:
                // Semantics, input, focus and drawing don't ask where the node is; layout and position callbacks do.
                if slots.indices.contains(k), let c = slots[k]?.custom, !c.kinds.isDisjoint(with: [.layout, .layoutAware, .globalPosition]) { canShift = false; return }
            case .sharedBounds, .animateBounds, .sharedOverlay, .skipToLookaheadSize, .approachLayout: canShift = false; return
            default: break
            }
        }
        switch kind {
        case .subcompose, .lazyColumn, .layoutGroup: canShift = false
        case .layout(let h): canShift = h.multi == nil
        default: canShift = true
        }
    }
    /// Moves an already placed subtree. Same result as placing it again, without running placement.
    private func shift(_ dx: CGFloat, _ dy: CGFloat, _ ctx: MeasureContext) {
        frame.origin.x += dx; frame.origin.y += dy
        #if os(Android) || os(Linux)
        LayoutNode.movedSinceFrame = true
        #endif
        if let l = isolationLayer { l.bounds.origin.x += dx; l.bounds.origin.y += dy }
        if hasSlots {
            for s in slots {
                guard let s else { continue }
                if let l = s.layer { l.bounds.origin.x += dx; l.bounds.origin.y += dy }
                if let l = s.inner { l.bounds.origin.x += dx; l.bounds.origin.y += dy }
            }
        }
        if hasVirtualChild { for c in children where c.isVirtualScope { c.shiftVirtualScope(dx, dy) } }
        for c in hasVirtualChild ? layoutChildren : children where !c.isOverlay && c.isPlaced {
            if !c.needsPlacement, c.canShift, !c.placesByPosition, c.rulerSources == nil, c.frame.size == c.measured { c.shift(dx, dy, ctx) }
            else { c.place(at: CGPoint(x: c.frame.minX + dx, y: c.frame.minY + dy), ctx) }
        }
    }

    private func reportSizes(_ queue: PostLayoutQueue) {
        guard modifier.hasPlacementCallbacks else { return }
        for k in modifier.elements.indices.reversed() {
            guard case .onSizeChanged(let l) = modifier.elements[k], k < chainSizes.count else { continue }
            let size = chainSizes[k], rect = CGRect(origin: .zero, size: size)
            if reportedRects[k]?.size != size { reportedRects[k] = rect; queue.addSize { l.fn(size) } }
        }
    }

    func reportPlacement(_ queue: PostLayoutQueue) {
        if !concentricUses.isEmpty { checkConcentric() }
        guard modifier.hasPlacementCallbacks else { return }
        let parentOrigin = parent?.frame.origin ?? .zero
        lazy var inWindow = rootOwner?.rootOffsetInWindow ?? .zero
        for (k, e) in modifier.elements.enumerated() {
            let rect = elementRect(k)
            switch e {
            case .onGloballyPositioned(let l):
                watchPosition()
                if positionChanged(k, rect) { queueGlobal(queue, k, rect, l.fn) }
            case .onPlaced(let l):
                // While placing, as Compose: a sibling placed later can use what it wrote.
                let c = LayoutCoordinates(node: self, element: k, rect: rect, parentOrigin: parentOrigin, rootOffsetInWindow: inWindow)
                Snapshot.withoutReadObservation { l.fn(c) }
            case .node:
                guard let custom = slots[k]?.custom, !custom.kinds.isDisjoint(with: [.layoutAware, .globalPosition]) else { break }
                var moved: Bool?
                for m in custom.flattened {
                    if let la = m as? LayoutAwareModifierNode {
                        let c = LayoutCoordinates(node: self, element: k, rect: rect, parentOrigin: parentOrigin, rootOffsetInWindow: inWindow)
                        Snapshot.withoutReadObservation { la.onPlaced(c) }
                    }
                    if let g = m as? GlobalPositionAwareModifierNode {
                        watchPosition()
                        if moved == nil { moved = positionChanged(k, rect) }
                        if moved == true { queueGlobal(queue, k, rect, g.onGloballyPositioned) }
                    }
                }
            default: break
            }
        }
    }

    /// `onPlaced` alone, for a node that its parent placed where it was.
    private func reportPlacedAgain() {
        let parentOrigin = parent?.frame.origin ?? .zero
        lazy var inWindow = rootOwner?.rootOffsetInWindow ?? .zero
        func coordinates(_ k: Int) -> LayoutCoordinates {
            LayoutCoordinates(node: self, element: k, rect: elementRect(k), parentOrigin: parentOrigin, rootOffsetInWindow: inWindow)
        }
        for (k, e) in modifier.elements.enumerated() {
            switch e {
            case .onPlaced(let l):
                let c = coordinates(k)
                Snapshot.withoutReadObservation { l.fn(c) }
            case .node:
                guard k < slots.count, let custom = slots[k]?.custom, custom.kinds.contains(.layoutAware) else { break }
                for case let la as LayoutAwareModifierNode in custom.flattened {
                    let c = coordinates(k)
                    Snapshot.withoutReadObservation { la.onPlaced(c) }
                }
            default: break
            }
        }
    }

    /// The global position callbacks again, for those a layer moved (no layout ran for it).
    func reportMovedPositions(_ queue: PostLayoutQueue) {
        for (k, e) in modifier.elements.enumerated() {
            switch e {
            case .onGloballyPositioned(let l):
                let rect = elementRect(k)
                if positionChanged(k, rect) { queueGlobal(queue, k, rect, l.fn) }
            case .node:
                guard k < slots.count, let custom = slots[k]?.custom, custom.kinds.contains(.globalPosition) else { break }
                var moved: Bool?
                for m in custom.flattened {
                    guard let g = m as? GlobalPositionAwareModifierNode else { continue }
                    let rect = elementRect(k)
                    if moved == nil { moved = positionChanged(k, rect) }
                    if moved == true { queueGlobal(queue, k, rect, g.onGloballyPositioned) }
                }
            default: break
            }
        }
    }

    private func watchPosition() {
        guard positionWatch == nil, let watch = rootOwner?.positionWatch else { return }
        watch.add(self)
        positionWatch = watch
    }

    /// The global position callbacks of what an ancestor's new size may have clipped or uncovered, though its own place stayed.
    func reportPositionsAgain(_ queue: PostLayoutQueue) {
        for (k, e) in modifier.elements.enumerated() {
            switch e {
            case .onGloballyPositioned(let l): queueGlobal(queue, k, elementRect(k), l.fn)
            case .node:
                guard k < slots.count, let custom = slots[k]?.custom, custom.kinds.contains(.globalPosition) else { break }
                for case let g as GlobalPositionAwareModifierNode in custom.flattened { queueGlobal(queue, k, elementRect(k), g.onGloballyPositioned) }
            default: break
            }
        }
    }

    /// Records what element `k` is about to report; false when it reported that already.
    private func positionChanged(_ k: Int, _ rect: CGRect) -> Bool {
        let shown = positionWatch?.shown(rect, of: self, upTo: k) ?? rect
        if reportedRects[k] == rect, (reportedShown[k] ?? rect) == shown { return false }
        reportedRects[k] = rect
        reportedShown[k] = shown == rect ? nil : shown
        return true
    }

    private func queueGlobal(_ queue: PostLayoutQueue, _ k: Int, _ rect: CGRect, _ callback: @escaping (LayoutCoordinates) -> Void) {
        toldInPass = LayoutNode.layoutPass
        let parentOrigin = parent?.frame.origin ?? .zero
        #if os(Android) || os(Linux)
        let around = parent?.frame.size ?? .zero
        #endif
        queue.add { [self] w in
            var c = LayoutCoordinates(node: self, element: k, rect: rect, parentOrigin: parentOrigin, rootOffsetInWindow: w)
            #if os(Android) || os(Linux)
            c.parentSize = around
            #endif
            callback(c)
        }
    }

    func updateLayerBounds() {
        isolationLayer?.bounds = frame
        for (k, s) in slots.enumerated() {
            guard let s else { continue }
            s.layer?.bounds = elementRect(s.placed ? k + 1 : k)
            s.inner?.bounds = elementRect(k + 1)
        }
    }

    /// Positions are recorded relative to the layer they're drawn in. Re-record a layer only when
    /// something inside it moved relative to that layer or resized; pure translation of a layer
    /// (scrolling, lazy items, offset{}) changes nothing but its matrix.
    func checkRecordingKeys() {
        // A plain mix, not `Hasher`: this runs for every node that is placed, and nobody chooses these numbers to collide.
        func mix(_ h: inout UInt64, _ v: CGFloat) { h = (h ^ Double(v).bitPattern) &* 0x9E37_79B9_7F4A_7C15; h ^= h >> 32 }
        func q(_ v: CGFloat) -> CGFloat { (v * 1024).rounded() }      // positions are sums: ignore rounding noise
        var inner: UInt64 = 1
        for s in chainSizes { mix(&inner, s.width); mix(&inner, s.height) }
        for p in childOffsets { mix(&inner, p.x); mix(&inner, p.y) }
        let innerKey = Int(truncatingIfNeeded: inner)
        var moved: UInt64 = 1
        for p in blockOffsets { mix(&moved, p.x); mix(&moved, p.y) }
        var outer = moved
        let containing = containingLayer
        let base = containing?.bounds.origin ?? .zero
        mix(&outer, q(frame.minX - base.x)); mix(&outer, q(frame.minY - base.y))
        mix(&outer, frame.width); mix(&outer, frame.height)
        let outerKey = Int(truncatingIfNeeded: outer)
        let innerChanged = innerKey != lastInnerKey, outerChanged = outerKey != lastOuterKey
        if (innerChanged || outerChanged) && hasPreLayerDrawing { containing?.markDirty() }
        if innerChanged { for l in layers { l.markDirty() } } else if moved != lastMovedKey { offsetInsideLayersMoved() }
        lastMovedKey = moved
        lastInnerKey = innerKey
        lastOuterKey = outerKey
    }

    /// What an `offset { }`, `animateBounds` or a shared element moves lies in the recording of the layers outside it; a layer inside it only gets another matrix.
    private func offsetInsideLayersMoved() {
        var inside = false
        for k in modifier.elements.indices.reversed() {
            if inside, k < slots.count { slots[k]?.layer?.markDirty(); slots[k]?.inner?.markDirty() }
            switch modifier.elements[k] {
            case .offsetBlock, .absoluteOffsetBlock, .animateBounds, .sharedBounds: inside = true
            default: break
            }
        }
        if inside, hasOwnDrawing { isolationLayer?.markDirty() }
    }
    private var hasOwnDrawing: Bool {
        if case .layout = kind { return modifier.elements.contains { e in if case .node = e { return true }; return e.isDraw } }
        return true
    }

    /// Runs a placement block over `children`: those it leaves out are no longer placed, and a state it reads places again.
    func place(_ children: [LayoutNode], _ ctx: MeasureContext, _ block: () -> Void) {
        for ch in children { ch.placeMark = false }
        ctx.observer.placement(self, block)
        for ch in children where !ctx.lookahead && ch.isPlaced != ch.placeMark {
            ch.isPlaced = ch.placeMark; ch.invalidateAllDrawing()
            if !ch.isPlaced { ch.forgetPlacement() }
        }
    }

    func placeContent(_ o: CGPoint, _ size: CGSize, _ ctx: MeasureContext) {
        switch kind {
        case .layout:
            for g in layoutChildren where g.kind == .layoutGroup { g.placeAsGroup(CGRect(origin: o, size: size)) }
            #if os(Android) || os(Linux)
            // A layout bigger than it may be sits centred on the size its parent sees.
            var o = o; let width = layoutResult?.width ?? size.width
            if let r = layoutResult, r.width != size.width || r.height != size.height {
                func half(_ v: CGFloat) -> CGFloat { ((v * PixelGrid.scale).rounded() / 2).rounded(.towardZero) / PixelGrid.scale }
                o.x += half(size.width - r.width); o.y += half(size.height - r.height)
            }
            #else
            let width = size.width
            #endif
            if let block = layoutResult?.placement {
                var placed = layoutChildren       // one array per child only where there are groups
                if placed.contains(where: { $0.kind == .layoutGroup }) { placed = placed.flatMap { $0.kind == .layoutGroup ? $0.layoutChildren : [$0] } }
                let scope = PlacementScope(origin: o, parentWidth: width, layoutDirection: layoutDirection, ctx: ctx,
                                           dryRun: false, parent: self)
                place(placed, ctx) { scope.run(block) }
            }
        case .subcompose(let host):
            host.place(o, size, ctx, node: self)
        case .lazyColumn:
            let d = lazyHost.map { h in ctx.observer.placement(self) { PixelGrid.round(h.state?.overscrollDisplacement ?? 0) } } ?? 0
            let v = lazyHost?.vertical ?? true
            lazyHost?.place(at: CGPoint(x: o.x + (v ? 0 : d), y: o.y + (v ? d : 0)), ctx)
        case .text:
            if let layout = textLayout {
                for ch in layoutChildren {
                    let r = linkBounds(ch, layout) ?? .zero
                    ch.place(at: CGPoint(x: o.x + r.minX, y: o.y + r.minY), ctx)
                }
            }
        case .spacer, .layoutGroup:
            break
        default:
            let list = layoutChildren
            let positions = childPositions(size)
            for (i, ch) in list.enumerated() {
                ch.place(at: CGPoint(x: o.x + positions[i].x, y: o.y + positions[i].y), ctx)
            }
        }
    }

    /// Positions of box/row/column children relative to the content origin (RTL mirrored).
    func childPositions(_ size: CGSize) -> [CGPoint] {
        let list = layoutChildren
        let rtl = layoutDirection == .rtl
        func mirror(_ x: CGFloat, _ w: CGFloat) -> CGFloat { rtl ? size.width - w - x : x }
        switch kind {
        case .box(let boxAlign, _):
            if let host = lazyItemOf { return host.itemPositions(list.map(\.measured), in: size, rtl: rtl) }
            return list.map { ch in
                let a = ch.modifier.parentAlignment ?? boxAlign
                return a.align(ch.measured, size, layoutDirection)
            }
        case .row(let arrangement, let va):
            let xs = arrangement.placed(size.width, list.map { $0.measured.width }, layoutDirection)
            let extent = hasAlignByChild ? baselineExtent(list, horizontal: true) : nil
            return list.enumerated().map { i, ch in
                let y: CGFloat
                if let line = ch.modifier.alignByLine, let (above, _) = extent, let b = ch.alignmentLinePosition(line) {
                    y = above - b
                } else if ch.modifier.alignByLine != nil {      // a child without the line is at the top, as Compose's
                    y = 0
                } else {
                    let v = ch.modifier.parentAlignment?.v ?? va
                    y = v.align(ch.measured.height, size.height)
                }
                return CGPoint(x: arrangement.absolute ? xs[i] : mirror(xs[i], ch.measured.width), y: y)
            }
        case .column(let arrangement, let ha):
            let ys = arrangement.arrange(size.height, list.map { $0.measured.height })
            let extent = hasAlignByChild ? baselineExtent(list, horizontal: false) : nil
            return list.enumerated().map { i, ch in
                if let line = ch.modifier.alignByLine, let (before, _) = extent, let x = ch.alignmentLinePosition(line) {
                    return CGPoint(x: mirror(before - x, ch.measured.width), y: ys[i])
                }
                if ch.modifier.alignByLine != nil { return CGPoint(x: 0, y: ys[i]) }
                let h = ch.modifier.parentAlignment?.h ?? ha
                return CGPoint(x: h.align(ch.measured.width, size.width, layoutDirection), y: ys[i])
            }
        default:
            return list.map { $0.frame.origin.applying(.init(translationX: -contentRect.minX, y: -contentRect.minY)) }
        }
    }

    /// For a Row or Column with `alignBy` children: the largest distance before and after the shared line.
    func baselineExtent(_ list: [LayoutNode], horizontal row: Bool) -> (CGFloat, CGFloat)? {
        var above: CGFloat = 0, below: CGFloat = 0, any = false
        for ch in list {
            guard let line = ch.modifier.alignByLine, let b = ch.alignmentLinePosition(line) else { continue }
            above = max(above, b); below = max(below, (row ? ch.measured.height : ch.measured.width) - b); any = true
        }
        return any ? (above, below) : nil
    }

    /// Requests layout on the next frame (running bounds animations).
    func requestLayoutNextFrame() {
        DispatchQueue.main.async { [weak self] in self?.requestLayout() }
    }

    /// Bounds of the modifier element at chain position `k` (k == count: the content), root coordinates.
    package func elementRect(_ k: Int) -> CGRect {
        guard k < chainOffsets.count, k < chainSizes.count else { return frame }
        return CGRect(origin: CGPoint(x: frame.minX + chainOffsets[k].x, y: frame.minY + chainOffsets[k].y),
                      size: chainSizes[k])
    }

    var contentRect: CGRect { elementRect(modifier.elements.count) }

    /// Every layer holding some of this node's drawing.
    package func invalidateAllDrawing() {
        containingLayer?.markDirty()
        markLayersDirty()
    }

    /// `layers`, each marked, with no list made.
    private func markLayersDirty() {
        isolationLayer?.markDirty()
        if hasSlots { for s in slots { s?.layer?.markDirty(); s?.inner?.markDirty() } }
    }

    // MARK: Recording (draw phase)

    /// Called while recording the layer that contains this node.
    func record(into r: Recorder, layerOrigin: CGPoint, _ ctx: RecordContext) {
        if sharedRender != .normal { return }        // hidden, or drawn by the SharedTransitionLayout overlay
        if let g = placementGraphics?[-1] {
            let rect = frame.offsetBy(dx: -layerOrigin.x, dy: -layerOrigin.y)
            record(through: g, r, rect) {
                if let iso = isolationLayer { r.addLayer(iso) } else { recordChain(0, r, layerOrigin, ctx) }
            }
            return
        }
        if let iso = isolationLayer {
            r.addLayer(iso)
            return
        }
        recordChain(0, r, layerOrigin, ctx)
    }

    /// The layer a scroll container's content is clipped in, and which way it scrolls.
    func scrollLayer(_ state: ScrollState) -> RenderNode? { scrollElement(state).flatMap { $0 < slots.count ? slots[$0]?.layer : nil } }
    func scrollsVertically(_ state: ScrollState) -> Bool {
        if let k = scrollElement(state), case .scroll(_, let vertical) = modifier.elements[k] { return vertical }
        return true
    }
    private func scrollElement(_ state: ScrollState) -> Int? {
        modifier.elements.firstIndex { if case .scroll(let s, _) = $0 { return s === state }; return false }
    }

    /// Records one of this node's own layers.
    func recordLayer(_ layer: RenderNode, into r: Recorder, _ ctx: RecordContext) {
        let origin = layer.bounds.origin
        #if os(Android)   // Android only
        // Modifier.overscroll's effect bends the layer that comes right after it.
        if case .element(let k) = layer.role, k > 0, let n = slots[k - 1]?.custom as? OverscrollNode, let e = n.effect as? LayerOverscrollEffect {
            e.attach(to: self, layer: layer, vertical: n.vertical)
        }
        if layer.edges != 0 { r.put(Op.edges); r.put(layer.edges) }
        #endif
        switch layer.role {
        case .isolation:
            recordChain(0, r, origin, ctx)
        case .element(let k):
            if let inner = slots[k]?.inner { r.addLayer(inner) } else { recordChain(k + 1, r, origin, ctx) }
        case .scrollContent(let k):
            recordChain(k + 1, r, origin, ctx)
        }
    }

    func recordChain(_ start: Int, _ r: Recorder, _ origin: CGPoint, _ ctx: RecordContext) {
        let elems = modifier.elements
        var k = start
        func local(_ rect: CGRect) -> CGRect { rect.offsetBy(dx: -origin.x, dy: -origin.y) }
        while k < elems.count {
            if let u = unplacedAt, k > u { return }
            let rect = local(elementRect(k))
            switch elems[k] {
            case let .background(brush, shape):
                r.addShape(rect, shape: resolved(shape, element: k), brush: brush, layoutDirection: layoutDirection)
            case let .border(width, brush, shape) where width >= 0:
                // As Compose's Border.kt: over the content and over the backgrounds that follow. No width is a hairline: one pixel.
                recordChain(k + 1, r, origin, ctx)
                // A shape's own outline may be larger than the element: the recorder holds the width to the outline's bounds.
                r.addShape(rect, shape: resolved(shape, element: k), brush: brush, stroke: width == 0 ? 1 / PixelGrid.scale : PixelGrid.border(width, shape.isFreeForm ? CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude) : rect.size), layoutDirection: layoutDirection)
                return
            case let .shadow(elevation, shape, color):
                if elevation > 0 {
                    let spread = rect.offsetBy(dx: 0, dy: elevation * 0.5).insetBy(dx: -elevation * 0.25, dy: -elevation * 0.25)
                    let shape = resolved(shape, element: k)
                    var corners = simd_abs(shape.radii(for: rect.size, layoutDirection))
                    if shape.isFreeForm, let free = shape.freeOutline(size: rect.size, layoutDirection: layoutDirection) { corners = free.ovalShadowRadii }
                    let radii = corners + SIMD4(repeating: Float(elevation * 0.25))
                    r.addRect(spread, brush: .solid(color), radii: radii, softEdge: elevation, cornerStyle: shape.cornerStyle)
                }
            case .drawBehind(let block):
                r.element = (self, k)
                block.fn(DrawScope(recorder: r, origin: rect.origin, size: rect.size))
                r.element = nil
            case .drawWithContent(let block):
                let next = k + 1
                block.fn(ContentDrawScope(recorder: r, origin: rect.origin, size: rect.size) { [unowned self] in
                    self.recordChain(next, r, origin, ctx)
                })
                return
            case .drawWithCache(let build):
                guard let cache = slots[k]?.cache, let layer = ctx.layer else { break }
                let result = cache.resolve(DrawScope(recorder: r, origin: rect.origin, size: rect.size), self,
                                           { b in ctx.observer.drawCache(cache, layer: layer, b) }, build.fn)
                if let behind = result?.behind {
                    behind(DrawScope(recorder: r, origin: rect.origin, size: rect.size))
                } else if let withContent = result?.withContent {
                    let next = k + 1
                    withContent(ContentDrawScope(recorder: r, origin: rect.origin, size: rect.size) { [unowned self] in
                        self.recordChain(next, r, origin, ctx)
                    })
                    return
                }
            case .graphicsLayer, .graphicsLayerBlock, .scroll:
                if let l = slots[k]?.layer { r.addLayer(l) }
                return
            case .node:
                if let n = slots[k]?.custom, n.kinds.contains(.draw) {
                    let next = k + 1
                    // A node that draws itself, as most do: no list of one is made.
                    if let d = n as? DrawModifierNode {
                        d.draw(ContentDrawScope(recorder: r, origin: rect.origin, size: rect.size) { self.recordDrawn(next, r, origin, ctx) })
                    } else {
                        recordDelegates(n.drawNodes, 0, next, rect, r, origin, ctx)
                    }
                    return
                }
                if let l = placementLayer(at: k) { r.addLayer(l); return }
                if let g = placementGraphics?[k] { record(through: g, r, local(elementRect(k + 1))) { recordChain(k + 1, r, origin, ctx) }; return }
            case .layout, .approachLayout:
                if let l = placementLayer(at: k) { r.addLayer(l); return }
                if let g = placementGraphics?[k] { record(through: g, r, local(elementRect(k + 1))) { recordChain(k + 1, r, origin, ctx) }; return }
            default:
                break
            }
            k += 1
        }
        if unplacedAt != nil { return }
        if case .text = kind, let box = textBox, let layout = textLayout {
            let rect = local(contentRect)
            #if os(Android) || os(Linux)
            let clips = box.payload.overflow != .visible      // Compose's: an ellipsis text that still doesn't fit is cut too
            #else
            let clips = box.payload.overflow == .clip
            #endif
            let clip = clips && layout.hasVisualOverflow ? rect.size : nil
            r.addTextLayout(layout, origin: rect.origin, color: box.payload.drawColor(), clipSize: clip, paint: TextPaint(box.payload.style))
        }
        for ch in drawOrder { ch.record(into: r, layerOrigin: origin, ctx) }
        if let scope = sharedOverlayScope { scope.recordOverlay(into: r) }
        if LayoutNode.showsBounds { r.addRect(local(frame), brush: .solid(Color(1, 0, 0)), radii: .zero, stroke: 1 / PixelGrid.scale) }
    }

    /// A delegating node's delegates draw in their order, each around the next.
    private func recordDelegates(_ drawing: [DrawModifierNode], _ i: Int, _ next: Int, _ rect: CGRect, _ r: Recorder, _ origin: CGPoint, _ ctx: RecordContext) {
        guard i < drawing.count else { return recordDrawn(next, r, origin, ctx) }
        drawing[i].draw(ContentDrawScope(recorder: r, origin: rect.origin, size: rect.size) { self.recordDelegates(drawing, i + 1, next, rect, r, origin, ctx) })
    }

    /// What is inside the drawing node before `next`.
    private func recordDrawn(_ next: Int, _ r: Recorder, _ origin: CGPoint, _ ctx: RecordContext) {
        if let l = placementLayer(at: next - 1) { r.addLayer(l); return }
        recordChain(next, r, origin, ctx)
    }

    // MARK: Hit testing

    /// What a press landed on; two hits are the same target when node and chain index match.
    struct ClickTarget {
        let callback: Callback
        let node: ObjectIdentifier
        let index: Int
        func same(_ o: ClickTarget?) -> Bool { o.map { $0.node == node && $0.index == index } ?? false }
    }

    func hitTestClick(_ p0: CGPoint) -> ClickTarget? {
        if transformLayer?.props.clip == true, !frame.contains(p0) { return nil }
        let p = transformLayer.map { $0.untransform(p0) } ?? p0
        if transformLayer?.clipsOut(p) == true { return nil }
        let elems = modifier.elements
        let inner = mapThroughLayers(p, upTo: elems.count)
        for ch in drawOrder.reversed() {
            if let t = ch.hitTestClick(inner) { return t }
        }
        let id = ObjectIdentifier(self)
        for k in stride(from: min(elems.count - 1, unplacedAt ?? .max), through: 0, by: -1) {
            let q = mapThroughLayers(p, upTo: k)
            guard elementRect(k).contains(q) else { continue }
            switch elems[k] {
            case let .clickable(cb, enabled, _, _) where enabled:
                return ClickTarget(callback: cb, node: id, index: k)
            case .onTap(let l):
                let local = CGPoint(x: q.x - frame.minX, y: q.y - frame.minY)
                return ClickTarget(callback: Callback { l.fn(local) }, node: id, index: k)
            case .node:
                if let pn = slots[k]?.custom?.firstNode(PointerInputModifierNode.self) {
                    let local = CGPoint(x: q.x - frame.minX, y: q.y - frame.minY)
                    return ClickTarget(callback: Callback { _ = pn.onTap(at: local) }, node: id, index: k)
                }
            default: break
            }
        }
        return nil
    }

    func scrollable(at p0: CGPoint, vertical: Bool) -> Scrollable? { scrollHit(at: p0, vertical: vertical)[vertical]?.target }

    /// The innermost scroll containers under `p0`, both directions found in one walk; `vertical`: only this one is asked for.
    func scrollHit(at p0: CGPoint, vertical: Bool? = nil) -> ScrollHit {
        #if os(Android) || os(Linux)
        // Scrolling follows the touch: what takes it keeps it from the siblings drawn below (HitTestResult.hitInMinimumTouchTarget).
        // Who takes it is found once for all levels.
        let memo = HitMemo()
        _ = pointerHitPath(p0, memo: memo)
        return scrollHit(at: p0, vertical: nil, memo)
        #else
        return scrollHit(at: p0, vertical: vertical, nil)
        #endif
    }
    private func scrollHit(at p0: CGPoint, vertical: Bool?, _ touched: HitMemo?) -> ScrollHit {
        var hit = ScrollHit()
        if transformLayer?.props.clip == true, !frame.contains(p0) { return hit }
        let p = transformLayer.map { $0.untransform(p0) } ?? p0
        if transformLayer?.clipsOut(p) == true { return hit }
        let inner = mapThroughLayers(p, upTo: modifier.elements.count)
        if !clippedOut(p) {
            for ch in drawOrder.reversed() {
                let found = ch.scrollHit(at: inner, vertical: vertical, touched)
                if hit.vertical == nil { hit.vertical = found.vertical }
                if hit.horizontal == nil { hit.horizontal = found.horizontal }
                if hit.has(vertical) { return hit }
                if let touched {
                    let any = found.vertical != nil || found.horizontal != nil
                    if touched.shares[ObjectIdentifier(ch)].map({ !$0 }) ?? any { break }
                }
            }
        }
        if case .lazyColumn = kind, unplacedAt == nil, let host = lazyHost, vertical == nil || vertical == host.vertical, hit[host.vertical] == nil,
           frame.contains(p), host.userScrollEnabled, let target = host.state?.onScreen { hit[host.vertical] = (target, self) }
        // Modifier.scrollable nodes and verticalScroll/horizontalScroll elements, innermost first.
        let elems = modifier.elements
        for k in elems.indices.reversed() where k <= unplacedAt ?? .max {
            switch elems[k] {
            case let .scroll(state, v):
                if vertical == nil || v == vertical, hit[v] == nil, state.scrollEnabled, elementRect(k).contains(mapThroughLayers(p, upTo: k)) { hit[v] = (state.onScreen, self) }
            case .node:
                if let n = slots[k]?.custom?.firstNode(ScrollableModifierNode.self), n.enabled, vertical == nil || n.vertical == vertical, hit[n.vertical] == nil,
                   elementRect(k).contains(mapThroughLayers(p, upTo: k)) { hit[n.vertical] = (n.target, self) }
            default: break
            }
        }
        return hit
    }
}

/// The innermost scroll container of each direction under a point, and the node it belongs to.
struct ScrollHit {
    typealias Found = (target: Scrollable, owner: LayoutNode)
    var vertical: Found?, horizontal: Found?
    subscript(_ v: Bool) -> Found? {
        get { v ? vertical : horizontal }
        set { if v { vertical = newValue } else { horizontal = newValue } }
    }
    /// Nil: both.
    func has(_ v: Bool?) -> Bool { v.map { self[$0] != nil } ?? (vertical != nil && horizontal != nil) }
}

/// Per-recording context: the observer for draw-phase reads and the layer being recorded.
struct RecordContext {
    let observer: OwnerObserver
    let layer: RenderNode?
}

/// Applies the composer's change list to a LayoutNode tree.
extension LayoutNode: MovableContentNode {
    public func movableContentDiscarded() {
        if parent == nil { detachModifiers(from: nil) }
    }
}

final class LayoutNodeApplier: MovableNodeApplier {
    unowned let root: LayoutNode
    init(root: LayoutNode) { self.root = root }

    func insert(parent: AnyObject, index: Int, node: AnyObject) {
        (parent as! LayoutNode).insertChild(node as! LayoutNode, at: index)
    }
    func remove(parent: AnyObject, index: Int, count: Int) {
        (parent as! LayoutNode).removeChildren(at: index, count: count)
    }
    func move(parent: AnyObject, from: Int, to: Int, count: Int) {
        (parent as! LayoutNode).moveChildren(from: from, to: to, count: count)
    }
    func unlinkForMove(parent: AnyObject, index: Int, count: Int) {
        (parent as! LayoutNode).unlinkChildren(at: index, count: count)
    }
    func clear() {
        root.removeChildren(at: 0, count: root.children.count)
    }
}
#endif
