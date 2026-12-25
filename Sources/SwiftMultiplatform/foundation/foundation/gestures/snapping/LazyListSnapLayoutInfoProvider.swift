/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. On Apple's systems a list's own snapping is LazyListSnapFlingBehavior, with UIScrollView's throw; what is scrolled but not laid out yet is counted.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Snaps the items of a lazy list or grid: a throw coasts to one item before the place it would end at, then stops at the next one.
/// Compose's `SnapLayoutInfoProvider(lazyListState, snapPosition)`.
public func snapLayoutInfoProvider(_ lazyListState: LazyListState, snapPosition: SnapPosition = .center) -> SnapLayoutInfoProvider {
    LazyListSnapLayoutInfoProvider(state: lazyListState, snapPosition: snapPosition)
}

struct LazyListSnapLayoutInfoProvider: SnapLayoutInfoProvider {
    let state: LazyListState, snapPosition: SnapPosition
    private var layoutInfo: LazyListLayoutInfo { state.layoutInfoState.untrackedValue }

    func calculateApproachOffset(velocity: CGFloat, decayOffset: CGFloat) -> CGFloat {
        let items = layoutInfo.visibleItemsInfo
        let average = items.isEmpty ? 0 : items.reduce(0) { $0 + $1.size } / CGFloat(items.count)
        return max(0, abs(decayOffset) - average) * (decayOffset < 0 ? -1 : 1)
    }

    func calculateSnapOffset(velocity: CGFloat) -> CGFloat {
        let info = layoutInfo
        var lower = -CGFloat.infinity, upper = CGFloat.infinity
        for item in info.visibleItemsInfo where !item.isPinned {
            let d = calculateDistanceToDesiredSnapPosition(
                mainAxisViewPortSize: info.singleAxisViewportSize, beforeContentPadding: info.beforeContentPadding,
                afterContentPadding: info.afterContentPadding, itemSize: item.size, itemOffset: item.offset - state.pendingScroll,
                itemIndex: item.index, snapPosition: snapPosition, itemCount: info.totalItemsCount)
            if d <= 0, d > lower { lower = d }
            if d >= 0, d < upper { upper = d }
        }
        return calculateFinalOffset(calculateFinalSnappingItem(velocity), lowerBound: lower, upperBound: upper)
    }
}

enum FinalSnappingItem { case closestItem, nextItem, previousItem }
func calculateFinalSnappingItem(_ velocity: CGFloat) -> FinalSnappingItem {
    abs(velocity) < MinFlingVelocityDp ? .closestItem : velocity > 0 ? .nextItem : .previousItem
}

/// Compose's `SnapFlingBehavior` for a LazyList: projects where a decay fling would stop (UIScrollView
/// normal rate), picks the item whose snap point is nearest that projection (at least one item in the
/// fling direction when above the velocity threshold), and springs to it.
public struct LazyListSnapFlingBehavior: FlingBehavior {
    let state: LazyListState
    public var snapPosition: SnapPosition
    public var decelerationRate: DecayFlingBehavior.DecelerationRate = .normal
    public var snapAnimationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessMediumLow)
    public var velocityThreshold: CGFloat = 400

    public init(state: LazyListState, snapPosition: SnapPosition = .center) { self.state = state; self.snapPosition = snapPosition }

    @MainActor
    public func performFling(_ scope: ScrollScope, initialVelocity v: CGFloat, clock: FrameClock?) async -> CGFloat {
        let info = state.layoutInfoState.untrackedValue
        guard !info.visibleItemsInfo.isEmpty else { return v }
        let viewport = info.orientation == .vertical ? info.viewportSize.height : info.viewportSize.width
        let pending = state.pendingScroll
        // Distance (scroll units) from each visible item's snap point to the viewport's snap point.
        let distances: [(index: Int, d: CGFloat)] = info.visibleItemsInfo.filter { !$0.isPinned }.map { item in
            (item.index, calculateDistanceToDesiredSnapPosition(
                mainAxisViewPortSize: viewport, beforeContentPadding: info.beforeContentPadding, afterContentPadding: info.afterContentPadding,
                itemSize: item.size, itemOffset: item.offset - pending, itemIndex: item.index, snapPosition: snapPosition, itemCount: info.totalItemsCount))
        }
        guard !distances.isEmpty else { return v }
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

/// Compose's `rememberSnapFlingBehavior(lazyListState, snapPosition)`, for grids too.
public func rememberSnapFlingBehavior(lazyListState: LazyListState, snapPosition: SnapPosition = .center) -> FlingBehavior {
    #if os(Android) || os(Linux)
    return rememberSnapFlingBehavior(snapLayoutInfoProvider(lazyListState, snapPosition: snapPosition))
    #else
    return LazyListSnapFlingBehavior(state: lazyListState, snapPosition: snapPosition)
    #endif
}
public func rememberSnapFlingBehavior(lazyGridState: LazyGridState, snapPosition: SnapPosition = .center) -> FlingBehavior {
    rememberSnapFlingBehavior(lazyListState: lazyGridState, snapPosition: snapPosition)
}
#endif
