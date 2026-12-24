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
}

/// Compose's LazyGrid names over the shared lazy engine.
public typealias LazyGridState = LazyListState
public typealias LazyGridLayoutInfo = LazyListLayoutInfo
public typealias LazyGridItemInfo = LazyListItemInfo

/// Scroll position as (first visible item, offset into it), like Compose's LazyListState.
/// Anchored to the first item's key, so inserts/removes above keep the viewport stable.
public final class LazyListState: Scrollable, TakesTurns {
    let scrollMutex = MutatorMutex()
    private weak var mirror: MirroredScrollable?
    let indexState: MutableState<Int>
    var index: Int
    var offset: CGFloat
    var anchorKey: AnyHashable?
    var pendingScroll: CGFloat = 0
    /// Toward higher / lower item indices (layout terms).
    var listCanForward = false
    var listCanBackward = false
    var reverseLayout = false
    /// Toward higher item indices, wherever those are.
    public var canScrollForward: Bool { listCanForward }
    public var canScrollBackward: Bool { listCanBackward }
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
    var headersBelowPadding = false
    weak var node: LayoutNode? { didSet { overscroll.node = node } }
    weak var clock: FrameClock? { didSet { overscroll.clock = clock } }
    /// iOS rubber band (applied in placement) and the fling behaviour from `LazyColumn(flingBehavior:)`.
    var overscroll: IOSOverscrollEffect { ends.bounce }
    let ends = ContainerOverscroll()
    /// What the local factory gives this list.
    var activeOverscroll: OverscrollEffect? {
        ends.effect(on: node, layer: node?.isolationLayer, vertical: layoutInfoState.untrackedValue.orientation == .vertical)
    }
    var flingBehavior: FlingBehavior?
    #if os(Android) || os(Linux)
    /// Called with the viewport's main size before each measure (a pager whose page size comes from it).
    var beforeMeasure: ((CGFloat) -> Void)?
    /// Compose's beyondViewportPageCount: items composed past each end of the viewport.
    var beyondBoundsPages = 0
    #endif

    private var flingVelocity: CGFloat = 0
    private var flingLast: Int64?
    private var flingToken = 0
    private let friction: CGFloat = 2.0   // UIScrollView.DecelerationRate.normal ≈ 0.998/ms

    let offsetState: MutableState<CGFloat>
    let layoutInfoState = mutableStateOf(LazyListLayoutInfo())
    /// How long the content is and how far it is scrolled, for scroll bars. Read `layoutInfo` first to hear of changes.
    var extent: (() -> (content: CGFloat, position: CGFloat))?
    /// The item at a scroll position and how far into it that is.
    var itemAt: ((CGFloat) -> (index: Int, offset: CGFloat))?
    /// Compose's prefetchStrategy (set through rememberLazyListState).
    public var prefetchStrategy: LazyListPrefetchStrategy = DefaultLazyListPrefetchStrategy()
    private let progress = ScrollProgress()
    private var flingRunning = false

    public init(firstVisibleItemIndex: Int = 0, firstVisibleItemScrollOffset: CGFloat = 0) {
        index = firstVisibleItemIndex
        offset = firstVisibleItemScrollOffset
        indexState = mutableStateOf(firstVisibleItemIndex)
        offsetState = mutableStateOf(firstVisibleItemScrollOffset)
        overscroll.viewport = { [unowned self] in let i = layoutInfoState.untrackedValue; return i.orientation == .vertical ? i.viewportSize.height : i.viewportSize.width }
        overscroll.canScroll = { [unowned self] in canScrollForward || canScrollBackward }
        overscroll.isVertical = { [unowned self] in layoutInfoState.untrackedValue.orientation == .vertical }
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
        stopFling()
        await animateScroll(self, by: delta, clock: clock)
    }

    /// Animates to an item (Compose's `LazyLayoutScrollScope.animateScrollToItem`): toward it until it shows, then onto it.
    @MainActor
    public func animateScrollToItem(_ index: Int, scrollOffset: CGFloat = 0) async {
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
        pendingScroll += delta
        node?.requestLayout()
    }

    /// Ends a fling or an animation; does nothing while a finger scrolls.
    public func scrollToItem(_ index: Int, scrollOffset: CGFloat = 0) {
        guard let turn = scrollMutex.take(.default) else { return }
        jump(to: index, scrollOffset: scrollOffset)
        scrollMutex.end(turn)
    }

    func jump(to index: Int, scrollOffset: CGFloat = 0) {
        stopFling()
        self.index = max(0, index)
        offset = scrollOffset
        anchorKey = nil
        pendingScroll = 0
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
    public var savedValue: Any { [index, Double(offset)] as [Any] }
    public func restore(from saved: Any) {
        guard let a = saved as? [Any], a.count == 2, let i = a[0] as? Int, let o = a[1] as? Double else { return }
        index = i
        offset = CGFloat(o)
        anchorKey = nil
        indexState.value = i
        offsetState.value = CGFloat(o)
    }
}

/// Remembered and saveable (position survives navigation and recycling, like Compose's).
public func rememberLazyListState(initialFirstVisibleItemIndex: Int = 0, initialFirstVisibleItemScrollOffset: CGFloat = 0,
                                  prefetchStrategy: LazyListPrefetchStrategy? = nil,
                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> LazyListState {
    let s = rememberSaveable(file: file, line: line, column: column) {
        LazyListState(firstVisibleItemIndex: initialFirstVisibleItemIndex,
                      firstVisibleItemScrollOffset: initialFirstVisibleItemScrollOffset)
    }
    if let prefetchStrategy { s.prefetchStrategy = prefetchStrategy }
    return s
}

// MARK: - Prefetch strategy (Compose's LazyListPrefetchStrategy / PrefetchScheduler)

/// Compose's PrefetchScheduler: runs prefetch work between frames.
public protocol PrefetchScheduler: AnyObject {
    func schedulePrefetch(_ work: @escaping () -> Void)
}

/// Default scheduler: after the current frame, on the main queue (composition is main-thread only).
public final class MainQueuePrefetchScheduler: PrefetchScheduler {
    public static let shared = MainQueuePrefetchScheduler()
    #if os(Android) || os(Linux)
    static let standard: PrefetchScheduler = AndroidPrefetchScheduler.shared
    #else
    static let standard: PrefetchScheduler = shared
    #endif
    public init() {}
    public func schedulePrefetch(_ work: @escaping () -> Void) { DispatchQueue.main.async(execute: work) }
}

/// Compose's LazyListPrefetchStrategy: how many items ahead of the scroll direction get composed early.
public protocol LazyListPrefetchStrategy {
    /// Items (grids: lines) composed ahead. Compose's default is 1.
    var prefetchItemCount: Int { get }
    /// Items a nested lazy layout prefetches when its parent prefetches it (Compose's default 2). Accepted for
    /// API parity: nested layouts are composed, not measured, ahead.
    var nestedPrefetchItemCount: Int { get }
    var scheduler: PrefetchScheduler { get }
}

public struct DefaultLazyListPrefetchStrategy: LazyListPrefetchStrategy {
    public var prefetchItemCount: Int
    public var nestedPrefetchItemCount: Int
    public var scheduler: PrefetchScheduler
    public init(prefetchItemCount: Int = 1, nestedPrefetchItemCount: Int = 2,
                scheduler: PrefetchScheduler? = nil) {
        self.prefetchItemCount = prefetchItemCount; self.nestedPrefetchItemCount = nestedPrefetchItemCount
        self.scheduler = scheduler ?? MainQueuePrefetchScheduler.standard
    }
}

/// Compose's `LazyListPrefetchStrategy(nestedPrefetchItemCount)` factory. Swift can't share the protocol's
/// name with a function, so it is `.default(nestedPrefetchItemCount:)` (or `DefaultLazyListPrefetchStrategy`).
public extension LazyListPrefetchStrategy where Self == DefaultLazyListPrefetchStrategy {
    static func `default`(prefetchItemCount: Int = 1, nestedPrefetchItemCount: Int = 2) -> DefaultLazyListPrefetchStrategy {
        DefaultLazyListPrefetchStrategy(prefetchItemCount: prefetchItemCount, nestedPrefetchItemCount: nestedPrefetchItemCount)
    }
}

// MARK: - DSL

/// Compose's GridItemSpan.
public struct GridItemSpan: Equatable {
    public let currentLineSpan: Int
    public init(_ span: Int) { currentLineSpan = span }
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
        case .fixed(let n): return split(n)
        case .adaptive(let m): return split(max(1, Int((available + spacing) / (m + spacing))))
        case .fixedSize(let size):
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
    struct Interval {
        let count: Int
        let key: ((Int) -> AnyHashable)?
        let contentType: (Int) -> AnyHashable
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
    private let intervals: [LazyListScope.Interval]
    private let starts: [Int]
    let count: Int
    private var keyIndex: [AnyHashable: Int]?

    init(_ intervals: [LazyListScope.Interval]) {
        self.intervals = intervals
        var s: [Int] = [], total = 0
        for iv in intervals { s.append(total); total += iv.count }
        starts = s
        count = total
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
        var lo = 0, hi = starts.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if starts[mid] <= i { lo = mid } else { hi = mid - 1 }
        }
        return (intervals[lo], i - starts[lo])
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
        for (n, iv) in intervals.enumerated() where iv.sticky { out.append(starts[n]) }
        return out
    }()

    func span(_ i: Int, _ scope: LazyGridItemSpanScope) -> Int {
        let (iv, local) = locate(i)
        return iv.span.map { max(1, min(scope.maxLineSpan, $0(local, scope))) } ?? 1
    }
    var hasSpans: Bool { intervals.contains { $0.span != nil } }

    func isFullLine(_ i: Int) -> Bool {
        let (iv, local) = locate(i)
        return iv.fullLine?(local) ?? false
    }
    lazy var hasFullLine: Bool = intervals.contains { $0.fullLine != nil }

    func index(of key: AnyHashable) -> Int? {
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
final class LazyListHost: RememberObserver {
    final class Slot {
        let root: LayoutNode
        let composition: Composition
        var key: AnyHashable
        let contentType: AnyHashable
        var generation = -1
        /// Layout pass that last used this slot.
        var pass = 0
        var registry = SaveableStateRegistry()
        /// `localsVersion` its parentLocals were built from.
        var localsVersion = -1
        #if os(Android) || os(Linux)
        /// Held composed while off screen (Compose's PinnableContainer): a text with a selection in it.
        var pins = 0
        /// The layout direction it was last composed for.
        var direction: LayoutDirection?
        #endif
        init(root: LayoutNode, composition: Composition, key: AnyHashable, contentType: AnyHashable) {
            self.root = root; self.composition = composition; self.key = key; self.contentType = contentType
        }
    }

    weak var recomposer: Recomposer?
    private(set) var state: LazyListState?
    private var provider = LazyItemProvider([])
    private var generation = 0
    private var pass = 0
    private weak var visibleProvider: LazyItemProvider?
    private var prefetchedFor: (edge: Int, direction: Int, generation: Int) = (-1, 0, -1)
    private var locals: LocalMap = [:]
    private var localsVersion = 0
    private var spacing: CGFloat = 0
    private var padding = EdgeInsets()
    private var horizontalAlignment: HAlign = .start
    private(set) var userScrollEnabled = true
    var itemCount: Int { provider.count }

    private var active: [AnyHashable: Slot] = [:]
    private var pool: [AnyHashable: [Slot]] = [:]
    private var visible: [Placed] = []
    #if os(Android) || os(Linux)
    /// The rows in item order, for the focus search.
    var focusOrder: [LayoutNode] { visible.sorted { $0.index < $1.index }.map { $0.slot.root } }
    #endif
    private var firstVisible = 0
    private var lastVisible = -1
    /// Item composed ahead of time. Stage 1: not applied (deferred edits, no nodes or effects; abandoned for
    /// free). Stage 2 (nested prefetch): applied and premeasured, so nested lazy layouts inside it have
    /// composed their items (Compose's precompose + premeasure).
    private final class Prefetched {
        let slot: Slot; var pending: PendingComposition?; let fromPool: Bool
        /// A lazy layout composed inside it (nested prefetch applies + premeasures only these).
        var hasNestedLazy = false
        init(slot: Slot, pending: PendingComposition?, fromPool: Bool) { self.slot = slot; self.pending = pending; self.fromPool = fromPool }
        #if os(Android) || os(Linux)
        /// Composed over several frames; nil once applied.
        var paused: PausedComposition?
        var isMeasured = false
        /// It scrolled in: the rest now. False when its content failed, and the slot with it.
        func finish() -> Bool {
            guard let c = paused else { return true }
            paused = nil
            c.resume { false }
            guard !c.isResolved else { return false }
            c.apply()
            return true
        }
        #endif
    }
    /// Constraints and context of the last measured item (premeasure of prefetched items).
    private var lastItemConstraints: Constraints?
    private var lastMeasureContext: MeasureContext?
    /// Precomposed (not applied) items ahead of the scroll direction, by key.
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
                horizontalAlignment: HAlign, userScrollEnabled: Bool, state: LazyListState, node: LayoutNode) {
        #if os(Android) || os(Linux)
        // The same items with the same captures: the ones on screen stay as they are.
        let same = localsUnchanged && generation > 0 && self.provider.isSame(as: provider)
        #else
        let same = false
        #endif
        if !same {
            self.provider = provider
            self.locals = locals
            localsVersion &+= 1
            generation &+= 1                 // item content lambdas changed: refresh active items
        }
        self.spacing = PixelGrid.dimension(spacing)     // whole pixels on Android, as LazyList.kt
        self.padding = PixelGrid.dimension(padding)
        self.horizontalAlignment = horizontalAlignment
        self.userScrollEnabled = userScrollEnabled
        self.state = state
        state.node = node
        state.clock = recomposer?.frameClock
        state.extent = { [weak self] in self?.extent() ?? (0, 0) }
        state.itemAt = { [weak self] in self?.item(at: $0) ?? (0, 0) }
        node.lazyHost = self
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
            savedStates[key] = nil                // consumed by the prefetched item's registry
            if let sk = stableKeyString(key) { restoredByStableKey[sk] = nil }
            #if os(Android) || os(Linux)
            if p.finish() { active[key] = p.slot }
            #else
            p.pending?.apply()                    // nodes, effects and table edits land now (if not premeasured)
            active[key] = p.slot
            #endif
        }
        if let s = active[key] {
            if s.generation != generation {
                s.generation = generation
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
            s.root.resetModifierNodes()
            s.composition.setContentWithReuse(provider.content(index))
        } else {
            let root = LayoutNode(kind: .box(.topStart))
            root.lazyItemOf = self
            root.isolate()                  // each item records into its own layer: scrolling moves it, no re-record
            let comp = Composition(rootNode: root, applier: LayoutNodeApplier(root: root),
                                   recomposer: recomposer, parentLocals: locals)
            s = Slot(root: root, composition: comp, key: key, contentType: type)
            s.registry = SaveableStateRegistry(restored: takeSaved(key))
            comp.parentLocals = itemLocals(s)
            comp.setContent(provider.content(index))
        }
        s.generation = generation
        active[key] = s
        return s
    }

    private func itemLocals(_ s: Slot) -> LocalMap {
        s.localsVersion = localsVersion
        var m = locals
        m[ObjectIdentifier(LocalSaveableStateRegistry)] = Optional(s.registry) as Any
        #if os(Android) || os(Linux)
        // A static local's change doesn't reach into a subcomposition by itself: a flipped direction recomposes the item.
        let d = LocalLayoutDirection.value(in: locals)
        s.root.setLayoutDirection(d)
        if s.direction != d { if s.direction != nil { s.composition.invalidateAll() }; s.direction = d }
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
    private var linesKey: (ObjectIdentifier, Int)?

    var laneCount: Int { laneSizes.count }
    private var isGrid: Bool { cells != nil }

    private func prepareLines() {
        guard isGrid, provider.hasSpans else { lineStarts = nil; return }
        let key = (ObjectIdentifier(provider), laneCount)
        if let k = linesKey, k == key { return }
        var starts: [Int] = []
        var used = laneCount
        for i in 0..<provider.count {
            let sp = provider.span(i, LazyGridItemSpanScope(maxLineSpan: laneCount, maxCurrentLineSpan: laneCount - (used % laneCount)))
            if used + sp > laneCount { starts.append(i); used = 0 }
            used += sp
        }
        lineStarts = starts
        linesKey = key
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
        if let ls = lineStarts { return ls[l]..<(l + 1 < ls.count ? ls[l + 1] : provider.count) }
        if isGrid { return (l * laneCount)..<min(provider.count, (l + 1) * laneCount) }
        return l..<(l + 1)
    }

    struct Placed { let slot: Slot; var main: CGFloat; let cross: CGFloat; let lane: Int; let crossSize: CGFloat; let index: Int }

    /// Items placed outside the viewport for assistive tech (see `measure`).
    private var beyondPlaced: [Placed] = []
    /// Lines composed past each end of the viewport: 1 while VoiceOver / Switch Control run (or forced by
    /// tests), else 0 (Compose's default).
    static var beyondBoundsLinesOverride: Int?
    static var beyondBoundsLines: Int {
        if let o = beyondBoundsLinesOverride { return o }
        #if os(Android) || os(Linux)
        if InputModeManager.shared.current == .keyboard { return 1 }      // for the focus search
        #elseif os(tvOS)
        return 2                // the remote's next stop has to be there, and what is left of the page under a tab bar
        #endif
        #if !os(tvOS)
        return AssistiveTechStatus.shared.running ? 1 : 0
        #endif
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
            let span = isGrid ? (lineStarts != nil ? provider.span(i, LazyGridItemSpanScope(maxLineSpan: laneCount, maxCurrentLineSpan: laneCount - lane)) : 1) : 1
            let cross: CGFloat
            var crossPos: CGFloat = 0
            if isGrid {
                let end = min(laneCount, lane + span)
                cross = laneSpan(lane, end)
                crossPos = lane < laneCount ? lanePositions[lane] : 0
            } else {
                cross = laneSizes[0]
            }
            let c: Constraints
            let minCross = isGrid ? cross : 0
            if vertical {
                c = Constraints(minW: minCross, maxW: cross, minH: fixed ?? 0, maxH: fixed ?? .infinity)
            } else {
                c = Constraints(minW: fixed ?? 0, maxW: fixed ?? .infinity, minH: minCross, maxH: cross)
            }
            let sz = s.root.measure(c, ctx)
            if lane == 0 { lastItemConstraints = c; lastMeasureContext = ctx }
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
            guard sg.valid == provider.count, sg.start.count == provider.count else { return (0, 0) }
            return (sgLength() + mainStartPad + mainEndPad, sg.start[index] + state.offset)
        }
        guard lengths.count == lineCount else { return (0, 0) }
        return (CGFloat(lengths.length(spacing: Double(spacing))) + mainStartPad + mainEndPad,
                CGFloat(lengths.start(lineOf(index), spacing: Double(spacing))) + state.offset)
    }
    private func item(at position: CGFloat) -> (index: Int, offset: CGFloat) {
        guard provider.count > 0 else { return (0, 0) }
        if staggered {
            let i = sg.start.lastIndex { $0 <= position } ?? 0
            return (i, position - (i < sg.start.count ? sg.start[i] : 0))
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

    /// Compose measures every prefetched row ahead of time. On Apple only rows with a list inside are.
    #if os(Android) || os(Linux)
    private static let prefetchMeasuresAllRows = true
    #else
    private static let prefetchMeasuresAllRows = false
    #endif
    private var measuredWith: Constraints?
    private var hasSpareSpace = false
    /// How much of the start of the list a pinned header covers.
    private(set) var stickingSize: CGFloat = 0
    nonisolated(unsafe) static var skippedMeasures = 0
    /// Compose's `copyWithScrollDeltaWithoutRemeasure`: when the scroll keeps the same items on screen, only
    /// their offsets change. False: measure normally.
    private func scrollWithoutRemeasure(_ c: Constraints, _ state: LazyListState, viewport: CGFloat) -> Bool {
        let delta = state.pendingScroll
        guard delta != 0, measuredWith == c, !isGrid, !staggered, !tracker.active, beyondPlaced.isEmpty, provider.stickyIndices.isEmpty,
              visibleProvider === provider, let shown = visible.first, let last = visible.last, !hasSpareSpace,
              let first = visible.first(where: { $0.index == state.index }), first.slot.key == state.anchorKey else { return false }
        for p in visible where p.slot.generation != generation || p.slot.root.needsMeasure { return false }
        func size(_ p: Placed) -> CGFloat { vertical ? p.slot.root.measuredSize.height : p.slot.root.measuredSize.width }
        let offset = state.offset + delta
        guard offset >= 0, offset < size(first) + spacing else { return false }
        // The start padding shows items before the first one.
        if delta > 0 { guard shown.main + size(shown) + spacing > delta else { return false } } else {
            guard shown.index == 0 || shown.main - delta <= 0 else { return false }
        }
        if delta > 0 {
            guard last.main + size(last) + spacing - viewport > delta else { return false }    // needs another item, or the end
        } else {
            guard last.main - delta < viewport else { return false }                             // the last item leaves
        }
        state.pendingScroll = 0
        for i in visible.indices { visible[i].main -= delta }
        for i in tracker.lastPlaced.indices { tracker.lastPlaced[i].1 -= delta }
        state.offset = offset
        if state.offsetState.untrackedValue != offset { state.offsetState.value = offset }
        state.listCanBackward = first.index > 0 || offset > 0
        state.listCanForward = state.listCanForward || delta < 0
        var info = state.layoutInfoState.untrackedValue
        for i in info.visibleItemsInfo.indices { info.visibleItemsInfo[i].offset -= delta }
        state.layoutInfoState.value = info
        direction = delta > 0 ? 1 : -1
        schedulePrefetch(Constraints())
        LazyListHost.skippedMeasures += 1
        return true
    }

    func measure(_ c: Constraints, _ ctx: MeasureContext) -> CGSize {
        let mainBound = vertical ? c.maxH : c.maxW
        precondition(mainBound.isFinite,
                     "\(vertical ? "LazyColumn" : "LazyRow") was measured with unbounded \(vertical ? "height" : "width") (e.g. inside a scroll container of the same axis). Give it a size or weight.")
        guard let state else { return CGSize(width: c.minW, height: c.minH) }
        let crossBound = vertical ? c.maxW : c.maxH
        let viewport = mainBound
        #if os(Android) || os(Linux)
        state.beforeMeasure?(viewport)
        let beyondLines = max(LazyListHost.beyondBoundsLines, state.beyondBoundsPages)
        #else
        let beyondLines = LazyListHost.beyondBoundsLines
        #endif
        let crossInner = max(0, (crossBound.isFinite ? crossBound : 0) - crossStartPad - crossEndPad)
        laneSizes = cells?.laneSizes(crossInner, crossSpacing) ?? [crossBound.isFinite ? crossInner : .infinity]
        lanePositions = isGrid ? crossArrangement.arrange(crossInner, laneSizes) : [0]
        let inner = max(0, viewport - mainStartPad - mainEndPad)
        let crossMax = crossBound.isFinite ? crossInner : .infinity
        let parent = vertical ? CGSize(width: crossMax, height: inner) : CGSize(width: inner, height: crossMax)
        if parentSize.untrackedValue != parent { parentSize.value = parent }
        let holdsEstimate = barShows(state)
        if scrollWithoutRemeasure(c, state, viewport: viewport) { return lastSize }
        measuredWith = c
        if staggered { return measureStaggered(c, ctx, state, viewport: viewport, crossBound: crossBound) }
        prepareLines()
        let n = lineCount
        prepareLengths(n)
        pass &+= 1
        state.reverseLayout = reverse

        func lineMain(_ l: Int) -> CGFloat { measureLine(l, ctx, mainMax: viewport) }

        hasSpareSpace = false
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
            commit(state, index: index, offset: offset, placed: placed, reachedEnd: reachedEnd, bottom: bottom, viewport: viewport)
            return lastSize
        }

        guard n > 0, viewport > 0 else {
            return finish([], index: 0, offset: 0, reachedEnd: true, bottom: mainStartPad)
        }

        var line = lineOf(min(max(state.index, 0), max(0, provider.count - 1)))
        if let k = state.anchorKey, let found = provider.index(of: k) { line = lineOf(found) }
        line = min(max(line, 0), n - 1)
        var offset = state.offset + state.pendingScroll
        state.pendingScroll = 0

        /// A line with the space after it (Compose's mainAxisSizeWithSpacings).
        func advance(_ main: CGFloat) -> CGFloat { max(0, main + spacing) }

        while offset < 0 && line > 0 {
            line -= 1
            offset += advance(lineMain(line))
        }
        offset = max(0, offset)
        while line < n - 1 {
            let h = advance(lineMain(line))
            if offset >= h { offset -= h; line += 1 } else { break }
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

        #if os(Android) || os(Linux)
        // Pinned items are measured and placed past the ends, as Compose places them outside the viewport.
        if active.values.contains(where: { $0.pins > 0 }) {
            var before = top, after = result.bottom + spacing
            let held = active.values.filter { $0.pins > 0 && $0.pass != pass }.compactMap { provider.index(of: $0.key) }.sorted()
            for i in held.reversed() where i < items(inLine: firstLine).lowerBound {
                let l = lineOf(i), h = measureLine(l, ctx, mainMax: viewport)
                before -= advance(h)
                for var p in lineBuf where p.index == i { p.main = before; beyondPlaced.append(p) }
            }
            for i in held where i >= items(inLine: firstLine).lowerBound {
                let h = measureLine(lineOf(i), ctx, mainMax: viewport)
                for var p in lineBuf where p.index == i { p.main = after; beyondPlaced.append(p) }
                after += advance(h)
            }
        }
        #endif

        // Sticky headers: the last header at or above the first visible item stays pinned at the
        // start, pushed off by the next header.
        stickingSize = 0
        if !provider.stickyIndices.isEmpty, let first = placed.first {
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
                placed.append(hp)                // last: drawn above the items
            }
        }

        let firstItem = items(inLine: line).lowerBound
        let size = finish(placed, index: firstItem, offset: offset, reachedEnd: reachedEnd, bottom: result.bottom)
        schedulePrefetch(Constraints())
        return size
    }

    // MARK: Staggered grids (Compose's LazyStaggeredGrid: each item goes to the lane that ends first)

    private struct Stagger {
        weak var provider: LazyItemProvider?
        var lanes = 0
        var crossKey: CGFloat = -1
        var main: [CGFloat] = []          // measured main size, or -1
        var longest: CGFloat = 0
        var lane: [Int] = []
        var start: [CGFloat] = []
        var endsBefore: [CGFloat] = []    // lanes × n: lane ends before item i
        var valid = 0
        var measuredSum: CGFloat = 0, measuredCount = 0
        var estimate: CGFloat { measuredCount > 0 ? measuredSum / CGFloat(measuredCount) : 100 }
    }
    private var sg = Stagger()

    private func sgReset(_ n: Int, lanes: Int, cross: CGFloat) {
        // Keep measured sizes by index when only the data identity changed but the count/lanes did not.
        let keep = sg.lanes == lanes && sg.crossKey == cross && sg.main.count == n
        sg.provider = provider; sg.lanes = lanes; sg.crossKey = cross
        if !keep { sg.main = Array(repeating: -1, count: n); sg.measuredSum = 0; sg.measuredCount = 0; sg.longest = 0 }
        sg.lane = Array(repeating: 0, count: n); sg.start = Array(repeating: 0, count: n)
        sg.endsBefore = Array(repeating: 0, count: n * lanes); sg.valid = 0
    }

    private func sgEnsure(_ upTo: Int) {
        let L = sg.lanes
        guard upTo >= sg.valid else { return }
        var ends = [CGFloat](repeating: 0, count: L)
        if sg.valid > 0 {
            let i = sg.valid - 1
            for l in 0..<L { ends[l] = sg.endsBefore[i * L + l] }
            let e = sg.start[i] + (sg.main[i] >= 0 ? sg.main[i] : sg.estimate)
            if sg.lane[i] < 0 { for l in 0..<L { ends[l] = e } } else { ends[sg.lane[i]] = e }
        }
        var i = sg.valid
        let full = provider.hasFullLine
        while i <= upTo {
            for l in 0..<L { sg.endsBefore[i * L + l] = ends[l] }
            let size = sg.main[i] >= 0 ? sg.main[i] : sg.estimate
            if full && provider.isFullLine(i) {
                let top = ends.max() ?? 0
                let st = top + (top > 0 ? spacing : 0)
                sg.lane[i] = -1; sg.start[i] = st
                for l in 0..<L { ends[l] = st + size }
            } else {
                var best = 0
                for l in 1..<max(1, L) where ends[l] < ends[best] - 0.01 { best = l }
                let st = ends[best] + (ends[best] > 0 ? spacing : 0)
                sg.lane[i] = best; sg.start[i] = st
                ends[best] = st + size
            }
            i += 1
        }
        sg.valid = upTo + 1
    }

    private func sgLength() -> CGFloat {
        let n = sg.start.count, L = sg.lanes
        var total: CGFloat = 0
        let lastItemSize: CGFloat = sg.main[n - 1] >= 0 ? sg.main[n - 1] : sg.estimate
        for l in 0..<L {
            let end: CGFloat = (l == sg.lane[n - 1] || sg.lane[n - 1] < 0) ? sg.start[n - 1] + lastItemSize : sg.endsBefore[(n - 1) * L + l]
            total = max(total, end)
        }
        return total
    }

    private func sgSetSize(_ i: Int, _ m: CGFloat) {
        if sg.main[i] < 0 { sg.measuredSum += m; sg.measuredCount += 1 }
        else if abs(sg.main[i] - m) > 0.01 { sg.measuredSum += m - sg.main[i] }
        else { return }
        sg.main[i] = m
        sg.longest = max(sg.longest, m)
        sg.valid = min(sg.valid, i + 1)
    }

    private func measureStaggered(_ c: Constraints, _ ctx: MeasureContext, _ state: LazyListState,
                                  viewport: CGFloat, crossBound: CGFloat) -> CGSize {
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
            commit(state, index: 0, offset: 0, placed: [], reachedEnd: true, bottom: 0, viewport: viewport)
            return lastSize
        }
        if sg.provider !== provider || sg.lanes != L || sg.crossKey != laneSizes[0] || sg.main.count != n { sgReset(n, lanes: L, cross: laneSizes[0]) }
        var anchor = min(max(state.index, 0), n - 1)
        if let k = state.anchorKey, let f = provider.index(of: k) { anchor = f }
        let laneCross = { (l: Int) -> CGFloat in self.lanePositions[l] }

        func measureItem(_ i: Int) -> Placed {
            let s = slot(for: i); s.pass = pass
            let isFull = sg.lane[i] < 0
            let w = isFull ? laneSpan(0, L) : laneSizes[sg.lane[i]]
            let cons = vertical ? Constraints(minW: w, maxW: w, minH: 0, maxH: .infinity)
                                : Constraints(minW: 0, maxW: .infinity, minH: w, maxH: w)
            let sz = s.root.measure(cons, ctx)
            sgSetSize(i, vertical ? sz.height : sz.width)
            return Placed(slot: s, main: 0, cross: isFull ? 0 : laneCross(sg.lane[i]), lane: max(0, sg.lane[i]),
                          crossSize: vertical ? sz.width : sz.height, index: i)
        }

        var placed: [Placed] = []
        var pos: CGFloat = 0
        for _ in 0..<3 {                     // sizes replace estimates; settle in a few passes
            sgEnsure(n - 1)
            let content = sgLength() + mainStartPad + mainEndPad
            pos = sg.start[anchor] + state.offset + state.pendingScroll
            pos = min(max(0, pos), max(0, content - viewport))
            // First item that can be visible: starts are non-decreasing; back off by the largest size.
            var lo = 0, hi = n - 1
            while lo < hi { let mid = (lo + hi) / 2; if sg.start[mid] < pos - mainStartPad - max(sg.longest, sg.estimate) { lo = mid + 1 } else { hi = mid } }
            placed.removeAll(keepingCapacity: true)
            var changed = false
            var i = lo
            while i < n, sg.start[i] + mainStartPad < pos + viewport {
                let before = sg.main[i]
                var p = measureItem(i)
                if before < 0 || abs(before - sg.main[i]) > 0.01 { changed = true }
                p.main = sg.start[i] + mainStartPad - pos
                if p.main + sg.main[i] > 0 { placed.append(p) }
                i += 1
            }
            if !changed { break }
        }
        state.pendingScroll = 0
        let first = placed.min { $0.index < $1.index }
        let index = first?.index ?? anchor
        let offset = first.map { pos - sg.start[$0.index] } ?? 0
        sgEnsure(n - 1)
        let lastEnd = placed.map { $0.main + sg.main[$0.index] }.max() ?? 0
        lastSize = sized(pos > 0 ? viewport : sgLength() + mainStartPad + mainEndPad)
        let reachedEnd = placed.contains { $0.index == n - 1 } && lastEnd + mainEndPad <= viewport + 0.5
        commit(state, index: index, offset: offset, placed: placed, reachedEnd: reachedEnd,
               bottom: lastEnd, viewport: viewport)
        state.listCanBackward = pos > 0.5
        return lastSize
    }

    private func commit(_ state: LazyListState, index: Int, offset: CGFloat,
                        placed placedIn: [Placed], reachedEnd: Bool, bottom: CGFloat, viewport: CGFloat) {
        var placed = placedIn
        let animatedExtra = applyItemAnimations(&placed)
        // Items that fade out keep their room.
        if let end = animatedExtra.map({ $0.main + (vertical ? $0.slot.root.measuredSize.height : $0.slot.root.measuredSize.width) }).max() {
            if vertical { lastSize.height = max(lastSize.height, min(viewport, end)) } else { lastSize.width = max(lastSize.width, min(viewport, end)) }
        }
        let previousIndex = state.index
        let previousOffset = state.offset
        state.index = index
        state.offset = offset
        state.anchorKey = provider.count > 0 ? provider.key(index) : nil
        state.listCanBackward = index > 0 || offset > 0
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
        info.orientation = vertical ? .vertical : .horizontal
        info.visibleItemsInfo = (zip(placed, placed.dropFirst()).allSatisfy { $0.index < $1.index } ? placed : placed.sorted { $0.index < $1.index }).map { p in
            let size = vertical ? p.slot.root.measuredSize.height : p.slot.root.measuredSize.width
            var item = LazyListItemInfo(index: p.index, key: p.slot.key, contentType: p.slot.contentType,
                                        offset: p.main - mainStartPad, size: size)
            item.lane = p.lane; item.crossOffset = p.cross; item.crossSize = p.crossSize
            return item
        }
        if state.layoutInfoState.untrackedValue != info { state.layoutInfoState.value = info }
        direction = (index, offset) == (previousIndex, previousOffset) ? 0
            : (index > previousIndex || (index == previousIndex && offset > previousOffset) ? 1 : -1)

        firstVisible = placed.map(\.index).min() ?? index
        lastVisible = placed.map(\.index).max() ?? index - 1
        visible = placed + animatedExtra + beyondPlaced
        visibleProvider = provider
        state.node?.setLazyChildren(visible.map { $0.slot.root })

        if active.contains(where: { $0.value.pass != pass }) {
            for (k, s) in active where s.pass != pass { active[k] = nil; recycle(s) }
        }
    }

    private var direction = 0

    #if os(Android) || os(Linux)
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
    #endif

    private func recycle(_ s: Slot) {
        if let layer = s.root.isolationLayer, tracker.anims.removeValue(forKey: s.key) != nil || layer.props.alpha != 1 {
            layer.props.alpha = 1; layer.props.translationX = 0; layer.props.translationY = 0
        }
        #if os(Android) || os(Linux)
        let focusOwner = ComposeView.current?.focusOwner
        #endif
        let saved = s.registry.performSave()   // before deactivation unregisters the providers
        if !saved.isEmpty { savedStates[s.key] = saved }
        s.composition.deactivate()   // detached from the list node by setLazyChildren already
        #if os(Android) || os(Linux)
        focusOwner?.releaseIfInside(s.root)    // after it: focus in movable content that just left stays
        #endif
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
            let sz = p.slot.root.measuredSize
            let mainSize = vertical ? sz.height : sz.width
            let main = (reverse ? viewport - p.main - mainSize : p.main) + together
            var x: CGFloat, y: CGFloat
            let cross = isGrid ? p.cross : crossAlign(listCrossInner - p.crossSize)
            if vertical { x = crossStartPad + cross; y = main } else { x = main; y = crossStartPad + cross }
            if rtl { x = lastSize.width - x - sz.width }
            p.slot.root.place(at: CGPoint(x: origin.x + x, y: origin.y + y), ctx)
        }
    }

    // MARK: Accessibility (Compose's collectionInfo / collectionItemInfo for lazy layouts)

    /// Rows × columns along the layout's axes (unknown line count for staggered grids: -1, as Compose).
    var collectionInfo: CollectionInfo {
        let lanes = isGrid ? laneCount : 1
        let lines = staggered ? -1 : (isGrid ? lineCount : provider.count)
        return vertical ? CollectionInfo(rowCount: lines, columnCount: lanes)
                        : CollectionInfo(rowCount: lanes, columnCount: lines)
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

    /// Starts placement / fade animations for a data change and returns the fading-out items to place.
    private func applyItemAnimations(_ placed: inout [Placed]) -> [Placed] {
        let providerChanged = tracker.previousProvider != nil && tracker.previousProvider !== provider
        defer {
            tracker.previousProvider = provider
            tracker.anchor = placed.first?.slot.key
            tracker.lastPlaced.removeAll(keepingCapacity: true)
            for p in placed { tracker.lastPlaced.append((p.slot.key, p.main, p.cross)) }
        }
        guard providerChanged || tracker.active else { return [] }
        tracker.last = Dictionary(tracker.lastPlaced.map { ($0.0, ($0.1, $0.2)) }, uniquingKeysWith: { $1 })
        // How far the anchor item moved: scrolling, not a data change.
        var delta: CGFloat = 0
        if let a = tracker.anchor, let old = tracker.last[a], let now = placed.first(where: { $0.slot.key == a }) {
            delta = now.main - old.main
        }
        let clock = recomposer?.frameClock
        if providerChanged {
            let oldProvider = tracker.previousProvider
            for p in placed {
                guard let node = p.slot.root.findModifierNode(LazyItemAnimationNode.self, depth: 2) else { continue }
                let key = p.slot.key
                if let old = tracker.last[key] {
                    let dMain = old.main + delta - p.main, dCross = old.cross - p.cross
                    if let spec = node.specs.placement, abs(dMain) > 0.5 || abs(dCross) > 0.5 {
                        startPlacement(p.slot, from: dMain, cross: dCross, spec: spec, clock: clock)
                    }
                } else if let spec = node.specs.fadeIn, oldProvider?.index(of: key) == nil {
                    startFade(p.slot, from: 0, to: 1, spec: spec, clock: clock, onEnd: nil)
                }
            }
            // Removed items that were visible fade out where they were.
            for (key, old) in tracker.last where provider.index(of: key) == nil && tracker.disappearing[key] == nil {
                guard let slot = active[key],
                      let spec = slot.root.findModifierNode(LazyItemAnimationNode.self, depth: 2)?.specs.fadeOut else { continue }
                tracker.disappearing[key] = (slot, old.main, old.cross)
                startFade(slot, from: tracker.anims[key]?.alpha ?? 1, to: 0, spec: spec, clock: clock) { [weak self] in
                    guard let self, let d = self.tracker.disappearing.removeValue(forKey: key) else { return }
                    self.tracker.anims[key] = nil
                    d.slot.root.isolationLayer?.props.alpha = 1
                    if self.active[key] === d.slot { self.active[key] = nil; self.recycle(d.slot) }
                    self.state?.node?.requestLayout()
                }
            }
        }
        var extra: [Placed] = []
        for (key, d) in tracker.disappearing {
            guard active[key] === d.slot else { tracker.disappearing[key] = nil; continue }
            d.slot.pass = pass
            let main = d.main + delta
            tracker.disappearing[key] = (d.slot, main, d.cross)
            extra.append(Placed(slot: d.slot, main: main, cross: d.cross, lane: 0,
                                crossSize: vertical ? d.slot.root.measuredSize.width : d.slot.root.measuredSize.height, index: -1))
        }
        return extra
    }

    private func anim(_ key: AnyHashable) -> LazyItemAnim {
        if let a = tracker.anims[key] { return a }
        let a = LazyItemAnim(); tracker.anims[key] = a; return a
    }

    private func applyAnim(_ slot: Slot, _ a: LazyItemAnim) {
        guard let layer = slot.root.isolationLayer else { return }
        let sign: CGFloat = reverse ? -1 : 1
        layer.props.translationX = vertical ? a.tx : a.tx * sign
        layer.props.translationY = vertical ? a.ty * sign : a.ty
        layer.props.alpha = a.alpha
        state?.node?.requestDraw()
    }

    private func startPlacement(_ slot: Slot, from dMain: CGFloat, cross dCross: CGFloat, spec: AnimationSpec, clock: FrameClock?) {
        let key = slot.key
        let a = anim(key)
        // Continue from where a running placement is.
        let startMain = dMain + (vertical ? a.ty : a.tx), startCross = dCross + (vertical ? a.tx : a.ty)
        a.placementToken += 1
        let token = a.placementToken
        func set(_ f: CGFloat) {
            if vertical { a.ty = startMain * f; a.tx = startCross * f } else { a.tx = startMain * f; a.ty = startCross * f }
            applyAnim(slot, a)
        }
        set(1)
        Task { @MainActor [weak self] in
            _ = await animateScalar(from: 1, to: 0, velocity: 0, spec: spec, clock: clock,
                                    isCurrent: { a.placementToken == token && self != nil }) { f in set(f) }
            if a.placementToken == token { a.placementToken = 0; set(0); self?.dropIfIdle(key) }
        }
    }

    private func startFade(_ slot: Slot, from: CGFloat, to: CGFloat, spec: AnimationSpec, clock: FrameClock?, onEnd: (() -> Void)?) {
        let key = slot.key
        let a = anim(key)
        a.alphaToken += 1
        let token = a.alphaToken
        a.alpha = from; applyAnim(slot, a)
        Task { @MainActor [weak self] in
            _ = await animateScalar(from: from, to: to, velocity: 0, spec: spec, clock: clock,
                                    isCurrent: { a.alphaToken == token && self != nil }) { v in
                a.alpha = max(0, min(1, v)); self?.applyAnim(slot, a)
            }
            guard a.alphaToken == token else { return }
            a.alphaToken = 0; a.alpha = to; self?.applyAnim(slot, a)
            if let onEnd { onEnd() } else { self?.dropIfIdle(key) }
        }
    }

    private func dropIfIdle(_ key: AnyHashable) {
        if let a = tracker.anims[key], a.isIdle { tracker.anims[key] = nil }
    }

    // MARK: Prefetch

    /// After the frame, composes the next item in the scroll direction without applying it.
    /// If it scrolls in, `slot(for:)` applies the pending pass; if the direction changes, the pass is
    /// abandoned and nothing was ever created or remembered (pool slots go back untouched).
    private func schedulePrefetch(_ unused: Constraints) {
        guard direction != 0 else { return }
        // Compose: a list prefetches the strategy's count of items; a grid prefetches whole lines.
        let strategy = state?.prefetchStrategy ?? DefaultLazyListPrefetchStrategy()
        let ahead = max(0, strategy.prefetchItemCount) * max(1, laneCount)
        guard ahead > 0 else { cancelAllPrefetches(); return }
        // Same edge as last time: already asked for.
        let want = (edge: direction > 0 ? lastVisible : firstVisible, direction: direction, generation: generation)
        if want == prefetchedFor { return }
        prefetchedFor = want
        var targets: [Int] = []
        for k in 1...ahead {
            let t = direction > 0 ? lastVisible + k : firstVisible - k
            if t >= 0, t < provider.count { targets.append(t) }
        }
        let wanted = Set(targets.map { provider.key($0) })
        // Direction changed or items scrolled in: drop prefetches that are no longer ahead.
        for key in prefetched.keys where !wanted.contains(key) { cancelPrefetch(key) }
        let todo = targets.filter { let k = provider.key($0); return active[k] == nil && prefetched[k] == nil }
        guard !todo.isEmpty else { return }
        let scheduler = strategy.scheduler
        #if os(Android) || os(Linux)
        prefetchWanted = wanted
        for target in todo {
            let key = provider.key(target)
            let request: (PrefetchRequestScope?) -> Bool = { [weak self] scope in self?.executePrefetch(target, key, scope) ?? false }
            if let s = scheduler as? AndroidPrefetchScheduler { s.schedulePrefetch(request: request) } else { scheduler.schedulePrefetch { _ = request(nil) } }
        }
        return
        #endif
        for target in todo {
            let key = provider.key(target)
            scheduler.schedulePrefetch { [weak self] in
                guard let self, target < self.provider.count, self.provider.key(target) == key,
                      self.active[key] == nil, self.prefetched[key] == nil else { return }
                self.precompose(target, key)
                // Nested prefetch: next idle slot, apply + premeasure so lazy layouts inside compose too.
                guard strategy.nestedPrefetchItemCount > 0 else { return }
                scheduler.schedulePrefetch { [weak self] in self?.premeasure(key) }
            }
        }
    }

    #if os(Android) || os(Linux)
    private var prefetchWanted: Set<AnyHashable> = []
    private var prefetchAverages: [AnyHashable: PrefetchAverages] = [:]

    /// LazyLayoutPrefetchState's HandleAndRequestImpl.executeRequest: composes an item in slices, applies it and measures it, each only when it
    /// is likely to fit in what is left of the frame. Returns whether there is more to do.
    private func executePrefetch(_ target: Int, _ key: AnyHashable, _ scope: PrefetchRequestScope?) -> Bool {
        guard target < provider.count, prefetchWanted.contains(key), provider.key(target) == key, active[key] == nil else { return false }
        let type = provider.contentType(target)
        let average = prefetchAverages[type] ?? { let a = PrefetchAverages(); prefetchAverages[type] = a; return a }()
        var available = scope?.availableTimeNanos() ?? .max, start = nanoTime()
        func elapsed() -> Int64 { let now = nanoTime(), e = now - start; start = now; if available != .max { available -= e }; return e }
        if prefetched[key]?.paused?.isComplete != true, prefetched[key]?.isMeasured != true, prefetched[key] == nil || prefetched[key]?.paused != nil {
            guard available > average.resumeTimeNanos + average.pauseTimeNanos else { return true }
            let p = prefetched[key] ?? startPrefetch(target, key)
            guard let composition = p.paused else { return false }
            var pauseRequested = false
            while !composition.isComplete, !pauseRequested {
                composition.resume {
                    if !pauseRequested {
                        average.save(elapsed(), \.resumeTimeNanos)
                        pauseRequested = available <= average.resumeTimeNanos + average.pauseTimeNanos
                    }
                    return pauseRequested
                }
            }
            average.save(elapsed(), pauseRequested ? \.pauseTimeNanos : \.resumeTimeNanos)
            if composition.isResolved { prefetched[key] = nil; return false }         // its content failed
            if !composition.isComplete { return true }
        }
        guard let p = prefetched[key] else { return false }
        if p.paused != nil {
            guard available > average.applyTimeNanos else { return true }
            savedStates[key] = nil
            if let sk = stableKeyString(key) { restoredByStableKey[sk] = nil }
            _ = p.finish()
            average.save(elapsed(), \.applyTimeNanos)
        }
        if !p.isMeasured, let c = lastItemConstraints, var mc = lastMeasureContext {
            guard available > average.measureTimeNanos else { return true }
            p.isMeasured = true
            mc.postLayout = nil
            p.slot.root.measure(c, mc)
            premeasuredCount += 1
            average.save(elapsed(), \.measureTimeNanos)
        }
        return false
    }

    private func startPrefetch(_ target: Int, _ key: AnyHashable) -> Prefetched {
        let (slot, fromPool) = takeSlot(target, key), content = provider.content(target)
        let p = Prefetched(slot: slot, pending: nil, fromPool: fromPool)
        p.paused = fromPool ? slot.composition.setPausableContentWithReuse(content) : slot.composition.setPausableContent(content)
        slot.generation = generation
        prefetched[key] = p
        return p
    }
    #endif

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
            root.lazyItemOf = self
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
        return (slot, fromPool)
    }

    private func precompose(_ target: Int, _ key: AnyHashable) {
        let (slot, fromPool) = takeSlot(target, key), content = provider.content(target)
        let before = LazyListHost.composedCount
        let pending = slot.composition.precompose(content, reuse: fromPool)
        slot.generation = generation
        let p = Prefetched(slot: slot, pending: pending, fromPool: fromPool)
        p.hasNestedLazy = LazyListHost.composedCount != before
        prefetched[key] = p
    }

    /// Stage 2 of a prefetch: applies the precomposed item into its (detached) slot and measures it with the
    /// list's item constraints. Only when it contains a nested lazy layout (otherwise applying early would only
    /// start its effects sooner).
    private func premeasure(_ key: AnyHashable) {
        guard let p = prefetched[key], let pending = p.pending, active[key] == nil,
              let c = lastItemConstraints, let ctx = lastMeasureContext, p.hasNestedLazy || Self.prefetchMeasuresAllRows else { return }
        savedStates[key] = nil
        if let sk = stableKeyString(key) { restoredByStableKey[sk] = nil }
        pending.apply()
        p.pending = nil
        var mc = ctx
        mc.postLayout = nil
        p.slot.root.measure(c, mc)
        premeasuredCount += 1
    }
    /// Items applied + premeasured ahead (tests / diagnostics).
    private(set) var premeasuredCount = 0
    /// Lazy layouts composed so far (any host); see `precompose`.
    static var composedCount = 0

    private func cancelPrefetch(_ key: AnyHashable) {
        guard let p = prefetched.removeValue(forKey: key) else { return }
        #if os(Android) || os(Linux)
        if let c = p.paused { c.cancel(); return }          // its composition ends with it
        #endif
        guard let pending = p.pending else {     // already applied (nested prefetch): recycle like an item
            p.slot.generation = -1
            recycle(p.slot)
            return
        }
        pending.abandon()
        if p.fromPool {
            pool[p.slot.contentType, default: []].append(p.slot)
        } else {
            p.slot.composition.disposeReleasingMovableContent()
        }
    }

    private func cancelAllPrefetches() { for k in Array(prefetched.keys) { cancelPrefetch(k) } }

    // MARK: Teardown

    private func disposeAll() {
        cancelAllPrefetches()
        for s in active.values { s.composition.disposeReleasingMovableContent() }
        for bucket in pool.values { for s in bucket { s.composition.disposeReleasingMovableContent() } }
        active.removeAll()
        pool.removeAll()
        visible.removeAll()
    }
}

// MARK: - LazyColumn / LazyRow / grids

/// `verticalArrangement`: the space between the items, and where they go when they are smaller than the list (nil: at its start, which
/// is the bottom with `reverseLayout`).
public func LazyColumn(_ modifier: Modifier = .empty, state: LazyListState? = nil,
                       contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                       verticalArrangement: Arrangement? = nil, horizontalAlignment: HAlign = .start,
                       flingBehavior: FlingBehavior? = nil, userScrollEnabled: Bool = true,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       content: (LazyListScope) -> Void) {
    lazyImpl(modifier, state, LazyConfig(vertical: true, reverse: reverseLayout, spacing: verticalArrangement?.spacing ?? 0,
                                         crossAlign: horizontalAlignment.offset, arrangement: verticalArrangement),
             contentPadding, userScrollEnabled, flingBehavior, file, line, column, content)
}

/// Shorthand for `verticalArrangement: .spacedBy(spacing)`.
public func LazyColumn(_ modifier: Modifier = .empty, state: LazyListState? = nil, spacing: CGFloat,
                       contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                       horizontalAlignment: HAlign = .start, flingBehavior: FlingBehavior? = nil,
                       userScrollEnabled: Bool = true,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       content: (LazyListScope) -> Void) {
    lazyImpl(modifier, state, LazyConfig(vertical: true, reverse: reverseLayout, spacing: spacing, crossAlign: horizontalAlignment.offset),
             contentPadding, userScrollEnabled, flingBehavior, file, line, column, content)
}

/// Compose's LazyRow (RTL starts at the right).
public func LazyRow(_ modifier: Modifier = .empty, state: LazyListState? = nil,
                    contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                    horizontalArrangement: Arrangement? = nil, verticalAlignment: VAlign = .top,
                    flingBehavior: FlingBehavior? = nil, userScrollEnabled: Bool = true,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    content: (LazyListScope) -> Void) {
    lazyImpl(modifier, state, LazyConfig(vertical: false, reverse: reverseLayout, spacing: horizontalArrangement?.spacing ?? 0,
                                         crossAlign: verticalAlignment.offset, arrangement: horizontalArrangement),
             contentPadding, userScrollEnabled, flingBehavior, file, line, column, content)
}

/// Compose's LazyVerticalGrid.
public func LazyVerticalGrid(columns: GridCells, _ modifier: Modifier = .empty, state: LazyGridState? = nil,
                             contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                             verticalArrangement: Arrangement? = nil, horizontalArrangement: Arrangement = .start,
                             flingBehavior: FlingBehavior? = nil, userScrollEnabled: Bool = true,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             content: (LazyGridScope) -> Void) {
    lazyImpl(modifier, state, LazyConfig(vertical: true, reverse: reverseLayout, spacing: verticalArrangement?.spacing ?? 0,
                                         cells: columns, crossSpacing: horizontalArrangement.spacing, arrangement: verticalArrangement,
                                         crossArrangement: horizontalArrangement),
             contentPadding, userScrollEnabled, flingBehavior, file, line, column, content)
}

/// Compose's LazyHorizontalGrid.
public func LazyHorizontalGrid(rows: GridCells, _ modifier: Modifier = .empty, state: LazyGridState? = nil,
                               contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                               horizontalArrangement: Arrangement? = nil, verticalArrangement: Arrangement = .top,
                               flingBehavior: FlingBehavior? = nil, userScrollEnabled: Bool = true,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                               content: (LazyGridScope) -> Void) {
    lazyImpl(modifier, state, LazyConfig(vertical: false, reverse: reverseLayout, spacing: horizontalArrangement?.spacing ?? 0,
                                         cells: rows, crossSpacing: verticalArrangement.spacing, arrangement: horizontalArrangement,
                                         crossArrangement: verticalArrangement),
             contentPadding, userScrollEnabled, flingBehavior, file, line, column, content)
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
                                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                      content: (LazyStaggeredGridScope) -> Void) {
    var cfg = LazyConfig(vertical: true, reverse: reverseLayout, spacing: verticalItemSpacing, cells: columns,
                         crossSpacing: horizontalArrangement.spacing, crossArrangement: horizontalArrangement)
    cfg.staggered = true
    lazyImpl(modifier, state, cfg, contentPadding, userScrollEnabled, flingBehavior, file, line, column, content)
}

/// Compose's LazyHorizontalStaggeredGrid.
public func LazyHorizontalStaggeredGrid(rows: StaggeredGridCells, _ modifier: Modifier = .empty, state: LazyStaggeredGridState? = nil,
                                        contentPadding: EdgeInsets = EdgeInsets(), reverseLayout: Bool = false,
                                        verticalArrangement: Arrangement = .top, horizontalItemSpacing: CGFloat = 0,
                                        flingBehavior: FlingBehavior? = nil, userScrollEnabled: Bool = true,
                                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                        content: (LazyStaggeredGridScope) -> Void) {
    var cfg = LazyConfig(vertical: false, reverse: reverseLayout, spacing: horizontalItemSpacing, cells: rows,
                         crossSpacing: verticalArrangement.spacing, crossArrangement: verticalArrangement)
    cfg.staggered = true
    lazyImpl(modifier, state, cfg, contentPadding, userScrollEnabled, flingBehavior, file, line, column, content)
}

public func rememberLazyStaggeredGridState(initialFirstVisibleItemIndex: Int = 0, initialFirstVisibleItemScrollOffset: CGFloat = 0,
                                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> LazyStaggeredGridState {
    rememberLazyListState(initialFirstVisibleItemIndex: initialFirstVisibleItemIndex,
                          initialFirstVisibleItemScrollOffset: initialFirstVisibleItemScrollOffset, file: file, line: line, column: column)
}

public func rememberLazyGridState(initialFirstVisibleItemIndex: Int = 0, initialFirstVisibleItemScrollOffset: CGFloat = 0,
                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> LazyGridState {
    rememberLazyListState(initialFirstVisibleItemIndex: initialFirstVisibleItemIndex,
                          initialFirstVisibleItemScrollOffset: initialFirstVisibleItemScrollOffset, file: file, line: line, column: column)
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
}

func lazyImpl(_ modifier: Modifier, _ state: LazyListState?, _ config: LazyConfig,
              _ contentPadding: EdgeInsets, _ userScrollEnabled: Bool, _ flingBehavior: FlingBehavior?,
              _ file: StaticString, _ line: UInt, _ column: UInt,
              _ content: (LazyListScope) -> Void) {
    guard let c = Composer.current else { preconditionFailure("Lazy layout outside composition") }
    let key = siteKey(file, line, column)
    let listState = state ?? rememberLazyListState(file: file, line: line, column: column &+ 1)
    listState.flingBehavior = flingBehavior
    let recomposer = c.composition.recomposer
    let host = c.rememberImpl(key &+ 2, keys: []) { LazyListHost(recomposer: recomposer) }
    LazyListHost.composedCount &+= 1           // lets a parent's prefetch see it contains a lazy layout
    host.connect(parent: LocalSaveableStateRegistry.current, key: c.currentCompositeKeyHash &* 31 &+ key)
    let scope = LazyListScope()
    content(scope)
    let provider = LazyItemProvider(scope.intervals)
    let locals = c.currentLocals, localsUnchanged = c.localsUnchanged
    let fullModifier = modifier.lazyScrollIndicator(listState, vertical: config.vertical)
    emitNode(key, .lazyColumn, update: { node in
        node.setModifier(fullModifier)
        host.configure(vertical: config.vertical, reverse: config.reverse, cells: config.cells,
                       crossSpacing: config.crossSpacing, fixedMain: config.fixedMain, crossAlign: config.crossAlign,
                       staggered: config.staggered, arrangement: config.arrangement, crossArrangement: config.crossArrangement)
        host.update(provider: provider, locals: locals, localsUnchanged: localsUnchanged, spacing: config.spacing, padding: contentPadding,
                    horizontalAlignment: .start, userScrollEnabled: userScrollEnabled,
                    state: listState, node: node)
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

#if os(Android) || os(Linux)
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
#endif
