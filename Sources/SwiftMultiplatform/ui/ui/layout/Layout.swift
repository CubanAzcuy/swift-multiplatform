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

// androidx.compose.ui.layout: Layout, MeasurePolicy, Placeable placement, alignment lines, intrinsics,
// layoutId, SubcomposeLayout, LookaheadScope / animateBounds / approachLayout.

// MARK: - Layout direction

public enum LayoutDirection: Equatable {
    case ltr, rtl
    public static let Ltr = LayoutDirection.ltr
    public static let Rtl = LayoutDirection.rtl
}

/// Compose's LocalLayoutDirection. ComposeView provides it from the trait collection; override it for a
/// subtree with `CompositionLocalProvider(LocalLayoutDirection.provides(.rtl))`.
public let LocalLayoutDirection = staticCompositionLocalOf { LayoutDirection.ltr }

// MARK: - Alignment lines

/// Compose's AlignmentLine. Identity-based; `merger` combines the values of several children.
open class AlignmentLine: Hashable {
    let isHorizontal: Bool
    let merger: (CGFloat, CGFloat) -> CGFloat
    init(horizontal: Bool, merger: @escaping (CGFloat, CGFloat) -> CGFloat) {
        isHorizontal = horizontal; self.merger = merger
    }
    public static func == (a: AlignmentLine, b: AlignmentLine) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}

/// A horizontal line (a y position), e.g. text baselines.
public final class HorizontalAlignmentLine: AlignmentLine {
    public init(merger: @escaping (CGFloat, CGFloat) -> CGFloat) { super.init(horizontal: true, merger: merger) }
}

/// A vertical line (an x position).
public final class VerticalAlignmentLine: AlignmentLine {
    public init(merger: @escaping (CGFloat, CGFloat) -> CGFloat) { super.init(horizontal: false, merger: merger) }
}

/// The line of `alignBy` with a block: asked of the child itself, in a Row or a Column.
final class BlockAlignmentLine: AlignmentLine {
    let position: (Placeable) -> CGFloat
    init(_ position: @escaping (Placeable) -> CGFloat) { self.position = position; super.init(horizontal: true, merger: { a, _ in a }) }
}

/// Baseline of the first line of text.
public let FirstBaseline = HorizontalAlignmentLine(merger: { min($0, $1) })
/// Baseline of the last line of text.
public let LastBaseline = HorizontalAlignmentLine(merger: { max($0, $1) })

// MARK: - Intrinsics

public enum IntrinsicSize: Equatable {
    case min, max
    public static let Min = IntrinsicSize.min
    public static let Max = IntrinsicSize.max
}

enum IntrinsicKind { case minWidth, maxWidth, minHeight, maxHeight
    var isWidth: Bool { self == .minWidth || self == .maxWidth }
}

// MARK: - Measure and placement scopes

/// Receiver of a measure policy (Compose's MeasureScope).
public struct MeasureScope: MeasureScopeDensity {
    public let layoutDirection: LayoutDirection
    /// Pixels per point.
    public let density: CGFloat
    /// In the lookahead pass of a `LookaheadScope`: a layout that animates goes straight to its end here.
    public var isLookingAhead = false
    /// The node's composition locals, for `fontScale`.
    var locals: LocalMap = [:]
    public func layout(_ width: CGFloat, _ height: CGFloat, alignmentLines: [AlignmentLine: CGFloat] = [:],
                       _ placementBlock: @escaping (PlacementScope) -> Void = { _ in }) -> MeasureResult {
        SwiftMultiplatform.layout(width, height, alignmentLines: alignmentLines, placementBlock)
    }
    public func layout(_ width: CGFloat, _ height: CGFloat, alignmentLines: [AlignmentLine: CGFloat] = [:], rulers: @escaping (RulerScope) -> Void,
                       _ placementBlock: @escaping (PlacementScope) -> Void) -> MeasureResult {
        SwiftMultiplatform.layout(width, height, alignmentLines: alignmentLines, rulers: rulers, placementBlock)
    }
}

/// Compose's measure scopes are a `Density`: the conversions and the font scale on them. Layout sizes here are already dp
/// (points), so `toPx` is only needed for what is given in pixels.
public protocol MeasureScopeDensity {
    var density: CGFloat { get }
    var fontScale: CGFloat { get }
}
public extension MeasureScopeDensity {
    private var asDensity: Density { Density(density: density, fontScale: fontScale) }
    func toPx(_ dp: Dp) -> CGFloat { asDensity.toPx(dp) }
    func roundToPx(_ dp: Dp) -> Int { asDensity.roundToPx(dp) }
    func toDp(_ px: CGFloat) -> Dp { asDensity.toDp(px) }
    func toDp(_ px: Int) -> Dp { asDensity.toDp(px) }
    func toDp(_ sp: TextUnit) -> Dp { asDensity.toDp(sp) }
    func toSp(_ dp: Dp) -> TextUnit { asDensity.toSp(dp) }
    func toPx(_ sp: TextUnit) -> CGFloat { asDensity.toPx(sp) }
    func roundToPx(_ sp: TextUnit) -> Int { asDensity.roundToPx(sp) }
    func toSize(_ size: DpSize) -> CGSize { asDensity.toSize(size) }
    func toRect(_ rect: DpRect) -> CGRect { asDensity.toRect(rect) }
}
public extension MeasureScope {
    var fontScale: CGFloat { LocalDensity.value(in: locals).fontScale }
}

/// Receiver of a placement block (Compose's Placeable.PlacementScope). `Placeable.place` calls go to the
/// scope of the placement block that is running.
public final class PlacementScope {
    static var current: PlacementScope?

    let origin: CGPoint
    public let parentWidth: CGFloat
    public let layoutDirection: LayoutDirection
    let ctx: MeasureContext?
    /// Dry run: record positions (alignment lines of a parent), don't place.
    let dryRun: Bool
    var positions: [ObjectIdentifier: CGPoint] = [:]
    var chainOffset: CGPoint?
    /// The layer block of a `placeWithLayer` in a modifier's placement block.
    var chainLayer: ((inout GraphicsLayerScope) -> Void)?
    var chainGraphics: GraphicsLayer?
    var chainZIndex: CGFloat = 0
    @WeakNode var parent: LayoutNode?
    /// The modifier whose block this is, by its place in the chain; the count for the layout itself.
    let level: Int
    /// The size is known, the place not yet: a block that asks for it runs again when it is placed.
    let isMeasuring: Bool
    /// In the lookahead pass of a `LookaheadScope`.
    public var isLookingAhead: Bool { ctx?.lookahead ?? parent?.lastMeasureContext?.lookahead ?? false }
    func usesPosition() { parent?.placesByPosition = true }
    /// How many children this block has placed: the later one is in front.
    private var placedCount = 0

    init(origin: CGPoint, parentWidth: CGFloat, layoutDirection: LayoutDirection, ctx: MeasureContext?,
         dryRun: Bool, parent: LayoutNode?, level: Int? = nil, isMeasuring: Bool = false) {
        self.level = level ?? parent?.modifier.elements.count ?? 0; self.isMeasuring = isMeasuring
        self.origin = origin; self.parentWidth = parentWidth; self.layoutDirection = layoutDirection
        self.ctx = ctx; self.dryRun = dryRun; self.parent = parent
    }

    private var motionFrame = false
    /// Compose's `withMotionFrameOfReferencePlacement`: what `block` places moves the frame of reference (as scrolling does), so
    /// `animateBounds` follows it at once unless it animates the motion frame of reference.
    public func withMotionFrameOfReferencePlacement(_ block: () -> Void) {
        motionFrame = true
        block()
        motionFrame = false
    }

    /// Coordinates of the layout being placed (Compose's `PlacementScope.coordinates`).
    public var coordinates: LayoutCoordinates? { usesPosition(); return isMeasuring ? nil : parent?.levelCoordinates(level) }

    func run(_ block: (PlacementScope) -> Void) {
        let saved = PlacementScope.current
        PlacementScope.current = self
        block(self)
        PlacementScope.current = saved
    }

    func place(_ p: Placeable, at position: CGPoint, zIndex: CGFloat,
               layer: ((inout GraphicsLayerScope) -> Void)?, mirror: Bool, graphics: GraphicsLayer? = nil) {
        var pos = position
        // As Compose: not in a parent without width.
        let mirrors = mirror && layoutDirection == .rtl && parentWidth != 0
        if mirrors { pos.x = parentWidth - p.width - position.x }
        switch p.target {
        case .node(let n)?:
            if dryRun { positions[ObjectIdentifier(n)] = pos; return }
            placedCount += 1
            // Order and layers are of the pass that draws.
            if n.look?.swapped != true {
                if n.placementZIndex != zIndex || n.placeOrder != placedCount {
                    n.placementZIndex = zIndex; n.placeOrder = placedCount
                    (parent ?? n.parent)?.invalidateDrawContent()
                }
                n.setPlacementLayer(layer)
                if graphics != nil || n.placementGraphics != nil { n.setPlacementGraphics(graphics) }
            }
            n.motionOffset = motionFrame ? pos : nil
            if let ctx { n.place(at: CGPoint(x: origin.x + pos.x, y: origin.y + pos.y), ctx) }
        case .chain?:
            chainOffset = pos
            chainLayer = layer
            chainGraphics = graphics
            chainZIndex = zIndex
        case nil:
            break
        }
    }
}

// MARK: - MeasurePolicy

/// Compose's MeasurePolicy. Intrinsics default to measuring with the corresponding constraints.
public protocol MeasurePolicy {
    func measure(_ scope: MeasureScope, _ measurables: [Measurable], _ constraints: Constraints) -> MeasureResult
    func minIntrinsicWidth(_ measurables: [Measurable], _ height: CGFloat) -> CGFloat?
    func maxIntrinsicWidth(_ measurables: [Measurable], _ height: CGFloat) -> CGFloat?
    func minIntrinsicHeight(_ measurables: [Measurable], _ width: CGFloat) -> CGFloat?
    func maxIntrinsicHeight(_ measurables: [Measurable], _ width: CGFloat) -> CGFloat?
    /// The same with the scope of a measure policy. What isn't written asks the ones without it.
    func minIntrinsicWidth(_ scope: IntrinsicMeasureScope, _ measurables: [Measurable], _ height: CGFloat) -> CGFloat?
    func maxIntrinsicWidth(_ scope: IntrinsicMeasureScope, _ measurables: [Measurable], _ height: CGFloat) -> CGFloat?
    func minIntrinsicHeight(_ scope: IntrinsicMeasureScope, _ measurables: [Measurable], _ width: CGFloat) -> CGFloat?
    func maxIntrinsicHeight(_ scope: IntrinsicMeasureScope, _ measurables: [Measurable], _ width: CGFloat) -> CGFloat?
}

/// Compose's IntrinsicMeasureScope: layoutDirection, density and isLookingAhead.
public typealias IntrinsicMeasureScope = MeasureScope

public extension MeasurePolicy {
    func minIntrinsicWidth(_ measurables: [Measurable], _ height: CGFloat) -> CGFloat? { nil }
    func maxIntrinsicWidth(_ measurables: [Measurable], _ height: CGFloat) -> CGFloat? { nil }
    func minIntrinsicHeight(_ measurables: [Measurable], _ width: CGFloat) -> CGFloat? { nil }
    func maxIntrinsicHeight(_ measurables: [Measurable], _ width: CGFloat) -> CGFloat? { nil }
    func minIntrinsicWidth(_ scope: IntrinsicMeasureScope, _ measurables: [Measurable], _ height: CGFloat) -> CGFloat? { minIntrinsicWidth(measurables, height) }
    func maxIntrinsicWidth(_ scope: IntrinsicMeasureScope, _ measurables: [Measurable], _ height: CGFloat) -> CGFloat? { maxIntrinsicWidth(measurables, height) }
    func minIntrinsicHeight(_ scope: IntrinsicMeasureScope, _ measurables: [Measurable], _ width: CGFloat) -> CGFloat? { minIntrinsicHeight(measurables, width) }
    func maxIntrinsicHeight(_ scope: IntrinsicMeasureScope, _ measurables: [Measurable], _ width: CGFloat) -> CGFloat? { maxIntrinsicHeight(measurables, width) }
}

struct ClosureMeasurePolicy: MeasurePolicy {
    let block: (MeasureScope, [Measurable], Constraints) -> MeasureResult
    func measure(_ scope: MeasureScope, _ measurables: [Measurable], _ constraints: Constraints) -> MeasureResult {
        block(scope, measurables, constraints)
    }
}


/// Holds a layout node's policy; the node keeps one holder, the policy is replaced on apply.
public final class MeasurePolicyHolder: Equatable {
    var policy: MeasurePolicy?
    var multi: MultiContentMeasurePolicy?
    init() {}
    public static func == (a: MeasurePolicyHolder, b: MeasurePolicyHolder) -> Bool { a === b }
}

// MARK: - Layout composables

/// Compose's `Layout(content, modifier, measurePolicy)`.
public func Layout(_ modifier: Modifier = .empty, measurePolicy: MeasurePolicy,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   content: () -> Void = {}) {
    guard let c = Composer.current else { preconditionFailure("Layout outside composition") }
    let key = siteKey(file, line, column)
    let holder = c.rememberImpl(key &+ 1, keys: []) { MeasurePolicyHolder() }
    let modifier = modifier.materialized(key)
    emitNode(key, .layout(holder), update: { node in
        // Only another policy measures again (LayoutNode.measurePolicy): a closure is another one when it captured other values.
        let same = holder.policy.map { areEqual($0, measurePolicy) } ?? false
        holder.policy = measurePolicy
        holder.multi = nil
        node.setModifier(modifier)
        if !same { node.requestLayout() }
    }, content: content)
}

/// `Layout(content: { … }) { measurables, constraints in layout(w, h) { … } }`
public func Layout(_ modifier: Modifier = .empty,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   content: () -> Void = {},
                   measurePolicy: @escaping ([Measurable], Constraints) -> MeasureResult) {
    Layout(modifier, measurePolicy: ClosureMeasurePolicy { _, m, c in measurePolicy(m, c) },
           file: file, line: line, column: column, content: content)
}

/// With the MeasureScope receiver (layoutDirection, density).
public func Layout(_ modifier: Modifier = .empty,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   content: () -> Void = {},
                   measurePolicy: @escaping (MeasureScope, [Measurable], Constraints) -> MeasureResult) {
    Layout(modifier, measurePolicy: ClosureMeasurePolicy(block: measurePolicy),
           file: file, line: line, column: column, content: content)
}

/// Compose's `Layout(contents: List<@Composable () -> Unit>, modifier, measurePolicy)`: the policy gets
/// one list of measurables per content lambda.
public func Layout(_ modifier: Modifier = .empty, contents: [() -> Void],
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   measurePolicy: @escaping (MeasureScope, [[Measurable]], Constraints) -> MeasureResult) {
    Layout(modifier, contents: contents, measurePolicy: ClosureMultiContentMeasurePolicy(block: measurePolicy), file: file, line: line, column: column)
}

/// With a policy of your own type, which can answer intrinsics.
public func Layout(_ modifier: Modifier = .empty, contents: [() -> Void], measurePolicy: MultiContentMeasurePolicy,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    guard let c = Composer.current else { preconditionFailure("Layout outside composition") }
    let key = siteKey(file, line, column)
    let holder = c.rememberImpl(key &+ 1, keys: []) { MeasurePolicyHolder() }
    let modifier = modifier.materialized(key)
    emitNode(key, .layout(holder), update: { node in
        let same = holder.multi.map { areEqual($0, measurePolicy) } ?? false
        holder.multi = measurePolicy
        holder.policy = nil
        node.setModifier(modifier)
        if !same { node.requestLayout() }
    }, content: {
        for (i, content) in contents.enumerated() {
            emitNode(key &+ 7 &* (i + 1), .layoutGroup, update: { _ in }, content: content)
        }
    })
}

// MARK: - Modifiers: layoutId, intrinsic size, alignment lines

public extension Modifier {
    /// Tags the element for the parent layout (`measurable.layoutId`).
    __consuming func layoutId(_ id: AnyHashable) -> Modifier { then(LayoutIdElement(layoutId: id)) }

    /// Compose's `Modifier.width(IntrinsicSize.Min/Max)`.
    __consuming func width(_ intrinsic: IntrinsicSize) -> Modifier { adding(.intrinsicSize(width: intrinsic, height: nil, required: false)) }
    __consuming func height(_ intrinsic: IntrinsicSize) -> Modifier { adding(.intrinsicSize(width: nil, height: intrinsic, required: false)) }
    __consuming func requiredWidth(_ intrinsic: IntrinsicSize) -> Modifier { adding(.intrinsicSize(width: intrinsic, height: nil, required: true)) }
    __consuming func requiredHeight(_ intrinsic: IntrinsicSize) -> Modifier { adding(.intrinsicSize(width: nil, height: intrinsic, required: true)) }

    /// In a Row: align this child so its `line` lines up with the other `alignBy` children.
    __consuming func alignBy(_ line: HorizontalAlignmentLine) -> Modifier { adding(.alignBy(line)) }
    /// In a Column: align this child so its `line` lines up with the other `alignBy` children.
    __consuming func alignBy(_ line: VerticalAlignmentLine) -> Modifier { adding(.alignBy(line)) }
    /// Compose's `alignBy { measured -> }` (RowScope, ColumnScope): the line's position is what the block says for this child, from
    /// its top in a Row and its start in a Column.
    __consuming func alignBy(_ alignmentLineBlock: @escaping (Placeable) -> CGFloat) -> Modifier { adding(.alignBy(BlockAlignmentLine(alignmentLineBlock))) }
    /// Compose's `Modifier.alignByBaseline()` (RowScope).
    __consuming func alignByBaseline() -> Modifier { alignBy(FirstBaseline) }

    /// Padding measured from an alignment line: at least `before` from the top to the line and `after`
    /// from the line to the bottom (Compose's `paddingFrom`).
    __consuming func paddingFrom(_ line: AlignmentLine, before: CGFloat = 0, after: CGFloat = 0) -> Modifier {
        adding(.paddingFrom(line, before: before, after: after))
    }
    /// Compose's `paddingFromBaseline(top, bottom)`: `top` from the top to the first baseline, `bottom`
    /// from the last baseline to the bottom.
    __consuming func paddingFromBaseline(top: CGFloat = 0, bottom: CGFloat = 0) -> Modifier {
        var m = self
        if top != 0 { m = m.paddingFrom(FirstBaseline, before: top) }
        if bottom != 0 { m = m.paddingFrom(LastBaseline, after: bottom) }
        return m
    }
}

struct LayoutIdElement: ModifierNodeElement {
    let layoutId: AnyHashable
    func create() -> LayoutIdNode { LayoutIdNode(layoutId) }
    func update(_ node: LayoutIdNode) {
        if node.layoutId != layoutId { node.layoutId = layoutId; node.invalidateParentData() }
    }
}

final class LayoutIdNode: ModifierNode, ParentDataModifierNode, LayoutIdParentData {
    var layoutId: AnyHashable
    init(_ id: AnyHashable) { layoutId = id }
    func modifyParentData(_ parentData: Any?) -> Any? { self }
}

// MARK: - SubcomposeLayout

/// Compose's SubcomposeSlotReusePolicy: which unused slots keep their nodes, and which of them another slot id may take.
public struct SubcomposeSlotReusePolicy {
    /// `Int.max` for a policy of one's own.
    public let maxSlotsToRetainForReuse: Int
    /// Takes out of the unused slot ids, newest first, those to dispose.
    public let getSlotsToRetain: (inout [AnyHashable]) -> Void
    public let areCompatible: (_ slotId: AnyHashable, _ reusableSlotId: AnyHashable) -> Bool
    public init(maxSlotsToRetainForReuse: Int) {
        self.maxSlotsToRetainForReuse = maxSlotsToRetainForReuse
        getSlotsToRetain = { if $0.count > maxSlotsToRetainForReuse { $0.removeLast($0.count - max(0, maxSlotsToRetainForReuse)) } }
        areCompatible = { _, _ in true }
    }
    public init(getSlotsToRetain: @escaping (inout [AnyHashable]) -> Void, areCompatible: @escaping (AnyHashable, AnyHashable) -> Bool) {
        maxSlotsToRetainForReuse = .max
        self.getSlotsToRetain = getSlotsToRetain; self.areCompatible = areCompatible
    }
}

/// Compose's SubcomposeLayoutState: precompose slots ahead of measurement (prefetch).
public final class SubcomposeLayoutState {
    let reusePolicy: SubcomposeSlotReusePolicy
    weak var host: SubcomposeHost?
    public init(slotReusePolicy: SubcomposeSlotReusePolicy = SubcomposeSlotReusePolicy(maxSlotsToRetainForReuse: 0)) {
        reusePolicy = slotReusePolicy
    }

    /// Composes `content` for `slotId` now, so a later `subcompose(slotId)` in measure finds it ready.
    @discardableResult
    public func precompose(_ slotId: AnyHashable, content: @escaping () -> Void) -> PrecomposedSlotHandle {
        guard let host else { return PrecomposedSlotHandle(dispose: {}, count: { 0 }, premeasure: { _, _ in }, size: { _ in .zero }) }
        return host.precompose(slotId, content)
    }

    /// Composes `content` for `slotId` in slices: `resume` until complete, then `apply` for the handle (Compose's
    /// createPausedPrecomposition). nil without a layout or when the slot is there already.
    public func createPausedPrecomposition(_ slotId: AnyHashable, content: @escaping () -> Void) -> PausedPrecomposition? {
        host?.pausedPrecompose(slotId, content)
    }
}

/// Compose's SubcomposeLayoutState.PausedPrecomposition.
public final class PausedPrecomposition {
    private weak var host: SubcomposeHost?
    private let slot: SubcomposeHost.Slot
    private let slotId: AnyHashable
    fileprivate init(_ host: SubcomposeHost, _ slot: SubcomposeHost.Slot, _ slotId: AnyHashable) {
        self.host = host; self.slot = slot; self.slotId = slotId
    }
    /// Nothing is left to compose; also true when a layout pass took the slot meanwhile.
    public var isComplete: Bool { slot.paused?.isComplete ?? true }
    /// Composes until done or until `shouldPause` says so. Returns `isComplete`.
    @discardableResult
    public func resume(_ shouldPause: @escaping () -> Bool) -> Bool {
        guard let paused = slot.paused, !paused.isComplete else { return true }
        return paused.resume(shouldPause: shouldPause)
    }
    /// Puts the nodes and effects in place.
    @discardableResult
    public func apply() -> PrecomposedSlotHandle {
        host?.finishPaused(slot)
        return host?.handle(slotId, slot) ?? PrecomposedSlotHandle(dispose: {}, count: { 0 }, premeasure: { _, _ in }, size: { _ in .zero })
    }
    /// Gives it up.
    public func cancel() { host?.cancelPaused(slotId, slot) }
}

public struct PrecomposedSlotHandle {
    let disposeBlock: () -> Void
    let countBlock: () -> Int
    let premeasureBlock: (Int, Constraints) -> Void
    let sizeBlock: (Int) -> CGSize
    var traverseBlock: (AnyHashable, (TraversableNode) -> TraversalDecision) -> Void = { _, _ in }
    /// The nodes with this key in what the slot composed, depth first.
    public func traverseDescendants(_ key: AnyHashable, _ block: (TraversableNode) -> TraversalDecision) {
        withoutActuallyEscaping(block) { traverseBlock(key, $0) }
    }
    init(dispose: @escaping () -> Void, count: @escaping () -> Int, premeasure: @escaping (Int, Constraints) -> Void, size: @escaping (Int) -> CGSize) {
        disposeBlock = dispose; countBlock = count; premeasureBlock = premeasure; sizeBlock = size
    }
    /// What the root at `index` was premeasured to.
    public func getSize(_ index: Int) -> CGSize { sizeBlock(index) }
    public func dispose() { disposeBlock() }
    public var placeablesCount: Int { countBlock() }
    public func premeasure(_ index: Int, _ constraints: Constraints) { premeasureBlock(index, constraints) }
}

/// Receiver of a SubcomposeLayout policy.
public final class SubcomposeMeasureScope: MeasureScopeDensity {
    public var fontScale: CGFloat { host.node.map { LocalDensity.value(in: $0.compositionLocals).fontScale } ?? 1 }
    unowned let host: SubcomposeHost
    public let layoutDirection: LayoutDirection
    public let density: CGFloat
    let ctx: MeasureContext
    /// Which run of the policy this is, for the check that measures a Measurable once in it (debug builds).
    var run: UInt = 0
    init(host: SubcomposeHost, layoutDirection: LayoutDirection, density: CGFloat, ctx: MeasureContext) {
        self.host = host; self.layoutDirection = layoutDirection; self.density = density; self.ctx = ctx
    }
    /// Composes `content` for `slotId` (reusing the slot's composition) and returns its root measurables.
    public func subcompose(_ slotId: AnyHashable, _ content: @escaping () -> Void) -> [Measurable] {
        host.checkUnused(slotId)
        return host.subcompose(slotId, content, ctx, run)
    }
    /// For layouts here that ask for a slot again while trying what fits.
    func subcomposeAgain(_ slotId: AnyHashable, _ content: @escaping () -> Void) -> [Measurable] { host.subcompose(slotId, content, ctx) }
    func unuse(_ slotId: AnyHashable) { host.unuse(slotId) }
    public func layout(_ width: CGFloat, _ height: CGFloat, alignmentLines: [AlignmentLine: CGFloat] = [:],
                       _ placementBlock: @escaping (PlacementScope) -> Void = { _ in }) -> MeasureResult {
        SwiftMultiplatform.layout(width, height, alignmentLines: alignmentLines, placementBlock)
    }
}

/// Owns the compositions of a SubcomposeLayout's slots (like LazyListHost, for any layout).
public final class SubcomposeHost: Equatable, RememberObserver {
    final class Slot {
        let root: LayoutNode
        let composition: Composition
        var generation = -1
        var precomposed = false
        /// What it shows. Content that captured other values, such as new constraints, is composed again.
        var content: SameClosure?
        /// From the pool: its nodes may be used again, its state is another id's and gone.
        var recycled = false
        /// Composed over several slices; nil once applied.
        var paused: PausedComposition?
        #if os(Android) || os(Linux)
        var direction: LayoutDirection?
        #endif
        init(root: LayoutNode, composition: Composition) { self.root = root; self.composition = composition }
    }

    weak var recomposer: Recomposer?
    @WeakNode var node: LayoutNode?
    var locals: LocalMap = [:]
    var policy: ((SubcomposeMeasureScope, Constraints) -> MeasureResult)?
    var reusePolicy = SubcomposeSlotReusePolicy(maxSlotsToRetainForReuse: 0)
    var generation = 0
    private var slots: [AnyHashable: Slot] = [:]
    /// Unused slots with the id they showed, the newest first.
    private var pool: [(id: AnyHashable, slot: Slot)] = []
    private var usedOrder: [AnyHashable] = []
    /// The same keys, so that asking whether one was used compares none of the others.
    private var used: Set<AnyHashable> = []
    private var lastResult: MeasureResult?

    /// Compose's compositeKeyHashCode where the SubcomposeLayout is: the slots' key hashes go on from it.
    var keyHash = 0
    init(recomposer: Recomposer?) { self.recomposer = recomposer }
    public static func == (a: SubcomposeHost, b: SubcomposeHost) -> Bool { a === b }

    public func onRemembered() {}
    public func onForgotten() { disposeAll() }
    public func onAbandoned() { disposeAll() }

    /// The roots of the slots kept for reuse (ui-test's assertIsDeactivated).
    var pooledRoots: [LayoutNode] { pool.map(\.slot.root) }

    private func disposeAll() {
        for s in slots.values { s.paused?.cancel(); s.paused = nil; s.composition.disposeReleasingMovableContent() }
        for s in pool { s.slot.composition.disposeReleasingMovableContent() }
        slots.removeAll(); pool.removeAll()
    }

    private func makeSlot(_ slotId: AnyHashable) -> Slot {
        // The one that showed this id, else the oldest the policy lets it take.
        if let i = pool.lastIndex(where: { $0.id == slotId }) ?? pool.lastIndex(where: { reusePolicy.areCompatible(slotId, $0.id) }) {
            let reused = pool.remove(at: i).slot
            reused.recycled = true
            return reused
        }
        let root = LayoutNode(kind: .layoutGroup)
        root.madeFor = node
        let comp = Composition(rootNode: root, applier: LayoutNodeApplier(root: root), recomposer: recomposer,
                               parentLocals: locals)
        comp.parentKeyHash = keyHash
        return Slot(root: root, composition: comp)
    }

    #if os(Android) || os(Linux)
    /// A static local's change doesn't reach into a subcomposition by itself: a flipped direction recomposes the slot.
    private func followDirection(_ s: Slot) {
        let d = LocalLayoutDirection.value(in: locals)
        s.root.setLayoutDirection(d)
        if let old = s.direction, old != d { s.composition.inheritedValuesChanged() }
        s.direction = d
    }
    #endif

    private var measuring = false
    /// Compose's "Key was already used": a slot id is for one `subcompose` in a measure. An error on Android and Linux, as
    /// there; on Apple's systems, where such layouts have worked so far, a diagnostic.
    func checkUnused(_ slotId: AnyHashable) {
        guard measuring, used.contains(slotId) else { return }
        let message = "Key \"\(slotId)\" was already used. If you are using LazyColumn/Row please make sure you provide a unique key for each item."
        #if os(Android) || os(Linux)
        preconditionFailure(message)
        #else
        ComposeDiagnostics.warn("subcompose-key-used", message)
        #endif
    }

    func subcompose(_ slotId: AnyHashable, _ content: @escaping () -> Void, _ ctx: MeasureContext, _ run: UInt = 0) -> [Measurable] {
        let slot: Slot
        if let s = slots[slotId] {
            slot = s
        } else {
            slot = makeSlot(slotId)
            slots[slotId] = slot
            slot.generation = -1
        }
        finishPaused(slot)          // what was composed ahead in slices is needed now
        if slot.generation != generation || slot.content != SameClosure(f: content) {
            slot.generation = generation
            slot.composition.parentLocals = locals
            #if os(Android) || os(Linux)
            followDirection(slot)
            #endif
            compose(slot, content)
        }
        slot.precomposed = false
        if used.insert(slotId).inserted { usedOrder.append(slotId) }
        let shared = SharedMeasureContext(ctx)
        return slot.root.layoutChildren.map { NodeMeasurable(node: $0, shared: shared, run: run) }
    }

    private func putAside(_ s: Slot) {
        s.composition.deactivate()
        s.root.deactivateModifiers(from: node?.rootOwner)
    }

    private func compose(_ slot: Slot, _ content: @escaping () -> Void) {
        slot.content = SameClosure(f: content)
        if slot.recycled { slot.root.resetModifierNodes() }
        if slot.recycled { slot.composition.setContentWithReuse(content) } else { slot.composition.setContent(content) }
        slot.recycled = false
    }

    /// Composes the slot again at its next `subcompose`, for content that takes something measured before it.
    func refresh(_ slotId: AnyHashable) { slots[slotId]?.generation = -1 }

    /// Drops a slot subcomposed in this pass that the layout decided not to use (it is disposed or
    /// pooled with the other unused slots at the end of the pass).
    func unuse(_ slotId: AnyHashable) { if used.remove(slotId) != nil { usedOrder.removeAll { $0 == slotId } } }

    fileprivate func finishPaused(_ slot: Slot) {
        guard let p = slot.paused else { return }
        slot.paused = nil
        if !p.isComplete { p.resume { false } }
        // Its content failed: composed again when asked for.
        if p.isResolved { slot.content = nil; slot.generation = -1 } else { p.apply() }
    }

    fileprivate func cancelPaused(_ slotId: AnyHashable, _ slot: Slot) {
        guard let p = slot.paused, slots[slotId] === slot else { return }
        slot.paused = nil
        p.cancel()                  // its composition ends with it
        slots[slotId] = nil
    }

    fileprivate func pausedPrecompose(_ slotId: AnyHashable, _ content: @escaping () -> Void) -> PausedPrecomposition? {
        guard slots[slotId] == nil else { return nil }
        let slot = makeSlot(slotId)
        slots[slotId] = slot
        slot.precomposed = true
        slot.generation = generation
        slot.composition.parentLocals = locals
        #if os(Android) || os(Linux)
        followDirection(slot)
        #endif
        slot.content = SameClosure(f: content)
        if slot.recycled { slot.root.resetModifierNodes() }
        slot.paused = slot.recycled ? slot.composition.setPausableContentWithReuse(content) : slot.composition.setPausableContent(content)
        slot.recycled = false
        return PausedPrecomposition(self, slot, slotId)
    }

    func precompose(_ slotId: AnyHashable, _ content: @escaping () -> Void) -> PrecomposedSlotHandle {
        // One that is on screen keeps what it shows, as in Compose.
        if let s = slots[slotId] { finishPaused(s); if !s.precomposed { return handle(slotId, s) } }
        let known = slots[slotId], slot = known ?? makeSlot(slotId)
        slots[slotId] = slot
        slot.precomposed = true
        slot.generation = generation
        slot.composition.parentLocals = locals
        #if os(Android) || os(Linux)
        followDirection(slot)
        #endif
        compose(slot, content)
        return handle(slotId, slot)
    }

    /// One that was composed ahead and is let go of: pooled if the policy keeps it (Compose's disposePrecomposedSlot).
    private func release(_ slotId: AnyHashable, _ slot: Slot) {
        guard slot.paused == nil else { slot.composition.disposeReleasingMovableContent(); return }
        var retain = [slotId] + pool.map(\.id)
        reusePolicy.getSlotsToRetain(&retain)
        let kept = Set(retain)
        if kept.contains(slotId) { slot.precomposed = false; putAside(slot); pool.insert((slotId, slot), at: 0) }
        else { slot.composition.disposeReleasingMovableContent() }
        for old in pool where !kept.contains(old.id) { old.slot.composition.disposeReleasingMovableContent() }
        pool.removeAll { !kept.contains($0.id) }
    }

    fileprivate func handle(_ slotId: AnyHashable, _ slot: Slot) -> PrecomposedSlotHandle {
        var handle = PrecomposedSlotHandle(dispose: { [weak self] in
            guard let self, let s = self.slots[slotId], s.precomposed else { return }
            self.slots[slotId] = nil
            self.release(slotId, s)
        }, count: { slot.root.layoutChildren.count }, premeasure: { [weak self] i, c in
            guard let self, let n = self.node, i < slot.root.layoutChildren.count else { return }
            let ctx = n.lastMeasureContext
            if let ctx { _ = slot.root.layoutChildren[i].measure(c, ctx) }
        }, size: { i in i < slot.root.layoutChildren.count ? slot.root.layoutChildren[i].measuredSize : .zero })
        handle.traverseBlock = { key, block in ModifierNode().traverse(key, slot.root.layoutChildren, block) }
        return handle
    }
    /// The root of a slot that is there, and whether it was only composed ahead.
    func present(_ slotId: AnyHashable) -> (root: LayoutNode, isAhead: Bool)? { slots[slotId].map { ($0.root, $0.precomposed) } }

    func measure(_ c: Constraints, _ ctx: MeasureContext, node: LayoutNode) -> CGSize {
        let before = usedOrder
        usedOrder.removeAll(keepingCapacity: true); used.removeAll(keepingCapacity: true)
        let scope = SubcomposeMeasureScope(host: self, layoutDirection: node.layoutDirection, density: ctx.scale, ctx: ctx)
        measuring = true
        LayoutNode.policyRuns &+= 1
        scope.run = LayoutNode.policyRuns
        let r = policy?(scope, c) ?? MeasureResult(width: 0, height: 0)
        measuring = false
        lastResult = r
        // Unused slots: keep up to the reuse budget (state forgotten on reuse), dispose the rest.
        var unused: [(id: AnyHashable, slot: Slot)] = []
        if slots.count != usedOrder.count {          // else every slot was used: each key in `usedOrder` is one of them, once
            for (id, s) in slots where !used.contains(id) && !s.precomposed { unused.append((id, s)) }
        }
        if !unused.isEmpty {
            unused.sort { (before.firstIndex(of: $0.id) ?? .max) < (before.firstIndex(of: $1.id) ?? .max) }
            var retain = (unused + pool).map(\.id)
            reusePolicy.getSlotsToRetain(&retain)
            let kept = Set(retain)
            for (id, s) in unused {
                slots[id] = nil
                // Effects end, state goes, movable content may be wanted elsewhere; the nodes stay.
                if kept.contains(id) { putAside(s) } else { s.composition.disposeReleasingMovableContent() }
            }
            for old in pool where !kept.contains(old.id) { old.slot.composition.disposeReleasingMovableContent() }
            pool = (unused + pool).filter { kept.contains($0.id) }
        }
        node.setLazyChildren(usedOrder.compactMap { slots[$0]?.root })
        return CGSize(width: r.width, height: r.height)
    }

    func place(_ o: CGPoint, _ size: CGSize, _ ctx: MeasureContext, node: LayoutNode) {
        var o = o, width = size.width
        #if os(Android) || os(Linux)
        // A result bigger than it may be sits centred on the size its parent sees, as for `Layout`.
        if let r = lastResult, r.width != size.width || r.height != size.height {
            func half(_ v: CGFloat) -> CGFloat { ((v * PixelGrid.scale).rounded() / 2).rounded(.towardZero) / PixelGrid.scale }
            o.x += half(size.width - r.width); o.y += half(size.height - r.height); width = r.width
        }
        #endif
        for id in usedOrder { slots[id]?.root.placeAsGroup(CGRect(origin: o, size: size)) }
        guard let block = lastResult?.placement else { return }
        node.place(usedOrder.flatMap { slots[$0]?.root.layoutChildren ?? [] }, ctx) {
            PlacementScope(origin: o, parentWidth: width, layoutDirection: node.layoutDirection, ctx: ctx,
                           dryRun: false, parent: node).run(block)
        }
        #if os(Android) || os(Linux)
        // In Compose the slots' contents are siblings, so their zIndex orders them across slots.
        var moved = false
        for id in usedOrder {
            guard let root = slots[id]?.root else { continue }
            let z = root.layoutChildren.map(\.placementZIndex).max() ?? 0
            if root.placementZIndex != z { root.placementZIndex = z; moved = true }
        }
        if moved { node.invalidateDrawContent() }
        #endif
    }

    var alignmentLines: [AlignmentLine: CGFloat] { lastResult?.alignmentLines ?? [:] }
    var placement: ((PlacementScope) -> Void)? { lastResult?.placement }
}

/// Compose's SubcomposeLayout: measure-time composition (content depends on constraints or on the size
/// of other content, e.g. BoxWithConstraints, Scaffold).
public func SubcomposeLayout(_ modifier: Modifier = .empty, state: SubcomposeLayoutState? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             measurePolicy: @escaping (SubcomposeMeasureScope, Constraints) -> MeasureResult) {
    guard let c = Composer.current else { preconditionFailure("SubcomposeLayout outside composition") }
    let key = siteKey(file, line, column)
    let recomposer = c.composition.recomposer
    let host = c.rememberImpl(key &+ 1, keys: []) { SubcomposeHost(recomposer: recomposer) }
    host.keyHash = c.currentCompositeKeyHash
    let locals = c.currentLocals
    let modifier = modifier.materialized(key)
    emitNode(key, .subcompose(host), update: { node in
        host.node = node
        host.locals = locals
        host.policy = measurePolicy
        if let state { host.reusePolicy = state.reusePolicy; state.host = host }
        host.generation &+= 1
        node.setModifier(modifier)
        node.requestLayout()
    }, content: {})
}

/// Compose's BoxWithConstraints: content composed during measure, with the incoming constraints, and laid out as a
/// Box's (`Modifier.align` and `matchParentSize` work).
public func BoxWithConstraints(_ modifier: Modifier = .empty, contentAlignment: Alignment = .topStart, propagateMinConstraints: Bool = false,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                               content: @escaping (Constraints) -> Void) {
    SubcomposeLayout(modifier, file: file, line: line, column: column) { scope, constraints in
        let box = scope.subcompose(0) {
            Box(contentAlignment: contentAlignment, propagateMinConstraints: propagateMinConstraints) { content(constraints) }
        }.map { $0.measure(constraints) }
        let w = box.first?.width ?? constraints.minW, h = box.first?.height ?? constraints.minH
        return scope.layout(w, h) { _ in for p in box { p.place(x: 0, y: 0) } }
    }
}

/// What Compose's BoxWithConstraintsScope answers; the content of `BoxWithConstraints` is given the constraints themselves, which
/// have `minWidth`, `maxWidth`, `minHeight` and `maxHeight`. The scope's BoxScope functions are on `Modifier`.
public typealias BoxWithConstraintsScope = Constraints
public extension Constraints {
    var constraints: Constraints { self }
}

// MARK: - Lookahead

/// Compose's LookaheadScope. The scope's root layout node first runs a lookahead pass over its subtree
/// (approach modifiers transparent), recording every node's target size and position; the approach pass
/// then measures normally and `animateBounds` / `approachLayout` animate toward those targets.
public class LookaheadScopeRef: Equatable {
    @WeakNode var root: LayoutNode?
    init() {}
    public static func == (a: LookaheadScopeRef, b: LookaheadScopeRef) -> Bool { a === b }
}
public let LocalLookaheadScope = staticCompositionLocalOf { nil as LookaheadScopeRef? }

/// Compose's `LookaheadScope { }`. Compose's root is a virtual node; here it is a pass-through box
/// (min constraints propagated; several direct children stack like a Box).
public func LookaheadScope(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           content: (LookaheadScopeRef) -> Void) {
    guard let c = Composer.current else { preconditionFailure("LookaheadScope outside composition") }
    let key = siteKey(file, line, column)
    let scope = c.rememberImpl(key, keys: []) { LookaheadScopeRef() }
    emitLookaheadRoot(key &+ 1, scope, .empty) { content(scope) }
}

/// The node of a LookaheadScope / SharedTransitionLayout: a pass-through box that runs the lookahead pass.
func emitLookaheadRoot(_ key: Int, _ scope: LookaheadScopeRef, _ modifier: Modifier, isolate: Bool = false,
                       propagateMin: Bool = true, content: () -> Void) {
    let modifier = modifier.materialized(key)
    emitNode(key, .box(.topStart, propagateMin: propagateMin), update: { n in
        n.isLookaheadRoot = true
        if isolate { n.isolate() }
        n.setModifier(modifier)
        n.sharedOverlayScope = scope as? SharedTransitionScope
        scope.root = n
    }) {
        CompositionLocalProvider(LocalLookaheadScope.provides(scope)) { content() }
    }
}

/// Compose's BoundsTransform: the animation from one place and size to another, for `animateBounds` and shared elements. By default a
/// spring (StiffnessMediumLow); `BoundsTransform { initialBounds, targetBounds in tween(500) }` chooses by the two bounds.
public struct BoundsTransform: Equatable {
    private final class Function { let f: (CGRect, CGRect) -> AnimationSpec; init(_ f: @escaping (CGRect, CGRect) -> AnimationSpec) { self.f = f } }
    private let function: Function?
    private let stiffness: CGFloat
    /// `animateBounds`: whether scrolling is animated too, and whether the content is left to be measured as the constraints say
    /// (the outer half when a modifier stands between).
    var motionFrame = false, passesConstraints = false
    /// `animateBounds`: the scope asked for, whose coordinates the position is animated in; nil: the nearest.
    weak var scope: LookaheadScopeRef?
    public init(stiffness: CGFloat = 400) { self.stiffness = stiffness; function = nil }
    public init(_ transform: @escaping (_ initialBounds: CGRect, _ targetBounds: CGRect) -> AnimationSpec) { stiffness = 0; function = Function(transform) }
    public func transform(_ initialBounds: CGRect, _ targetBounds: CGRect) -> AnimationSpec {
        function?.f(initialBounds, targetBounds) ?? .spring(stiffness: Float(stiffness), visibilityThreshold: 0.17)
    }
    public static func == (a: BoundsTransform, b: BoundsTransform) -> Bool {
        a.motionFrame == b.motionFrame && a.scope === b.scope && a.passesConstraints == b.passesConstraints && a.stiffness == b.stiffness && (a.function === b.function || areEqual(a.function?.f as Any, b.function?.f as Any))
    }
}

/// Approach state for `approachLayout`.
public struct ApproachMeasureScope: MeasureScopeDensity {
    var locals: LocalMap = [:]
    public var fontScale: CGFloat { LocalDensity.value(in: locals).fontScale }
    /// Size the content measured to in the (lookahead) pass.
    public let lookaheadSize: CGSize
    public let lookaheadConstraints: Constraints
    public let layoutDirection: LayoutDirection
    /// Pixels per point.
    public let density: CGFloat
    /// Never: this is the pass that goes there.
    public var isLookingAhead: Bool { false }
    let scopeRoot: LayoutNode?
    public func layout(_ width: CGFloat, _ height: CGFloat, alignmentLines: [AlignmentLine: CGFloat] = [:],
                       _ placementBlock: @escaping (PlacementScope) -> Void = { _ in }) -> MeasureResult {
        SwiftMultiplatform.layout(width, height, alignmentLines: alignmentLines, placementBlock)
    }
    /// The element's coordinates where the lookahead pass put it.
    public func toLookaheadCoordinates(_ coordinates: LayoutCoordinates) -> LayoutCoordinates { coordinates.lookahead }
    /// Of the LookaheadScope itself, in a placement block.
    public func lookaheadScopeCoordinates(_ scope: PlacementScope) -> LayoutCoordinates {
        scope.usesPosition()
        guard let scopeRoot else { preconditionFailure("Requesting lookaheadScopeCoordinates is not permitted from outside of a LookaheadScope.") }
        return scopeRoot.levelCoordinates(scopeRoot.modifier.elements.count)
    }
}

public final class ApproachSpec: Equatable {
    var measure: (ApproachMeasureScope, Measurable, Constraints) -> MeasureResult
    var inProgress: (CGSize) -> Bool
    var placing: (PlacementScope, LayoutCoordinates) -> Bool
    init(_ m: @escaping (ApproachMeasureScope, Measurable, Constraints) -> MeasureResult,
         _ p: @escaping (CGSize) -> Bool, _ q: @escaping (PlacementScope, LayoutCoordinates) -> Bool) { measure = m; inProgress = p; placing = q }
    public static func == (a: ApproachSpec, b: ApproachSpec) -> Bool { a === b }
}

/// The animation of one element's bounds: its place and its size each go on from where they are, with their speed, when a target changes.
final class BoundsAnimation {
    var position: CGPoint?
    var size: CGSize?
    var targetPosition: CGPoint?
    var targetSize: CGSize?
    private var positionRun: (animation: TargetBasedAnimation<CGPoint>, start: Int64)?
    private var sizeRun: (animation: TargetBasedAnimation<CGSize>, start: Int64)?
    private var lastTime: CFTimeInterval = 0
    /// Its own time, which stands still while no frame comes.
    private var clock: Int64 = 0

    /// Starts anew at `rect`, at rest.
    func reset(to rect: CGRect) {
        position = rect.origin; size = rect.size
        positionRun = nil; sizeRun = nil; lastTime = 0
    }

    /// One frame toward the targets; true while still moving.
    func step(_ transform: BoundsTransform, now: CFTimeInterval) -> Bool {
        let before = clock
        if lastTime != 0 { clock += Int64(min(0.05, max(0, now - lastTime)) * 1e9) }
        lastTime = now
        let from = CGRect(origin: position ?? .zero, size: size ?? .zero)
        let to = CGRect(origin: targetPosition ?? from.origin, size: targetSize ?? from.size)
        BoundsAnimation.advance(&position, targetPosition, &positionRun, .point, before, clock) { transform.transform(from, to) }
        BoundsAnimation.advance(&size, targetSize, &sizeRun, .size, before, clock) { transform.transform(from, to) }
        let moving = positionRun != nil || sizeRun != nil
        if !moving { lastTime = 0 }
        return moving
    }

    private static func advance<T: Equatable>(_ value: inout T?, _ target: T?, _ run: inout (animation: TargetBasedAnimation<T>, start: Int64)?,
                                              _ converter: TwoWayConverter<T>, _ before: Int64, _ now: Int64, _ spec: () -> AnimationSpec) {
        guard let v = value, let target else { run = nil; return }
        if run?.animation.targetValue != target {
            if run == nil && v == target { return }
            let speed = run.map { $0.animation.getVelocityVectorFromNanos(scaledPlayTime(before - $0.start, total: .max)) } ?? []
            run = (TargetBasedAnimation(animationSpec: spec(), typeConverter: converter, initialValue: v, targetValue: target, initialVelocityVector: speed), before)
        }
        guard let r = run else { return }
        let play = scaledPlayTime(now - r.start, total: .max)
        value = r.animation.getValueFromNanos(play)
        if r.animation.isFinishedFromNanos(play) { value = target; run = nil }
    }
}

public extension Modifier {
    /// Compose's `Modifier.animateBounds(lookaheadScope, modifier, boundsTransform, animateMotionFrameOfReference)`: position and
    /// size changes animate with a spring (content is measured at the animated size). `modifier` sits between the animation of the
    /// space taken and of the content. Scrolling is followed at once unless `animateMotionFrameOfReference`.
    __consuming func animateBounds(_ lookaheadScope: LookaheadScopeRef? = nil, modifier: Modifier = .empty,
                       boundsTransform: BoundsTransform = BoundsTransform(),
                       animateMotionFrameOfReference: Bool = false) -> Modifier {
        var transform = boundsTransform
        transform.motionFrame = animateMotionFrameOfReference
        transform.scope = lookaheadScope
        if modifier == .empty { return adding(.animateBounds(transform)) }
        var outer = transform
        outer.passesConstraints = true
        return adding(.animateBounds(outer)).then(modifier).adding(.animateBounds(transform))
    }

    /// Compose's `Modifier.approachLayout`: measure toward the lookahead size over several frames.
    __consuming func approachLayout(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        isMeasurementApproachInProgress: @escaping (CGSize) -> Bool,
                        isPlacementApproachInProgress: @escaping (PlacementScope, _ lookaheadCoordinates: LayoutCoordinates) -> Bool = { _, _ in false },
                        approachMeasure: @escaping (ApproachMeasureScope, Measurable, Constraints) -> MeasureResult) -> Modifier {
        let spec: ApproachSpec
        if let c = Composer.current {
            spec = c.rememberImpl(siteKey(file, line, column), keys: []) { ApproachSpec(approachMeasure, isMeasurementApproachInProgress, isPlacementApproachInProgress) }
            spec.measure = approachMeasure
            spec.inProgress = isMeasurementApproachInProgress
            spec.placing = isPlacementApproachInProgress
        } else {
            spec = ApproachSpec(approachMeasure, isMeasurementApproachInProgress, isPlacementApproachInProgress)
        }
        return adding(.approachLayout(spec))
    }
}

// MARK: - Measurables

extension Measurable {
    /// For our own layouts that measure a child again (flow and flex layouts): not the app's mistake that is checked for.
    func measureAgain(_ constraints: Constraints) -> Placeable { (self as? NodeMeasurable)?.unchecked(constraints) ?? measure(constraints) }
}

/// What the children of one run of a measure policy share.
final class SharedMeasureContext {
    let value: MeasureContext
    init(_ value: MeasureContext) { self.value = value }
}

/// A child node as seen by a parent layout. Three words, which is what a `Measurable` holds without a place on the heap.
struct NodeMeasurable: Measurable {
    let node: LayoutNode
    let shared: SharedMeasureContext
    private var ctx: MeasureContext { shared.value }
    /// The run of the measure policy it was made for; 0 where measuring again is not checked (subcomposed content, our own).
    var run: UInt = 0
    func measure(_ constraints: Constraints) -> Placeable {
        // Compose stops here in every build; checked in debug builds only, so that it costs nothing otherwise.
        assert(node.firstMeasure(in: run), "measure() may not be called multiple times on the same Measurable. If you want to "
            + "get the content size of the Measurable before calculating the final constraints, please use methods like "
            + "minIntrinsicWidth()/maxIntrinsicWidth() and minIntrinsicHeight()/maxIntrinsicHeight()")
        return unchecked(constraints)
    }
    func unchecked(_ constraints: Constraints) -> Placeable {
        let s = node.measure(constraints, ctx)
        return Placeable(width: s.width, height: s.height, target: .node(node), measured: node.measuredRaw)
    }
    func minIntrinsicWidth(_ height: CGFloat) -> CGFloat { node.intrinsic(.minWidth, from: 0, height, ctx) }
    func maxIntrinsicWidth(_ height: CGFloat) -> CGFloat { node.intrinsic(.maxWidth, from: 0, height, ctx) }
    func minIntrinsicHeight(_ width: CGFloat) -> CGFloat { node.intrinsic(.minHeight, from: 0, width, ctx) }
    func maxIntrinsicHeight(_ width: CGFloat) -> CGFloat { node.intrinsic(.maxHeight, from: 0, width, ctx) }
    var parentData: Any? { node.parentDataValue }
}
#endif
