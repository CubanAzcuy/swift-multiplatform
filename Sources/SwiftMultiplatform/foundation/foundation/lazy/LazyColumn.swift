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

// MARK: - State

/// One visible item after the last layout (Compose's LazyListItemInfo).
public struct LazyListItemInfo: Equatable {
    public let index: Int
    public let key: AnyHashable
    public let contentType: AnyHashable
    /// Main-axis offset from the start of the content, after the padding (negative when partly scrolled off).
    public internal(set) var offset: CGFloat
    public let size: CGFloat
    /// Grids: the lane (column of a vertical grid) and cross-axis offset of the item.
    public var lane: Int = 0
    public var crossOffset: CGFloat = 0
    public var crossSize: CGFloat = 0
    /// Grids: how many cells of its line the item takes (Compose's LazyGridItemInfo.span).
    public internal(set) var span = 1
    /// Its place along the scroll: the index in a list, the row of a vertical grid.
    var line: Int = 0
    var isVertical = true
    /// A sticky header held at the start: nothing snaps to it (Compose's nonScrollableItem).
    var isPinned = false
    /// Grids: Compose's LazyGridItemInfo.
    public var row: Int { isVertical ? line : lane }
    public var column: Int { isVertical ? lane : line }
    /// Compose's LazyGridItemInfo and LazyStaggeredGridItemInfo `offset` and `size`, in layout units (`offset` and `size` here are
    /// the main axis alone, as a list's are).
    public var gridOffset: IntOffset {
        let main = Int(offset.rounded()), cross = Int(crossOffset.rounded())
        return isVertical ? IntOffset(cross, main) : IntOffset(main, cross)
    }
    public var gridSize: IntSize {
        let main = Int(size.rounded()), cross = Int(crossSize.rounded())
        return isVertical ? IntSize(cross, main) : IntSize(main, cross)
    }
}

/// Compose's LazyListLayoutInfo.
public struct LazyListLayoutInfo: Equatable {
    public var visibleItemsInfo: [LazyListItemInfo] = []
    public var totalItemsCount = 0
    public var viewportStartOffset: CGFloat = 0
    public var viewportEndOffset: CGFloat = 0
    public var viewportSize: CGSize = .zero
    public var beforeContentPadding: CGFloat = 0
    public var afterContentPadding: CGFloat = 0
    public var mainAxisItemSpacing: CGFloat = 0
    public var reverseLayout = false
    public var orientation: Orientation = .vertical
    /// Compose's LazyGridLayoutInfo.maxSpan: how many cells a line has; 0 for a list.
    public var maxSpan = 0
}

/// Compose's LazyGrid names over the shared lazy engine.
public typealias LazyGridState = LazyListState
public typealias LazyGridLayoutInfo = LazyListLayoutInfo
public typealias LazyGridItemInfo = LazyListItemInfo

/// Scroll position as (first visible item, offset into it), like Compose's LazyListState.
/// Anchored to the first item's key, so inserts/removes above keep the viewport stable.
public final class LazyListState: Scrollable, TakesTurns {
    package let scrollMutex = MutatorMutex()
    private weak var mirror: MirroredScrollable?
    let indexState: MutableState<Int>
    package var index: Int
    package var offset: CGFloat
    package var anchorKey: AnyHashable?
    /// It has shown items: from then on an empty list is one that lost them.
    var hadItems = false
    /// Pagers: the item whose key is followed through data changes is the current page (Compose's PagerScrollPosition), this many
    /// after the first one; `anchorItem` says which it is.
    var anchorShift = 0
    /// The pager over this list, if it is one.
    weak var pager: PagerState?
    var anchorItem: (() -> Int)?
    /// Heard by the scrolling of what is inside, before the list's own (a pager's pageNestedScrollConnection).
    var innerConnection: NestedScrollConnection?
    /// Staggered grids: the first item of each lane and how far it is scrolled past (LazyStaggeredGridScrollPosition), saved so that
    /// the lanes come back.
    var laneAnchors: (indices: [Int], offsets: [Double])?
    lazy var laneInfo = LazyStaggeredGridLaneInfo()
    private var hasBeenLaidOut = false
    private var layoutWaiters: [UUID: CheckedContinuation<Void, Never>] = [:]
    package var pendingScroll: CGFloat = 0
    /// How far scrolling has moved the items, in total: what animateBounds and shared bounds don't animate (Compose's motion
    /// frame of reference). Counted when a layout follows a scroll.
    var motionShift: CGFloat = 0
    var scrolledSinceLayout = false
    /// What the next measure takes of it. On Android and Linux lists move by whole pixels, as Google's: the rest waits, so that
    /// small steps add up.
    var scrollToTake: CGFloat {
        #if os(Android) || os(Linux)
        PixelGrid.round(pendingScroll)
        #else
        pendingScroll
        #endif
    }
    /// Inside a LookaheadScope: a lookahead pass has measured this list. From then on it alone moves the scroll position; the approach
    /// pass only reads it, plus what `deltaBetweenPasses` still has to go.
    var hasLookaheadOccurred = false
    let deltaBetweenPasses = LazyLayoutScrollDeltaBetweenPasses()
    /// Toward higher / lower item indices (layout terms).
    var listCanForward = false
    var listCanBackward = false
    var reverseLayout = false
    /// Toward higher item indices, wherever those are.
    public var canScrollForward: Bool { listCanForward }
    public var canScrollBackward: Bool { listCanBackward }
    private let lastScrolled = LastScrolled()
    /// What a finger drags the list with (Compose's interactionSource: DragInteraction.Start/Stop/Cancel).
    let internalInteractionSource = MutableInteractionSource()
    public var interactionSource: InteractionSource { internalInteractionSource }
    public var lastScrolledForward: Bool { lastScrolled.forward.value }
    public var lastScrolledBackward: Bool { lastScrolled.backward.value }
    /// The first item is at the bottom or the right.
    var isMirrored: Bool {
        reverseLayout != (layoutInfoState.untrackedValue.orientation == .horizontal && node?.layoutDirection == .rtl)
    }
    var onScreen: Scrollable {
        guard isMirrored else { return self }
        if let mirror { return mirror }
        let m = MirroredScrollable(self); mirror = m
        return m
    }
    /// Sticky headers stay below the content padding (UIKit's, under a bar) instead of at the edge of the list.
    package var headersBelowPadding = false
    @WeakNode package var node: LayoutNode? { didSet { overscroll.layoutNode = node } }
    package weak var clock: FrameClock? { didSet { overscroll.clock = clock } }
    /// iOS rubber band (applied in placement) and the fling behaviour from `LazyColumn(flingBehavior:)`.
    var overscroll: IOSOverscrollEffect { (givenOverscroll as? IOSOverscrollEffect) ?? ends.bounce }
    let ends = ContainerOverscroll()
    /// The `overscrollEffect` of the list over this state.
    private(set) var givenOverscroll: OverscrollEffect? = FactoryOverscrollEffect.shared
    func giveOverscroll(_ effect: OverscrollEffect?) {
        guard !isSameOverscroll(effect, givenOverscroll) else { return }
        givenOverscroll = effect
        if let bounce = effect?.bounce { connect(bounce) }
    }
    private func connect(_ bounce: IOSOverscrollEffect) {
        bounce.viewport = { [weak self] in
            guard let i = self?.layoutInfoState.untrackedValue else { return 800 }
            return i.orientation == .vertical ? i.viewportSize.height : i.viewportSize.width
        }
        bounce.canScroll = { [weak self] in self.map { $0.canScrollForward || $0.canScrollBackward } ?? false }
        bounce.isVertical = { [weak self] in self?.layoutInfoState.untrackedValue.orientation == .vertical }
        bounce.layoutNode = node
        bounce.clock = clock
    }
    /// The given effect, or what the local factory gives this list.
    var activeOverscroll: OverscrollEffect? {
        let vertical = layoutInfoState.untrackedValue.orientation == .vertical
        guard givenOverscroll === FactoryOverscrollEffect.shared else {
            (givenOverscroll?.shown as? LayerOverscrollEffect)?.attach(to: node, layer: node?.isolationLayer, vertical: vertical)
            return givenOverscroll
        }
        return ends.effect(on: node, layer: node?.isolationLayer, vertical: vertical)
    }
    /// How far the content is moved by the effect.
    var overscrollDisplacement: CGFloat {
        givenOverscroll === FactoryOverscrollEffect.shared ? ends.bounce.displacement : givenOverscroll?.displacement ?? 0
    }
    var flingBehavior: FlingBehavior?
    /// Called with the viewport's main size before each measure (a pager whose page size or first offset comes from it).
    package var beforeMeasure: ((CGFloat) -> Void)?
    /// Compose's beyondViewportPageCount: items composed past each end of the viewport.
    var beyondBoundsPages = 0

    private var flingVelocity: CGFloat = 0
    private var flingLast: Int64?
    private var flingToken = 0
    private let friction: CGFloat = 2.0   // UIScrollView.DecelerationRate.normal ≈ 0.998/ms

    let offsetState: MutableState<CGFloat>
    package let layoutInfoState = mutableStateOf(LazyListLayoutInfo())
    /// How long the content is and how far it is scrolled, for scroll bars. Read `layoutInfo` first to hear of changes.
    var extent: (() -> (content: CGFloat, position: CGFloat))?
    /// The item at a scroll position and how far into it that is.
    var itemAt: ((CGFloat) -> (index: Int, offset: CGFloat))?
    /// What was given with the state; it goes before the list's own `cacheWindow`.
    public var prefetchStrategy: LazyListPrefetchStrategy?
    var gridPrefetchStrategy: LazyGridPrefetchStrategy?
    var cacheWindow: LazyLayoutCacheWindow?
    /// The list was sent elsewhere: what was prepared is of no use.
    var onJump: (() -> Void)?
    private let progress = ScrollProgress()
    private var flingRunning = false

    /// `cacheWindow`: what to prepare ahead and to keep behind, for whatever list uses this state.
    public convenience init(cacheWindow: LazyLayoutCacheWindow, firstVisibleItemIndex: Int = 0, firstVisibleItemScrollOffset: CGFloat = 0) {
        self.init(firstVisibleItemIndex: firstVisibleItemIndex, firstVisibleItemScrollOffset: firstVisibleItemScrollOffset)
        self.cacheWindow = cacheWindow
    }

    public init(firstVisibleItemIndex: Int = 0, firstVisibleItemScrollOffset: CGFloat = 0) {
        index = firstVisibleItemIndex
        offset = firstVisibleItemScrollOffset
        indexState = mutableStateOf(firstVisibleItemIndex)
        offsetState = mutableStateOf(firstVisibleItemScrollOffset)
        connect(ends.bounce)
    }

    /// Observable: composables reading this recompose when the first visible item changes.
    public var firstVisibleItemIndex: Int { indexState.value }
    /// Observable (changes every scrolled frame: prefer reading it in draw/layout lambdas or derivedStateOf).
    public var firstVisibleItemScrollOffset: CGFloat { offsetState.value }
    /// Observable: visible items, total count and viewport after the last layout.
    public var layoutInfo: LazyListLayoutInfo { layoutInfoState.value }
    /// Observable: true while the user drags, a fling runs or an animated scroll runs.
    public var isScrollInProgress: Bool { progress.state.value }
    var isMoving: Bool { progress.state.untrackedValue }
    public func setScrollInProgress(_ active: Bool) { if active { progress.begin() } else { progress.end() } }

    /// Spring-animated scroll by `delta` points. Suspends until settled.
    @MainActor
    public func animateScrollBy(_ delta: CGFloat) async {
        await awaitFirstLayout()
        if Task.isCancelled { return }
        stopFling()
        await animateScroll(self, by: delta, clock: clock)
    }

    /// Compose's AwaitFirstLayoutModifier: returns after the first layout, or when the task is cancelled.
    @MainActor
    func awaitFirstLayout() async {
        guard !hasBeenLaidOut else { return }
        let id = UUID()
        await withTaskCancellationHandler {
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                if Task.isCancelled { c.resume() } else { layoutWaiters[id] = c }
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.layoutWaiters.removeValue(forKey: id)?.resume() }
        }
    }
    func laidOut() {
        hasBeenLaidOut = true
        guard !layoutWaiters.isEmpty else { return }
        let waiters = layoutWaiters.values
        layoutWaiters = [:]
        waiters.forEach { $0.resume() }
    }

    /// Animates to an item (Compose's `LazyLayoutScrollScope.animateScrollToItem`): toward it until it shows, then onto it.
    @MainActor
    public func animateScrollToItem(_ index: Int, scrollOffset: CGFloat = 0) async {
        await awaitFirstLayout()
        if Task.isCancelled { return }
        guard let clock, !layoutInfoState.untrackedValue.visibleItemsInfo.isEmpty else { return scrollToItem(index, scrollOffset: scrollOffset) }
        guard let turn = scrollMutex.take(.default) else { return }
        stopFling()
        codeScrolls.insert(ObjectIdentifier(self))
        setScrollInProgress(true)
        defer { codeScrolls.remove(ObjectIdentifier(self)); setScrollInProgress(false); scrollMutex.end(turn) }
        await scroll(toItem: max(0, index), scrollOffset, clock) { !turn.isOver && !Task.isCancelled }
    }

    /// The item is at the start after the next layout, whatever its key was before (Compose's requestScrollToItem: for position changes
    /// during data updates). Ends a fling or an animation.
    public func requestScrollToItem(_ index: Int, scrollOffset: CGFloat = 0) {
        scrollMutex.end(scrollMutex.take(.default))
        jump(to: index, scrollOffset: scrollOffset)
    }

    /// Positive delta scrolls toward higher indices. Consumed by the next measure pass.
    public func scrollBy(_ delta: CGFloat) {
        if delta != 0, delta > 0 ? listCanForward : listCanBackward { lastScrolled.note(delta) }
        pendingScroll += delta
        #if os(Android) || os(Linux)
        guard scrollToTake != 0 else { return }          // less than half a pixel: nothing would move
        #endif
        scrolledSinceLayout = true
        LayoutNode.onlyScrolls = true          // the list stays as big as it is
        defer { LayoutNode.onlyScrolls = false }
        node?.requestLayout()
    }

    #if os(Android) || os(Linux)
    /// Compose's onScroll: what reaches past an end is not taken, so that it goes on to a nested parent or the overscroll effect in
    /// the same step. The end is known once the first or the last item is in the last layout.
    public func dispatchRawDelta(_ delta: CGFloat) -> CGFloat {
        guard delta != 0, delta > 0 ? listCanForward : listCanBackward else { return 0 }
        var used = delta
        if delta < 0 {
            if index == 0 { used = max(delta, min(0, -(offset + pendingScroll))) }
        } else {
            let info = layoutInfoState.untrackedValue
            if info.visibleItemsInfo.last?.index == info.totalItemsCount - 1 {
                var end: CGFloat = 0
                for item in info.visibleItemsInfo { end = max(end, item.offset + item.size) }
                used = min(delta, max(0, end - (info.viewportEndOffset - info.afterContentPadding) - pendingScroll))
            }
        }
        if used != 0 { scrollBy(used) }
        return used
    }
    #endif

    /// Ends a fling or an animation; does nothing while a finger scrolls.
    public func scrollToItem(_ index: Int, scrollOffset: CGFloat = 0) {
        guard let turn = scrollMutex.take(.default) else { return }
        jump(to: index, scrollOffset: scrollOffset)
        scrollMutex.end(turn)
    }

    func jump(to index: Int, scrollOffset: CGFloat = 0) {
        stopFling()
        if index != self.index { onJump?() }
        self.index = max(0, index)
        #if os(Android) || os(Linux)
        offset = PixelGrid.round(scrollOffset)
        #else
        offset = scrollOffset
        #endif
        anchorKey = nil
        anchorShift = 0
        laneAnchors = nil
        pendingScroll = 0
        scrolledSinceLayout = true
        deltaBetweenPasses.stop()
        node?.requestLayout()
    }

    public func fling(velocity: CGFloat) {
        stopFling()
        guard abs(velocity) > 50 else { setScrollInProgress(false); return }
        flingVelocity = velocity
        flingLast = nil
        flingRunning = true                   // takes over the drag's "in progress" count
        scheduleFling(flingToken)
    }

    public func stopFling() {
        flingToken += 1
        endFling()
    }

    private func endFling() {
        if flingRunning { flingRunning = false; setScrollInProgress(false) }
    }

    private func scheduleFling(_ token: Int) {
        clock?.withFrameNanos { [weak self] t in self?.flingFrame(t, token) }
    }

    private func flingFrame(_ t: Int64, _ token: Int) {
        guard token == flingToken else { return }
        if let last = flingLast {
            let dt = min(CGFloat(t - last) / 1e9, 1 / 30)
            let decay = exp(-friction * dt)
            scrollBy(flingVelocity * (1 - decay) / friction)   // exact integral of v0·e^(−kt)
            flingVelocity *= decay
        }
        flingLast = t
        let blocked = (flingVelocity > 0 && !canScrollForward) || (flingVelocity < 0 && !canScrollBackward)
        if abs(flingVelocity) > 10 && !blocked { scheduleFling(token) } else { endFling() }
    }
}

extension LazyListState: RestorableValue {
    public var savedValue: Any {
        if let lanes = laneAnchors { return [index, Double(offset), lanes.indices, lanes.offsets] as [Any] }
        return [index, Double(offset)] as [Any]
    }
    public func restore(from saved: Any) {
        guard let a = saved as? [Any], a.count == 2 || a.count == 4, let i = a[0] as? Int, let o = a[1] as? Double else { return }
        index = i
        offset = CGFloat(o)
        anchorKey = nil
        if a.count == 4, let indices = a[2] as? [Int], let offsets = a[3] as? [Double], indices.count == offsets.count { laneAnchors = (indices, offsets) }
        indexState.value = i
        offsetState.value = CGFloat(o)
    }
}

/// Remembered and saveable (position survives navigation and recycling, like Compose's).
public func rememberLazyListState(initialFirstVisibleItemIndex: Int = 0, initialFirstVisibleItemScrollOffset: CGFloat = 0,
                                  prefetchStrategy: LazyListPrefetchStrategy? = nil, cacheWindow: LazyLayoutCacheWindow? = nil,
                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> LazyListState {
    let s = rememberSaveable(file: file, line: line, column: column) {
        LazyListState(firstVisibleItemIndex: initialFirstVisibleItemIndex,
                      firstVisibleItemScrollOffset: initialFirstVisibleItemScrollOffset)
    }
    if let prefetchStrategy { s.prefetchStrategy = prefetchStrategy }
    if let cacheWindow { s.cacheWindow = cacheWindow }
    return s
}

// MARK: - DSL

/// Compose's GridItemSpan.
public struct GridItemSpan: Equatable {
    public let currentLineSpan: Int
    public init(_ span: Int) {
        precondition(span > 0, "The span value should be higher than 0")
        currentLineSpan = span
    }
}
/// Compose's LazyGridItemSpanScope.
public struct LazyGridItemSpanScope {
    public let maxLineSpan: Int
    public let maxCurrentLineSpan: Int
}
/// Compose's GridCells: how many lanes and how wide.
public enum GridCells: Equatable {
    case fixed(Int)
    case adaptive(minSize: CGFloat)
    case fixedSize(CGFloat)
    public static func Fixed(_ n: Int) -> GridCells { .fixed(n) }
    public static func Adaptive(_ minSize: CGFloat) -> GridCells { .adaptive(minSize: minSize) }
    public static func FixedSize(_ size: CGFloat) -> GridCells { .fixedSize(size) }

    /// Lane sizes for `available` cross size with `spacing` between lanes (Compose's calculateCrossAxisCellSizes).
    func laneSizes(_ available: CGFloat, _ spacing: CGFloat) -> [CGFloat] {
        func split(_ n: Int) -> [CGFloat] {
            let n = max(1, n)
            let total = max(0, available - spacing * CGFloat(n - 1))
            let base = PixelGrid.floor(total / CGFloat(n)), pixel = 1 / PixelGrid.scale
            var extra = Int(((total - base * CGFloat(n)) / pixel).rounded(.down))
            return (0..<n).map { _ in base + (extra > 0 ? { extra -= 1; return pixel }() : 0) }
        }
        switch self {
        case .fixed(let n):
            precondition(n > 0, "Provided count should be larger than zero")
            return split(n)
        case .adaptive(let m):
            precondition(m > 0, "Provided min size should be larger than zero.")
            return split(max(1, Int((available + spacing) / (m + spacing))))
        case .fixedSize(let size):
            precondition(size > 0, "Provided size should be larger than zero.")
            let n = max(1, Int((available + spacing) / (size + spacing)))
            return Array(repeating: min(size, available), count: n)
        }
    }
}

public typealias LazyGridScope = LazyListScope

/// Compose's StaggeredGridItemSpan.
public enum StaggeredGridItemSpan: Equatable {
    case singleLane, fullLine
    public static let SingleLane = StaggeredGridItemSpan.singleLane, FullLine = StaggeredGridItemSpan.fullLine
}

public final class LazyListScope {
    struct Interval: LazyLayoutInterval {
        let count: Int
        let key: ((Int) -> AnyHashable)?
        let contentType: (Int) -> AnyHashable
        var type: (Int) -> AnyHashable? { contentType }
        let content: (Int) -> Void
        var sticky = false
        /// Grids: span of local item i given the line scope.
        var span: ((Int, LazyGridItemSpanScope) -> Int)? = nil
        /// Staggered grids: local item i spans every lane.
        var fullLine: ((Int) -> Bool)? = nil
    }

    // Staggered grid DSL (LazyStaggeredGridScope).
    public func item(key: AnyHashable? = nil, contentType: AnyHashable = "item", span: StaggeredGridItemSpan,
                     content: @escaping () -> Void) {
        let keyFn: ((Int) -> AnyHashable)? = key.map { k in { (_: Int) -> AnyHashable in k } }
        var iv = Interval(count: 1, key: keyFn, contentType: { _ in contentType }, content: { _ in content() })
        iv.fullLine = { _ in span == .fullLine }
        intervals.append(iv)
    }
    public func items<T>(_ data: [T], key: ((T) -> AnyHashable)? = nil, contentType: @escaping (T) -> AnyHashable = { _ in "item" },
                         span: @escaping (T) -> StaggeredGridItemSpan, itemContent: @escaping (T) -> Void) {
        let keyFn: ((Int) -> AnyHashable)? = key.map { k in { (i: Int) -> AnyHashable in k(data[i]) } }
        var iv = Interval(count: data.count, key: keyFn, contentType: { contentType(data[$0]) }, content: { itemContent(data[$0]) })
        iv.fullLine = { span(data[$0]) == .fullLine }
        intervals.append(iv)
    }
    var intervals: [Interval] = []

    /// Compose's `stickyHeader`: stays pinned to the top until the next header pushes it off.
    public func stickyHeader(key: AnyHashable? = nil, contentType: AnyHashable = "stickyHeader", content: @escaping () -> Void) {
        let keyFn: ((Int) -> AnyHashable)? = key.map { k in { (_: Int) -> AnyHashable in k } }
        var iv = Interval(count: 1, key: keyFn, contentType: { _ in contentType }, content: { _ in content() })
        iv.sticky = true
        iv.span = { _, scope in scope.maxLineSpan }
        intervals.append(iv)
    }

    /// Compose's `stickyHeader { index -> }`: the content is told the header's place in the list.
    public func stickyHeader(key: AnyHashable? = nil, contentType: AnyHashable = "stickyHeader", content: @escaping (Int) -> Void) {
        let index = intervals.reduce(0) { $0 + $1.count }
        stickyHeader(key: key, contentType: contentType) { content(index) }
    }
    public func items(count: Int, key: ((Int) -> AnyHashable)? = nil, span: @escaping (LazyGridItemSpanScope, Int) -> GridItemSpan,
                      contentType: @escaping (Int) -> AnyHashable = { _ in "item" }, itemContent: @escaping (Int) -> Void) {
        var iv = Interval(count: count, key: key, contentType: contentType, content: itemContent)
        iv.span = { i, sc in span(sc, i).currentLineSpan }
        intervals.append(iv)
    }
    public func itemsIndexed<T>(_ data: [T], key: ((Int, T) -> AnyHashable)? = nil, span: @escaping (LazyGridItemSpanScope, Int, T) -> GridItemSpan,
                                contentType: @escaping (Int, T) -> AnyHashable = { _, _ in "item" }, itemContent: @escaping (Int, T) -> Void) {
        itemsIndexed(data, key: key, contentType: contentType, itemContent: itemContent)
        intervals[intervals.count - 1].span = { i, sc in span(sc, i, data[i]).currentLineSpan }
    }
    // The same for staggered grids.
    public func items(count: Int, key: ((Int) -> AnyHashable)? = nil, contentType: @escaping (Int) -> AnyHashable = { _ in "item" },
                      span: @escaping (Int) -> StaggeredGridItemSpan, itemContent: @escaping (Int) -> Void) {
        var iv = Interval(count: count, key: key, contentType: contentType, content: itemContent)
        iv.fullLine = { span($0) == .fullLine }
        intervals.append(iv)
    }
    public func itemsIndexed<T>(_ data: [T], key: ((Int, T) -> AnyHashable)? = nil, contentType: @escaping (Int, T) -> AnyHashable = { _, _ in "item" },
                                span: @escaping (Int, T) -> StaggeredGridItemSpan, itemContent: @escaping (Int, T) -> Void) {
        itemsIndexed(data, key: key, contentType: contentType, itemContent: itemContent)
        intervals[intervals.count - 1].fullLine = { span($0, data[$0]) == .fullLine }
    }

    // Grid DSL (LazyGridScope): items with spans.
    public func item(key: AnyHashable? = nil, span: ((LazyGridItemSpanScope) -> GridItemSpan)?, contentType: AnyHashable = "item",
                     content: @escaping () -> Void) {
        let keyFn: ((Int) -> AnyHashable)? = key.map { k in { (_: Int) -> AnyHashable in k } }
        var iv = Interval(count: 1, key: keyFn, contentType: { _ in contentType }, content: { _ in content() })
        if let span { iv.span = { _, sc in span(sc).currentLineSpan } }
        intervals.append(iv)
    }
    public func items<T>(_ data: [T], key: ((T) -> AnyHashable)? = nil, span: ((LazyGridItemSpanScope, T) -> GridItemSpan)?,
                         contentType: @escaping (T) -> AnyHashable = { _ in "item" }, itemContent: @escaping (T) -> Void) {
        let keyFn: ((Int) -> AnyHashable)? = key.map { k in { (i: Int) -> AnyHashable in k(data[i]) } }
        var iv = Interval(count: data.count, key: keyFn, contentType: { contentType(data[$0]) }, content: { itemContent(data[$0]) })
        if let span { iv.span = { i, sc in span(sc, data[i]).currentLineSpan } }
        intervals.append(iv)
    }

    public func item(key: AnyHashable? = nil, contentType: AnyHashable = "item", content: @escaping () -> Void) {
        let keyFn: ((Int) -> AnyHashable)? = key.map { k in { (_: Int) -> AnyHashable in k } }
        intervals.append(Interval(count: 1, key: keyFn, contentType: { _ in contentType }, content: { _ in content() }))
    }

    public func items<T>(_ data: [T], key: ((T) -> AnyHashable)? = nil,
                         contentType: @escaping (T) -> AnyHashable = { _ in "item" },
                         itemContent: @escaping (T) -> Void) {
        let keyFn: ((Int) -> AnyHashable)? = key.map { k in { (i: Int) -> AnyHashable in k(data[i]) } }
        intervals.append(Interval(count: data.count, key: keyFn,
                                  contentType: { contentType(data[$0]) },
                                  content: { itemContent(data[$0]) }))
    }

    public func itemsIndexed<T>(_ data: [T], key: ((Int, T) -> AnyHashable)? = nil,
                                contentType: @escaping (Int, T) -> AnyHashable = { _, _ in "item" },
                                itemContent: @escaping (Int, T) -> Void) {
        let keyFn: ((Int) -> AnyHashable)? = key.map { k in { (i: Int) -> AnyHashable in k(i, data[i]) } }
        intervals.append(Interval(count: data.count, key: keyFn,
                                  contentType: { contentType($0, data[$0]) },
                                  content: { itemContent($0, data[$0]) }))
    }

    public func items(count: Int, key: ((Int) -> AnyHashable)? = nil,
                      contentType: @escaping (Int) -> AnyHashable = { _ in "item" },
                      itemContent: @escaping (Int) -> Void) {
        intervals.append(Interval(count: count, key: key, contentType: contentType, content: itemContent))
    }
}

struct DefaultLazyKey: Hashable, StableKeyConvertible {
    let index: Int
    var stableKey: String { "lazy-index:\(index)" }
}

final class LazyItemProvider {
    private let list = MutableIntervalList<LazyListScope.Interval>()
    private let intervals: [LazyListScope.Interval]
    var count: Int { list.size }
    private var nearestKeys: (range: Range<Int>, map: NearestRangeKeyIndexMap)?
    private var keyIndex: [AnyHashable: Int]?

    init(_ intervals: [LazyListScope.Interval]) {
        self.intervals = intervals
        for iv in intervals { list.addInterval(size: iv.count, value: iv) }
    }

    /// Whether every interval has the same items, by what its closures captured.
    func isSame(as o: LazyItemProvider) -> Bool {
        guard count == o.count, intervals.count == o.intervals.count else { return false }
        for (a, b) in zip(intervals, o.intervals) {
            guard a.count == b.count, a.sticky == b.sticky else { return false }
            guard closuresEqual(in: KeyOf(f: a.key), KeyOf(f: b.key)), closuresEqual(in: TypeOf(f: a.contentType), TypeOf(f: b.contentType)),
                  closuresEqual(in: ContentOf(f: a.content), ContentOf(f: b.content)), closuresEqual(in: SpanOf(f: a.span), SpanOf(f: b.span)),
                  closuresEqual(in: LineOf(f: a.fullLine), LineOf(f: b.fullLine)) else { return false }
        }
        return true
    }
    // One closure each, as `closuresEqual(in:)` reads them.
    private struct KeyOf { let f: ((Int) -> AnyHashable)? }
    private struct TypeOf { let f: (Int) -> AnyHashable }
    private struct ContentOf { let f: (Int) -> Void }
    private struct SpanOf { let f: ((Int, LazyGridItemSpanScope) -> Int)? }
    private struct LineOf { let f: ((Int) -> Bool)? }

    private func locate(_ i: Int) -> (LazyListScope.Interval, Int) {
        let run = list[i]
        return (run.value, i - run.startIndex)
    }

    func key(_ i: Int) -> AnyHashable {
        let (iv, local) = locate(i)
        return iv.key?(local) ?? AnyHashable(DefaultLazyKey(index: i))
    }

    func contentType(_ i: Int) -> AnyHashable {
        let (iv, local) = locate(i)
        return iv.contentType(local)
    }

    func content(_ i: Int) -> () -> Void {
        let (iv, local) = locate(i)
        return { iv.content(local) }
    }

    /// Indices of sticky headers, ascending.
    lazy var stickyIndices: [Int] = {
        var out: [Int] = []
        for run in list.intervals where run.value.sticky { out.append(run.startIndex) }
        return out
    }()

    func span(_ i: Int, _ scope: LazyGridItemSpanScope) -> Int {
        let (iv, local) = locate(i)
        return iv.span.map { max(1, $0(local, scope)) } ?? 1      // one above maxLineSpan fits no line (prepareLines)
    }
    var hasSpans: Bool { intervals.contains { $0.span != nil } }

    func isFullLine(_ i: Int) -> Bool {
        let (iv, local) = locate(i)
        return iv.fullLine?(local) ?? false
    }
    lazy var hasFullLine: Bool = intervals.contains { $0.fullLine != nil }

    /// `near`: the item to look around first, as Compose does. An item that has gone further is found too (Compose lets go of it),
    /// for which all keys are read once.
    func index(of key: AnyHashable, near: Int? = nil) -> Int? {
        // Compose's findIndexByKey: around the place it was at. An item that went further is let go, and the list stays at its index.
        if let near {
            let range = calculateNearestItemsRange(max(near, 0))
            if nearestKeys?.range != range { nearestKeys = (range, NearestRangeKeyIndexMap(range, list)) }
            guard let i = nearestKeys?.map.getIndex(key), i >= 0 else { return nil }
            return i
        }
        if keyIndex == nil {
            var m: [AnyHashable: Int] = [:]
            m.reserveCapacity(count)
            for i in 0..<count { m[self.key(i)] = i }
            keyIndex = m
        }
        return keyIndex?[key]
    }
}

// MARK: - Subcompose host (SubcomposeLayoutState + LazyLayout item reuse)

/// Owns one Composition per item slot. Items leaving the viewport are deactivated (remembered
/// values forgotten, slot table and nodes kept) into a pool keyed by contentType, then reused with
/// `setContentWithReuse` for the next item of that type: node trees are recycled, not rebuilt.
final class LazyListHost: RememberObserver, PrefetchItemHost, LazyListPrefetchScope, LazyGridPrefetchScope {
    final class Slot {
        let root: LayoutNode
        let composition: Composition
        var key: AnyHashable
        let contentType: AnyHashable
        var generation = -1
        /// The index it was last composed or asked for at: where a pinned item is looked for first.
        var index = -1
        /// Layout pass that last used this slot.
        var pass = 0
        var registry = SaveableStateRegistry()
        /// `localsVersion` its parentLocals were built from.
        var localsVersion = -1
        #if os(Android) || os(Linux)
        /// The layout direction it was last composed for.
        var direction: LayoutDirection?
        #endif
        /// Held composed while off screen (Compose's PinnableContainer): a video that plays, a text with a selection in it.
        var pins = 0
        var pinnable: LazyListPinnableItem?
        init(root: LayoutNode, composition: Composition, key: AnyHashable, contentType: AnyHashable) {
            self.root = root; self.composition = composition; self.key = key; self.contentType = contentType
        }
    }

    weak var recomposer: Recomposer?
    private(set) var state: LazyListState?
    private var provider = LazyItemProvider([])
    var stickyHeadersEnabled = true
    private var generation = 0
    private var pass = 0
    private weak var visibleProvider: LazyItemProvider?
    private var locals: LocalMap = [:]
    private var localsVersion = 0
    private var spacing: CGFloat = 0
    private var padding = EdgeInsets()
    private var horizontalAlignment: HAlign = .start
    private(set) var userScrollEnabled = true
    var itemCount: Int { provider.count }

    private var active: [AnyHashable: Slot] = [:]
    private var pool: [AnyHashable: [Slot]] = [:]
    /// The roots of the items kept for reuse (ui-test's assertIsDeactivated).
    var pooledRoots: [LayoutNode] { pool.values.flatMap { $0.map(\.root) } }
    private var visible: [Placed] = []
    /// The rows in item order, for the focus search.
    var focusOrder: [LayoutNode] { visible.sorted { $0.index < $1.index }.map { $0.slot.root } }
    /// An item composed ahead of time. On Apple's platforms its edits wait until it is applied: no nodes or effects, abandoned for free.
    private final class Prefetched: PrecomposedItem {
        let slot: Slot, fromPool: Bool
        weak var host: LazyListHost?
        /// A lazy layout was composed inside it.
        var hasNestedLazy = false
        /// It scrolled in, or its content failed.
        var isOver = false
        var root: LayoutNode { slot.root }
        #if os(Android) || os(Linux)
        /// Composed over several frames; nil once applied.
        var paused: PausedComposition?
        var isApplied: Bool { paused == nil }
        var isComposed: Bool { paused?.isComplete ?? true }
        #else
        var content: (() -> Void)?
        var pending: PendingComposition?
        var isApplied: Bool { content == nil && pending == nil }
        var isComposed: Bool { content == nil }
        #endif
        init(_ host: LazyListHost, _ slot: Slot, _ fromPool: Bool, _ content: @escaping () -> Void) {
            self.host = host; self.slot = slot; self.fromPool = fromPool
            #if os(Android) || os(Linux)
            paused = fromPool ? slot.composition.setPausableContentWithReuse(content) : slot.composition.setPausableContent(content)
            #else
            self.content = content
            #endif
        }
        func compose(_ shouldPause: @escaping () -> Bool) {
            #if os(Android) || os(Linux)
            guard let c = paused else { return }
            var pauses = false
            while !c.isComplete, !pauses { c.resume { pauses = shouldPause(); return pauses } }
            if c.isResolved { fail() }
            #else
            guard let content else { return }
            self.content = nil
            let before = LazyListHost.composedCount
            pending = slot.composition.precompose(content, reuse: fromPool)
            hasNestedLazy = LazyListHost.composedCount != before
            #endif
        }
        private func fail() { isOver = true; if host?.prefetched[slot.key] === self { host?.prefetched[slot.key] = nil } }
        /// Nodes, effects and table edits land now.
        func apply() {
            host?.forgetSaved(slot.key)            // its registry took them
            #if os(Android) || os(Linux)
            guard let c = paused else { return }
            paused = nil
            if !c.isComplete { c.resume { false } }
            if c.isResolved { fail() } else { c.apply() }
            #else
            if content != nil { compose { false } }
            pending?.apply()
            pending = nil
            #endif
        }
        func premeasure(_ c: Constraints) -> [CGSize] {
            guard let host, var mc = host.lastMeasureContext else { return [] }
            mc.postLayout = nil
            host.premeasuredCount += 1
            return [slot.root.measure(c, mc)]
        }
        /// Given up, unless it shows by now.
        func dispose() {
            guard !isOver, let host, host.prefetched[slot.key] === self else { return }
            host.prefetched[slot.key] = nil
            isOver = true
            if isApplied { slot.generation = -1; return host.recycle(slot) }
            #if os(Android) || os(Linux)
            paused?.cancel()                      // its composition ends with it
            #else
            pending?.abandon()
            if fromPool {
                slot.root.deactivateModifiers(from: host.state?.node?.rootOwner)      // attached again when it was taken
                host.pool[slot.contentType, default: []].append(slot)
            } else { slot.composition.disposeReleasingMovableContent() }
            #endif
        }
    }
    /// The context of the last measured item (premeasure of prefetched items).
    private var lastMeasureContext: MeasureContext?
    /// Items composed before they show, by key.
    private var prefetched: [AnyHashable: Prefetched] = [:]
    private let maxPooledPerType = 7
    /// SaveableStateHolder: rememberSaveable values of items that left the viewport, by item key.
    private var savedStates: [AnyHashable: [Int: Any]] = [:]

    init(recomposer: Recomposer?) { self.recomposer = recomposer }

    // Process-death restoration: item states go into the parent registry under this list's key.
    private weak var parentRegistry: SaveableStateRegistry?
    private var parentToken: UUID?
    private var parentKey = 0
    private var restoredByStableKey: [String: [Int: Any]] = [:]

    /// Compose's compositeKeyHashCode where the list is. An item's goes on from it and its own key, as Compose's
    /// `SaveableStateProvider(key)` mixes it in: what items `retain` must not be taken for another's.
    var keyHash = 0
    private func itemKeyHash(_ key: AnyHashable) -> Int { keyHash &* 31 &+ ((key.base as? DefaultLazyKey)?.index ?? stableHash(key)) }

    func connect(parent: SaveableStateRegistry?, key: Int) {
        guard parentToken == nil, let parent else { return }
        parentRegistry = parent
        parentKey = key
        if let saved = parent.consumeRestored(key) as? [String: [String: Any]] {
            for (itemKey, values) in saved {
                var m: [Int: Any] = [:]
                for (k, v) in values { if let i = Int(k) { m[i] = v } }
                restoredByStableKey[itemKey] = m
            }
        }
        parentToken = parent.register(key) { [weak self] in self?.savePropertyList() ?? [:] }
    }

    private func savePropertyList() -> [String: [String: Any]] {
        var out: [String: [String: Any]] = [:]
        func add(_ key: AnyHashable, _ values: [Int: Any]) {
            guard let sk = stableKeyString(key) else { return }
            var m: [String: Any] = [:]
            for (k, v) in values where canBeSaved(v) { m[String(k)] = v }
            if !m.isEmpty { out[sk] = m }
        }
        for (k, values) in restoredByStableKey {
            var m: [String: Any] = [:]
            for (i, v) in values { m[String(i)] = v }
            out[k] = m
        }
        for (key, values) in savedStates { add(key, values) }
        for s in active.values { add(s.key, s.registry.performSave()) }
        return out
    }

    /// Saved values for an item key: from this session, else from the restored state.
    private func takeSaved(_ key: AnyHashable) -> [Int: Any] {
        if let s = savedStates.removeValue(forKey: key) { return s }
        if let sk = stableKeyString(key), let r = restoredByStableKey.removeValue(forKey: sk) { return r }
        return [:]
    }

    func onRemembered() {}
    func onForgotten() {
        if let t = parentToken { parentRegistry?.unregister(parentKey, t) }
        parentToken = nil
        disposeAll()
    }

    /// Called from the LazyColumn node's update during apply.
    func update(provider: LazyItemProvider, locals: LocalMap, localsUnchanged: Bool, spacing: CGFloat, padding: EdgeInsets,
                horizontalAlignment: HAlign, userScrollEnabled: Bool, state: LazyListState, cacheWindow: LazyLayoutCacheWindow?, node: LayoutNode) {
        // The same items with the same captures: the ones on screen stay as they are.
        let same = localsUnchanged && generation > 0 && (self.provider === provider || self.provider.isSame(as: provider))
        if !same {
            self.provider = provider
            self.locals = locals
            localsVersion &+= 1
            generation &+= 1                 // item content lambdas changed: refresh active items
        }
        let newSpacing = PixelGrid.dimension(spacing), newPadding = PixelGrid.dimension(padding)     // whole pixels on Android, as LazyList.kt
        if newSpacing != self.spacing || newPadding != self.padding { measuredWith = nil }     // a scroll alone would keep the old places
        self.spacing = newSpacing
        self.padding = newPadding
        self.horizontalAlignment = horizontalAlignment
        self.userScrollEnabled = userScrollEnabled
        self.state = state
        state.node = node
        state.clock = recomposer?.frameClock
        state.extent = { [weak self] in self?.extent() ?? (0, 0) }
        state.itemAt = { [weak self] in self?.item(at: $0) ?? (0, 0) }
        node.lazyHost = self
        chooseStrategy(state, cacheWindow)
        node.prefetchState = prefetchState
        state.onJump = { [weak self] in self?.strategy?.window?.resetStrategy() }
        node.isolate(clip: true, scrollVertical: vertical)
        node.isolationLayer?.props.clipReach = LayoutNode.scrollClipReach(vertical: vertical)
        node.requestLayout()
    }

    private func slot(for index: Int) -> Slot {
        // Still on screen since the last pass, with the same content: no key lookups.
        if visibleProvider === provider, let first = visible.first?.index, first >= 0, index >= first, index - first < visible.count {
            let p = visible[index - first]
            if p.index == index, p.slot.generation == generation { return p.slot }
        }
        let key = provider.key(index)
        if let p = prefetched.removeValue(forKey: key) {
            p.apply()
            if !p.isOver { p.isOver = true; active[key] = p.slot }
        }
        if let s = active[key] {
            if s.generation != generation {
                s.generation = generation; s.index = index
                s.composition.parentLocals = itemLocals(s)
                s.composition.setContent(provider.content(index))   // skips unchanged children
            }
            return s
        }
        let type = provider.contentType(index)
        let s: Slot
        if var bucket = pool[type], let reused = bucket.popLast() {
            pool[type] = bucket
            s = reused
            s.key = key
            s.registry.reset(restored: takeSaved(key))   // same object: the item's locals map stays valid
            if s.localsVersion != localsVersion { s.composition.parentLocals = itemLocals(s) }
            s.composition.parentKeyHash = itemKeyHash(key)
            s.root.resetModifierNodes()
            s.composition.setContentWithReuse(provider.content(index))
        } else {
            let root = LayoutNode(kind: .box(.topStart))
            root.lazyItemOf = self; root.madeFor = state?.node
            root.isolate()                  // each item records into its own layer: scrolling moves it, no re-record
            let comp = Composition(rootNode: root, applier: LayoutNodeApplier(root: root),
                                   recomposer: recomposer, parentLocals: locals)
            s = Slot(root: root, composition: comp, key: key, contentType: type)
            s.registry = SaveableStateRegistry(restored: takeSaved(key))
            comp.parentLocals = itemLocals(s)
            comp.parentKeyHash = itemKeyHash(key)
            comp.setContent(provider.content(index))
        }
        s.generation = generation; s.index = index
        active[key] = s
        return s
    }

    private func itemLocals(_ s: Slot) -> LocalMap {
        s.localsVersion = localsVersion
        var m = locals
        m[ObjectIdentifier(LocalSaveableStateRegistry)] = Optional(s.registry) as Any
        let pin = s.pinnable ?? LazyListPinnableItem(self, s.root)
        s.pinnable = pin; pin.parent = LocalPinnableContainer.value(in: locals)
        m[ObjectIdentifier(LocalPinnableContainer)] = Optional<PinnableContainer>(pin) as Any
        #if os(Android) || os(Linux)
        // A static local's change doesn't reach into a subcomposition by itself: a flipped direction recomposes the item.
        let d = LocalLayoutDirection.value(in: locals)
        s.root.setLayoutDirection(d)
        if s.direction != d { if s.direction != nil { s.composition.inheritedValuesChanged() }; s.direction = d }
        #endif
        return m
    }

    // MARK: Configuration (LazyColumn / LazyRow / grids / pagers share this engine)

    /// Main axis is vertical (LazyColumn, vertical grids, VerticalPager).
    private(set) var vertical = true
    private var reverse = false
    private var cells: GridCells?
    private var crossSpacing: CGFloat = 0
    /// Pagers: every item's main size from the viewport's main size (PageSize).
    private var fixedMain: ((CGFloat) -> CGFloat)?
    /// Where the lines go when they are smaller than the list; nil: at its start.
    private var arrangement: Arrangement?
    private var crossArrangement: Arrangement = .start
    /// Cross alignment of an item inside its lane (column: horizontalAlignment, row: verticalAlignment).
    private var crossAlign: (CGFloat) -> CGFloat = { _ in 0 }

    private(set) var staggered = false
    var isPager: Bool { fixedMain != nil }

    func configure(vertical: Bool, reverse: Bool, cells: GridCells?, crossSpacing: CGFloat,
                   fixedMain: ((CGFloat) -> CGFloat)?, crossAlign: @escaping (CGFloat) -> CGFloat, staggered: Bool = false,
                   arrangement: Arrangement? = nil, crossArrangement: Arrangement = .start) {
        if self.vertical != vertical || self.reverse != reverse { for s in active.values { s.root.requestLayout() } }
        if self.reverse != reverse || self.crossSpacing != PixelGrid.dimension(crossSpacing) { measuredWith = nil }
        self.arrangement = arrangement; self.crossArrangement = crossArrangement
        self.vertical = vertical; self.reverse = reverse; self.cells = cells; self.crossSpacing = PixelGrid.dimension(crossSpacing)
        self.staggered = staggered
        self.fixedMain = fixedMain; self.crossAlign = crossAlign
    }

    // `reverse` starts at the other end, with the padding that is there.
    private var mainStartPad: CGFloat { vertical ? (reverse ? padding.bottom : padding.top) : (reverse ? padding.right : padding.left) }
    private var mainEndPad: CGFloat { vertical ? (reverse ? padding.top : padding.bottom) : (reverse ? padding.left : padding.right) }

    /// What an item's roots are measured with and where they go in it: one after another (LazyListMeasuredItem).
    func measureItem(_ children: [LayoutNode], _ c: Constraints, _ ctx: MeasureContext) -> CGSize {
        var main: CGFloat = 0, cross: CGFloat = 0
        let c = isPager ? c.loosened : c
        for ch in children {
            let m = ch.measure(c, ctx)
            main += vertical ? m.height : m.width
            cross = max(cross, vertical ? m.width : m.height)
        }
        return vertical ? CGSize(width: cross, height: main) : CGSize(width: main, height: cross)
    }
    func itemPositions(_ sizes: [CGSize], in size: CGSize, rtl: Bool) -> [CGPoint] {
        var at: CGFloat = 0
        return sizes.map { s in
            let length = vertical ? s.height : s.width, total = vertical ? size.height : size.width
            let main = reverse ? total - at - length : at
            at += length
            let cross = isGrid ? 0 : crossAlign(vertical ? size.width - s.width : size.height - s.height)
            let x = vertical ? cross : main
            return CGPoint(x: rtl ? size.width - x - s.width : x, y: vertical ? main : cross)
        }
    }
    /// What `fillParentMaxSize` fills: the list without its padding.
    let parentSize = mutableStateOf(CGSize.zero)
    private var crossStartPad: CGFloat { vertical ? padding.left : padding.top }
    private var crossEndPad: CGFloat { vertical ? padding.right : padding.bottom }

    // MARK: Lines (one item per line for lists; a row of cells for grids)

    private var laneSizes: [CGFloat] = [0]
    private var lanePositions: [CGFloat] = [0]
    private func laneSpan(_ lane: Int, _ end: Int) -> CGFloat { end <= lane ? 0 : lanePositions[end - 1] + laneSizes[end - 1] - lanePositions[lane] }
    private var lineStarts: [Int]?          // grids with spans: first item of each line
    /// What each item answered then: it isn't asked again with another line (Compose's knownCurrentItemSpan).
    private var lineSpans: [Int] = []
    /// Weak, as `lengthsProvider`: a later provider may have the address of one that is gone.
    private weak var linesProvider: LazyItemProvider?
    private var linesLanes = 0

    var laneCount: Int { laneSizes.count }
    private var isGrid: Bool { cells != nil }

    private func prepareLines() {
        guard isGrid, provider.hasSpans else { lineStarts = nil; return }
        if linesProvider === provider, linesLanes == laneCount, lineStarts != nil { return }
        var starts: [Int] = []
        lineSpans = []
        lineSpans.reserveCapacity(provider.count)
        var used = laneCount
        for i in 0..<provider.count {
            let sp = provider.span(i, LazyGridItemSpanScope(maxLineSpan: laneCount, maxCurrentLineSpan: laneCount - (used % laneCount)))
            // As Compose: no line takes such an item, its line stays empty and the grid ends before it.
            if sp > laneCount { break }
            if used + sp > laneCount { starts.append(i); used = 0 }
            used += sp
            lineSpans.append(sp)
        }
        lineStarts = starts
        linesProvider = provider; linesLanes = laneCount
    }
    private var lineCount: Int {
        if let ls = lineStarts { return ls.count }
        return isGrid ? (provider.count + laneCount - 1) / laneCount : provider.count
    }
    private func lineOf(_ item: Int) -> Int {
        if let ls = lineStarts {
            var lo = 0, hi = ls.count - 1
            while lo < hi { let mid = (lo + hi + 1) / 2; if ls[mid] <= item { lo = mid } else { hi = mid - 1 } }
            return lo
        }
        return isGrid ? item / laneCount : item
    }
    private func items(inLine l: Int) -> Range<Int> {
        // `lineSpans` holds the items that are in lines.
        if let ls = lineStarts { return ls.indices.contains(l) ? ls[l]..<(l + 1 < ls.count ? ls[l + 1] : lineSpans.count) : 0..<0 }
        if isGrid { return (l * laneCount)..<min(provider.count, (l + 1) * laneCount) }
        return l..<(l + 1)
    }

    struct Placed { let slot: Slot; var main: CGFloat; let cross: CGFloat; let lane: Int; let crossSize: CGFloat; let index: Int }

    /// Items placed outside the viewport: for assistive tech, pinned ones and those a focus search asks for (see `measure`).
    private var beyondPlaced: [Placed] = []
    /// What a focus search asked to have composed (Compose's LazyLayoutBeyondBoundsInfo).
    let beyondBoundsInfo = LazyLayoutBeyondBoundsInfo()
    var isReversed: Bool { reverse }
    private var isHolding: Bool { beyondBoundsInfo.hasIntervals() || active.values.contains { $0.pins > 0 } }

    /// The pinned items and those asked for beyond bounds that are not in place yet, ascending.
    private func heldItems(_ placed: [Placed]) -> [Int] {
        var held = Set(active.values.filter { $0.pins > 0 }.compactMap { slot -> Int? in
            let i = slot.index      // without reading every key, when it is still there
            return i >= 0 && i < provider.count && provider.key(i) == slot.key ? i : provider.index(of: slot.key)
        })
        if beyondBoundsInfo.hasIntervals() {
            let end = min(beyondBoundsInfo.end, provider.count - 1)
            if beyondBoundsInfo.start <= end { held.formUnion(beyondBoundsInfo.start...end) }
        }
        for p in placed { held.remove(p.index) }
        for p in beyondPlaced { held.remove(p.index) }
        return held.sorted()
    }
    /// Lines composed past each end of the viewport: 1 while VoiceOver / Switch Control run (or forced by
    /// tests), else 0 (Compose's default).
    static var beyondBoundsLinesOverride: Int?
    static var beyondBoundsLines: Int {
        if let o = beyondBoundsLinesOverride { return o }
        #if os(tvOS)
        return 2                // the remote's next stop has to be there, and what is left of the page under a tab bar
        #endif
        #if !os(tvOS)
        return AssistiveTechStatus.shared.running ? 1 : 0
        #endif
    }

    private func itemConstraints(_ cross: CGFloat, _ fixed: CGFloat?) -> Constraints {
        let minCross = isGrid ? cross : 0
        return vertical ? Constraints(minW: minCross, maxW: cross, minH: fixed ?? 0, maxH: fixed ?? .infinity)
                        : Constraints(minW: fixed ?? 0, maxW: fixed ?? .infinity, minH: minCross, maxH: cross)
    }

    /// Scratch for `measureLine`: reused so measuring a line allocates nothing.
    private var lineBuf: [Placed] = []

    /// Measures one line; returns its main size. Its items (cross offsets relative to cross start) are in
    /// `lineBuf` until the next call.
    @discardableResult
    private func measureLine(_ l: Int, _ ctx: MeasureContext, mainMax: CGFloat) -> CGFloat {
        lineBuf.removeAll(keepingCapacity: true)
        var lane = 0, lineMain: CGFloat = 0
        let fixed = fixedMain?(mainMax)
        for i in items(inLine: l) {
            let s = slot(for: i)
            s.pass = pass
            let span = isGrid && lineStarts != nil ? lineSpans[i] : 1
            let cross: CGFloat
            var crossPos: CGFloat = 0
            if isGrid {
                let end = min(laneCount, lane + span)
                cross = laneSpan(lane, end)
                crossPos = lane < laneCount ? lanePositions[lane] : 0
            } else {
                cross = laneSizes[0]
            }
            let sz = s.root.measure(itemConstraints(cross, fixed), ctx)
            lastMeasureContext = ctx
            let m = vertical ? sz.height : sz.width
            let itemCross = vertical ? sz.width : sz.height
            lineMain = max(lineMain, m)
            // Lists align inside the final cross size in place(); grids inside the lane here.
            lineBuf.append(Placed(slot: s, main: 0, cross: isGrid ? crossPos + crossAlign(cross - itemCross) : 0, lane: lane, crossSize: itemCross, index: i))
            lane += span
        }
        lengths.set(l, Double(lineMain), key: provider.key(items(inLine: l).lowerBound))
        return lineMain
    }

    // MARK: Length of the content (scroll bars)

    private var lengths = LineLengths()
    private weak var lengthsProvider: LazyItemProvider?
    private var lengthsLanes = 0

    private var lastMoving: CFTimeInterval = -.infinity
    /// Whether the scroll bar can be on screen: then the estimate stands still.
    private func barShows(_ state: LazyListState) -> Bool {
        let now = CACurrentMediaTime(), shows = now - lastMoving < 0.8
        if state.isMoving { lastMoving = now }
        return shows
    }

    private func prepareLengths(_ n: Int) {
        guard lengthsProvider !== provider || lengths.count != n || lengthsLanes != laneCount else { return }
        // Another width keeps the old sizes until they are measured again: nearer than a mean.
        if lengthsLanes != laneCount { lengths.reset(n) } else {
            lengths.adopt(n, key: { provider.key(items(inLine: $0).lowerBound) }, line: { key in
                guard let i = provider.index(of: key) else { return nil }
                let l = lineOf(i)
                return items(inLine: l).lowerBound == i ? l : nil
            })
        }
        lengthsProvider = provider; lengthsLanes = laneCount
    }

    private func extent() -> (content: CGFloat, position: CGFloat) {
        guard let state, provider.count > 0 else { return (0, 0) }
        let index = min(state.index, provider.count - 1)
        if staggered {
            guard sgLengths.count == provider.count else { return (0, 0) }
            // Asked between a jump and its layout: the estimate.
            let at = state.laneAnchors == nil ? CGFloat(sgLengths.start(index, spacing: 0)) + state.offset : sgPosition
            return (sgContent, at)
        }
        guard lengths.count == lineCount else { return (0, 0) }
        return (CGFloat(lengths.length(spacing: Double(spacing))) + mainStartPad + mainEndPad,
                CGFloat(lengths.start(lineOf(index), spacing: Double(spacing))) + state.offset)
    }
    private func item(at position: CGFloat) -> (index: Int, offset: CGFloat) {
        guard provider.count > 0 else { return (0, 0) }
        if staggered {
            guard sgLengths.count == provider.count else { return (0, 0) }
            let at = sgLengths.line(at: Double(position), spacing: 0)
            return (at.line, CGFloat(at.offset))
        }
        guard lengths.count == lineCount else { return (0, 0) }
        let at = lengths.line(at: Double(position), spacing: Double(spacing))
        return (items(inLine: at.line).lowerBound, CGFloat(at.offset))
    }

    // MARK: Measure

    private var lastSize: CGSize = .zero
    private var lastPlacedCount = 0
    private var listCrossInner: CGFloat = 0
    private var lastWidth: CGFloat { lastSize.width }

    private var measuredWith: Constraints?
    private var hasSpareSpace = false
    /// How much of the start of the list a pinned header covers.
    private(set) var stickingSize: CGFloat = 0
    private var pinnedHeader: Int?
    nonisolated(unsafe) static var skippedMeasures = 0
    /// Set by a list that was asked for its size along an axis without a limit, for `ComposeView.intrinsicContentSize`.
    nonisolated(unsafe) static var unboundedWhileSizing = (width: false, height: false)
    /// Compose's `copyWithScrollDeltaWithoutRemeasure`: when the scroll keeps the same items on screen, only
    /// their offsets change. False: measure normally.
    private func scrollWithoutRemeasure(_ c: Constraints, _ state: LazyListState, viewport: CGFloat) -> Bool {
        let delta = state.scrollToTake
        guard delta != 0, !beyondBoundsInfo.hasIntervals(), measuredWith == c, state.node?.approachInSubtree != true, !staggered, !tracker.active, provider.stickyIndices.isEmpty,
              visibleProvider === provider else { return false }
        // What is placed past the ends (a pager's pages beyond the viewport) comes after what shows, and moves with it.
        let inView = visible.dropLast(beyondPlaced.count)
        guard let shown = inView.first, let last = inView.last, !hasSpareSpace,
              let first = inView.first(where: { $0.index == state.index }), state.anchorShift != 0 || first.slot.key == state.anchorKey else { return false }
        for p in visible where p.slot.generation != generation || p.slot.root.needsMeasure { return false }
        func itemSize(_ p: Placed) -> CGFloat { vertical ? p.slot.root.measuredSize.height : p.slot.root.measuredSize.width }
        // A grid's line is as long as its longest item.
        func size(_ p: Placed) -> CGFloat {
            isGrid ? inView.reduce(0) { $1.main == p.main ? max($0, itemSize($1)) : $0 } : itemSize(p)
        }
        let offset = state.offset + delta
        guard offset >= 0, offset < size(first) + spacing - Self.hair else { return false }
        // The start padding shows items before the first one.
        if delta > 0 { guard shown.main + size(shown) + spacing > delta else { return false } } else {
            guard shown.index == 0 || shown.main - delta <= 0 else { return false }
        }
        if delta > 0 {
            let after = lineOf(last.index) == lineCount - 1 ? 0 : spacing
            guard last.main + size(last) + after - viewport > delta else { return false }    // needs another item, or the end
        } else {
            guard last.main - delta < viewport else { return false }                             // the last item leaves
        }
        state.pendingScroll -= delta
        state.scrolledSinceLayout = false
        state.motionShift += state.isMirrored ? delta : -delta
        for i in visible.indices { visible[i].main -= delta }
        for i in tracker.lastPlaced.indices { tracker.lastPlaced[i].1 -= delta }
        state.offset = offset
        if state.offsetState.untrackedValue != offset { state.offsetState.value = offset }
        state.listCanBackward = first.index > 0 || offset > 0
        state.listCanForward = state.listCanForward || delta < 0
        var info = state.layoutInfoState.untrackedValue
        for i in info.visibleItemsInfo.indices { info.visibleItemsInfo[i].offset -= delta }
        state.layoutInfoState.value = info
        strategy?.onScroll(-delta, info)
        LazyListHost.skippedMeasures += 1
        return true
    }

    private static let hair: CGFloat = 1e-6

    func measure(_ c: Constraints, _ ctx: MeasureContext) -> CGSize {
        let mainBound = vertical ? c.maxH : c.maxW
        // Only asked how big it would be with no room at all: nothing is laid out, or a list on screen would lose its items and
        // take itself for scrolled to the end until the next layout.
        if ctx.sizing, (vertical ? c.maxH : c.maxW) <= 0 { return CGSize(width: c.minW, height: c.minH) }
        // Only asked how big it would like to be, with no limit: it has no answer short of making every item.
        if ctx.sizing, !mainBound.isFinite || isGrid && !(vertical ? c.maxW : c.maxH).isFinite {
            if vertical ? !c.maxH.isFinite : !c.maxW.isFinite { if vertical { LazyListHost.unboundedWhileSizing.height = true } else { LazyListHost.unboundedWhileSizing.width = true } }
            else if vertical { LazyListHost.unboundedWhileSizing.width = true } else { LazyListHost.unboundedWhileSizing.height = true }
            return CGSize(width: c.minW, height: c.minH)
        }
        precondition(mainBound.isFinite,
                     "\(vertical ? "LazyColumn" : "LazyRow") was measured with unbounded \(vertical ? "height" : "width") (e.g. inside a scroll container of the same axis). Give it a size or weight.")
        guard let state else { return CGSize(width: c.minW, height: c.minH) }
        // The second pass of a LookaheadScope. (Without approach modifiers no lookahead pass runs, and this is the only one.)
        let isApproach = !ctx.lookahead && state.hasLookaheadOccurred && state.node?.approachInSubtree == true
        if ctx.lookahead { state.hasLookaheadOccurred = true }
        let crossBound = vertical ? c.maxW : c.maxH
        precondition(!isGrid || crossBound.isFinite,
                     "Lazy\(vertical ? "Vertical" : "Horizontal")\(staggered ? "StaggeredGrid's" : "Grid's") \(vertical ? "width" : "height") should be bound by parent.")
        let viewport = mainBound
        state.beforeMeasure?(viewport)
        let beyondLines = max(LazyListHost.beyondBoundsLines, state.beyondBoundsPages)
        let crossInner = max(0, (crossBound.isFinite ? crossBound : 0) - crossStartPad - crossEndPad)
        laneSizes = cells?.laneSizes(crossInner, crossSpacing) ?? [crossBound.isFinite ? crossInner : .infinity]
        lanePositions = isGrid ? crossArrangement.arrange(crossInner, laneSizes) : [0]
        let inner = max(0, viewport - mainStartPad - mainEndPad)
        let crossMax = crossBound.isFinite ? crossInner : .infinity
        let parent = vertical ? CGSize(width: crossMax, height: inner) : CGSize(width: inner, height: crossMax)
        if !isApproach, parentSize.untrackedValue != parent { parentSize.value = parent }
        let holdsEstimate = barShows(state)
        if scrollWithoutRemeasure(c, state, viewport: viewport) { return lastSize }
        measuredWith = c
        if staggered { return measureStaggered(c, ctx, state, viewport: viewport, crossBound: crossBound, isApproach: isApproach) }
        prepareLines()
        let n = lineCount
        prepareLengths(n)
        pass &+= 1
        state.reverseLayout = reverse

        func lineMain(_ l: Int) -> CGFloat { measureLine(l, ctx, mainMax: viewport) }

        hasSpareSpace = false
        var scrolledNow: CGFloat = 0, movementNow: CGFloat = 0
        var finalCross: CGFloat = 0
        func finish(_ placed: [Placed], index: Int, offset: CGFloat, reachedEnd: Bool, bottom: CGFloat) -> CGSize {
            // Cross size: the constraint if bounded, else the widest item (LazyRow in a Column).
            // Lists wrap the largest visible item within the constraints (Compose); grids fill the cross axis.
            let contentCross = (placed.map { $0.cross + $0.crossSize }.max() ?? 0) + crossStartPad + crossEndPad
            let minCross = vertical ? c.minW : c.minH
            finalCross = isGrid && crossBound.isFinite ? crossBound : min(crossBound, max(minCross, contentCross))
            listCrossInner = max(0, finalCross - crossStartPad - crossEndPad)
            let main = min(viewport, max(vertical ? c.minH : c.minW, bottom + mainEndPad))
            lastSize = vertical ? CGSize(width: finalCross, height: main) : CGSize(width: main, height: finalCross)
            if !holdsEstimate { lengths.updateEstimate() }
            consumedScroll = consumed(of: scrolledNow, movement: movementNow)
            commit(state, index: index, offset: offset, placed: placed, reachedEnd: reachedEnd, bottom: bottom, viewport: viewport,
                   pass: isApproach ? .approach(ctx) : (ctx.lookahead ? .lookahead : .only))
            return lastSize
        }

        guard n > 0, viewport > 0 else {
            let at = state.placeWhileEmpty(n)
            let size = finish([], index: at.index, offset: at.offset, reachedEnd: true, bottom: mainStartPad)
            if !isApproach { notifyPrefetch(state, 0) }
            return size
        }
        state.hadItems = true

        var line = lineOf(min(max(state.index, 0), max(0, provider.count - 1)))
        if let k = state.anchorKey, let found = provider.index(of: k, near: state.index + state.anchorShift) {
            line = lineOf(min(max(found - state.anchorShift, 0), max(0, provider.count - 1)))
        }
        line = min(max(line, 0), n - 1)
        let scrolled = isApproach ? 0 : state.scrollToTake
        var offset = state.offset + (isApproach ? state.deltaBetweenPasses.scrollDeltaBetweenPasses : scrolled)
        if !isApproach { state.pendingScroll -= scrolled }
        var scrolledBack: CGFloat = 0

        /// A line with the space after it (Compose's mainAxisSizeWithSpacings).
        func advance(_ main: CGFloat) -> CGFloat { max(0, main + spacing) }

        while offset < 0 && line > 0 {
            line -= 1
            offset += advance(lineMain(line))
        }
        var movement = scrolled + max(0, -offset)            // less what goes past the start
        offset = max(0, offset)
        while line < n - 1 {
            let h = advance(lineMain(line))
            // Many small steps end a hair before the place they were meant for (359.9999999 of 360): that is the next line, as in whole pixels.
            if offset >= h - Self.hair { offset = max(0, offset - h); line += 1 } else { break }
        }

        var lines: [(first: Int, size: CGFloat)] = []         // into `placed`, for the arrangement
        func fill() -> (placed: [Placed], lines: Int, bottom: CGFloat) {
            var placed: [Placed] = [], end = mainStartPad - offset
            lines.removeAll(keepingCapacity: true)
            placed.reserveCapacity(lastPlacedCount + 4)
            var y = mainStartPad - offset
            var l = line, count = 0
            while l < n && (y < viewport || count == 0) {
                let h = measureLine(l, ctx, mainMax: viewport)
                lines.append((placed.count, h))
                for var p in lineBuf { p.main = y; placed.append(p) }
                end = y + h; y += advance(h)
                l += 1; count += 1
            }
            lastPlacedCount = placed.count
            return (placed, count, end)
        }

        var result = fill()
        var reachedEnd = line + result.lines == n
        if reachedEnd {
            var gap = viewport - (result.bottom + mainEndPad)
            if gap > 0 && (offset > 0 || line > 0) {
                let asked = gap
                defer { scrolledBack = asked - max(0, gap) - max(0, scrolled); movement -= asked - max(0, gap) }
                while gap > 0 && (offset > 0 || line > 0) {
                    if offset >= gap { offset -= gap; gap = 0 } else {
                        gap -= offset; offset = 0
                        if line > 0 { line -= 1; offset = advance(lineMain(line)) }
                    }
                }
                result = fill()
                reachedEnd = line + result.lines == n
            }
        }
        var placed = result.placed
        // Lines that are scrolled into the padding at the start still show there.
        var firstLine = line, top = mainStartPad - offset
        if top > 0, firstLine > 0 {
            var before: [Placed] = []
            while top > 0, firstLine > 0 {
                firstLine -= 1
                top -= advance(measureLine(firstLine, ctx, mainMax: viewport))
                before.insert(contentsOf: lineBuf.map { var p = $0; p.main = top; return p }, at: 0)
            }
            placed.insert(contentsOf: before, at: 0)
        }
        // Smaller than the list: the arrangement says where they go.
        let size0 = max(vertical ? c.minH : c.minW, 0)
        if reachedEnd, line == 0, offset == 0, result.bottom + mainEndPad < min(size0, viewport) {
            hasSpareSpace = true
            let total = min(size0, viewport) - mainStartPad - mainEndPad
            let how = arrangement ?? Arrangement(reverse ? .end : .start, spacing: spacing)
            let sizes = lines.map(\.size), at = how.arrange(total, reverse ? sizes.reversed() : sizes)
            for (i, l) in lines.enumerated() {
                let main = mainStartPad + (reverse ? total - at[lines.count - 1 - i] - l.size : at[i])
                for k in l.first..<(i + 1 < lines.count ? lines[i + 1].first : placed.count) { placed[k].main = main }
            }
        }
        // Beyond-bounds items (Compose's LazyLayout beyondBoundsItemCount): while assistive tech runs, one line
        // past each end is composed and placed outside the viewport, so VoiceOver / Switch Control can move to
        // it (focusing it scrolls it in). Not part of layoutInfo's visible items.
        beyondPlaced.removeAll()
        if beyondLines > 0 {
            var before = firstLine, top = top
            for _ in 0..<beyondLines where before > 0 {
                before -= 1
                let h = measureLine(before, ctx, mainMax: viewport)
                top -= advance(h)
                for var p in lineBuf { p.main = top; beyondPlaced.append(p) }
            }
            var after = line + result.lines, y = result.bottom + spacing
            for _ in 0..<beyondLines where after < n {
                let h = measureLine(after, ctx, mainMax: viewport)
                for var p in lineBuf { p.main = y; beyondPlaced.append(p) }
                y += advance(h)
                after += 1
            }
        }

        // Pinned items and those asked for are measured and placed past the ends, as Compose places them outside the viewport.
        if isHolding {
            var before = min(top, beyondPlaced.map(\.main).min() ?? top), after = result.bottom + spacing
            for p in beyondPlaced where p.main >= result.bottom {
                after = max(after, p.main + (vertical ? p.slot.root.measuredSize.height : p.slot.root.measuredSize.width) + spacing)
            }
            let lines = heldItems(placed).map { lineOf($0) }.reduce(into: [Int]()) { if $0.last != $1 { $0.append($1) } }
            for l in lines.reversed() where l < firstLine {
                let h = measureLine(l, ctx, mainMax: viewport)
                before -= advance(h)
                for var p in lineBuf { p.main = before; beyondPlaced.append(p) }
            }
            for l in lines where l >= firstLine {
                let h = measureLine(l, ctx, mainMax: viewport)
                for var p in lineBuf { p.main = after; beyondPlaced.append(p) }
                after += advance(h)
            }
        }

        // Sticky headers: the last header at or above the first visible item stays pinned at the
        // start, pushed off by the next header.
        stickingSize = 0
        pinnedHeader = nil
        if stickyHeadersEnabled, !provider.stickyIndices.isEmpty, let first = placed.first {
            let headers = provider.stickyIndices
            if let h = headers.last(where: { $0 <= first.index }) {
                var hp: Placed
                if let k = placed.firstIndex(where: { $0.index == h }) { hp = placed.remove(at: k) } else {
                    measureLine(lineOf(h), ctx, mainMax: viewport)
                    hp = lineBuf[0]
                }
                let edge = state.headersBelowPadding ? mainStartPad : 0
                let hSize = vertical ? hp.slot.root.measuredSize.height : hp.slot.root.measuredSize.width
                var pos = hp.index < first.index ? edge : max(hp.main, edge)
                if let next = placed.first(where: { $0.index > h && headers.contains($0.index) }), next.main < pos + advance(hSize) {
                    pos = next.main - advance(hSize)
                }
                stickingSize = max(0, pos + hSize)
                hp.main = pos
                pinnedHeader = h
                beyondPlaced.removeAll { $0.index == h }
                placed.append(hp)                // last: drawn above the items
            }
        }

        if !ctx.lookahead { keepAroundItems(firstLine, line + result.lines - 1) }      // isKeepAroundDuringLookaheadDisabled
        let firstItem = items(inLine: line).lowerBound
        scrolledNow = scrolled; movementNow = movement
        let size = finish(placed, index: firstItem, offset: offset, reachedEnd: reachedEnd, bottom: result.bottom)
        if isApproach {
            if firstItem == state.index, abs(offset - state.offset) < 0.5 { state.deltaBetweenPasses.stop() }
        } else {
            notifyPrefetch(state, scrolled)
            if ctx.lookahead { scrollBackForApproach(state, scrolledBack) }
        }
        return size
    }

    /// What the lookahead pass scrolled back by at the end of the content, the approach passes go to gradually.
    private func scrollBackForApproach(_ state: LazyListState, _ delta: CGFloat) {
        guard delta > 0 else { return }
        let clock = recomposer?.frameClock
        assumeMainActor {
            state.deltaBetweenPasses.updateScrollDeltaForApproach(delta, clock: clock) { [weak state] in state?.node?.requestLayout(approachOnly: true) }
        }
    }

    // MARK: Staggered grids (LazyStaggeredGridMeasure has Compose's algorithm)

    /// For the scroll bar: each item's share of the length, where the viewport is along it and how long it all is.
    private var sgLengths = LineLengths()
    private weak var sgLengthsProvider: LazyItemProvider?
    private var sgLanes = 0
    private var sgPosition: CGFloat = 0
    private var sgContent: CGFloat = 0

    private func staggeredContext(_ n: Int, viewport: CGFloat, measureSize: @escaping (Int, Int, Bool) -> CGFloat) -> LazyStaggeredGridMeasureContext? {
        guard let state else { return nil }
        let provider = provider
        return LazyStaggeredGridMeasureContext(
            laneInfo: state.laneInfo, laneCount: laneSizes.count, itemCount: n,
            mainAxisAvailableSize: viewport - mainStartPad - mainEndPad, beforeContentPadding: mainStartPad,
            afterContentPadding: mainEndPad, mainAxisSpacing: spacing,
            isFullSpan: { $0 >= 0 && $0 < n && provider.hasFullLine && provider.isFullLine($0) }, measureSize: measureSize)
    }

    private func measureStaggered(_ c: Constraints, _ ctx: MeasureContext, _ state: LazyListState,
                                  viewport: CGFloat, crossBound: CGFloat, isApproach: Bool) -> CGSize {
        let commitPass: MeasurePass = isApproach ? .approach(ctx) : (ctx.lookahead ? .lookahead : .only)
        let asked = isApproach ? state.deltaBetweenPasses.scrollDeltaBetweenPasses : state.scrollToTake
        beyondPlaced.removeAll()
        let n = provider.count
        let L = laneSizes.count
        pass &+= 1
        state.reverseLayout = reverse
        func sized(_ content: CGFloat) -> CGSize {
            let main = min(viewport, max(vertical ? c.minH : c.minW, content))
            return vertical ? CGSize(width: crossBound, height: main) : CGSize(width: main, height: crossBound)
        }
        lastSize = sized(0)
        guard n > 0, viewport > 0 else {
            let at = state.placeWhileEmpty(n)
            commit(state, index: at.index, offset: at.offset, placed: [], reachedEnd: true, bottom: 0, viewport: viewport, pass: commitPass)
            return lastSize
        }
        state.hadItems = true
        // The scroll bar's lengths follow the data by key.
        var estimatePosition = sgLanes != L
        if sgLanes != L { sgLengths.reset(n) }
        else if sgLengths.count != n || sgLengthsProvider !== provider {
            sgLengths.adopt(n, key: { provider.key($0) }, line: { provider.index(of: $0) })
        }
        sgLengthsProvider = provider; sgLanes = L

        var measured: [Int: Placed] = [:]
        func measureItem(_ i: Int, _ lane: Int, _ isFull: Bool) -> CGFloat {
            let s = slot(for: i); s.pass = pass
            lastMeasureContext = ctx
            let sz = s.root.measure(staggeredConstraints(lane, isFull), ctx)
            let main = vertical ? sz.height : sz.width
            sgLengths.set(i, Double(isFull ? main + spacing : (main + spacing) / CGFloat(L)), key: provider.key(i))
            measured[i] = Placed(slot: s, main: 0, cross: isFull ? 0 : lanePositions[lane], lane: isFull ? 0 : lane,
                                 crossSize: vertical ? sz.width : sz.height, index: i)
            return main
        }
        guard let grid = staggeredContext(n, viewport: viewport, measureSize: measureItem) else { return lastSize }

        // Where each lane was, or what a scroll to an item starts them with.
        var indices: [Int], offsets: [CGFloat]
        if let saved = state.laneAnchors, !saved.indices.isEmpty {
            indices = saved.indices
            offsets = saved.offsets.map { CGFloat($0) }
            // The first item's key says where it went (updateScrollPositionIfTheFirstItemWasMoved).
            if let key = state.anchorKey {
                let found = provider.index(of: key, near: state.index)
                let moved = found ?? indices[0]
                if !indices.contains(moved) {
                    indices = grid.fillNearestIndices(min(max(moved, 0), n - 1))
                    estimatePosition = true
                }
            }
        } else {
            indices = grid.fillNearestIndices(min(max(state.index, 0), n - 1))
            offsets = Array(repeating: state.offset, count: indices.count)
            estimatePosition = true
        }
        (indices, offsets) = grid.initialPosition(indices, offsets)
        let result = grid.measure(scrollDelta: -asked, initialItemIndices: indices, initialItemOffsets: offsets,
                                  scrollToBeConsumed: -asked, canRestartMeasure: true)

        var placed: [Placed] = result.visibleItems.compactMap { item, offset in
            guard var p = measured[item.index] else { return nil }
            p.main = offset + mainStartPad
            return p
        }
        // Pinned items, those a focus search asks for and, while assistive tech runs, the ones next to the viewport.
        let beyondCount = max(LazyListHost.beyondBoundsLines, state.beyondBoundsPages) * L
        if isHolding || beyondCount > 0 {
            var wanted = heldItems(placed)
            if beyondCount > 0, let lo = placed.map(\.index).min(), let hi = placed.map(\.index).max() {
                let shown = Set(placed.map(\.index))
                wanted = Set(wanted).union((max(0, lo - beyondCount)...min(n - 1, hi + beyondCount)).filter { !shown.contains($0) }).sorted()
            }
            placeBeyond(wanted.filter { $0 < n }, grid, result, placed, measureItem)
        }

        var index = Int.max
        for i in result.firstVisibleItemIndices { if i <= 0 { index = 0; break }; index = min(index, i) }
        if index == Int.max { index = 0 }
        var offset = CGFloat.infinity
        for l in result.firstVisibleItemIndices.indices where result.firstVisibleItemIndices[l] == index {
            offset = min(offset, result.firstVisibleItemScrollOffsets[l])
        }
        if offset == .infinity { offset = 0 }

        let maxEnd = result.currentItemOffsets.max() ?? 0
        lastSize = sized(maxEnd + mainStartPad + mainEndPad)
        if !ctx.lookahead { keepAroundStaggered(placed) }
        if !isApproach {
            state.pendingScroll -= asked
            state.laneAnchors = (result.firstVisibleItemIndices, result.firstVisibleItemScrollOffsets.map { Double($0) })
            #if !(os(Android) || os(Linux))
            #endif
            if !barShows(state) || sgLengths.estimate == 0 { sgLengths.updateEstimate() }
            let start = CGFloat(sgLengths.start(index, spacing: 0)) + offset
            sgPosition = index == 0 ? offset : max(offset, estimatePosition ? start : sgPosition + result.movement)
            let last = max(-1, result.currentItemIndices.max() ?? -1)
            let rest = sgLengths.start(n, spacing: 0) - sgLengths.start(min(n, last + 1), spacing: 0)
            sgContent = sgPosition + mainStartPad + maxEnd + mainEndPad + CGFloat(rest)
        }
        placed.sort { $0.index < $1.index }
        consumedScroll = consumed(of: asked, movement: result.movement)
        commit(state, index: index, offset: offset, placed: placed, reachedEnd: !result.canScrollForward,
               bottom: maxEnd + mainStartPad, viewport: viewport, pass: commitPass)
        if isApproach {
            if index == state.index, abs(offset - state.offset) < 0.5 { state.deltaBetweenPasses.stop() }
        } else {
            state.listCanBackward = index > 0 || offset > 0.5
            notifyPrefetch(state, asked)
            if ctx.lookahead { scrollBackForApproach(state, result.scrolledBack) }
        }
        return lastSize
    }

    /// Items outside the viewport, stacked on from their lanes' ends (calculateExtraItems).
    private func placeBeyond(_ wanted: [Int], _ grid: LazyStaggeredGridMeasureContext, _ result: LazyStaggeredGridMeasureResult,
                             _ placed: [Placed], _ measureItem: (Int, Int, Bool) -> CGFloat) {
        let L = laneSizes.count
        var tops = [CGFloat](repeating: 0, count: L), found = [Bool](repeating: false, count: L)
        for (item, offset) in result.visibleItems {
            for l in item.lane..<(item.lane + item.span) where !found[l] { tops[l] = offset; found[l] = true }
        }
        var ends = result.currentItemOffsets
        let shown = Set(placed.map(\.index))
        let firsts = result.firstVisibleItemIndices
        var before: [Int] = [], after: [Int] = []
        for i in wanted where !shown.contains(i) {
            let lane = grid.laneInfo.getLane(i)
            let isBefore = lane >= 0 && lane < L ? firsts[lane] > i : firsts.allSatisfy { $0 > i }
            if isBefore { before.append(i) } else { after.append(i) }
        }
        func add(_ i: Int, up: Bool) {
            let isFull = grid.isFullSpan(i)
            let kept = grid.laneInfo.getLane(i)
            let lane = isFull ? 0 : (kept >= 0 && kept < L ? kept : 0)
            let range = isFull ? 0..<L : lane..<(lane + 1)
            let size = measureItem(i, lane, isFull)
            let s = slot(for: i)
            var main: CGFloat
            if up {
                main = (range.map { tops[$0] }.min() ?? 0) - size - spacing
                for l in range { tops[l] = main }
            } else {
                main = range.map { ends[$0] }.max() ?? 0
                for l in range { ends[l] = main + size + spacing }
            }
            let sz = s.root.measuredSize
            beyondPlaced.append(Placed(slot: s, main: main + mainStartPad, cross: isFull ? 0 : lanePositions[lane], lane: lane,
                                       crossSize: vertical ? sz.width : sz.height, index: i))
        }
        for i in before.reversed() { add(i, up: true) }
        for i in after { add(i, up: false) }
    }

    private func staggeredConstraints(_ lane: Int, _ isFull: Bool) -> Constraints {
        let w = isFull ? laneSpan(0, laneSizes.count) : laneSizes[min(max(lane, 0), laneSizes.count - 1)]
        return vertical ? Constraints(minW: w, maxW: w, minH: 0, maxH: .infinity) : Constraints(minW: 0, maxW: .infinity, minH: w, maxH: w)
    }
    var staggeredLaneInfo: LazyStaggeredGridLaneInfo? { state?.laneInfo }
    /// The lane of an item, -1 for one over all of them; nil when it has none yet.
    func staggeredLane(_ i: Int) -> Int? {
        guard i >= 0, i < provider.count else { return nil }
        if provider.hasFullLine && provider.isFullLine(i) { return -1 }
        let lane = state?.laneInfo.getLane(i) ?? -1
        return lane < 0 ? nil : lane
    }

    /// Which pass is being committed: the only one, or one of a LookaheadScope's two.
    private enum MeasurePass { case only, lookahead, approach(MeasureContext) }
    /// What the last lookahead pass placed and animated: the approach pass keeps those composed.
    private var lookaheadPlaced: [Placed] = []
    private var lookaheadAnimated: (fading: [Placed], leaving: [Placed]) = ([], [])

    private func commit(_ state: LazyListState, index: Int, offset: CGFloat,
                        placed: [Placed], reachedEnd: Bool, bottom: CGFloat, viewport: CGFloat, pass commitPass: MeasurePass) {
        if case .approach(let ctx) = commitPass { return commitApproach(state, placed, ctx) }
        let animated = applyItemAnimations(placed)
        // Items that fade out keep their room.
        if let end = animated.fading.map({ $0.main + (vertical ? $0.slot.root.measuredSize.height : $0.slot.root.measuredSize.width) }).max() {
            if vertical { lastSize.height = max(lastSize.height, min(viewport, end)) } else { lastSize.width = max(lastSize.width, min(viewport, end)) }
        }
        state.index = index
        state.offset = offset
        state.anchorKey = index < provider.count ? provider.key(index) : nil
        state.listCanBackward = provider.count > 0 && (index > 0 || offset > 0)
        state.listCanForward = !(reachedEnd && bottom + mainEndPad <= viewport + 0.5)
        if state.indexState.untrackedValue != index { state.indexState.value = index }
        if state.offsetState.untrackedValue != offset { state.offsetState.value = offset }
        var info = LazyListLayoutInfo()
        info.totalItemsCount = provider.count
        info.viewportStartOffset = -mainStartPad
        info.viewportEndOffset = viewport - mainStartPad
        info.viewportSize = lastSize
        info.beforeContentPadding = mainStartPad
        info.afterContentPadding = mainEndPad
        info.mainAxisItemSpacing = spacing
        info.reverseLayout = reverse
        info.maxSpan = isGrid && !staggered ? laneCount : 0
        info.orientation = vertical ? .vertical : .horizontal
        info.visibleItemsInfo = (zip(placed, placed.dropFirst()).allSatisfy { $0.index < $1.index } ? placed : placed.sorted { $0.index < $1.index }).map { p in
            let size = vertical ? p.slot.root.measuredSize.height : p.slot.root.measuredSize.width
            var item = LazyListItemInfo(index: p.index, key: p.slot.key, contentType: p.slot.contentType,
                                        offset: p.main - mainStartPad, size: size)
            item.lane = p.lane; item.crossOffset = p.cross; item.crossSize = p.crossSize
            item.line = isGrid && !staggered ? lineOf(p.index) : p.index; item.isVertical = vertical
            item.isPinned = p.index == pinnedHeader
            if isGrid, !staggered, lineStarts != nil { item.span = lineSpans[p.index] }
            return item
        }
        if state.layoutInfoState.untrackedValue != info { state.layoutInfoState.value = info }
        // A pager's current page is known once the layout says how long a page is.
        if let item = state.anchorItem, provider.count > 0 {
            let current = min(max(item(), 0), provider.count - 1)
            state.anchorKey = provider.key(current)
            state.anchorShift = current - index
        }
        state.laidOut()
        #if os(Android) || os(Linux)
        viewportMeasured(state)
        #endif
        if state.scrolledSinceLayout {
            state.scrolledSinceLayout = false
            // An item that was there before says how far they moved.
            for p in placed {
                guard let old = visible.first(where: { $0.slot.key == p.slot.key }) else { continue }
                state.motionShift += state.isMirrored ? old.main - p.main : p.main - old.main
                break
            }
        }
        let previous = visible
        visible = animated.fading + placed + animated.leaving + beyondPlaced      // what fades out is under the rest
        visibleProvider = provider
        if case .lookahead = commitPass {
            // Nothing is recycled before the approach pass has said what it shows too.
            lookaheadPlaced = placed + beyondPlaced
            lookaheadAnimated = animated
            let shown = Set(visible.map { ObjectIdentifier($0.slot) })
            let others = previous.filter { !shown.contains(ObjectIdentifier($0.slot)) && active[$0.slot.key] === $0.slot }
            state.node?.setLazyChildren((visible + others).map { $0.slot.root })
            return
        }
        lookaheadPlaced = []; lookaheadAnimated = ([], [])
        state.node?.setLazyChildren(visible.map { $0.slot.root })
        recycleUnused()
    }

    /// The approach pass places what it measured; the scroll position and the layout info stay the lookahead pass's.
    private func commitApproach(_ state: LazyListState, _ placed: [Placed], _ ctx: MeasureContext) {
        let shown = Set(placed.map { ObjectIdentifier($0.slot) })
        let animated = (fading: lookaheadAnimated.fading.filter { !shown.contains(ObjectIdentifier($0.slot)) && active[$0.slot.key] === $0.slot },
                        leaving: lookaheadAnimated.leaving.filter { !shown.contains(ObjectIdentifier($0.slot)) && active[$0.slot.key] === $0.slot })
        for p in animated.fading + animated.leaving { p.slot.pass = pass }
        for p in lookaheadPlaced where p.slot.pass != pass && active[p.slot.key] === p.slot {
            p.slot.pass = pass
            if let c = p.slot.root.lastConstraints { _ = p.slot.root.measure(c, ctx) }
            beyondPlaced.append(p)
        }
        visible = animated.fading + placed + animated.leaving + beyondPlaced
        visibleProvider = provider
        state.node?.setLazyChildren(visible.map { $0.slot.root })
        recycleUnused()
    }

    private func recycleUnused() {
        if active.contains(where: { $0.value.pass != pass }) {
            for (k, s) in active where s.pass != pass { active[k] = nil; recycle(s) }
        }
    }

    #if os(Android) || os(Linux)
    private var reportedSize: CGSize = .zero
    private func viewportMeasured(_ state: LazyListState) {
        let previous = reportedSize, size = lastSize
        reportedSize = size
        guard vertical ? size.height < previous.height : size.width < previous.width, let node = state.node else { return }
        assumeMainActor {
            ContentInViewScrolls.viewportShrank(state.onScreen, at: node, vertical: vertical, reverse: state.isMirrored, from: previous, to: size,
                                                viewport: { [weak node] in node?.contentRect ?? .zero })
        }
    }
    #endif

    /// Keeps the item whose root this is composed until the result is called; nil when it is none of ours.
    func pin(_ root: LayoutNode) -> (() -> Void)? {
        guard let slot = active.values.first(where: { $0.root === root }) else { return nil }
        slot.pins += 1
        return { [weak self, weak slot] in
            guard let self, let slot else { return }
            slot.pins -= 1
            if slot.pins == 0 { self.state?.node?.requestLayout() }
        }
    }

    private func recycle(_ s: Slot) {
        resetAnimations(s)
        let focusOwner = (s.root.rootOwner as? ComposeView ?? state?.node?.rootOwner as? ComposeView)?.focusOwner
        let saved = s.registry.performSave()   // before deactivation unregisters the providers
        if !saved.isEmpty { savedStates[s.key] = saved }
        s.composition.deactivate()   // detached from the list node by setLazyChildren already
        focusOwner?.releaseIfInside(s.root)    // after it: focus in movable content that just left stays
        s.root.deactivateModifiers(from: state?.node?.rootOwner)
        var bucket = pool[s.contentType] ?? []
        if bucket.count < maxPooledPerType {
            bucket.append(s)
            pool[s.contentType] = bucket
        } else {
            s.composition.dispose()
        }
    }

    func place(at origin: CGPoint, _ ctx: MeasureContext) {
        let rtl = state?.node?.layoutDirection == .rtl
        let viewport = vertical ? lastSize.height : lastSize.width
        // The scroll position goes to whole pixels once, as UIScrollView's: every item then steps in the same frame.
        let scrolled = state?.offsetState.untrackedValue ?? 0
        let together = (scrolled - PixelGrid.round(scrolled)) * (reverse ? -1 : 1)
        for p in visible {
            let at = position(of: p, viewport: viewport, together: together, rtl: rtl)
            p.slot.root.place(at: CGPoint(x: origin.x + at.x, y: origin.y + at.y), ctx)
        }
    }

    private func position(of p: Placed, viewport: CGFloat, together: CGFloat, rtl: Bool) -> CGPoint {
        let sz = p.slot.root.measuredSize
        let mainSize = vertical ? sz.height : sz.width
        let main = (reverse ? viewport - p.main - mainSize : p.main) + together
        var x: CGFloat, y: CGFloat
        let cross = isGrid ? p.cross : crossAlign(listCrossInner - p.crossSize)
        if vertical { x = crossStartPad + cross; y = main } else { x = main; y = crossStartPad + cross }
        if rtl { x = lastSize.width - x - sz.width }
        return CGPoint(x: x, y: y)
    }

    /// Where the items of the last measure go in the list, for the alignment lines it hands on (also before it is placed).
    var itemOffsets: [ObjectIdentifier: CGPoint] {
        let rtl = state?.node?.layoutDirection == .rtl, viewport = vertical ? lastSize.height : lastSize.width
        return Dictionary(visible.map { (ObjectIdentifier($0.slot.root), position(of: $0, viewport: viewport, together: 0, rtl: rtl)) },
                          uniquingKeysWith: { a, _ in a })
    }

    // MARK: Accessibility (Compose's collectionInfo / collectionItemInfo for lazy layouts)

    /// Rows × columns along the layout's axes (unknown line count for staggered grids: -1, as Compose).
    var collectionInfo: CollectionInfo {
        #if os(Android) || os(Linux)
        if isGrid { return CollectionInfo(rowCount: -1, columnCount: -1) }      // as Compose's grids
        #endif
        let lanes = isGrid ? laneCount : 1
        let lines = staggered ? -1 : (isGrid ? lineCount : provider.count)
        return vertical ? CollectionInfo(rowCount: lines, columnCount: lanes)
                        : CollectionInfo(rowCount: lanes, columnCount: lines)
    }

    func indexForKey(_ key: AnyHashable) -> Int { (0..<provider.count).first { provider.key($0) == key } ?? -1 }

    /// Where a pager is and how far it goes (Compose's currentAbsoluteScrollOffset and calculateNewMaxScrollOffset).
    var pagerScrollRange: (CGFloat, CGFloat) {
        guard let state else { return (0, 0) }
        let info = state.layoutInfoState.untrackedValue
        guard let page = info.visibleItemsInfo.first?.size else { return (0, 0) }
        let stride = page + info.mainAxisItemSpacing
        let viewport = vertical ? info.viewportSize.height : info.viewportSize.width
        let end = stride * CGFloat(provider.count) + info.beforeContentPadding + info.afterContentPadding - info.mainAxisItemSpacing - viewport
        return (CGFloat(state.index) * stride + state.offset, max(0, end))
    }

    /// Main-axis size without content padding (Compose's getScrollViewportLength).
    var viewportLength: CGFloat {
        guard let i = state?.layoutInfoState.untrackedValue else { return 0 }
        return max(0, (vertical ? i.viewportSize.height : i.viewportSize.width) - mainStartPad - mainEndPad)
    }

    func collectionItemInfo(for root: LayoutNode) -> CollectionItemInfo? {
        guard let p = visible.first(where: { $0.slot.root === root }), p.index >= 0 else { return nil }
        let line = staggered ? p.index : (isGrid ? lineOf(p.index) : p.index)
        return vertical ? CollectionItemInfo(rowIndex: line, columnIndex: p.lane)
                        : CollectionItemInfo(rowIndex: p.lane, columnIndex: line)
    }

    // MARK: Item animations (Modifier.animateItem)

    private var tracker = LazyAnimationTracker()
    /// What the measure pass being committed took of the scroll, forward positive.
    private var consumedScroll: CGFloat = 0
    /// Compose's consumedScroll: the movement, as long as it goes the way that was asked and not further.
    private func consumed(of asked: CGFloat, movement: CGFloat) -> CGFloat {
        asked * movement > 0 && abs(asked) >= abs(movement) ? movement : (asked != 0 && movement == 0 ? 0 : asked)
    }

    /// Compose's LazyLayoutItemAnimator: what was placed elsewhere slides there, what the data adds fades in and what it removes fades out.
    /// Returns the fading items, to draw under the rest, and those on their way out of the viewport.
    private func applyItemAnimations(_ placed: [Placed]) -> (fading: [Placed], leaving: [Placed]) {
        let providerChanged = tracker.previousProvider != nil && tracker.previousProvider !== provider
        // A header that may be pinned doesn't move with the scroll.
        let sticky = Set(provider.stickyIndices)
        // As Compose: nothing to keep track of while no item has or had animation specs.
        let animates = placed.contains { $0.slot.root.itemAnimationSpecs != nil }
        defer {
            tracker.hadSpecs = animates
            tracker.startPadding = mainStartPad
            tracker.previousProvider = provider
            tracker.anchor = placed.first { !sticky.contains($0.index) }?.slot.key
            tracker.firstIndex = placed.first?.index ?? 0
            tracker.lastPlaced.removeAll(keepingCapacity: true)
            tracker.lastLanes.removeAll(keepingCapacity: true)
            for p in placed {
                tracker.lastPlaced.append((p.slot.key, p.main, p.cross))
                if isGrid { tracker.lastLanes.append((p.slot.key, p.lane, laneSpanOf(p.index))) }
            }
        }
        guard tracker.previousProvider != nil, animates || tracker.hadSpecs || tracker.active else { return ([], []) }
        tracker.last = Dictionary(tracker.lastPlaced.map { ($0.0, ($0.1, $0.2)) }, uniquingKeysWith: { $1 })
        // How far the anchor item moved: scrolling, not a data change.
        var delta: CGFloat = 0, anchored = false
        if let a = tracker.anchor, let old = tracker.last[a], let now = placed.first(where: { $0.slot.key == a }) {
            delta = now.main - old.main
            anchored = true
        }
        // With new data only what was scrolled counts, as Compose's consumedScroll: the anchor itself may have moved, when a list
        // that is shorter than its viewport is put in another order. After a jump (no anchor key) the anchor still tells.
        if providerChanged, state?.anchorKey != nil { delta = -consumedScroll + mainStartPad - tracker.startPadding }
        let clock = recomposer?.frameClock
        let oldProvider = tracker.previousProvider
        func specs(_ slot: Slot) -> AnimateItemElement? { slot.root.itemAnimationSpecs }
        func size(_ slot: Slot) -> CGFloat { vertical ? slot.root.measuredSize.height : slot.root.measuredSize.width }
        // Without new data an item may still move, when one before it changes its size.
        if providerChanged || anchored {
            var fromStart: [(p: Placed, previous: Int)] = [], fromEnd: [(p: Placed, previous: Int)] = []
            for p in placed where providerChanged || !sticky.contains(p.index) {
                let key = p.slot.key
                if let old = tracker.last[key] {
                    let dMain = old.main + delta - p.main, dCross = old.cross - p.cross
                    if abs(dMain) > 0.5 || abs(dCross) > 0.5, specs(p.slot)?.placement != nil {
                        startPlacement(p.slot, from: dMain, cross: dCross, clock: clock)
                    }
                } else if providerChanged, let node = specs(p.slot) {
                    if let previous = oldProvider?.index(of: key) {
                        // It comes from outside the viewport: in from the edge it was beyond.
                        if previous != p.index, node.placement != nil {
                            if previous < tracker.firstIndex { fromStart.append((p, previous)) } else { fromEnd.append((p, previous)) }
                        }
                    } else if node.fadeIn != nil {
                        startFade(p.slot, appearing: true, clock: clock, onEnd: nil)
                    }
                }
            }
            var accumulated: [Int: CGFloat] = [:]
            for item in fromStart.sorted(by: { $0.previous > $1.previous }) {
                let offset = stack(&accumulated, item.p.lane, laneSpanOf(item.p.index), size(item.p.slot) + spacing)
                startPlacement(item.p.slot, from: -offset - item.p.main, cross: 0, clock: clock)
            }
            accumulated = [:]
            let viewport = vertical ? lastSize.height : lastSize.width
            for item in fromEnd.sorted(by: { $0.previous < $1.previous }) {
                let offset = stack(&accumulated, item.p.lane, laneSpanOf(item.p.index), size(item.p.slot) + spacing)
                let from = viewport + offset - size(item.p.slot) - spacing
                startPlacement(item.p.slot, from: from - item.p.main, cross: 0, clock: clock)
            }
        }
        if providerChanged {
            // Removed items that were visible fade out where they were.
            for (key, old) in tracker.last where provider.index(of: key) == nil && tracker.disappearing[key] == nil {
                tracker.movingAway[key] = nil
                guard let slot = active[key], specs(slot)?.fadeOut != nil else { continue }
                tracker.disappearing[key] = (slot, old.main, old.cross)
                startFade(slot, appearing: false, clock: clock) { [weak self] in
                    guard let self, let d = self.tracker.disappearing.removeValue(forKey: key) else { return }
                    self.resetAnimations(d.slot)
                    if self.active[key] === d.slot { self.active[key] = nil; self.recycle(d.slot) }
                    self.state?.node?.requestLayout()
                }
            }
        }
        var shown = Set<AnyHashable>()
        for p in placed { shown.insert(p.slot.key) }
        if providerChanged { startMovingAway(shown, clock) }
        var fading: [Placed] = [], leaving: [Placed] = []
        func kept(_ slot: Slot, _ main: CGFloat, _ cross: CGFloat) -> Placed {
            slot.pass = pass
            return Placed(slot: slot, main: main, cross: cross, lane: 0,
                          crossSize: vertical ? slot.root.measuredSize.width : slot.root.measuredSize.height, index: -1)
        }
        for (key, d) in tracker.disappearing {
            guard active[key] === d.slot else { tracker.disappearing[key] = nil; continue }
            tracker.disappearing[key] = (d.slot, d.main + delta, d.cross)
            fading.append(kept(d.slot, d.main + delta, d.cross))
        }
        for (key, m) in tracker.movingAway {
            guard active[key] === m.slot, !shown.contains(key), isPlacing(m.slot),
                  let i = provider.index(of: key) else { tracker.movingAway[key] = nil; continue }
            if m.slot.generation != generation { remeasureLeaving(i) }
            tracker.movingAway[key] = (m.slot, m.main + delta, m.cross)
            leaving.append(kept(m.slot, m.main + delta, m.cross))
        }
        return (fading, leaving)
    }

    /// How many lanes item `i` takes.
    private func laneSpanOf(_ i: Int) -> Int {
        if staggered { return provider.isFullLine(i) ? laneCount : 1 }
        return isGrid && lineStarts != nil && lineSpans.indices.contains(i) ? lineSpans[i] : 1
    }

    /// Compose's updateAndReturnOffsetFor: one more item beyond the edge in these lanes; how far out its far side is.
    private func stack(_ accumulated: inout [Int: CGFloat], _ lane: Int, _ span: Int, _ size: CGFloat) -> CGFloat {
        var most: CGFloat = 0
        for i in lane..<(lane + max(1, span)) {
            accumulated[i, default: 0] += size
            most = max(most, accumulated[i]!)
        }
        return most
    }

    /// The items the new data put outside the viewport slide out past the edge they went beyond.
    private func startMovingAway(_ shown: Set<AnyHashable>, _ clock: FrameClock?) {
        var toStart: [(key: AnyHashable, index: Int, slot: Slot)] = [], toEnd = toStart
        for (key, _) in tracker.last where !shown.contains(key) {
            guard let slot = active[key], slot.pass != pass, let new = provider.index(of: key),
                  new != tracker.previousProvider?.index(of: key),
                  slot.root.itemAnimationSpecs?.placement != nil else { continue }
            if new < (state?.index ?? 0) { toStart.append((key, new, slot)) } else { toEnd.append((key, new, slot)) }
        }
        let viewport = vertical ? lastSize.height : lastSize.width
        let lanes = Dictionary(tracker.lastLanes.map { ($0.0, ($0.1, $0.2)) }, uniquingKeysWith: { $1 })
        for (items, atStart) in [(toStart.sorted { $0.index > $1.index }, true), (toEnd.sorted { $0.index < $1.index }, false)] {
            var accumulated: [Int: CGFloat] = [:]
            for item in items {
                guard let old = tracker.last[item.key] else { continue }
                remeasureLeaving(item.index)
                let size = (vertical ? item.slot.root.measuredSize.height : item.slot.root.measuredSize.width) + spacing
                let (lane, span) = lanes[item.key] ?? (0, 1)
                let offset = stack(&accumulated, lane, span, size)
                let target = atStart ? -offset : viewport + offset - size
                tracker.movingAway[item.key] = (item.slot, target, old.cross)
                startPlacement(item.slot, from: old.main - target, cross: 0, clock: clock) { [weak self] in
                    self?.tracker.movingAway[item.key] = nil
                    self?.state?.node?.requestLayout()
                }
            }
        }
    }

    /// An item that leaves may show other content now.
    private func remeasureLeaving(_ i: Int) {
        let s = slot(for: i)
        s.pass = pass
        guard let ctx = lastMeasureContext, s.root.needsMeasure else { return }
        if staggered {
            if let c = s.root.lastConstraints { _ = s.root.measure(c, ctx) }       // in the lanes it had
            return
        }
        _ = s.root.measure(itemConstraints(laneSizes[0], fixedMain?(vertical ? lastSize.height : lastSize.width)), ctx)
    }

    private func anim(_ key: AnyHashable) -> LazyItemAnim {
        if let a = tracker.anims[key] { return a }
        let a = LazyItemAnim(); tracker.anims[key] = a; return a
    }

    private func applyAnim(_ node: LayoutNode, _ a: LazyItemAnim) {
        guard let layer = node.isolationLayer else { return }
        let sign: CGFloat = reverse ? -1 : 1
        // Right to left, what is across a vertical list and along a horizontal one is mirrored.
        let across: CGFloat = state?.node?.layoutDirection == .rtl ? -1 : 1
        layer.props.translationX = vertical ? a.tx * across : a.tx * sign * across
        layer.props.translationY = vertical ? a.ty * sign : a.ty
        layer.props.alpha = a.alpha
        state?.node?.requestDraw()
    }

    private func animKey(_ slot: Slot, _ root: Int?) -> AnyHashable {
        root.map { AnyHashable(LazyItemRootKey(item: slot.key, root: $0)) } ?? slot.key
    }

    /// Whether any of the item's roots is still on its way.
    private func isPlacing(_ slot: Slot) -> Bool {
        slot.root.itemAnimationUnits.contains { (tracker.anims[animKey(slot, $0.root)]?.placementToken ?? 0) != 0 }
    }

    /// Forgets the item's animations and puts its layers back.
    @discardableResult private func resetAnimations(_ slot: Slot) -> Bool {
        var had = tracker.anims.removeValue(forKey: slot.key) != nil
        func reset(_ node: LayoutNode) {
            guard let layer = node.isolationLayer, had || layer.props.alpha != 1 else { return }
            layer.props.alpha = 1; layer.props.translationX = 0; layer.props.translationY = 0
        }
        reset(slot.root)
        let roots = slot.root.layoutChildren
        if roots.count > 1 {
            for (i, node) in roots.enumerated() {
                had = tracker.anims.removeValue(forKey: animKey(slot, i)) != nil
                reset(node)
            }
        }
        return had
    }

    private func startPlacement(_ slot: Slot, from dMain: CGFloat, cross dCross: CGFloat, clock: FrameClock?, onEnd: (() -> Void)? = nil) {
        var running = 0
        for unit in slot.root.itemAnimationUnits {
            guard let spec = unit.specs?.placement else { continue }
            if unit.root != nil { unit.node.isolate() }
            running += 1
            startPlacement(unit.node, animKey(slot, unit.root), from: dMain, cross: dCross, spec: spec, clock: clock,
                           onEnd: onEnd.map { done in { running -= 1; if running == 0 { done() } } })
        }
    }

    private func startPlacement(_ node: LayoutNode, _ key: AnyHashable, from dMain: CGFloat, cross dCross: CGFloat, spec: AnimationSpec,
                                clock: FrameClock?, onEnd: (() -> Void)?) {
        let a = anim(key)
        // Continue from where a running placement is, with its speed; only a spring can take that over.
        let running = a.placementToken != 0
        var spec = spec
        if running, case .spring = spec {} else if running { spec = .spring(stiffness: Spring.StiffnessMediumLow) }
        let start: [Float] = [Float(dMain + (vertical ? a.ty : a.tx)), Float(dCross + (vertical ? a.tx : a.ty))]
        let speed: [Float] = running ? a.velocity : [0, 0]
        a.placementToken += 1
        let token = a.placementToken
        let vertical = vertical
        func set(_ v: [Float]) {
            if vertical { a.ty = CGFloat(v[0]); a.tx = CGFloat(v[1]) } else { a.tx = CGFloat(v[0]); a.ty = CGFloat(v[1]) }
            applyAnim(node, a)
        }
        set(start)
        #if os(Android) || os(Linux)
        let threshold = Float(1 / PixelGrid.scale)                       // IntOffset.VisibilityThreshold
        #else
        let threshold = max(0.001, 0.01 * max(abs(start[0]), abs(start[1])))   // a hundredth of the way
        #endif
        let engine = SpecEngine(spec: spec, start: start, end: [0, 0], startVelocity: speed, threshold: threshold)
        Task { @MainActor [weak self] in
            var velocity = speed, current = start
            var startNanos: Int64?, last: Int64 = 0
            while true {
                let now: Int64
                if let c = FrameClock.current ?? clock { now = await c.awaitFrame() } else { now = await withFrameNanos() }
                guard a.placementToken == token, self != nil, !Task.isCancelled else { return }
                if startNanos == nil { startNanos = now; last = now }
                let dt = Float(min(now - last, 33_333_333)) / 1e9
                last = now
                let step = engine.value(elapsedNanos: now - startNanos!, dt: dt, current: current, velocity: &velocity)
                current = step.value
                a.velocity = velocity
                if step.finished { break }
                set(current)
            }
            a.placementToken = 0; a.velocity = [0, 0]
            set([0, 0])
            if let onEnd { onEnd() }
            self?.dropIfIdle(key)
        }
    }

    /// Fades the item in, or out: a root without a fade out is gone at once.
    private func startFade(_ slot: Slot, appearing: Bool, clock: FrameClock?, onEnd: (() -> Void)?) {
        var running = 0
        for unit in slot.root.itemAnimationUnits {
            let spec = appearing ? unit.specs?.fadeIn : unit.specs?.fadeOut
            if unit.root != nil { unit.node.isolate() }
            let key = animKey(slot, unit.root)
            guard let spec else {
                if !appearing { let a = anim(key); a.alphaToken += 1; a.alpha = 0; applyAnim(unit.node, a) }
                continue
            }
            running += 1
            startFade(unit.node, key, from: appearing ? 0 : tracker.anims[key]?.alpha ?? 1, to: appearing ? 1 : 0, spec: spec, clock: clock,
                      onEnd: onEnd.map { done in { running -= 1; if running == 0 { done() } } })
        }
    }

    private func startFade(_ node: LayoutNode, _ key: AnyHashable, from: CGFloat, to: CGFloat, spec: AnimationSpec, clock: FrameClock?,
                           onEnd: (() -> Void)?) {
        let a = anim(key)
        a.alphaToken += 1
        let token = a.alphaToken
        a.alpha = from; applyAnim(node, a)
        Task { @MainActor [weak self] in
            _ = await animateScalar(from: from, to: to, velocity: 0, spec: spec, clock: clock,
                                    isCurrent: { a.alphaToken == token && self != nil }) { v in
                a.alpha = max(0, min(1, v)); self?.applyAnim(node, a)
            }
            guard a.alphaToken == token else { return }
            a.alphaToken = 0; a.alpha = to; self?.applyAnim(node, a)
            if let onEnd { onEnd() } else { self?.dropIfIdle(key) }
        }
    }

    private func dropIfIdle(_ key: AnyHashable) {
        if let a = tracker.anims[key], a.isIdle { tracker.anims[key] = nil }
    }

    // MARK: Prefetch

    /// Calls what was chosen for this kind of list: items, lines or lanes.
    private struct Strategy {
        let onScroll: (CGFloat, LazyListLayoutInfo) -> Void
        let onVisibleItemsUpdated: (LazyListLayoutInfo) -> Void
        let onNestedPrefetch: (NestedPrefetchScope, Int) -> Void
        let window: CacheWindowLogic?
        let scheduler: PrefetchScheduler?
    }
    private var strategy: Strategy?
    private var strategyFor: (state: LazyListState, given: AnyObject?, window: LazyLayoutCacheWindow?, kind: Int)?
    private(set) var prefetchState = LazyLayoutPrefetchState()
    /// It was scrolled: what it asks for goes before what others fill up.
    private var isRequestHighPriority = false

    private func chooseStrategy(_ state: LazyListState, _ cacheWindow: LazyLayoutCacheWindow?) {
        let kind = staggered ? 2 : (isGrid ? 1 : 0)
        let given: AnyObject? = kind == 0 ? state.prefetchStrategy : (kind == 1 ? state.gridPrefetchStrategy : nil)
        let window = state.cacheWindow ?? cacheWindow
        if let f = strategyFor, f.state === state, f.given === given, f.kind == kind, isSameWindow(f.window, window) { return }
        strategyFor = (state, given, window, kind)
        strategy?.window?.resetStrategy()
        let s: Strategy
        #if os(Android) || os(Linux)
        let wanted: LazyLayoutCacheWindow? = window ?? (isPager ? PagerCacheWindow(state) : defaultCacheWindow(state))
        #else
        let wanted = window                       // else the next item only: see LazyListDefaults
        #endif
        switch kind {
        case 2:
            let g = LazyStaggeredGridCacheWindowLogic(wanted ?? defaultCacheWindow(state), self)
            s = Strategy(onScroll: g.onScroll, onVisibleItemsUpdated: g.onVisibleItemsUpdated, onNestedPrefetch: { scope, first in
                for i in 0..<nestedPrefetchCount(scope) { scope.schedulePrecomposition(first + i) }
            }, window: g.logic, scheduler: nil)
        case 1:
            let w = given == nil ? wanted.map { LazyGridCacheWindowPrefetchStrategy($0, self) } : nil
            let g = state.gridPrefetchStrategy ?? w ?? DefaultLazyGridPrefetchStrategy()
            s = Strategy(onScroll: { [unowned self] in g.onScroll(self, $0, $1) }, onVisibleItemsUpdated: { [unowned self] in g.onVisibleItemsUpdated(self, $0) },
                         onNestedPrefetch: g.onNestedPrefetch, window: w?.logic, scheduler: g.prefetchScheduler)
        default:
            let w = given == nil ? wanted.map { LazyListCacheWindowStrategy($0) } : nil
            let l = state.prefetchStrategy ?? w ?? DefaultLazyListPrefetchStrategy()
            s = Strategy(onScroll: { [unowned self] in l.onScroll(self, $0, $1) }, onVisibleItemsUpdated: { [unowned self] in l.onVisibleItemsUpdated(self, $0) },
                         onNestedPrefetch: l.onNestedPrefetch, window: w?.logic, scheduler: l.prefetchScheduler)
        }
        strategy = s
        prefetchState = LazyLayoutPrefetchState(prefetchScheduler: s.scheduler) { [weak state] scope in s.onNestedPrefetch(scope, state?.index ?? 0) }
        prefetchState.host = self
    }

    /// After a measure, as LazyListState.applyMeasureResult and onScroll.
    private func notifyPrefetch(_ state: LazyListState, _ scrolled: CGFloat) {
        let info = state.layoutInfoState.untrackedValue
        prefetchState.idealNestedPrefetchCount = info.visibleItemsInfo.count
        strategy?.onVisibleItemsUpdated(info)
        if scrolled != 0 { isRequestHighPriority = true; strategy?.onScroll(-scrolled, info) }
    }

    /// The lines of the cache window stay composed.
    private func keepAroundItems(_ first: Int, _ last: Int) {
        guard let w = strategy?.window, w.hasValidBounds else { return }
        func keep(_ l: Int) { for i in items(inLine: l) { slot(for: i).pass = pass } }
        for l in max(0, w.startIndex[0])..<max(first, max(0, w.startIndex[0])) { keep(l) }
        let end = min(w.endIndex[0], lineCount - 1)
        if end > last { for l in (last + 1)...end { keep(l) } }
    }
    private func keepAroundStaggered(_ placed: [Placed]) {
        guard let state, let w = strategy?.window, w.hasValidBounds, let first = placed.map(\.index).min(),
              let last = placed.map(\.index).max() else { return }
        for lane in w.startIndex.indices {
            let from = max(0, w.startIndex[lane]), to = min(w.endIndex[lane], provider.count - 1)
            guard from <= to else { continue }
            for i in from...to where (i < first || i > last) && state.laneInfo.assignedToLane(i, lane) { slot(for: i).pass = pass }
        }
    }

    // What the strategies ask.
    func schedulePrefetch(_ index: Int, _ onPrefetchFinished: ((LazyListPrefetchResultScope) -> Void)?) -> PrefetchHandle {
        prefetchState.schedule(index, itemConstraints(laneSizes[0], fixedMain?(vertical ? lastSize.height : lastSize.width)), isRequestHighPriority,
                               onPrefetchFinished.map { done in { done(LazyListPrefetchResultScope(index: index, mainAxisSize: self.mainAxisSize($0))) } })
    }
    private func mainAxisSize(_ r: PrefetchResultScope) -> CGFloat {
        (0..<r.placeablesCount).reduce(0) { $0 + (vertical ? r.getSize($1).height : r.getSize($1).width) }
    }
    func scheduleLinePrefetch(_ lineIndex: Int, _ onPrefetchFinished: ((LazyGridPrefetchResultScope) -> Void)?) -> [PrefetchHandle] {
        guard let items = itemsOfLine(lineIndex) else { return [] }
        var lane = 0, sizes: [CGFloat] = []
        return items.map { i in
            let span = lineStarts != nil ? provider.span(i, LazyGridItemSpanScope(maxLineSpan: laneCount, maxCurrentLineSpan: laneCount - lane)) : 1
            let c = itemConstraints(laneSpan(lane, min(laneCount, lane + span)), nil)
            lane += span
            return prefetchState.schedule(i, c, isRequestHighPriority, onPrefetchFinished.map { done in { r in
                sizes.append(self.mainAxisSize(r))
                if sizes.count == items.count { done(LazyGridPrefetchResultScope(lineIndex: lineIndex, mainAxisSizes: sizes)) }
            } })
        }
    }
    func prefetchItem(_ i: Int, _ lane: Int, _ onItemPrefetched: @escaping (CGFloat) -> Void) -> PrefetchHandle {
        guard i >= 0, i < provider.count else { return DummyHandle.shared }
        let isFull = provider.hasFullLine && provider.isFullLine(i)
        return prefetchState.schedule(i, staggeredConstraints(lane, isFull), isRequestHighPriority) { onItemPrefetched(self.mainAxisSize($0)) }
    }
    func itemsOfLine(_ l: Int) -> Range<Int>? { l >= 0 && l < lineCount && (lineStarts?.isEmpty != true) ? items(inLine: l) : nil }
    var linesCount: Int { lineCount }

    // PrefetchItemHost
    var prefetchItemCount: Int { provider.count }
    func prefetchKey(_ index: Int) -> AnyHashable { provider.key(index) }
    func prefetchContentType(_ index: Int) -> AnyHashable? { provider.contentType(index) }
    func startPrecomposition(_ index: Int, _ key: AnyHashable) -> PrecomposedItem? {
        guard active[key] == nil, prefetched[key] == nil else { return nil }
        let (slot, fromPool) = takeSlot(index, key)
        slot.generation = generation
        let p = Prefetched(self, slot, fromPool, provider.content(index))
        prefetched[key] = p
        return p
    }
    func sizesOfPresent(_ key: AnyHashable) -> [CGSize]? {
        guard let s = active[key] ?? prefetched[key]?.slot, s.root.measuredSize != .zero else { return nil }
        return [s.root.measuredSize]
    }
    private func forgetSaved(_ key: AnyHashable) {
        savedStates[key] = nil
        if let sk = stableKeyString(key) { restoredByStableKey[sk] = nil }
    }

    /// A slot of the pool, or a new one, ready to be composed as item `target`.
    private func takeSlot(_ target: Int, _ key: AnyHashable) -> (Slot, fromPool: Bool) {
        let type = provider.contentType(target)
        let slot: Slot
        let fromPool: Bool
        if var bucket = pool[type], let reused = bucket.popLast() {
            pool[type] = bucket
            slot = reused
            slot.key = key
            fromPool = true
        } else {
            let root = LayoutNode(kind: .box(.topStart))
            root.lazyItemOf = self; root.madeFor = state?.node
            root.isolate()
            let comp = Composition(rootNode: root, applier: LayoutNodeApplier(root: root),
                                   recomposer: recomposer, parentLocals: locals)
            slot = Slot(root: root, composition: comp, key: key, contentType: type)
            fromPool = false
        }
        let restored = savedStates[key] ?? stableKeyString(key).flatMap { restoredByStableKey[$0] } ?? [:]
        if fromPool {
            slot.registry.reset(restored: restored)
            if slot.localsVersion != localsVersion { slot.composition.parentLocals = itemLocals(slot) }
        } else {
            slot.registry = SaveableStateRegistry(restored: restored)
            slot.composition.parentLocals = itemLocals(slot)
        }
        if fromPool { slot.root.resetModifierNodes() }
        slot.composition.parentKeyHash = itemKeyHash(key)
        return (slot, fromPool)
    }

    /// Items applied + premeasured ahead (tests / diagnostics).
    private(set) var premeasuredCount = 0
    /// Lazy layouts composed so far (any host); see `Prefetched.compose`.
    static var composedCount = 0

    private func cancelAllPrefetches() { for p in Array(prefetched.values) { p.dispose() } }

    // MARK: Teardown

    private func disposeAll() {
        #if os(Android) || canImport(UIKit)
        defer { releaseKeptViews(of: ObjectIdentifier(self)) }      // after the items have handed their views in
        #endif
        strategy?.window?.resetStrategy()
        cancelAllPrefetches()
        for s in active.values { s.composition.disposeReleasingMovableContent() }
        for bucket in pool.values { for s in bucket { s.composition.disposeReleasingMovableContent() } }
        active.removeAll()
        pool.removeAll()
        visible.removeAll()
    }
}

extension LazyListHost: LazyLayoutBeyondBoundsState {
    var hasVisibleItems: Bool { state?.layoutInfoState.untrackedValue.visibleItemsInfo.isEmpty == false }
    var firstPlacedIndex: Int { max(0, (state?.index ?? 0) - (state?.beyondBoundsPages ?? 0)) }
    var lastPlacedIndex: Int {
        let last = state?.layoutInfoState.untrackedValue.visibleItemsInfo.last?.index ?? 0
        return max(0, min(itemCount - 1, last + (state?.beyondBoundsPages ?? 0)))
    }
    func itemsPerViewport() -> Int {
        guard let info = state?.layoutInfoState.untrackedValue, !info.visibleItemsInfo.isEmpty else { return 0 }
        let viewport = info.orientation == .vertical ? info.viewportSize.height : info.viewportSize.width
        // Grids count lines, lists and staggered grids items.
        var size: CGFloat = 0, count = 0, line = -1
        for i in info.visibleItemsInfo where staggered || i.line != line { size += i.size; count += 1; line = i.line }
        let average = size / CGFloat(count) + info.mainAxisItemSpacing
        return average <= 0 ? 1 : max(1, Int(viewport / average))
    }
}

// MARK: - LazyColumn / LazyRow / grids

/// `verticalArrangement`: the space between the items, and where they go when they are smaller than the list (nil: at its start, which
/// is the bottom with `reverseLayout`).
public func LazyColumn(_ modifier: Modifier = .empty, state: LazyListState? = nil,
                       contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                       verticalArrangement: Arrangement? = nil, horizontalAlignment: HAlign = .start,
                       flingBehavior: FlingBehavior? = nil, userScrollEnabled: Bool = true,
                       overscrollEffect: OverscrollEffect? = FactoryOverscrollEffect.shared,
                       cacheWindow: LazyLayoutCacheWindow? = nil,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       content: @escaping (LazyListScope) -> Void) {
    lazyImpl(modifier, state, LazyConfig(vertical: true, reverse: reverseLayout, spacing: verticalArrangement?.spacing ?? 0,
                                         crossAlign: horizontalAlignment.offset, arrangement: verticalArrangement, cacheWindow: cacheWindow),
             contentPadding, userScrollEnabled, flingBehavior, file, line, column, overscrollEffect: overscrollEffect, content)
}

/// Shorthand for `verticalArrangement: .spacedBy(spacing)`.
public func LazyColumn(_ modifier: Modifier = .empty, state: LazyListState? = nil, spacing: CGFloat,
                       contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                       horizontalAlignment: HAlign = .start, flingBehavior: FlingBehavior? = nil,
                       userScrollEnabled: Bool = true,
                       overscrollEffect: OverscrollEffect? = FactoryOverscrollEffect.shared,
                       cacheWindow: LazyLayoutCacheWindow? = nil,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       content: @escaping (LazyListScope) -> Void) {
    lazyImpl(modifier, state, LazyConfig(vertical: true, reverse: reverseLayout, spacing: spacing, crossAlign: horizontalAlignment.offset, cacheWindow: cacheWindow),
             contentPadding, userScrollEnabled, flingBehavior, file, line, column, overscrollEffect: overscrollEffect, content)
}

/// Compose's LazyRow (RTL starts at the right).
public func LazyRow(_ modifier: Modifier = .empty, state: LazyListState? = nil,
                    contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                    horizontalArrangement: Arrangement? = nil, verticalAlignment: VAlign = .top,
                    flingBehavior: FlingBehavior? = nil, userScrollEnabled: Bool = true,
                       overscrollEffect: OverscrollEffect? = FactoryOverscrollEffect.shared,
                    cacheWindow: LazyLayoutCacheWindow? = nil,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    content: @escaping (LazyListScope) -> Void) {
    lazyImpl(modifier, state, LazyConfig(vertical: false, reverse: reverseLayout, spacing: horizontalArrangement?.spacing ?? 0,
                                         crossAlign: verticalAlignment.offset, arrangement: horizontalArrangement, cacheWindow: cacheWindow),
             contentPadding, userScrollEnabled, flingBehavior, file, line, column, overscrollEffect: overscrollEffect, content)
}

/// Compose's LazyVerticalGrid.
public func LazyVerticalGrid(columns: GridCells, _ modifier: Modifier = .empty, state: LazyGridState? = nil,
                             contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                             verticalArrangement: Arrangement? = nil, horizontalArrangement: Arrangement = .start,
                             flingBehavior: FlingBehavior? = nil, userScrollEnabled: Bool = true,
                       overscrollEffect: OverscrollEffect? = FactoryOverscrollEffect.shared,
                             cacheWindow: LazyLayoutCacheWindow? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             content: @escaping (LazyGridScope) -> Void) {
    lazyImpl(modifier, state, LazyConfig(vertical: true, reverse: reverseLayout, spacing: verticalArrangement?.spacing ?? 0,
                                         cells: columns, crossSpacing: horizontalArrangement.spacing, arrangement: verticalArrangement,
                                         crossArrangement: horizontalArrangement, cacheWindow: cacheWindow),
             contentPadding, userScrollEnabled, flingBehavior, file, line, column, overscrollEffect: overscrollEffect, content)
}

/// Compose's LazyHorizontalGrid.
public func LazyHorizontalGrid(rows: GridCells, _ modifier: Modifier = .empty, state: LazyGridState? = nil,
                               contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                               horizontalArrangement: Arrangement? = nil, verticalArrangement: Arrangement = .top,
                               flingBehavior: FlingBehavior? = nil, userScrollEnabled: Bool = true,
                       overscrollEffect: OverscrollEffect? = FactoryOverscrollEffect.shared,
                               cacheWindow: LazyLayoutCacheWindow? = nil,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                               content: @escaping (LazyGridScope) -> Void) {
    lazyImpl(modifier, state, LazyConfig(vertical: false, reverse: reverseLayout, spacing: horizontalArrangement?.spacing ?? 0,
                                         cells: rows, crossSpacing: verticalArrangement.spacing, arrangement: horizontalArrangement,
                                         crossArrangement: verticalArrangement, cacheWindow: cacheWindow),
             contentPadding, userScrollEnabled, flingBehavior, file, line, column, overscrollEffect: overscrollEffect, content)
}

/// Compose's StaggeredGridCells.
public typealias StaggeredGridCells = GridCells
public typealias LazyStaggeredGridState = LazyListState
public typealias LazyStaggeredGridScope = LazyListScope

/// Compose's LazyVerticalStaggeredGrid: items fill the column that ends first.
public func LazyVerticalStaggeredGrid(columns: StaggeredGridCells, _ modifier: Modifier = .empty, state: LazyStaggeredGridState? = nil,
                                      contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                                      verticalItemSpacing: CGFloat = 0, horizontalArrangement: Arrangement = .start,
                                      flingBehavior: FlingBehavior? = nil, userScrollEnabled: Bool = true,
                       overscrollEffect: OverscrollEffect? = FactoryOverscrollEffect.shared,
                                      cacheWindow: LazyLayoutCacheWindow? = nil,
                                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                      content: @escaping (LazyStaggeredGridScope) -> Void) {
    var cfg = LazyConfig(vertical: true, reverse: reverseLayout, spacing: verticalItemSpacing, cells: columns,
                         crossSpacing: horizontalArrangement.spacing, crossArrangement: horizontalArrangement)
    cfg.staggered = true; cfg.cacheWindow = cacheWindow
    lazyImpl(modifier, state, cfg, contentPadding, userScrollEnabled, flingBehavior, file, line, column, overscrollEffect: overscrollEffect, content)
}

/// Compose's LazyHorizontalStaggeredGrid.
public func LazyHorizontalStaggeredGrid(rows: StaggeredGridCells, _ modifier: Modifier = .empty, state: LazyStaggeredGridState? = nil,
                                        contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                                        verticalArrangement: Arrangement = .top, horizontalItemSpacing: CGFloat = 0,
                                        flingBehavior: FlingBehavior? = nil, userScrollEnabled: Bool = true,
                       overscrollEffect: OverscrollEffect? = FactoryOverscrollEffect.shared,
                                        cacheWindow: LazyLayoutCacheWindow? = nil,
                                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                        content: @escaping (LazyStaggeredGridScope) -> Void) {
    var cfg = LazyConfig(vertical: false, reverse: reverseLayout, spacing: horizontalItemSpacing, cells: rows,
                         crossSpacing: verticalArrangement.spacing, crossArrangement: verticalArrangement)
    cfg.staggered = true; cfg.cacheWindow = cacheWindow
    lazyImpl(modifier, state, cfg, contentPadding, userScrollEnabled, flingBehavior, file, line, column, overscrollEffect: overscrollEffect, content)
}

public func rememberLazyStaggeredGridState(initialFirstVisibleItemIndex: Int = 0, initialFirstVisibleItemScrollOffset: CGFloat = 0,
                                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> LazyStaggeredGridState {
    rememberLazyListState(initialFirstVisibleItemIndex: initialFirstVisibleItemIndex,
                          initialFirstVisibleItemScrollOffset: initialFirstVisibleItemScrollOffset, file: file, line: line, column: column)
}

public func rememberLazyGridState(initialFirstVisibleItemIndex: Int = 0, initialFirstVisibleItemScrollOffset: CGFloat = 0,
                                  prefetchStrategy: LazyGridPrefetchStrategy? = nil, cacheWindow: LazyLayoutCacheWindow? = nil,
                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> LazyGridState {
    let s = rememberLazyListState(initialFirstVisibleItemIndex: initialFirstVisibleItemIndex,
                                  initialFirstVisibleItemScrollOffset: initialFirstVisibleItemScrollOffset, cacheWindow: cacheWindow,
                                  file: file, line: line, column: column)
    if let prefetchStrategy { s.gridPrefetchStrategy = prefetchStrategy }
    return s
}

struct LazyConfig {
    var vertical = true
    var reverse = false
    var spacing: CGFloat = 0
    var crossAlign: (CGFloat) -> CGFloat = { _ in 0 }
    var cells: GridCells? = nil
    var crossSpacing: CGFloat = 0
    var fixedMain: ((CGFloat) -> CGFloat)? = nil
    var staggered = false
    var arrangement: Arrangement? = nil
    var crossArrangement: Arrangement = .start
    var cacheWindow: LazyLayoutCacheWindow? = nil
}

func lazyImpl(_ modifier: Modifier, _ state: LazyListState?, _ config: LazyConfig,
              _ contentPadding: EdgeInsets, _ userScrollEnabled: Bool, _ flingBehavior: FlingBehavior?,
              _ file: StaticString, _ line: UInt, _ column: UInt,
              overscrollEffect: OverscrollEffect? = FactoryOverscrollEffect.shared,
              _ content: @escaping (LazyListScope) -> Void) {
    guard let c = Composer.current else { preconditionFailure("Lazy layout outside composition") }
    let key = siteKey(file, line, column)
    let listState = state ?? rememberLazyListState(file: file, line: line, column: column &+ 1)
    listState.flingBehavior = flingBehavior
    listState.giveOverscroll(overscrollEffect)
    let recomposer = c.composition.recomposer
    let host = c.rememberImpl(key &+ 2, keys: []) { LazyListHost(recomposer: recomposer) }
    LazyListHost.composedCount &+= 1           // lets a parent's prefetch see it contains a lazy layout
    host.keyHash = c.currentCompositeKeyHash &* 31 &+ key
    host.connect(parent: LocalSaveableStateRegistry.current, key: c.currentCompositeKeyHash &* 31 &+ key)
    let locals = c.currentLocals, localsUnchanged = c.localsUnchanged
    let intervalContent = c.rememberImpl(key &+ 3, keys: []) { LazyListItemProviderState() }
    let provider = intervalContent.provider(content, localsUnchanged: localsUnchanged, scope: c.currentRecomposeScope)
    let capturing = LocalScrollCaptureInProgress.current
    // An effect with a node of its own draws on the list's element (Compose's scrollableArea adds Modifier.overscroll).
    let own = overscrollEffect === FactoryOverscrollEffect.shared ? listState.ends.nodeEffectOfFactory() : overscrollEffect
    let drawn = own?.node != nil ? modifier.overscroll(own, orientation: config.vertical ? .vertical : .horizontal) : modifier
    let fullModifier = drawn.lazyScrollIndicator(listState, vertical: config.vertical).focusGroup().materialized(key)
    emitNode(key, .lazyColumn, update: { node in
        node.setModifier(fullModifier)
        host.configure(vertical: config.vertical, reverse: config.reverse, cells: config.cells,
                       crossSpacing: config.crossSpacing, fixedMain: config.fixedMain, crossAlign: config.crossAlign,
                       staggered: config.staggered, arrangement: config.arrangement, crossArrangement: config.crossArrangement)
        // A long screenshot has no use for pinned headers (LazyList.kt).
        if host.stickyHeadersEnabled == capturing { host.stickyHeadersEnabled = !capturing; node.requestLayout() }
        host.update(provider: provider, locals: locals, localsUnchanged: localsUnchanged, spacing: config.spacing, padding: contentPadding,
                    horizontalAlignment: .start, userScrollEnabled: userScrollEnabled,
                    state: listState, cacheWindow: config.cacheWindow, node: node)
    }, content: {})
}

/// VoiceOver / Switch Control status, cached (read on every lazy measure) and refreshed by notification.
final class AssistiveTechStatus {
    static let shared = AssistiveTechStatus()
    private(set) var running = false
    private var observers: [NSObjectProtocol] = []
    private init() {
        refresh()
        for name in [UIAccessibility.voiceOverStatusDidChangeNotification, UIAccessibility.switchControlStatusDidChangeNotification] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.refresh() })
        }
    }
    private func refresh() { running = UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning }
}

extension LazyListState {
    /// Where the list stands while it shows nothing: the place it was given waits for the first items, and for room to show them
    /// (LazyListScrollPosition.updateFromMeasureResult). A list whose items have all gone starts over.
    func placeWhileEmpty(_ count: Int) -> (index: Int, offset: CGFloat) { count > 0 || !hadItems ? (index, offset) : (0, 0) }
}

/// Pins every lazy list item around `node`; nil when there is none.
func lazyPin(_ node: LayoutNode) -> (() -> Void)? {
    var releases: [() -> Void] = [], n = node
    while let parent = n.parent {
        if let r = parent.lazyHost?.pin(n) { releases.append(r) }
        n = parent
    }
    return releases.isEmpty ? nil : { for r in releases { r() } }
}
#endif
