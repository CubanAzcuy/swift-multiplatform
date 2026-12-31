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

/// Identity box for closures stored in modifiers. Created through the composer at the call site, so the
/// same box comes back every recomposition (its `fn` refreshed on apply): modifiers holding lambdas stay
/// Equatable and composables taking them can skip.
public typealias Lambda<F> = LambdaBox<F>

func memoLambda<F>(_ file: StaticString, _ line: UInt, _ column: UInt, _ fn: F) -> Lambda<F> {
    guard let c = Composer.current else { return LambdaBox(fn) }
    return c.rememberLambda(siteKey(file, line, column), fn)
}

// MARK: - Modifier.Node API (custom modifiers)

/// What a node takes part in (Compose's `kindSet`): looked at before any cast, which would cost more than most nodes' whole share of a
/// measure or placement.
struct ModifierNodeKinds: OptionSet {
    let rawValue: UInt16
    static let layout = ModifierNodeKinds(rawValue: 1), approach = ModifierNodeKinds(rawValue: 2), layoutAware = ModifierNodeKinds(rawValue: 4)
    static let globalPosition = ModifierNodeKinds(rawValue: 8), measuredSize = ModifierNodeKinds(rawValue: 16), draw = ModifierNodeKinds(rawValue: 32)
    static let parentData = ModifierNodeKinds(rawValue: 64), locals = ModifierNodeKinds(rawValue: 128), unplaced = ModifierNodeKinds(rawValue: 256)
    static let beyondBounds = ModifierNodeKinds(rawValue: 512), lookaheadAware = ModifierNodeKinds(rawValue: 1024)

    init(rawValue: UInt16) { self.rawValue = rawValue }
    /// Of `node` alone, without what it delegates to.
    init(of node: ModifierNode) {
        var k: ModifierNodeKinds = []
        if node is LayoutModifierNode { k.insert(.layout); if node is ApproachLayoutModifierNode { k.insert(.approach) } }
        if node is MeasuredSizeAwareModifierNode { k.insert(.measuredSize); if node is LayoutAwareModifierNode { k.insert(.layoutAware) } }
        if node is GlobalPositionAwareModifierNode { k.insert(.globalPosition) }
        if node is DrawModifierNode { k.insert(.draw) }
        if node is ParentDataModifierNode { k.insert(.parentData) }
        if node is CompositionLocalConsumerModifierNode { k.insert(.locals) }
        if node is UnplacedAwareModifierNode { k.insert(.unplaced) }
        if node is BeyondBoundsLayoutProviderModifierNode { k.insert(.beyondBounds) }
        if node is LookaheadAwareModifierNode { k.insert(.lookaheadAware) }
        self = k
    }
}

/// What needs the root of a node that has none yet: the node is in movable content between two places. Compose attaches such a node only
/// when it is in the tree again.
struct RootWait {
    private weak var node: ModifierNode?
    private let run: (LayoutOwner) -> Void
    nonisolated(unsafe) private static var waiting: [RootWait] = []

    /// Runs `run` with the root of `node`, at once or when it has one. A node that is detached by then is dropped.
    static func whenRooted(_ node: ModifierNode, _ run: @escaping (LayoutOwner) -> Void) {
        if let root = node.owner?.rootOwner { run(root) } else { waiting.append(RootWait(node: node, run: run)) }
    }

    /// Takes in those whose node has a root now. Called when nodes are put into a layout.
    static func admit() {
        guard !waiting.isEmpty else { return }
        let all = waiting
        waiting = []
        for w in all {
            guard let node = w.node, node.isAttached else { continue }
            whenRooted(node, w.run)
        }
    }
}

/// Base class for custom modifier nodes (Compose's `Modifier.Node`). Nodes persist across recompositions
/// while their element type stays at the same chain position; `update` receives new parameters.
/// Capabilities are protocols, as in Compose: LayoutModifierNode, DrawModifierNode,
/// PointerInputModifierNode, SemanticsModifierNode, FocusTargetModifierNode, KeyInputModifierNode,
/// LayoutAwareModifierNode, GlobalPositionAwareModifierNode, ParentDataModifierNode, TraversableNode,
/// CompositionLocalConsumerModifierNode, ObserverModifierNode. `DelegatingNode` composes nodes.
open class ModifierNode {
    @WeakNode package var owner: LayoutNode?
    /// Set for nodes created through `delegate(_:)`.
    weak var delegatingParent: DelegatingNode?
    public private(set) var isAttached = false
    /// What a LayoutAwareModifierNode was told last.
    var remeasuredSize: CGSize?
    private var knownKinds: ModifierNodeKinds?
    /// What this node and everything it delegates to take part in.
    final var kinds: ModifierNodeKinds {
        if let knownKinds { return knownKinds }
        var k = ModifierNodeKinds(of: self)
        if let d = self as? DelegatingNode { for c in d.delegates { k.formUnion(c.kinds) } }
        knownKinds = k
        return k
    }
    fileprivate final func delegatesChanged() { knownKinds = nil; delegatingParent?.delegatesChanged() }
    public init() {}
    /// Whether an update of this node measures or draws again by itself, by what the node takes part in. A node that says no calls
    /// `invalidateMeasurement()`, `invalidateDraw()` and the like in its element's `update` for what really changed.
    open var shouldAutoInvalidate: Bool { true }
    open func onAttach() {}
    open func onDetach() {}
    /// Who has this node on a pointer's hit path, to take it off when it leaves (Compose's `detachedListener`).
    var detachedListener: (() -> Void)?
    /// Called when the node's layout node is reused for different content (lazy item recycling),
    /// before the new content's `update`: clear per-item state here.
    open func onReset() {}
    /// The density or the font size changed.
    open func onDensityChange() {}
    open func onLayoutDirectionChange() {}
    var placementHandle: RegistrationHandle?

    /// Compose's `Modifier.Node.coroutineScope`: tasks cancelled when the node detaches, on the frame clock of the node's view.
    public var coroutineScope: TaskScope {
        tasks.clock = owner?.rootOwner?.frameClock
        return tasks
    }
    private lazy var tasks = TaskScope()

    /// Re-record this node's drawing (draw phase only).
    public func invalidateDraw() { owner?.invalidateDraw(of: self) }
    /// Re-measure and re-place.
    public func invalidateMeasurement() { owner?.requestLayout() }
    /// Re-place. There is no placement-only pass yet: the node is measured again too.
    public func invalidatePlacement() { owner?.requestLayout() }
    /// Semantics changed: refresh the accessibility tree.
    public func invalidateSemantics() { owner?.invalidateSemantics() }
    /// Parent data changed: the parent layout measures again.
    public func invalidateParentData() { owner?.parent?.requestLayout() }
    /// Runs once the changes of this composition are applied.
    /// In movable content that is on its way to another place it waits until the node has a root again.
    public func sideEffect(_ effect: @escaping () -> Void) {
        guard isAttached else { preconditionFailure("sideEffect on a node that isn't attached") }
        RootWait.whenRooted(self) { $0.modifierLocalManager.onEndApplyChanges(effect) }
    }
    /// Whether an update of it asks for a new layout (Compose's autoInvalidateUpdatedNode).
    var updateMeasures: Bool {
        guard shouldAutoInvalidate, !kinds.isDisjoint(with: [.layout, .parentData, .measuredSize, .globalPosition, .unplaced, .beyondBounds]) else { return false }
        return anyFlattened { $0.shouldAutoInvalidate && ($0 is LayoutModifierNode || $0 is ParentDataModifierNode || $0 is MeasuredSizeAwareModifierNode
            || $0 is GlobalPositionAwareModifierNode || $0 is UnplacedAwareModifierNode || $0 is BeyondBoundsLayoutProviderModifierNode) }
    }
    /// Size of the node this modifier is attached to, from the last layout.
    public var nodeSize: CGSize { owner?.measuredSize ?? .zero }
    /// Layout direction of the node (Compose's `requireLayoutDirection()`).
    public var layoutDirection: LayoutDirection { owner?.layoutDirection ?? .ltr }
    /// Where the last placement put this modifier: inside those before it, around those after it.
    public var coordinates: LayoutCoordinates? { owner.map { $0.chainCoordinates($0.chainIndex(of: self)) } }

    func attach(to node: LayoutNode) {
        owner = node
        isAttached = true
        node.reachingOwner {
            if let d = self as? DelegatingNode { for c in d.delegates { c.attach(to: node) } }
            noteFocus()
            announceProvidedValues()
            if self is UnplacedAwareModifierNode { placementHandle = RectWatch.watchPlacement(self) }
            onAttach()
        }
    }

    /// Readers below hear of a provider of `providedValues` that came or goes.
    private func announceProvidedValues() {
        guard let p = self as? ModifierLocalModifierNode else { return }
        for id in p.providedValues.values.keys { owner?.rootOwner?.modifierLocalManager.updatedProvider(owner, id) }
    }

    /// What has to do with the focus is looked at once the composition is applied (Compose's autoInvalidateNode).
    func noteFocus() {
        guard self is FocusEventModifierNode || self is FocusPropertiesModifierNode, let o = focusOwner else { return }
        if let e = self as? FocusEventModifierNode { o.scheduleInvalidation(e) } else if o.focused != nil { o.scheduleInvalidation() }
    }

    /// The row it is in shows another item: itself, then what it delegated.
    func reset() {
        onReset()
        if let d = self as? DelegatingNode { for c in d.delegates { c.reset() } }
    }

    func detach() {
        onDetach()      // itself first, as in Compose: what it delegated is still there
        announceProvidedValues()
        if let d = self as? DelegatingNode { for c in d.delegates where c.isAttached { c.detach() } }
        placementHandle?.unregister(); placementHandle = nil
        coroutineScope.cancelAll()
        if self is ObserverModifierNode { ModifierNodeObserver.shared.observer.clear(self) }
        isAttached = false
        remeasuredSize = nil
        owner = nil
        if let detachedListener { self.detachedListener = nil; detachedListener() }
    }

    /// First node of type `T` among this node and its delegates (depth first), without allocating
    /// (hot path: measure, placement and hit testing).
    @inline(__always)
    func firstNode<T>(_ type: T.Type, _ kind: ModifierNodeKinds) -> T? { kinds.contains(kind) ? firstNode(type) : nil }
    @inline(__always)
    func firstNode<T>(_ type: T.Type) -> T? {
        if let t = self as? T { return t }
        guard let d = self as? DelegatingNode else { return nil }
        for x in d.delegates { if let t = x.firstNode(type) { return t } }
        return nil
    }

    /// What draws here: the node itself, or its delegates in their order when it doesn't draw.
    var drawNodes: [DrawModifierNode] {
        guard kinds.contains(.draw) else { return [] }
        if let d = self as? DrawModifierNode { return [d] }
        return (self as? DelegatingNode)?.delegates.flatMap(\.drawNodes) ?? []
    }

    /// This node and, for a DelegatingNode, every delegate (depth first).
    package var flattened: [ModifierNode] {
        var out: [ModifierNode] = []
        appendFlattened(to: &out)
        return out
    }
    func appendFlattened(to out: inout [ModifierNode]) {
        out.append(self)
        if let d = self as? DelegatingNode { for n in d.delegates { n.appendFlattened(to: &out) } }
    }
    /// `flattened.contains`, with no array made.
    func anyFlattened(_ match: (ModifierNode) -> Bool) -> Bool {
        match(self) || (self as? DelegatingNode)?.delegates.contains { $0.anyFlattened(match) } == true
    }
}

/// Compose's DelegatingNode: one element whose behaviour comes from several nodes
/// (`clickable` = focusable + hoverable + pointer input + semantics).
open class DelegatingNode: ModifierNode {
    public private(set) var delegates: [ModifierNode] = []

    /// Adds `node` as a delegate; it shares this node's lifecycle and position in the chain.
    @discardableResult
    public func delegate<T: ModifierNode>(_ node: T) -> T {
        precondition(node.delegatingParent == nil || node.delegatingParent === self, "Cannot delegate to an already delegated node")
        if node.delegatingParent === self { return node }
        node.delegatingParent = self
        delegates.append(node)
        delegatesChanged()
        if isAttached, let owner { node.attach(to: owner); owner.updateCanShift(); autoInvalidate(node) }
        owner?.invalidateSemantics()
        return node
    }

    public func undelegate(_ node: ModifierNode) {
        guard let i = delegates.firstIndex(where: { $0 === node }) else { return }
        delegates.remove(at: i)
        delegatesChanged()
        if node.isAttached { autoInvalidate(node); node.detach(); owner?.updateCanShift() }
        node.delegatingParent = nil
        owner?.invalidateSemantics()
    }

    /// What a delegate that came or went takes part in is done again (Compose's autoInvalidateInsertedNode).
    private func autoInvalidate(_ node: ModifierNode) {
        for n in node.flattened {
            if n is LayoutModifierNode { invalidateMeasurement() }
            if n is DrawModifierNode { invalidateDraw() }
            if n is ParentDataModifierNode { invalidateParentData() }
        }
    }
}

/// Size and alignment lines of a measured child. Inside a `layout(width, height) { }` placement block
/// call `place`/`placeRelative`/`placeWithLayer`, as in Compose.
/// Compose's Measured: what an `alignBy { }` block is given. `Placeable` is one.
public protocol Measured {
    var width: CGFloat { get }
    var height: CGFloat { get }
    var measuredWidth: CGFloat { get }
    var measuredHeight: CGFloat { get }
    var parentData: Any? { get }
    subscript(line: AlignmentLine) -> CGFloat? { get }
}

public struct Placeable: Measured {
    public let width: CGFloat
    public let height: CGFloat
    enum Target { case node(LayoutNode), chain(Chain, Int) }
    /// The node whose own modifier measured its content. That node keeps the modifier's placement block, which keeps this: not owned, or
    /// the node would never be freed.
    struct Chain { unowned let node: LayoutNode }
    let target: Target?

    private let measured: CGSize?

    public init(width: CGFloat, height: CGFloat) { self.width = width; self.height = height; target = nil; measured = nil }
    init(width: CGFloat, height: CGFloat, target: Target, measured: CGSize? = nil) {
        self.width = width; self.height = height; self.target = target; self.measured = measured
    }

    public var parentData: Any? {
        if case .node(let n)? = target { return n.parentDataValue }
        return nil
    }

    /// What the child measured to; `width` and `height` are that held to the constraints it was given.
    public var measuredWidth: CGFloat { measured?.width ?? width }
    public var measuredHeight: CGFloat { measured?.height ?? height }
    public var size: CGSize { CGSize(width: width, height: height) }

    /// Position of `line` from the top (horizontal lines) or start (vertical lines); nil if the child
    /// doesn't provide it (Compose's `AlignmentLine.Unspecified`).
    public subscript(line: AlignmentLine) -> CGFloat? {
        switch target {
        case .node(let n)?: return n.alignmentLinePosition(line)
        case .chain(let c, let k)?: return c.node.chainAlignmentLine(from: k, line)
        case nil: return nil
        }
    }

    /// Places the child at (x, y) in the parent's coordinates. Must run inside a placement block.
    public func place(x: CGFloat, y: CGFloat, zIndex: CGFloat = 0) { place(CGPoint(x: x, y: y), zIndex: zIndex) }
    public func place(_ position: CGPoint, zIndex: CGFloat = 0) {
        PlacementScope.current?.place(self, at: position, zIndex: zIndex, layer: nil, mirror: false)
    }
    /// Like `place`, mirrored horizontally in right-to-left layouts.
    public func placeRelative(x: CGFloat, y: CGFloat, zIndex: CGFloat = 0) {
        PlacementScope.current?.place(self, at: CGPoint(x: x, y: y), zIndex: zIndex, layer: nil, mirror: true)
    }
    /// Places the child in its own graphics layer configured by `layerBlock` (drawn with that transform).
    public func placeWithLayer(x: CGFloat, y: CGFloat, zIndex: CGFloat = 0,
                               layerBlock: @escaping (inout GraphicsLayerScope) -> Void) {
        PlacementScope.current?.place(self, at: CGPoint(x: x, y: y), zIndex: zIndex, layer: layerBlock, mirror: false)
    }
    public func placeRelativeWithLayer(x: CGFloat, y: CGFloat, zIndex: CGFloat = 0,
                                       layerBlock: @escaping (inout GraphicsLayerScope) -> Void) {
        PlacementScope.current?.place(self, at: CGPoint(x: x, y: y), zIndex: zIndex, layer: layerBlock, mirror: true)
    }
    /// Compose's `placeWithLayer(position, layer)`: what the child draws is recorded into `layer`, which is drawn with its own
    /// properties (and can be drawn again elsewhere, or read back).
    public func placeWithLayer(x: CGFloat, y: CGFloat, layer: GraphicsLayer, zIndex: CGFloat = 0) {
        PlacementScope.current?.place(self, at: CGPoint(x: x, y: y), zIndex: zIndex, layer: nil, mirror: false, graphics: layer)
    }
    public func placeRelativeWithLayer(x: CGFloat, y: CGFloat, layer: GraphicsLayer, zIndex: CGFloat = 0) {
        PlacementScope.current?.place(self, at: CGPoint(x: x, y: y), zIndex: zIndex, layer: nil, mirror: true, graphics: layer)
    }
}

public protocol Measurable {
    func measure(_ constraints: Constraints) -> Placeable
    func minIntrinsicWidth(_ height: CGFloat) -> CGFloat
    func maxIntrinsicWidth(_ height: CGFloat) -> CGFloat
    func minIntrinsicHeight(_ width: CGFloat) -> CGFloat
    func maxIntrinsicHeight(_ width: CGFloat) -> CGFloat
    /// Parent data set by `ParentDataModifierNode`s on the child (Compose's `Measurable.parentData`).
    var parentData: Any? { get }
}

public extension Measurable {
    func minIntrinsicWidth(_ height: CGFloat) -> CGFloat { measure(Constraints(maxH: height)).width }
    func maxIntrinsicWidth(_ height: CGFloat) -> CGFloat { measure(Constraints(maxH: height)).width }
    func minIntrinsicHeight(_ width: CGFloat) -> CGFloat { measure(Constraints(maxW: width)).height }
    func maxIntrinsicHeight(_ width: CGFloat) -> CGFloat { measure(Constraints(maxW: width)).height }
    var parentData: Any? { nil }
    /// `Modifier.layoutId` of the child.
    var layoutId: AnyHashable? { (parentData as? LayoutIdParentData)?.layoutId }
}

/// Result of measuring: the size, alignment lines, and (Compose style) a placement block that places
/// the measured children. Modifier nodes may instead give `contentOffset` for their single child.
public struct MeasureResult {
    public var width: CGFloat
    public var height: CGFloat
    /// Where the wrapped content is placed, relative to this modifier's origin.
    public var contentOffset: CGPoint
    public var alignmentLines: [AlignmentLine: CGFloat]
    var placement: ((PlacementScope) -> Void)?
    // See Ruler.swift.
    var rulers: ((RulerScope) -> Void)?, isRulerProvided: ((Ruler) -> Bool)?, rulerProvider: ((RulerScope, Ruler) -> Void)?
    public init(width: CGFloat, height: CGFloat, contentOffset: CGPoint = .zero) {
        self.width = width; self.height = height; self.contentOffset = contentOffset
        alignmentLines = [:]; placement = nil
    }
    init(width: CGFloat, height: CGFloat, alignmentLines: [AlignmentLine: CGFloat],
         placement: @escaping (PlacementScope) -> Void) {
        self.width = width; self.height = height; contentOffset = .zero
        self.alignmentLines = alignmentLines; self.placement = placement
    }
}

/// Compose's `MeasureScope.layout(width, height, alignmentLines) { placeable.place(...) }`.
public func layout(_ width: CGFloat, _ height: CGFloat, alignmentLines: [AlignmentLine: CGFloat] = [:],
                   _ placementBlock: @escaping (PlacementScope) -> Void = { _ in }) -> MeasureResult {
    checkMeasuredSize(width, height)
    return MeasureResult(width: width, height: height, alignmentLines: alignmentLines, placement: placementBlock)
}

/// MeasureScope's check, on Android and Linux as in Compose: no side is negative (half a point of rounding aside), infinite or
/// longer than 2^24 - 1 pixels. Apple's systems take such a size, as apps have been doing.
@inline(__always) private func checkMeasuredSize(_ width: CGFloat, _ height: CGFloat) {
    #if os(Android) || os(Linux)
    let limit = 16_777_216 / PixelGrid.scale
    precondition(width >= -0.5 && height >= -0.5 && width < limit && height < limit,
                 "Size(\(width) x \(height)) is out of range. Each dimension must be between 0 and 16777215 pixels.")
    #endif
}

/// The same with rulers for what is inside (see Ruler). `rulers` runs each time this is placed.
public func layout(_ width: CGFloat, _ height: CGFloat, alignmentLines: [AlignmentLine: CGFloat] = [:], rulers: @escaping (RulerScope) -> Void,
                   _ placementBlock: @escaping (PlacementScope) -> Void) -> MeasureResult {
    checkMeasuredSize(width, height)
    var r = MeasureResult(width: width, height: height, alignmentLines: alignmentLines, placement: placementBlock)
    r.rulers = rulers
    return r
}
/// The same for many rulers: only those that are read are asked for.
public func layout(_ width: CGFloat, _ height: CGFloat, alignmentLines: [AlignmentLine: CGFloat] = [:], isRulerProvided: @escaping (Ruler) -> Bool,
                   rulerProvider: @escaping (RulerScope, Ruler) -> Void, _ placementBlock: @escaping (PlacementScope) -> Void = { _ in }) -> MeasureResult {
    checkMeasuredSize(width, height)
    var r = MeasureResult(width: width, height: height, alignmentLines: alignmentLines, placement: placementBlock)
    r.isRulerProvided = isRulerProvided; r.rulerProvider = rulerProvider
    return r
}

public protocol LayoutModifierNode: ModifierNode {
    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult
    func minIntrinsicWidth(_ measurable: Measurable, _ height: CGFloat) -> CGFloat
    func maxIntrinsicWidth(_ measurable: Measurable, _ height: CGFloat) -> CGFloat
    func minIntrinsicHeight(_ measurable: Measurable, _ width: CGFloat) -> CGFloat
    func maxIntrinsicHeight(_ measurable: Measurable, _ width: CGFloat) -> CGFloat
}

public extension LayoutModifierNode {
    /// Measures and places now (Compose's `remeasureSync`).
    func remeasureSync() { owner?.forceRemeasure() }
    /// Draws the layer this node was placed in again, its block run anew.
    func invalidateLayer() { owner?.invalidateLayer(of: self) }
    /// Another block for that layer, without placing again (Compose's `updateLayerBlock`). Nothing when it has none.
    func updateLayerBlock(_ layerBlock: ((inout GraphicsLayerScope) -> Void)?) { owner?.updateLayerBlock(layerBlock, of: self) }

    // Compose's defaults: `measure` with a stand-in that answers with its natural size, so nothing is laid out.
    func minIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat {
        measure(IntrinsicStandIn(of: m, kind: .minWidth), Constraints(maxH: height)).width
    }
    func maxIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat {
        measure(IntrinsicStandIn(of: m, kind: .maxWidth), Constraints(maxH: height)).width
    }
    func minIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat {
        measure(IntrinsicStandIn(of: m, kind: .minHeight), Constraints(maxW: width)).height
    }
    func maxIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat {
        measure(IntrinsicStandIn(of: m, kind: .maxHeight), Constraints(maxW: width)).height
    }
}

public protocol DrawModifierNode: ModifierNode {
    func draw(_ scope: ContentDrawScope)
    /// The element was measured again: what was made for the old size is out of date.
    func onMeasureResultChanged()
}
public extension DrawModifierNode {
    func onMeasureResultChanged() {}
}

/// Compose's LayoutAwareModifierNode.
public protocol LayoutAwareModifierNode: MeasuredSizeAwareModifierNode {
    func onPlaced(_ coordinates: LayoutCoordinates)
}
public extension LayoutAwareModifierNode {
    func onRemeasured(_ size: CGSize) {}
    func onPlaced(_ coordinates: LayoutCoordinates) {}
}

/// Compose's GlobalPositionAwareModifierNode.
public protocol GlobalPositionAwareModifierNode: ModifierNode {
    func onGloballyPositioned(_ coordinates: LayoutCoordinates)
}

/// Compose's ParentDataModifierNode: data the parent layout reads from `Measurable.parentData`.
/// Applied from the innermost modifier to the outermost, so outer modifiers win.
public protocol ParentDataModifierNode: ModifierNode {
    func modifyParentData(_ parentData: Any?) -> Any?
}

/// Parent data of `Modifier.layoutId`.
public protocol LayoutIdParentData { var layoutId: AnyHashable { get } }

/// Compose's CompositionLocalConsumerModifierNode: read locals at the node's position in the tree.
public protocol CompositionLocalConsumerModifierNode: ModifierNode {}
public extension CompositionLocalConsumerModifierNode {
    func currentValueOf<T>(_ local: CompositionLocal<T>) -> T {
        guard let node = owner else { return local.defaultValue }
        return local.value(in: node.compositionLocals)
    }
}

/// Compose's ObserverModifierNode: `observeReads { }` and get `onObservedReadsChanged()` when any
/// state read inside changes (reads are re-registered by calling observeReads again).
public protocol ObserverModifierNode: ModifierNode {
    func onObservedReadsChanged()
}
public extension ObserverModifierNode {
    func observeReads(_ block: () -> Void) {
        ModifierNodeObserver.shared.observeReads(self, onChanged: { [weak self] in
            if let self, self.isAttached { self.onObservedReadsChanged() }
        }, block)
    }
}

final class ModifierNodeObserver {
    static let shared = ModifierNodeObserver()
    let observer: SnapshotStateObserver
    private init() {
        observer = SnapshotStateObserver { work in
            if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
        }
        observer.start()
    }
    func observeReads(_ node: ModifierNode, onChanged: @escaping () -> Void, _ block: () -> Void) {
        observer.observeReads(node, onValueChangedForScope: { _ in onChanged() }, block)
    }
}

/// Compose's `ModifierLocal`: a value provided by a modifier node to the nodes after it and below it.
public final class ProvidableModifierLocal<T> {
    let defaultFactory: () -> T
    public init(_ defaultFactory: @escaping () -> T) { self.defaultFactory = defaultFactory }
}
public func modifierLocalOf<T>(_ defaultFactory: @escaping () -> T) -> ProvidableModifierLocal<T> {
    ProvidableModifierLocal(defaultFactory)
}

/// Compose's ModifierLocalMap: the locals a node provides, made with `modifierLocalMapOf`.
public struct ModifierLocalMap {
    var values: [ObjectIdentifier: Any] = [:]
}
/// A value of one local, for `modifierLocalMapOf`.
public struct ModifierLocalEntry {
    let id: ObjectIdentifier, value: Any
}
public extension ProvidableModifierLocal {
    /// Compose's `local to value`.
    func to(_ value: T) -> ModifierLocalEntry { ModifierLocalEntry(id: ObjectIdentifier(self), value: value) }
}
public func modifierLocalMapOf(_ entries: ModifierLocalEntry...) -> ModifierLocalMap {
    ModifierLocalMap(values: Dictionary(entries.map { ($0.id, $0.value) }, uniquingKeysWith: { $1 }))
}
/// Of locals whose values come by `provide`: until then each reads as its default.
public func modifierLocalMapOf<T>(_ keys: ProvidableModifierLocal<T>...) -> ModifierLocalMap {
    ModifierLocalMap(values: Dictionary(keys.map { (ObjectIdentifier($0), $0.defaultFactory() as Any) }, uniquingKeysWith: { $1 }))
}

/// Compose's ModifierLocalModifierNode: `provide(local, value)` and read `current(local)`.
public protocol ModifierLocalModifierNode: ModifierNode {
    var providedLocals: [ObjectIdentifier: Any] { get set }
    /// What the node provides from the start: `modifierLocalMapOf(…)`. `provide` changes a value.
    var providedValues: ModifierLocalMap { get }
}
public extension ModifierLocalModifierNode {
    var providedValues: ModifierLocalMap { ModifierLocalMap() }
    /// What is provided here under `id`, a later `provide` over what was there from the start.
    internal func provided(_ id: ObjectIdentifier) -> Any? { providedLocals[id] ?? providedValues.values[id] }
    func provide<T>(_ local: ProvidableModifierLocal<T>, _ value: T) {
        let id = ObjectIdentifier(local), old = providedLocals[id]
        providedLocals[id] = value
        func same<V: Equatable>(_ v: V) -> Bool { (old as? V) == v }
        if let v = value as? any Equatable, same(v) { return }
        owner?.rootOwner?.modifierLocalManager.updatedProvider(owner, id)
    }
    /// It is provided here no more.
    func withdraw<T>(_ local: ProvidableModifierLocal<T>) {
        guard providedLocals.removeValue(forKey: ObjectIdentifier(local)) != nil else { return }
        owner?.rootOwner?.modifierLocalManager.updatedProvider(owner, ObjectIdentifier(local))
    }
    /// Value from the nearest node before this one in the chain, or in an ancestor, that provides it.
    func current<T>(_ local: ProvidableModifierLocal<T>) -> T {
        if !isAttached { rejectArgument("modifier-local-detached", "ModifierLocal accessed from an unattached node") }
        return modifierLocal(local)
    }
}
extension ModifierNode {
    func modifierLocal<T>(_ local: ProvidableModifierLocal<T>) -> T {
        let id = ObjectIdentifier(local)
        var node = owner
        var first = true
        while let n = node {
            var before = !first
            for m in n.allModifierNodes.reversed() {
                if first, m === self { before = true; continue }
                if before, let p = m as? ModifierLocalModifierNode, let v = p.provided(id) as? T { return v }
            }
            first = false
            // A popup or dialog is a window of its own: what is around it provides nothing to it. A slot composed while its layout measures
            // (a scaffold's bar, a list's row) joins the tree after that: until then it knows who it was made for.
            node = n.isOverlay ? nil : n.parent ?? n.madeFor
        }
        return local.defaultFactory()
    }
}

/// Element that creates/updates a custom node (Compose's ModifierNodeElement).
public protocol ModifierNodeElement: Equatable {
    associatedtype Node: ModifierNode
    func create() -> Node
    func update(_ node: Node)
    /// Compose's `InspectorInfo.inspectableProperties()`; by default the element's stored properties.
    func inspectableProperties(_ info: inout InspectorInfo)
}

public extension ModifierNodeElement {
    func inspectableProperties(_ info: inout InspectorInfo) {
        info.name = String(describing: Self.self)
        for c in Mirror(reflecting: self).children { if let l = c.label { info.properties.append((l, c.value)) } }
    }
}

public struct AnyNodeElement: Equatable {
    package let typeID: ObjectIdentifier
    /// One object for the element and what is done with it: a chain makes these on every composition.
    private let box: NodeElementBox
    /// What this element marks its chain with (`composed`, glass ink): it goes where the element goes. Not part of ==.
    var marks: Modifier.Kinds = []

    init<E: ModifierNodeElement>(_ e: E) {
        typeID = ObjectIdentifier(E.self)
        box = TypedNodeElementBox(e)
    }

    var value: Any { box.value }
    /// The element, when it is an `E`: without boxing it, as `value` does.
    package func element<E>(_: E.Type) -> E? { box.element(E.self) }
    func create() -> ModifierNode { box.create() }
    func update(_ node: ModifierNode) { box.update(node) }
    func inspect() -> InspectorInfo { box.inspect() }

    public static func == (a: AnyNodeElement, b: AnyNodeElement) -> Bool { a.typeID == b.typeID && a.box.isEqual(b.box) }
}

private class NodeElementBox {
    var value: Any { () }
    func element<T>(_: T.Type) -> T? { nil }
    func create() -> ModifierNode { preconditionFailure() }
    func update(_ node: ModifierNode) {}
    func isEqual(_ other: NodeElementBox) -> Bool { false }
    func inspect() -> InspectorInfo { InspectorInfo() }
}

private final class TypedNodeElementBox<E: ModifierNodeElement>: NodeElementBox {
    private let e: E
    init(_ e: E) { self.e = e }
    override var value: Any { e }
    override func element<T>(_: T.Type) -> T? { e as? T }
    override func create() -> ModifierNode { e.create() }
    override func update(_ node: ModifierNode) { if let node = node as? E.Node { e.update(node) } }
    override func isEqual(_ other: NodeElementBox) -> Bool { (other as? TypedNodeElementBox<E>)?.e == e }
    override func inspect() -> InspectorInfo { var i = InspectorInfo(); e.inspectableProperties(&i); return i }
}

// MARK: - Modifier

/// Ordered modifier chain (outermost first), Equatable so composables taking a Modifier can skip.
public struct Modifier: Equatable {
    public typealias LayoutBlock = (Measurable, Constraints) -> MeasureResult

    /// The large kinds are `indirect`: one of them would make every element, also a height, as large as itself, and each copy with it.
    public enum Element: Equatable {
        // Layout
        case padding(EdgeInsets)
        /// start/end padding (left = start): mirrored in right-to-left layouts.
        case paddingRelative(EdgeInsets)
        case offset(x: CGFloat, y: CGFloat)
        case absoluteOffset(x: CGFloat, y: CGFloat)
        indirect case intrinsicSize(width: IntrinsicSize?, height: IntrinsicSize?, required: Bool)
        indirect case paddingFrom(AlignmentLine, before: CGFloat, after: CGFloat)
        indirect case animateBounds(BoundsTransform)
        indirect case approachLayout(ApproachSpec)
        indirect case sharedBounds(SharedElementSpec)                    // sharedElement / sharedBounds
        indirect case sharedOverlay(SharedOverlaySpec)                   // renderInSharedTransitionScopeOverlay
        indirect case skipToLookaheadSize(SkipToLookaheadSizeSpec)
        case offsetBlock(Lambda<() -> CGPoint>)                 // reads state in placement: relayout only
        case absoluteOffsetBlock(Lambda<() -> CGPoint>)         // as offsetBlock, not mirrored in right-to-left
        case sizeIn(minW: CGFloat?, maxW: CGFloat?, minH: CGFloat?, maxH: CGFloat?, enforceIncoming: Bool)
        case fillMax(width: CGFloat?, height: CGFloat?)
        case wrapContent(Alignment, unbounded: Bool, width: Bool, height: Bool)
        case aspectRatio(CGFloat, heightFirst: Bool)
        case defaultMinSize(width: CGFloat?, height: CGFloat?)
        case scroll(ScrollState, vertical: Bool)
        case layout(Lambda<LayoutBlock>)
        // Parent data
        case weight(CGFloat, fill: Bool)
        case align(Alignment)
        case matchParentSize
        case zIndex(CGFloat)
        case alignBy(AlignmentLine)
        // Layout callbacks
        case onSizeChanged(Lambda<(CGSize) -> Void>)
        case onGloballyPositioned(Lambda<(LayoutCoordinates) -> Void>)
        case onPlaced(Lambda<(LayoutCoordinates) -> Void>)
        // Draw
        indirect case background(Brush, Shape)
        indirect case border(width: CGFloat, Brush, Shape)
        indirect case shadow(elevation: CGFloat, Shape, Color)
        case drawBehind(Lambda<(DrawScope) -> Void>)
        case drawWithContent(Lambda<(ContentDrawScope) -> Void>)
        case drawWithCache(Lambda<(CacheDrawScope) -> DrawResult>)
        // Layers
        indirect case graphicsLayer(GraphicsLayerScope)
        case graphicsLayerBlock(Lambda<(inout GraphicsLayerScope) -> Void>)
        // Pointer
        indirect case clickable(Callback, enabled: Bool, label: String?, role: Role?)
        case onTap(Lambda<(CGPoint) -> Void>)
        case pointerInteropFilter(Lambda<(PlatformTouchEvent) -> Bool>)
        // Custom Modifier.Node
        indirect case node(AnyNodeElement)

        /// Elements that need persistent per-node state at their chain position.
        var needsState: Bool {
            switch self {
            case .graphicsLayer, .graphicsLayerBlock, .scroll, .drawWithCache, .node: return true
            case .layout: return true       // may get a layer from placeWithLayer
            case .approachLayout: return true       // its placement block gives a zIndex or a layer, as a layout modifier's does
            default: return false
            }
        }

        var isLayer: Bool {
            switch self {
            case .graphicsLayer, .graphicsLayerBlock, .scroll: return true
            default: return false
            }
        }

        var isDraw: Bool {
            switch self {
            case .background, .border, .shadow, .drawBehind, .drawWithContent, .drawWithCache: return true
            default: return false
            }
        }

        var affectsLayout: Bool {
            switch self {
            case .padding, .offset, .offsetBlock, .absoluteOffsetBlock, .sizeIn, .fillMax, .wrapContent, .aspectRatio, .defaultMinSize,
                 .scroll, .layout, .weight, .align, .matchParentSize, .zIndex, .paddingRelative, .absoluteOffset,
                 .intrinsicSize, .paddingFrom, .animateBounds, .approachLayout, .alignBy, .sharedBounds, .sharedOverlay,
                 .skipToLookaheadSize:
                return true
            case .node: return true          // custom nodes may measure; re-layout conservatively
            default: return false
            }
        }

        /// Another one of these leaves what is recorded as it is: a move or a new size is noticed where the node is placed
        /// (`checkRecordingKeys`), a layer's properties belong to the layer, and the rest draws nothing.
        var keepsRecording: Bool {
            switch self {
            case .padding, .paddingRelative, .offset, .absoluteOffset, .intrinsicSize, .paddingFrom, .offsetBlock, .absoluteOffsetBlock,
                 .sizeIn, .fillMax, .wrapContent, .aspectRatio, .defaultMinSize, .weight, .align, .matchParentSize, .alignBy,
                 .onSizeChanged, .onGloballyPositioned, .onPlaced, .graphicsLayer, .graphicsLayerBlock, .clickable, .onTap, .pointerInteropFilter:
                return true
            default: return false
            }
        }

        /// `other` in this one's place gives the parent nothing new (`parentDataSignature`): neither gives any, or they are nodes of one type.
        func keepsParentData(_ other: Element) -> Bool {
            if case .node = self, case .node = other { return sameKind(other) }
            return Kinds(of: self).union(Kinds(of: other)).isDisjoint(with: .parentData)
        }

        func sameKind(_ other: Element) -> Bool {
            switch (self, other) {
            case (.graphicsLayer, .graphicsLayer), (.graphicsLayerBlock, .graphicsLayerBlock),
                 (.drawWithCache, .drawWithCache), (.layout, .layout): return true
            case (.scroll(_, let a), .scroll(_, let b)): return a == b
            case (.node(let a), .node(let b)): return a.typeID == b.typeID
            default: return false
            }
        }
    }

    public private(set) var elements: [Element] = []
    /// Which kinds of elements the chain has, so layout queries skip the scan (and the enum copies).
    package private(set) var kinds: Kinds = []
    public init() {}
    public static let empty = Modifier()

    package struct Kinds: OptionSet, Equatable {
        package let rawValue: UInt16
        static let weight = Kinds(rawValue: 1 << 0)
        static let align = Kinds(rawValue: 1 << 1)
        static let matchParent = Kinds(rawValue: 1 << 2)
        static let zIndex = Kinds(rawValue: 1 << 3)
        static let alignBy = Kinds(rawValue: 1 << 4)
        static let node = Kinds(rawValue: 1 << 5)
        static let callbacks = Kinds(rawValue: 1 << 6)
        static let lambdas = Kinds(rawValue: 1 << 7)
        package static let glassInk = Kinds(rawValue: 1 << 8)            // what lies on it takes its colours from the glass
        static let composed = Kinds(rawValue: 1 << 9)           // `composed { }`: run where the node is emitted
        static let parentData: Kinds = [.weight, .align, .matchParent, .zIndex, .alignBy, .node]

        package init(rawValue: UInt16) { self.rawValue = rawValue }
        package init(of e: Modifier.Element) {
            switch e {
            case Modifier.Element.weight: self = .weight
            case Modifier.Element.align: self = .align
            case Modifier.Element.matchParentSize: self = .matchParent
            case Modifier.Element.zIndex: self = .zIndex
            case Modifier.Element.alignBy: self = .alignBy
            case Modifier.Element.node(let n): self = n.marks.union([.node, .callbacks])
            case Modifier.Element.onSizeChanged, Modifier.Element.onGloballyPositioned, Modifier.Element.onPlaced: self = .callbacks
            case Modifier.Element.layout, Modifier.Element.offsetBlock, Modifier.Element.absoluteOffsetBlock, Modifier.Element.drawBehind, Modifier.Element.drawWithContent,
                 Modifier.Element.drawWithCache, Modifier.Element.graphicsLayerBlock: self = .lambdas
            default: self = []
            }
        }
    }
    /// Has closures that lay out or draw.
    var hasLambdas: Bool { kinds.contains(.lambdas) }

    public static func == (a: Modifier, b: Modifier) -> Bool { a.kinds == b.kinds && a.elements == b.elements }

    public __consuming func then(_ other: Modifier) -> Modifier {
        var m = self
        m.elements += other.elements
        m.kinds.formUnion(other.kinds)
        return m
    }

    public __consuming func then<E: ModifierNodeElement>(_ element: E) -> Modifier { adding(.node(AnyNodeElement(element))) }

    __consuming package func adding(_ e: Element) -> Modifier {
        var m = self
        if m.elements.isEmpty { m.elements.reserveCapacity(4) }      // most chains: else it moves after the first, the second and the fourth
        m.elements.append(e)
        m.kinds.formUnion(Kinds(of: e))
        return m
    }

    __consuming package func adding<E: ModifierNodeElement>(_ e: E, kind: Kinds) -> Modifier {
        var n = AnyNodeElement(e)
        n.marks = kind
        return adding(.node(n))
    }

    /// Has onSizeChanged / onGloballyPositioned / onPlaced / custom nodes (placement callbacks).
    var hasPlacementCallbacks: Bool { kinds.contains(.callbacks) }

    var weight: CGFloat {
        guard kinds.contains(.weight) else { return 0 }
        for case .weight(let w, _) in elements { return w }
        return 0
    }

    var parentAlignment: Alignment? {
        guard kinds.contains(.align) else { return nil }
        for case .align(let a) in elements { return a }
        return nil
    }

    var matchesParentSize: Bool {
        guard kinds.contains(.matchParent) else { return false }
        return elements.contains { if case .matchParentSize = $0 { return true } else { return false } }
    }

    var zIndex: CGFloat {
        guard kinds.contains(.zIndex) else { return 0 }
        var z: CGFloat = 0
        for case .zIndex(let v) in elements { z += v }
        return z
    }

    var alignByLine: AlignmentLine? {
        guard kinds.contains(.alignBy) else { return nil }
        for case .alignBy(let l) in elements { return l }
        return nil
    }

    /// Changes when anything the parent layout reads from this child changes (0: none).
    var parentDataSignature: Int {
        guard !kinds.isDisjoint(with: .parentData) else { return 0 }
        var h = Hasher()
        var any = false
        for e in elements {
            switch e {
            case .weight(let w, let f): h.combine(1); h.combine(w); h.combine(f); any = true
            case .align(let a): h.combine(2); h.combine(a); any = true   // the whole of it: a rule of one's own too
            case .matchParentSize: h.combine(3); any = true
            case .zIndex(let z): h.combine(4); h.combine(z); any = true
            case .alignBy(let l): h.combine(5); h.combine(l); any = true
            case .node(let n): h.combine(6); h.combine(n.typeID); any = true
            default: break
            }
        }
        return any ? h.finalize() | 1 : 0
    }

    /// Compose's `Modifier.inspectorInfo` view of the chain, for debugging and tooling.
    public var inspectorInfo: [InspectorInfo] {
        elements.map { e in
            if case .node(let n) = e { return n.inspect() }
            var i = InspectorInfo()
            let text = String(describing: e)
            i.name = String(text.prefix { $0 != "(" })
            i.value = text
            return i
        }
    }
}


// MARK: - ui modifiers (androidx.compose.ui: draw, graphicsLayer, shadow, layout)


public extension Modifier {
    __consuming func drawBehind(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    _ onDraw: @escaping (DrawScope) -> Void) -> Modifier {
        adding(.drawBehind(memoLambda(file, line, column, onDraw)))
    }
    __consuming func drawWithContent(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         _ onDraw: @escaping (ContentDrawScope) -> Void) -> Modifier {
        adding(.drawWithContent(memoLambda(file, line, column, onDraw)))
    }
    /// The build block runs again only when the size changes or a state it read changes.
    __consuming func drawWithCache(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       _ build: @escaping (CacheDrawScope) -> DrawResult) -> Modifier {
        adding(.drawWithCache(memoLambda(file, line, column, build)))
    }

    /// Parameter form: changing values recomposes the caller.
    __consuming func graphicsLayer(_ scope: GraphicsLayerScope) -> Modifier { adding(.graphicsLayer(scope)) }
    /// The same with a name for each value.
    __consuming func graphicsLayer(scaleX: CGFloat = 1, scaleY: CGFloat = 1, alpha: CGFloat = 1, translationX: CGFloat = 0, translationY: CGFloat = 0, shadowElevation: CGFloat = 0,
                       rotationX: CGFloat = 0, rotationY: CGFloat = 0, rotationZ: CGFloat = 0, cameraDistance: CGFloat = 8, transformOrigin: TransformOrigin = .center,
                       shape: Shape = .rectangle, clip: Bool = false, renderEffect: RenderEffect? = nil, ambientShadowColor: Color = Color(0, 0, 0),
                       spotShadowColor: Color = Color(0, 0, 0), compositingStrategy: CompositingStrategy = .auto, blendMode: BlendMode = .srcOver,
                       colorFilter: ColorFilter? = nil, outsets: LayerOutsets = .zero) -> Modifier {
        layer {
            $0.blendMode = blendMode; $0.colorFilter = colorFilter; $0.outsets = outsets
            $0.scaleX = scaleX; $0.scaleY = scaleY; $0.alpha = alpha; $0.translationX = translationX; $0.translationY = translationY
            $0.shadowElevation = shadowElevation; $0.rotationX = rotationX; $0.rotationY = rotationY; $0.rotationZ = rotationZ; $0.cameraDistance = cameraDistance
            $0.transformOrigin = transformOrigin; $0.shape = shape; $0.clip = clip; $0.renderEffect = renderEffect
            $0.ambientShadowColor = ambientShadowColor; $0.spotShadowColor = spotShadowColor; $0.compositingStrategy = compositingStrategy
        }
    }
    /// Lambda form: evaluated in the draw phase; state read inside only redraws the frame
    /// (no recomposition, layout or re-recording). Use for animations.
    __consuming func graphicsLayer(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       block: @escaping (inout GraphicsLayerScope) -> Void) -> Modifier {
        adding(.graphicsLayerBlock(memoLambda(file, line, column, block)))
    }
    private __consuming func layer(_ configure: (inout GraphicsLayerScope) -> Void) -> Modifier {
        var scope = GraphicsLayerScope()
        configure(&scope)
        return graphicsLayer(scope)
    }
    /// Fades the element and clips it to its bounds; at 1 it does nothing. Use `graphicsLayer { $0.alpha = … }` for something drawn outside them, a shadow say.
    __consuming func alpha(_ a: CGFloat) -> Modifier { a == 1 ? self : layer { $0.alpha = a; $0.clip = true } }
    /// SwiftUI's `opacity`: nothing is cut off.
    internal __consuming package func opacity(_ a: CGFloat) -> Modifier { a == 1 ? self : layer { $0.alpha = a } }
    __consuming func clip(_ shape: Shape) -> Modifier { layer { $0.clip = true; $0.shape = shape } }
    __consuming func clipToBounds() -> Modifier { clip(.rectangle) }
    __consuming func rotate(_ degrees: CGFloat) -> Modifier { degrees != 0 ? layer { $0.rotationZ = degrees } : self }
    __consuming func scale(_ s: CGFloat) -> Modifier { scale(s, s) }
    __consuming func scale(_ x: CGFloat, _ y: CGFloat) -> Modifier { x != 1 || y != 1 ? layer { $0.scaleX = x; $0.scaleY = y } : self }
    /// Compose's `Modifier.blur(radius, edgeTreatment = BlurredEdgeTreatment.Rectangle)`.
    __consuming func blur(_ radius: CGFloat, edgeTreatment: BlurredEdgeTreatment = .Rectangle) -> Modifier {
        blur(radiusX: radius, radiusY: radius, edgeTreatment: edgeTreatment)
    }
    __consuming func blur(radiusX: CGFloat, radiusY: CGFloat, edgeTreatment: BlurredEdgeTreatment = .Rectangle) -> Modifier {
        guard radiusX > 0 && radiusY > 0 || edgeTreatment.shape != nil else { return self }
        return layer {
            if radiusX > 0, radiusY > 0 { $0.renderEffect = .blur(radiusX: radiusX, radiusY: radiusY, edgeTreatment: edgeTreatment.shape == nil ? .decal : .clamp) }
            if let s = edgeTreatment.shape { $0.shape = s; $0.clip = true }
        }
    }
    /// Compose's `Modifier.shadow(elevation, shape, clip = elevation > 0, ambientColor, spotColor)`:
    /// a graphics layer with `shadowElevation` (ambient + spot Gaussian shadow behind the shape).
    __consuming func shadow(_ elevation: CGFloat, shape: Shape = .rectangle, clip: Bool? = nil,
                ambientColor: Color = Color(0, 0, 0), spotColor: Color = Color(0, 0, 0)) -> Modifier {
        guard elevation > 0 || clip == true else { return self }
        return layer {
            $0.shadowElevation = elevation
            $0.shape = shape
            $0.clip = clip ?? (elevation > 0)
            $0.ambientShadowColor = ambientColor
            $0.spotShadowColor = spotColor
        }
    }
    /// Single-colour shorthand (both ambient and spot).
    __consuming func shadow(_ elevation: CGFloat, shape: Shape = .rectangle, color: Color) -> Modifier {
        shadow(elevation, shape: shape, ambientColor: color, spotColor: color)
    }

    /// Draw and hit-test order among siblings (higher on top); ties keep composition order.
    __consuming func zIndex(_ z: CGFloat) -> Modifier { adding(.zIndex(z)) }

    /// Called after layout when the size changes (and once initially).
    __consuming func onSizeChanged(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       _ onSizeChanged: @escaping (CGSize) -> Void) -> Modifier {
        adding(.onSizeChanged(memoLambda(file, line, column, onSizeChanged)))
    }

    /// Called after layout when this element's bounds in the root change.
    __consuming func onGloballyPositioned(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                              _ onPositioned: @escaping (LayoutCoordinates) -> Void) -> Modifier {
        adding(.onGloballyPositioned(memoLambda(file, line, column, onPositioned)))
    }

    /// Called after every placement of this element (also when the position didn't change).
    __consuming func onPlaced(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                  _ onPlaced: @escaping (LayoutCoordinates) -> Void) -> Modifier {
        adding(.onPlaced(memoLambda(file, line, column, onPlaced)))
    }

    /// Modifier.layout { measurable, constraints in ... }
    __consuming func layout(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                _ block: @escaping LayoutBlock) -> Modifier {
        adding(.layout(memoLambda(file, line, column, block)))
    }
}
#endif
