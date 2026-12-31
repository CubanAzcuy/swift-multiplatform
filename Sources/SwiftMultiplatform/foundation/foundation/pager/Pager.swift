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

/// Compose's PagerState: page-level view over a LazyListState.
public final class PagerState {
    public let listState: LazyListState
    /// `HorizontalPager(bringIntoViewSpec:)`; nil: `PagerDefaults.bringIntoViewSpec`.
    var givenBringIntoViewSpec: BringIntoViewSpec?
    @MainActor
    func bringIntoViewSpec(at node: LayoutNode) -> BringIntoViewSpec {
        givenBringIntoViewSpec ?? DefaultPagerBringIntoViewSpec(self, LocalBringIntoViewSpec.value(in: node.compositionLocals), node.layoutDirection)
    }
    /// What a finger drags the pager with.
    public var interactionSource: InteractionSource { listState.interactionSource }
    package var pageCountProvider: () -> Int
    var lastSettled: Int
    /// Where a page rests in the viewport.
    var snapPosition: SnapPosition = SnapPositionStart()
    /// The page an animation or `updateTargetPage` heads for.
    private var programmaticTargetPage: Int?
    #if os(Android) || os(Linux)
    /// PageSize with its own calculateMainAxisPageSize (material3's carousel): page size from the viewport's.
    package var pageSizeProvider: ((CGFloat) -> CGFloat)?
    #endif

    /// `currentPageOffsetFraction` is applied at the first measure, which knows how long a page is.
    public convenience init(currentPage: Int = 0, currentPageOffsetFraction: CGFloat = 0, pageCount: @escaping () -> Int) {
        self.init(listState: LazyListState(firstVisibleItemIndex: currentPage), pageCount: pageCount)
        initialFraction = currentPageOffsetFraction
    }
    var initialFraction: CGFloat = 0

    package init(listState: LazyListState, pageCount: @escaping () -> Int) {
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
        return stride > 0 ? index + (listState.firstVisibleItemScrollOffset + snapOffset(listState.layoutInfo)) / stride : index
    }

    /// The snap position of a page from the start of the content, in points.
    func snapOffset(_ info: LazyListLayoutInfo) -> CGFloat {
        guard !(snapPosition is SnapPositionStart), let page = info.visibleItemsInfo.first?.size else { return 0 }
        return snapPosition.position(layoutSize: info.singleAxisViewportSize, itemSize: page, beforeContentPadding: info.beforeContentPadding,
                                     afterContentPadding: info.afterContentPadding, itemIndex: listState.index, itemCount: pageCount)
    }

    /// Position including scroll dispatched but not laid out yet (a release can arrive in the same
    /// frame as the last drag delta). Not observable: for flings and animations.
    var pagePositionNow: CGFloat {
        let info = listState.layoutInfoState.untrackedValue
        guard let first = info.visibleItemsInfo.first else { return CGFloat(listState.index) }
        let stride = first.size + info.mainAxisItemSpacing
        guard stride > 0 else { return CGFloat(listState.index) }
        return CGFloat(listState.index) + (listState.offset + listState.pendingScroll + snapOffset(info)) / stride
    }

    /// The page closest to the snap position (Compose's currentPage).
    public var currentPage: Int { min(max(0, nearestPage.value), max(0, pageCount - 1)) }
    /// Derived, so a reader hears of another page and not of every scrolled frame.
    private lazy var nearestPage = derivedStateOf { [unowned self] in Int(pagePosition.rounded()) }

    /// Signed distance of the current page from its snapped position, in pages (−0.5…0.5).
    public var currentPageOffsetFraction: CGFloat { pagePosition - CGFloat(currentPage) }

    /// The page the pager last came to rest on; changes only when scrolling stops.
    public var settledPage: Int {
        if !listState.isScrollInProgress { lastSettled = currentPage }
        return lastSettled
    }

    /// While scrolling, the page a release would settle on: the next one in the direction of travel once 56 points are behind;
    /// else currentPage.
    public var targetPage: Int {
        guard listState.isScrollInProgress else { return currentPage }
        if let programmaticTargetPage { return programmaticTargetPage }
        let stride = pageStride, page = listState.layoutInfo.visibleItemsInfo.first?.size ?? 0
        guard page > 0, abs(currentPageOffsetFraction) >= min(56, page / 2) / page else { return currentPage }
        let p = pagePosition, forward = listState.lastScrolledForward
        return clamp(Int((p - snapOffset(listState.layoutInfoState.untrackedValue) / stride).rounded(.down)) + (forward ? 1 : 0))
    }
    private func clamp(_ page: Int) -> Int { min(max(0, page), max(0, pageCount - 1)) }

    /// How far `page` is from where the pager is, in pages.
    public func getOffsetDistanceInPages(_ page: Int) -> CGFloat {
        precondition(page >= 0 && page <= pageCount, "page \(page) is not within the range 0 to \(pageCount)")
        return CGFloat(page - currentPage) - currentPageOffsetFraction
    }

    /// For a scroll of your own (`scroll { }`): goes to `page` at once, without ending the scroll.
    public func updateCurrentPage(_ page: Int, pageOffsetFraction: CGFloat = 0) {
        listState.jump(to: clamp(page), scrollOffset: offset(pageOffsetFraction))
    }
    /// For a scroll of your own: what `targetPage` says while it runs.
    public func updateTargetPage(_ page: Int) { programmaticTargetPage = clamp(page) }
    /// The page is there after the next layout (Compose's requestScrollToPage).
    public func requestScrollToPage(_ page: Int, pageOffsetFraction: CGFloat = 0) {
        listState.requestScrollToItem(clamp(page), scrollOffset: offset(pageOffsetFraction))
        lastSettled = clamp(page)
    }
    /// Compose's `scroll(scrollPriority) { }`.
    @MainActor
    public func scroll(_ scrollPriority: MutatePriority = .default, _ block: @escaping @MainActor (ScrollScope) async -> Void) async {
        lastSettled = isScrollInProgress ? lastSettled : currentPage
        await listState.scroll(scrollPriority, block)
        programmaticTargetPage = nil
    }
    private func offset(_ fraction: CGFloat) -> CGFloat { fraction * pageStride - snapOffset(listState.layoutInfoState.untrackedValue) }

    public var isScrollInProgress: Bool { listState.isScrollInProgress }
    public var canScrollForward: Bool { listState.canScrollForward }
    public var canScrollBackward: Bool { listState.canScrollBackward }
    public var lastScrolledForward: Bool { listState.lastScrolledForward }
    public var lastScrolledBackward: Bool { listState.lastScrolledBackward }

    /// Jumps to `page` (offset as a fraction of a page).
    public func scrollToPage(_ page: Int, pageOffsetFraction: CGFloat = 0) {
        let target = clamp(page)
        if pageStride == 0 { initialFraction = pageOffsetFraction }     // applied when a page has a size
        listState.scrollToItem(target, scrollOffset: offset(pageOffsetFraction))
        lastSettled = target
    }

    /// Animates to `page`: on Android and Linux with Compose's spring, elsewhere with a softer one (StiffnessMediumLow, no bounce).
    @MainActor
    public func animateScrollToPage(_ page: Int, pageOffsetFraction: CGFloat = 0,
                                    animationSpec: AnimationSpec = PagerState.defaultScrollSpec) async {
        await listState.awaitFirstLayout()
        if Task.isCancelled { return }
        let target = clamp(page)
        let stride = pageStride
        guard stride > 0 else { scrollToPage(target, pageOffsetFraction: pageOffsetFraction); return }
        guard let turn = listState.scrollMutex.take(.default) else { return }        // a finger has it
        listState.stopFling()
        programmaticTargetPage = target
        defer { listState.scrollMutex.end(turn); programmaticTargetPage = nil }
        // Far targets: jump nearer first.
        #if os(Android) || os(Linux)
        let shown = listState.layoutInfoState.untrackedValue.visibleItemsInfo
        if let first = shown.first?.index, let last = shown.last?.index, target > last || target < first, abs(target - first) >= 3 {
            let count = last - first + 1
            listState.jump(to: target > first ? max(target - count, first) : min(target + count, first))
            _ = await listState.clock?.awaitFrame()
        }
        #else
        if abs(CGFloat(target) - pagePosition) > 3 {
            listState.jump(to: target > currentPage ? target - 3 : target + 3)
            _ = await listState.clock?.awaitFrame()
        }
        #endif
        // A snap position may differ from page to page: the target's own counts, not that of the page now.
        let info = listState.layoutInfoState.untrackedValue
        var uneven: CGFloat = 0
        if !(snapPosition is SnapPositionStart), let size = info.visibleItemsInfo.first?.size {
            func snap(_ page: Int) -> CGFloat {
                snapPosition.position(layoutSize: info.singleAxisViewportSize, itemSize: size, beforeContentPadding: info.beforeContentPadding,
                                      afterContentPadding: info.afterContentPadding, itemIndex: page, itemCount: pageCount)
            }
            uneven = snap(listState.index) - snap(target)
        }
        let distance = (CGFloat(target) + pageOffsetFraction - pagePositionNow) * stride + uneven
        listState.setScrollInProgress(true)
        defer { listState.setScrollInProgress(false) }
        var applied: CGFloat = 0
        let token = listState.clock
        _ = await animateScalar(from: 0, to: distance, velocity: 0, spec: animationSpec, clock: token,
                                isCurrent: { !Task.isCancelled && !turn.isOver }) { [listState] v in
            listState.scrollBy(v - applied); applied = v
        }
        if turn.isOver { return }
        if !Task.isCancelled, applied != distance { listState.scrollBy(distance - applied) }
        lastSettled = target
    }

    #if os(Android) || os(Linux)
    public nonisolated static var defaultScrollSpec: AnimationSpec { .spring() }
    #else
    public nonisolated static var defaultScrollSpec: AnimationSpec { .spring(stiffness: Spring.StiffnessMediumLow) }
    #endif

    public func dispatchRawDelta(_ delta: CGFloat) -> CGFloat { listState.dispatchRawDelta(delta) }
}

/// Compose's DefaultPagerBringIntoViewSpec: what asks to be seen inside a page moves the pager by whole pages, and a pager between
/// two pages is settled on one.
struct DefaultPagerBringIntoViewSpec: BringIntoViewSpec {
    private weak var pagerState: PagerState?
    let defaultSpec: BringIntoViewSpec
    let layoutDirection: LayoutDirection
    init(_ state: PagerState, _ defaultSpec: BringIntoViewSpec, _ layoutDirection: LayoutDirection) {
        pagerState = state; self.defaultSpec = defaultSpec; self.layoutDirection = layoutDirection
    }
    var scrollAnimationSpec: AnimationSpec { defaultSpec.scrollAnimationSpec }

    func calculateScrollDistance(offset: CGFloat, size: CGFloat, containerSize: CGFloat) -> CGFloat {
        let proposed = defaultSpec.calculateScrollDistance(offset: offset, size: size, containerSize: containerSize)
        guard let state = pagerState else { return proposed }
        let outOfView = offset > 0 ? offset + size > containerSize : offset + size <= 1       // Int.VisibilityThreshold
        let info = state.listState.layoutInfoState.untrackedValue
        guard let page = info.visibleItemsInfo.first?.size else { return proposed }
        let stride = page + info.mainAxisItemSpacing
        let first = state.listState.offset + state.listState.pendingScroll
        let changesDirection = layoutDirection == .rtl && info.orientation == .horizontal
        let aware = changesDirection ? -first + stride : first
        if proposed != 0, outOfView {
            var corrected = -aware
            guard stride > 0 else { return proposed }
            while proposed > 0, corrected < proposed { corrected += stride }
            while proposed < 0, corrected > proposed { corrected -= stride }
            return corrected
        }
        if abs(first) < 1e-6 { return 0 }
        let reversed = -aware
        let forward = state.listState.lastScrolledForward
        let settling = forward != changesDirection ? reversed + stride : reversed
        return min(max(settling, -containerSize), containerSize)
    }
}

/// Compose's rememberPagerState.
public func rememberPagerState(initialPage: Int = 0, initialPageOffsetFraction: CGFloat = 0,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                               pageCount: @escaping () -> Int) -> PagerState {
    let list = rememberLazyListState(initialFirstVisibleItemIndex: initialPage, file: file, line: line, column: column)
    let state = remember(file: file, line: line, column: column &+ 1) {
        let s = PagerState(listState: list, pageCount: pageCount)
        s.initialFraction = initialPageOffsetFraction
        return s
    }
    state.pageCountProvider = pageCount
    return state
}

/// Compose's PagerDefaults.flingBehavior: a release settles on a page. Below the velocity threshold it
/// snaps to the nearest page; above it, to the next page in the direction of the fling (snap distance 1).
public struct PagerSnapFlingBehavior: FlingBehavior {
    let state: PagerState
    public var snapVelocityThreshold: CGFloat = 400          // dp/s, Compose's SnapVelocityThreshold
    public var snapAnimationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessMediumLow)
    public var pagerSnapDistance = PagerSnapDistance.atMost(1)
    /// How much of a page a slow drag has to cross to leave the one it came from.
    public var snapPositionalThreshold: CGFloat = 0.5

    #if os(Android) || os(Linux)
    /// How a throw slows down; it also says how many pages it reaches.
    package var decay = splineBasedDecay()
    #endif

    public init(state: PagerState) { self.state = state }

    @MainActor
    public func performFling(_ scope: ScrollScope, initialVelocity v: CGFloat, clock: FrameClock?) async -> CGFloat {
        let stride = state.pageStride
        guard stride > 0 else { return v }
        let p = state.pagePositionNow
        var target: CGFloat
        if abs(v) < snapVelocityThreshold {
            if snapPositionalThreshold == 0.5 { target = p.rounded() } else {
                let low = p.rounded(.down), crossed = p >= CGFloat(state.lastSettled) ? p - low : low + 1 - p
                target = (crossed > snapPositionalThreshold) == (p >= CGFloat(state.lastSettled)) ? low + 1 : low
            }
        } else {
            // Where the throw would end (UIScrollView's rate; Android's decay there), as far as the snap distance lets it.
            let low = (p + 1e-6).rounded(.down), high = (p - 1e-6).rounded(.up)
            let start = Int(v > 0 ? low : low + 1)
            #if os(Android) || os(Linux)
            let suggested = start + Int(CGFloat(decay.calculateTargetValue(initialValue: 0, initialVelocity: Float(v))) / stride)
            #else
            let suggested = Int((p + v / 2 / stride).rounded())
            #endif
            let page = stride - state.listState.layoutInfoState.untrackedValue.mainAxisItemSpacing
            let to = CGFloat(pagerSnapDistance.calculateTargetPage(start, suggested, v, page, stride - page))
            target = v > 0 ? max(to, low + 1) : min(to, high - 1)
            #if os(Android) || os(Linux)
            // More than a page to go: the throw slows down by itself first and springs over the last page only (Compose's SnapFlingBehavior).
            let approach = max(0, (abs(to - CGFloat(start)) - 1) * stride)
            if approach > 0 {
                target = min(max(0, target), CGFloat(max(0, state.pageCount - 1)))
                let snap = snapFlingBehavior(snapLayoutInfoProvider: PagerThrow(state: state, target: target, approach: approach),
                                             decayAnimationSpec: decay, snapAnimationSpec: snapAnimationSpec)
                let left = await snap.performFling(scope, initialVelocity: v, clock: clock)
                if !Task.isCancelled { state.lastSettled = Int(state.pagePositionNow.rounded()) }
                return left
            }
            #endif
        }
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

#if os(Android) || os(Linux)
/// A throw over several pages: it coasts to the last page before its target.
private struct PagerThrow: SnapLayoutInfoProvider {
    let state: PagerState, target: CGFloat, approach: CGFloat
    func calculateApproachOffset(velocity: CGFloat, decayOffset: CGFloat) -> CGFloat { velocity < 0 ? -approach : approach }
    func calculateSnapOffset(velocity: CGFloat) -> CGFloat { (target - state.pagePositionNow) * state.pageStride }
}
#endif

/// How many pages a throw may pass (Compose's PagerSnapDistance).
public struct PagerSnapDistance {
    public let calculateTargetPage: (_ startPage: Int, _ suggestedTargetPage: Int, _ velocity: CGFloat, _ pageSize: CGFloat, _ pageSpacing: CGFloat) -> Int
    public init(calculateTargetPage: @escaping (Int, Int, CGFloat, CGFloat, CGFloat) -> Int) { self.calculateTargetPage = calculateTargetPage }
    public static func atMost(_ pages: Int) -> PagerSnapDistance {
        precondition(pages >= 0, "pages should be greater than or equal to 0. You have used \(pages).")
        return PagerSnapDistance { start, suggested, _, _, _ in min(max(suggested, start - pages), start + pages) }
    }
}

/// Compose's PagerDefaults.
public enum PagerDefaults {
    /// How a pager moves for what asks to be seen inside it.
    @MainActor public static func bringIntoViewSpec(state: PagerState) -> BringIntoViewSpec {
        DefaultPagerBringIntoViewSpec(state, LocalBringIntoViewSpec.current, LocalLayoutDirection.current)
    }
    @MainActor public static func flingBehavior(state: PagerState, pagerSnapDistance: PagerSnapDistance = .atMost(1),
                                                snapAnimationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessMediumLow),
                                                snapPositionalThreshold: CGFloat = 0.5) -> FlingBehavior {
        precondition((0...1).contains(snapPositionalThreshold), "snapPositionalThreshold should be a number between 0 and 1")
        var f = PagerSnapFlingBehavior(state: state)
        f.pagerSnapDistance = pagerSnapDistance; f.snapAnimationSpec = snapAnimationSpec; f.snapPositionalThreshold = snapPositionalThreshold
        return f
    }
}

public func HorizontalPager(state: PagerState, _ modifier: Modifier = .empty, contentPadding: EdgeInsets = EdgeInsets(),
                            pageSize: PageSize = .fill, beyondViewportPageCount: Int = 0, pageSpacing: CGFloat = 0,
                            verticalAlignment: VAlign = .center, flingBehavior: FlingBehavior? = nil,
                            userScrollEnabled: Bool = true, reverseLayout: Bool = false,
                            overscrollEffect: OverscrollEffect? = FactoryOverscrollEffect.shared, key: ((Int) -> AnyHashable)? = nil,
                            snapPosition: SnapPosition = SnapPositionStart(),
                            pageNestedScrollConnection: NestedScrollConnection? = nil,
                            bringIntoViewSpec: BringIntoViewSpec? = nil,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                            pageContent: @escaping (Int) -> Void) {
    state.snapPosition = snapPosition
    state.givenBringIntoViewSpec = bringIntoViewSpec
    attachNestedScroll(state, pageNestedScrollConnection)
    pagerImpl(state, modifier, vertical: false, contentPadding, pageSize, pageSpacing, verticalAlignment.offset,
              flingBehavior, userScrollEnabled, reverseLayout, key, beyondViewportPageCount, file, line, column, overscrollEffect, pageContent)
}

public func VerticalPager(state: PagerState, _ modifier: Modifier = .empty, contentPadding: EdgeInsets = EdgeInsets(),
                          pageSize: PageSize = .fill, beyondViewportPageCount: Int = 0, pageSpacing: CGFloat = 0,
                          horizontalAlignment: HAlign = .center, flingBehavior: FlingBehavior? = nil,
                          userScrollEnabled: Bool = true, reverseLayout: Bool = false,
                          overscrollEffect: OverscrollEffect? = FactoryOverscrollEffect.shared, key: ((Int) -> AnyHashable)? = nil,
                            snapPosition: SnapPosition = SnapPositionStart(),
                          pageNestedScrollConnection: NestedScrollConnection? = nil,
                          bringIntoViewSpec: BringIntoViewSpec? = nil,
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                          pageContent: @escaping (Int) -> Void) {
    state.snapPosition = snapPosition
    state.givenBringIntoViewSpec = bringIntoViewSpec
    attachNestedScroll(state, pageNestedScrollConnection)
    pagerImpl(state, modifier, vertical: true, contentPadding, pageSize, pageSpacing, horizontalAlignment.offset,
              flingBehavior, userScrollEnabled, reverseLayout, key, beyondViewportPageCount, file, line, column, overscrollEffect, pageContent)
}

/// The connection sits between the pages and the pager's own scrolling. Apple's platforms have none of their own: there what a
/// scrollable inside leaves goes on to the pager and past it, as on UIKit.
private func attachNestedScroll(_ state: PagerState, _ connection: NestedScrollConnection?) {
    #if os(Android) || os(Linux)
    if let connection { state.listState.innerConnection = connection }
    else if !(state.listState.innerConnection is DefaultPagerNestedScrollConnection) {
        state.listState.innerConnection = DefaultPagerNestedScrollConnection(state)
    }
    #else
    state.listState.innerConnection = connection
    #endif
}

#if os(Android) || os(Linux)
/// Compose's DefaultPagerNestedScrollConnection: a pager between two pages is finished first by a drag on what is inside it, and
/// what is left of a fling inside stops at the pager.
final class DefaultPagerNestedScrollConnection: NestedScrollConnection {
    private weak var state: PagerState?
    init(_ state: PagerState) { self.state = state }
    private func main(_ p: CGPoint, _ vertical: Bool) -> CGFloat { vertical ? p.y : p.x }

    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard source == .userInput, let state else { return .zero }
        let info = state.listState.layoutInfoState.untrackedValue
        let vertical = info.orientation == .vertical, mirrored = state.listState.isMirrored
        guard let size = info.visibleItemsInfo.first?.size else { return .zero }
        let position = state.pagePositionNow, fraction = position - position.rounded()
        let delta = main(available, vertical)
        guard abs(fraction) > 1e-6, delta != 0 else { return .zero }
        // In the finger's direction.
        let shown = mirrored ? -fraction : fraction
        let offset = shown * size, next = offset + (size + info.mainAxisItemSpacing) * (shown > 0 ? -1 : 1)
        let coerced = min(max(delta, min(offset, next)), max(offset, next))
        let consumed = -state.listState.onScreen.dispatchRawDelta(-coerced)
        return vertical ? CGPoint(x: available.x, y: consumed) : CGPoint(x: consumed, y: available.y)
    }
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard let state, source != .userInput else { return .zero }
        return state.listState.layoutInfoState.untrackedValue.orientation == .vertical ? CGPoint(x: 0, y: available.y)
                                                                                    : CGPoint(x: available.x, y: 0)
    }
    @MainActor func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity {
        guard let state else { return .Zero }
        return state.listState.layoutInfoState.untrackedValue.orientation == .vertical ? Velocity(0, available.y) : Velocity(available.x, 0)
    }
}
#endif

private func pagerImpl(_ state: PagerState, _ modifier: Modifier, vertical: Bool, _ padding: EdgeInsets, _ pageSize: PageSize,
                       _ spacing: CGFloat, _ crossAlign: @escaping (CGFloat) -> CGFloat, _ fling: FlingBehavior?,
                       _ userScrollEnabled: Bool, _ reverse: Bool, _ key: ((Int) -> AnyHashable)?,
                       _ beyond: Int, _ file: StaticString, _ line: UInt, _ column: UInt, _ overscroll: OverscrollEffect?, _ content: @escaping (Int) -> Void) {
    let before = vertical ? padding.top : padding.left, after = vertical ? padding.bottom : padding.right
    let main: (CGFloat) -> CGFloat = { max(0, pageSize.calculateMainAxisPageSize(max(0, $0 - before - after), spacing)) }
    var config = LazyConfig(vertical: vertical, reverse: reverse, spacing: spacing, crossAlign: crossAlign, arrangement: .spacedBy(spacing))
    config.fixedMain = main
    #if os(Android) || os(Linux)
    if let custom = state.pageSizeProvider { config.fixedMain = custom }
    #endif
    let count = state.pageCount
    state.listState.beyondBoundsPages = beyond
    state.listState.pager = state
    state.listState.anchorItem = { [weak state] in state.map { Int($0.pagePositionNow.rounded()) } ?? 0 }
    // Not observed: it changes with every scrolled frame.
    if state.initialFraction != 0 || Snapshot.withoutReadObservation({ state.pageStride }) == 0 {
        // A fraction of a page asked for before a page had a size.
        state.listState.beforeMeasure = { [weak state] viewport in
            guard let state else { return }
            let page = main(viewport)
            // The page starts at its snap position, not at the edge.
            let snap = state.snapPosition is SnapPositionStart ? 0
                : state.snapPosition.position(layoutSize: viewport, itemSize: page, beforeContentPadding: before, afterContentPadding: after,
                                              itemIndex: state.listState.index, itemCount: state.pageCount)
            if state.initialFraction != 0 || snap != 0 { state.listState.offset = state.initialFraction * (page + spacing) - snap }
            state.initialFraction = 0
            state.listState.beforeMeasure = nil
        }
    }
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
             file, line, column, overscrollEffect: overscroll) { scope in
        scope.items(count: count, key: key, contentType: { _ in "page" }, itemContent: content)
    }
}
#endif
