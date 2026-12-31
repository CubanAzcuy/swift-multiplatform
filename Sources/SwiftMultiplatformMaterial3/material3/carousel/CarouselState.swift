/*
 * Copyright 2024 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. It also does the snapping and page maths Compose leaves to its pager (snap positions per page).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// The state of a carousel: which item is at the focal position, and scrolling to another.
public final class CarouselState: Scrollable, RestorableValue {
    let pagerState: PagerState
    var itemCount: () -> Int
    /// The last count seen, so that a new one invalidates.
    private let countState = mutableStateOf(0)
    /// The carousel's page size and keylines, once one is composed.
    var pageSize: CarouselPageSize?
    /// An item (and fraction of it) to move to at the next measure, when the keylines are known.
    private var pending: (item: Int, fraction: CGFloat)?
    /// Changes with what `currentItem` is made from besides the scroll position.
    private let geometry = mutableStateOf(0)
    private lazy var current = derivedStateOf { [unowned self] in
        _ = geometry.value
        let index = listState.firstVisibleItemIndex, scrolled = scroll
        return pending?.item ?? (stride > 0 ? page(at: scrolled) : index)
    }

    public init(currentItem: Int = 0, currentItemOffsetFraction: CGFloat = 0, itemCount: @escaping () -> Int) {
        precondition(currentItemOffsetFraction >= -0.5 && currentItemOffsetFraction <= 0.5)
        self.itemCount = itemCount
        pagerState = PagerState(listState: LazyListState(firstVisibleItemIndex: currentItem), pageCount: itemCount)
        pending = (currentItem, currentItemOffsetFraction)
        pagerState.pageCountProvider = { [unowned self] in self.count }
        countState.value = itemCount()
    }

    private var listState: LazyListState { pagerState.listState }
    private var count: Int { _ = countState.value; return itemCount() }
    func update(itemCount: @escaping () -> Int) {
        self.itemCount = itemCount
        let new = itemCount()
        if countState.untrackedValue != new { countState.value = new }
    }
    var strategy: Strategy { pageSize?.strategy ?? .empty }

    // MARK: Positions, in the pager's whole pixels

    private var stride: CGFloat { pageSize.map { $0.pagePx + $0.spacingPx } ?? 0 }
    private var scroll: CGFloat { CGFloat(listState.firstVisibleItemIndex) * stride + listState.firstVisibleItemScrollOffset }
    /// With the scroll not laid out yet; not observed.
    private var scrollNow: CGFloat {
        CGFloat(listState.index) * stride + listState.offset + listState.pendingScroll
    }
    private func maxScroll() -> CGFloat {
        guard let pageSize, count > 0 else { return 0 }
        return max(0, CGFloat(count) * pageSize.pagePx + CGFloat(count - 1) * pageSize.spacingPx - pageSize.viewport)
    }
    private func snapOffset(_ page: Int) -> CGFloat { getSnapPositionOffset(strategy, page, count) }
    /// The scroll position that snaps `page`.
    private func position(_ page: Int) -> CGFloat { min(max(0, CGFloat(page) * stride - snapOffset(page)), maxScroll()) }

    /// The page closest to its snap position.
    private func page(at scroll: CGFloat) -> Int {
        let n = count
        guard stride > 0, n > 0 else { return 0 }
        let base = min(max(0, Int(scroll / stride)), n - 1)
        let reach = Int(((pageSize?.viewport ?? 0) / stride).rounded(.up)) + 2
        var best = base, distance = CGFloat.greatestFiniteMagnitude
        for p in max(0, base - 2)...min(n - 1, base + reach) {
            let d = abs(CGFloat(p) * stride - snapOffset(p) - scroll)
            if d < distance { best = p; distance = d }
        }
        return best
    }

    private var currentPageOffsetFraction: CGFloat {
        if let pending { return pending.fraction }
        guard stride > 0 else { return 0 }
        let p = page(at: scroll)
        return (scroll + snapOffset(p) - CGFloat(p) * stride) / stride
    }

    /// The scroll position in the keylines' unrounded sizes (Compose's calculateCurrentScrollOffset).
    var scrollOffset: CGFloat {
        let strategy = self.strategy
        guard stride > 0 else { return 0 }
        // In whole pixels, as the pages are placed: the translation worked out from this has to round with them,
        // or the items tremble by a pixel while they move.
        let scroll = PixelGrid.round(self.scroll), p = page(at: scroll), snap = snapOffset(p)
        return (scroll + snap) / stride * (strategy.itemMainAxisSize + strategy.itemSpacing) - snap
    }

    /// Applies new keylines and any waiting jump, ahead of the measure that uses them.
    func beforeMeasure(_ viewport: CGFloat) {
        guard let pageSize else { return }
        // Item and fraction from the one position, scroll that waits included.
        var keep: (item: Int, fraction: CGFloat)?
        if pending == nil && stride > 0 {
            let now = scrollNow, p = page(at: now)
            keep = (p, (now + snapOffset(p) - CGFloat(p) * stride) / stride)
        }
        let changed = pageSize.update(viewport, itemCount: count)
        if let target = pending ?? (changed ? keep : nil), strategy.isValid, count > 0 {
            let item = min(max(0, target.item), count - 1)
            listState.index = item
            listState.offset = target.fraction * stride - snapOffset(item)
            listState.anchorKey = nil
            listState.pendingScroll = 0
            pending = nil
        }
        if changed { geometry.value = geometry.untrackedValue + 1 }
    }

    // MARK: Public

    /// The item at the focal position; observable.
    public var currentItem: Int { current.value }
    public var isScrollInProgress: Bool { listState.isScrollInProgress }

    /// Jumps to `item`.
    public func scrollToItem(_ item: Int) {
        // Its turn ends an animated scroll still running.
        guard let turn = listState.scrollMutex.take(.default) else { return }
        defer { listState.scrollMutex.end(turn) }
        listState.stopFling()
        pending = (min(max(0, item), max(0, count - 1)), 0)
        geometry.value = geometry.untrackedValue + 1
        listState.anchorKey = nil
        listState.node?.requestLayout()
    }

    /// Scrolls to `item` with an animation.
    @MainActor
    public func animateScrollToItem(_ item: Int, animationSpec: AnimationSpec = .spring()) async {
        if (item == currentItem && currentPageOffsetFraction == 0) || count == 0 { return }
        let target = min(max(0, item), count - 1)
        guard stride > 0, strategy.isValid else { scrollToItem(target); return }
        guard let turn = listState.scrollMutex.take(.default) else { return }        // a finger has it
        listState.stopFling()
        let scope = RawScrollScope(listState)
        listState.setScrollInProgress(true)
        defer { listState.setScrollInProgress(false); listState.scrollMutex.end(turn) }
        let first = listState.index, visible = max(1, listState.layoutInfoState.untrackedValue.visibleItemsInfo.count)
        // Far targets: jump close first (Compose animates over a few pages only).
        if abs(target - first) >= 3, target < first || target >= first + visible {
            let near = target > first ? max(target - visible, first) : min(target + visible, first)
            _ = scope.scrollBy(position(near) - scrollNow)
            _ = await listState.clock?.awaitFrame()
        }
        let distance = position(target) - scrollNow
        var applied: CGFloat = 0
        _ = await animateScalar(from: 0, to: distance, velocity: 0, spec: animationSpec, clock: listState.clock,
                                isCurrent: { !Task.isCancelled && !turn.isOver }) { x in applied += scope.scrollBy(x - applied) }
        if !Task.isCancelled, !turn.isOver, abs(distance - applied) > 0.01 { _ = scope.scrollBy(distance - applied) }
    }

    /// Compose's PagerSnapFlingBehavior over the keyline snap positions.
    @MainActor
    func performSnapFling(_ scope: ScrollScope, _ v: CGFloat, _ clock: FrameClock?, maxOne: Bool,
                          decay: DecayAnimationSpec?, snap: AnimationSpec) async -> CGFloat {
        let n = count
        guard stride > 0, n > 0, strategy.isValid else { return v }
        let now = scrollNow
        var target = page(at: now)
        if abs(v) >= 400 {          // dp/s, Compose's SnapVelocityThreshold
            let next = v > 0 ? (0..<n).first { position($0) > now + 0.5 } : (0..<n).last { position($0) < now - 0.5 }
            guard let next else { return v }
            target = next
            if !maxOne, let decay {
                let projected = now + CGFloat(decay.calculateTargetValue(initialValue: 0, initialVelocity: Float(v)))
                let far = page(at: min(max(0, projected), maxScroll()))
                target = v > 0 ? max(next, far) : min(next, far)
            }
        }
        let distance = position(target) - now
        var applied: CGFloat = 0, velocity = v
        // Far away: follow the decay until one page is left, then spring in.
        if let decay, let clock, abs(distance) > stride * 1.5, distance * v > 0 {
            var start: Int64?
            let spec = decay.floatDecaySpec
            while !Task.isCancelled, abs(distance - applied) > stride {
                let frame = await clock.awaitFrame()
                if start == nil { start = frame }
                let t = frame - start!
                let x = CGFloat(spec.getValueFromNanos(t, initialValue: 0, initialVelocity: Float(v)))
                velocity = CGFloat(spec.getVelocityFromNanos(t, initialValue: 0, initialVelocity: Float(v)))
                let step = abs(x) > abs(distance) ? distance - applied : x - applied
                let used = scope.scrollBy(step)
                applied += used
                if abs(used - step) > 0.5 || abs(velocity) < 400 { break }
            }
        }
        if Task.isCancelled { return 0 }
        _ = await animateScalar(from: applied, to: distance, velocity: velocity, spec: snap, clock: clock,
                                isCurrent: { !Task.isCancelled }) { x in applied += scope.scrollBy(x - applied) }
        if !Task.isCancelled, abs(distance - applied) > 0.01 { _ = scope.scrollBy(distance - applied) }
        return 0
    }

    // MARK: ScrollableState

    public func scrollBy(_ delta: CGFloat) { listState.scrollBy(delta) }
    public func dispatchRawDelta(_ delta: CGFloat) -> CGFloat { listState.dispatchRawDelta(delta) }
    public func fling(velocity: CGFloat) { listState.fling(velocity: velocity) }
    public func stopFling() { listState.stopFling() }
    public var canScrollForward: Bool { listState.canScrollForward }
    public var canScrollBackward: Bool { listState.canScrollBackward }
    public func setScrollInProgress(_ active: Bool) { listState.setScrollInProgress(active) }

    // MARK: Saved state (Compose's Saver)

    public var savedValue: Any { [pending?.item ?? currentItem, Double(currentPageOffsetFraction)] as [Any] }
    public func restore(from saved: Any) {
        guard let a = saved as? [Any], a.count == 2, let item = a[0] as? Int, let fraction = a[1] as? Double else { return }
        listState.index = item
        pending = (item, CGFloat(fraction))
    }
}

/// Creates and remembers the state of a carousel.
public func rememberCarouselState(initialItem: Int = 0, file: StaticString = #fileID, line: UInt = #line,
                                  column: UInt = #column, itemCount: @escaping () -> Int) -> CarouselState {
    let state = rememberSaveable(file: file, line: line, column: column) { CarouselState(currentItem: initialItem, itemCount: itemCount) }
    state.update(itemCount: itemCount)
    return state
}
#endif
