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

// Compose's foundation pager (HorizontalPager / VerticalPager) on the shared lazy engine: every item is one
// page of a fixed main size, and releases snap with PagerSnapFlingBehavior.

/// Compose's PageSize.
public enum PageSize: Equatable {
    /// Each page fills the viewport (minus contentPadding).
    case fill
    /// Each page has this main-axis size.
    case fixed(CGFloat)
    public static let Fill = PageSize.fill
    public static func Fixed(_ size: CGFloat) -> PageSize { .fixed(size) }
}

/// Compose's PagerState: page-level view over a LazyListState.
public final class PagerState {
    public let listState: LazyListState
    var pageCountProvider: () -> Int
    var lastSettled: Int
    #if os(Android) || os(Linux)
    /// PageSize with its own calculateMainAxisPageSize (material3's carousel): page size from the viewport's.
    var pageSizeProvider: ((CGFloat) -> CGFloat)?
    #endif

    init(listState: LazyListState, pageCount: @escaping () -> Int) {
        self.listState = listState
        self.pageCountProvider = pageCount
        lastSettled = listState.index
    }

    public var pageCount: Int { pageCountProvider() }

    /// Page stride (page size + spacing) from the last layout; observable.
    var pageStride: CGFloat {
        let info = listState.layoutInfo
        guard let first = info.visibleItemsInfo.first else { return 0 }
        return first.size + info.mainAxisItemSpacing
    }

    /// Scroll position in pages (2.25 = a quarter of the way from page 2 to page 3); observable.
    var pagePosition: CGFloat {
        let stride = pageStride
        let index = CGFloat(listState.firstVisibleItemIndex)
        return stride > 0 ? index + listState.firstVisibleItemScrollOffset / stride : index
    }

    /// Position including scroll dispatched but not laid out yet (a release can arrive in the same
    /// frame as the last drag delta). Not observable: for flings and animations.
    var pagePositionNow: CGFloat {
        let info = listState.layoutInfoState.untrackedValue
        guard let first = info.visibleItemsInfo.first else { return CGFloat(listState.index) }
        let stride = first.size + info.mainAxisItemSpacing
        guard stride > 0 else { return CGFloat(listState.index) }
        let pending = listState.reverseLayout ? -listState.pendingScroll : listState.pendingScroll
        return CGFloat(listState.index) + (listState.offset + pending) / stride
    }

    /// The page closest to the snap position (Compose's currentPage).
    public var currentPage: Int {
        let p = pagePosition
        return min(max(0, Int((p).rounded())), max(0, pageCount - 1))
    }

    /// Signed distance of the current page from its snapped position, in pages (−0.5…0.5).
    public var currentPageOffsetFraction: CGFloat { pagePosition - CGFloat(currentPage) }

    /// The page the pager last came to rest on; changes only when scrolling stops.
    public var settledPage: Int {
        if !listState.isScrollInProgress { lastSettled = currentPage }
        return lastSettled
    }

    /// While scrolling, the page a release would settle on (direction of travel); else currentPage.
    public var targetPage: Int {
        guard listState.isScrollInProgress else { return currentPage }
        let settled = lastSettled, p = pagePosition
        if p > CGFloat(settled) + 0.5 { return min(pageCount - 1, Int(p.rounded(.up))) }
        if p < CGFloat(settled) - 0.5 { return max(0, Int(p.rounded(.down))) }
        return settled
    }

    public var isScrollInProgress: Bool { listState.isScrollInProgress }
    public var canScrollForward: Bool { listState.canScrollForward }
    public var canScrollBackward: Bool { listState.canScrollBackward }

    /// Jumps to `page` (offset as a fraction of a page).
    public func scrollToPage(_ page: Int, pageOffsetFraction: CGFloat = 0) {
        let target = min(max(0, page), max(0, pageCount - 1))
        listState.scrollToItem(target, scrollOffset: pageOffsetFraction * pageStride)
        lastSettled = target
    }

    /// Animates to `page` with Compose's default pager spring (StiffnessMediumLow, no bounce).
    @MainActor
    public func animateScrollToPage(_ page: Int, pageOffsetFraction: CGFloat = 0,
                                    animationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessMediumLow)) async {
        let target = min(max(0, page), max(0, pageCount - 1))
        listState.stopFling()
        let stride = pageStride
        guard stride > 0 else { scrollToPage(target, pageOffsetFraction: pageOffsetFraction); return }
        // Far targets: jump to the neighbour first (Compose caps animated distance to a few pages).
        if abs(CGFloat(target) - pagePosition) > 3 {
            listState.scrollToItem(target > currentPage ? target - 3 : target + 3)
            _ = await listState.clock?.awaitFrame()
        }
        let distance = (CGFloat(target) + pageOffsetFraction - pagePositionNow) * stride
        listState.setScrollInProgress(true)
        defer { listState.setScrollInProgress(false) }
        var applied: CGFloat = 0
        let token = listState.clock
        _ = await animateScalar(from: 0, to: distance, velocity: 0, spec: animationSpec, clock: token,
                                isCurrent: { !Task.isCancelled }) { [listState] v in
            listState.scrollBy(v - applied); applied = v
        }
        if !Task.isCancelled, applied != distance { listState.scrollBy(distance - applied) }
        lastSettled = target
    }

    /// Compose's `scroll { }` with a raw scope.
    public func dispatchRawDelta(_ delta: CGFloat) -> CGFloat { listState.dispatchRawDelta(delta) }
}

/// Compose's rememberPagerState.
public func rememberPagerState(initialPage: Int = 0, initialPageOffsetFraction: CGFloat = 0,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                               pageCount: @escaping () -> Int) -> PagerState {
    let list = rememberLazyListState(initialFirstVisibleItemIndex: initialPage, file: file, line: line, column: column)
    let state = remember(file: file, line: line, column: column &+ 1) { PagerState(listState: list, pageCount: pageCount) }
    state.pageCountProvider = pageCount
    return state
}

/// Compose's PagerDefaults.flingBehavior: a release settles on a page. Below the velocity threshold it
/// snaps to the nearest page; above it, to the next page in the direction of the fling (snap distance 1).
public struct PagerSnapFlingBehavior: FlingBehavior {
    let state: PagerState
    public var snapVelocityThreshold: CGFloat = 400          // dp/s, Compose's SnapVelocityThreshold
    public var snapAnimationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessMediumLow)
    public var pagerSnapDistance = 1

    public init(state: PagerState) { self.state = state }

    @MainActor
    public func performFling(_ scope: ScrollScope, initialVelocity v: CGFloat, clock: FrameClock?) async -> CGFloat {
        let stride = state.pageStride
        guard stride > 0 else { return v }
        let p = state.pagePositionNow
        let from = CGFloat(state.settledPageForFling)
        var target: CGFloat
        if abs(v) < snapVelocityThreshold {
            target = p.rounded()
        } else if v > 0 {
            target = (p + 1e-6).rounded(.down) + 1
        } else {
            target = (p - 1e-6).rounded(.up) - 1
        }
        let d = CGFloat(pagerSnapDistance)
        target = min(max(target, from - d), from + d)
        target = min(max(0, target), CGFloat(max(0, state.pageCount - 1)))
        let distance = (target - p) * stride
        var applied: CGFloat = 0
        _ = await animateScalar(from: 0, to: distance, velocity: v, spec: snapAnimationSpec, clock: clock,
                                isCurrent: { !Task.isCancelled }) { x in
            applied += scope.scrollBy(x - applied)
        }
        // The spring stops within its visibility threshold: land exactly on the page, as Compose does.
        if !Task.isCancelled, abs(distance - applied) > 0.01 { applied += scope.scrollBy(distance - applied) }
        state.lastSettled = Int(target)
        return 0
    }
}

extension PagerState {
    /// The page a drag started from (snap distance is measured from it).
    var settledPageForFling: Int { lastSettled }
}

/// Compose's PagerDefaults.
public enum PagerDefaults {
    @MainActor public static func flingBehavior(state: PagerState) -> FlingBehavior { PagerSnapFlingBehavior(state: state) }
}

public func HorizontalPager(state: PagerState, _ modifier: Modifier = .empty, contentPadding: EdgeInsets = EdgeInsets(),
                            pageSize: PageSize = .fill, beyondViewportPageCount: Int = 0, pageSpacing: CGFloat = 0,
                            verticalAlignment: VAlign = .center, flingBehavior: FlingBehavior? = nil,
                            userScrollEnabled: Bool = true, reverseLayout: Bool = false, key: ((Int) -> AnyHashable)? = nil,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                            pageContent: @escaping (Int) -> Void) {
    pagerImpl(state, modifier, vertical: false, contentPadding, pageSize, pageSpacing, verticalAlignment.offset,
              flingBehavior, userScrollEnabled, reverseLayout, key, beyondViewportPageCount, file, line, column, pageContent)
}

public func VerticalPager(state: PagerState, _ modifier: Modifier = .empty, contentPadding: EdgeInsets = EdgeInsets(),
                          pageSize: PageSize = .fill, beyondViewportPageCount: Int = 0, pageSpacing: CGFloat = 0,
                          horizontalAlignment: HAlign = .center, flingBehavior: FlingBehavior? = nil,
                          userScrollEnabled: Bool = true, reverseLayout: Bool = false, key: ((Int) -> AnyHashable)? = nil,
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                          pageContent: @escaping (Int) -> Void) {
    pagerImpl(state, modifier, vertical: true, contentPadding, pageSize, pageSpacing, horizontalAlignment.offset,
              flingBehavior, userScrollEnabled, reverseLayout, key, beyondViewportPageCount, file, line, column, pageContent)
}

private func pagerImpl(_ state: PagerState, _ modifier: Modifier, vertical: Bool, _ padding: EdgeInsets, _ pageSize: PageSize,
                       _ spacing: CGFloat, _ crossAlign: @escaping (CGFloat) -> CGFloat, _ fling: FlingBehavior?,
                       _ userScrollEnabled: Bool, _ reverse: Bool, _ key: ((Int) -> AnyHashable)?,
                       _ beyond: Int, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping (Int) -> Void) {
    let before = vertical ? padding.top : padding.left, after = vertical ? padding.bottom : padding.right
    let main: (CGFloat) -> CGFloat
    switch pageSize {
    case .fill: main = { max(0, $0 - before - after) }
    case .fixed(let s): main = { _ in s }
    }
    var config = LazyConfig(vertical: vertical, reverse: reverse, spacing: spacing, crossAlign: crossAlign)
    config.fixedMain = main
    #if os(Android) || os(Linux)
    if let custom = state.pageSizeProvider { config.fixedMain = custom }
    #endif
    let count = state.pageCount
    #if os(Android) || os(Linux)
    state.listState.beyondBoundsPages = beyond
    #endif
    var modifier = modifier
    #if os(Android) || os(Linux)
    // Compose's pagerSemantics.
    if userScrollEnabled {
        modifier = modifier.semantics(file: file, line: line, column: column &+ 40) { s in
            let back: () -> Bool = {
                if !state.canScrollBackward { return false }
                Task { @MainActor in await state.animateScrollToPage(state.currentPage - 1) }
                return true
            }
            let forward: () -> Bool = {
                if !state.canScrollForward { return false }
                Task { @MainActor in await state.animateScrollToPage(state.currentPage + 1) }
                return true
            }
            if vertical { s.pageUp(action: back); s.pageDown(action: forward) } else { s.pageLeft(action: back); s.pageRight(action: forward) }
        }
    }
    #endif
    lazyImpl(modifier, state.listState, config, padding, userScrollEnabled, fling ?? PagerSnapFlingBehavior(state: state),
             file, line, column) { scope in
        scope.items(count: count, key: key, contentType: { _ in "page" }, itemContent: content)
    }
}
#endif

#if canImport(UIKit) || os(Android) || os(Linux)
// MARK: - Snapping for lazy lists (Compose's SnapFlingBehavior + SnapLayoutInfoProvider)

/// Compose's SnapPosition: which point of an item lines up with which point of the viewport.
public enum SnapPosition: Equatable {
    case start, center, end
    func offset(viewport: CGFloat, item: CGFloat, before: CGFloat, after: CGFloat) -> CGFloat {
        switch self {
        case .start: return before
        case .center: return (viewport - before - after - item) / 2 + before
        case .end: return viewport - after - item
        }
    }
}

/// Compose's `SnapFlingBehavior` for a LazyList: projects where a decay fling would stop (UIScrollView
/// normal rate), picks the item whose snap point is nearest that projection (at least one item in the
/// fling direction when above the velocity threshold), and springs to it.
public struct LazyListSnapFlingBehavior: FlingBehavior {
    let state: LazyListState
    public var snapPosition: SnapPosition = .start
    public var decelerationRate: DecayFlingBehavior.DecelerationRate = .normal
    public var snapAnimationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessMediumLow)
    public var velocityThreshold: CGFloat = 400

    public init(state: LazyListState, snapPosition: SnapPosition = .start) { self.state = state; self.snapPosition = snapPosition }

    @MainActor
    public func performFling(_ scope: ScrollScope, initialVelocity v: CGFloat, clock: FrameClock?) async -> CGFloat {
        let info = state.layoutInfoState.untrackedValue
        guard !info.visibleItemsInfo.isEmpty else { return v }
        let viewport = info.orientation == .vertical ? info.viewportSize.height : info.viewportSize.width
        let pending = state.reverseLayout ? -state.pendingScroll : state.pendingScroll
        // Distance (scroll units) from each visible item's snap point to the viewport's snap point.
        let distances: [(index: Int, d: CGFloat)] = info.visibleItemsInfo.map { item in
            let target = snapPosition.offset(viewport: viewport, item: item.size, before: info.beforeContentPadding,
                                             after: info.afterContentPadding)
            return (item.index, item.offset - pending - target)
        }
        let stride = (info.visibleItemsInfo.map(\.size).reduce(0, +) / CGFloat(info.visibleItemsInfo.count)) + info.mainAxisItemSpacing
        let k = decelerationRate.friction
        let projected = abs(v) < velocityThreshold ? 0 : v / k
        // Nearest snap point to the projection; beyond the visible items, extrapolate by average stride.
        var best = distances.min { abs($0.d - projected) < abs($1.d - projected) }!.d
        if let last = distances.last, projected > last.d + stride / 2 {
            best = last.d + ((projected - last.d) / stride).rounded() * stride
        } else if let first = distances.first, projected < first.d - stride / 2 {
            best = first.d + ((projected - first.d) / stride).rounded() * stride
        }
        if abs(v) >= velocityThreshold {
            // At least one item in the fling direction.
            if v > 0 && best <= 0.5 { best = distances.first(where: { $0.d > 0.5 })?.d ?? best }
            if v < 0 && best >= -0.5 { best = distances.last(where: { $0.d < -0.5 })?.d ?? best }
        }
        var applied: CGFloat = 0
        _ = await animateScalar(from: 0, to: best, velocity: v, spec: snapAnimationSpec, clock: clock,
                                isCurrent: { !Task.isCancelled }) { x in applied += scope.scrollBy(x - applied) }
        if !Task.isCancelled, abs(best - applied) > 0.01 { applied += scope.scrollBy(best - applied) }
        return 0
    }
}

/// Compose's `rememberSnapFlingBehavior(lazyListState, snapPosition)`.
public func rememberSnapFlingBehavior(lazyListState: LazyListState, snapPosition: SnapPosition = .start) -> FlingBehavior {
    LazyListSnapFlingBehavior(state: lazyListState, snapPosition: snapPosition)
}
#endif
