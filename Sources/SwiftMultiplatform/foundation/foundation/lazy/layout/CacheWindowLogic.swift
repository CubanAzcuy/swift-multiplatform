/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Only the window with lanes (Google's default); sizes are in points; the scope is given to each call.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

let InvalidIndex = -1

/// Prepares the items of a cache window ahead of the scroll, lane by lane, and says which ones behind it to keep.
final class CacheWindowLogic {
    let cacheWindow: LazyLayoutCacheWindow
    private let laneCount: () -> Int

    private struct CachedItem { var key: AnyHashable?, mainAxisSize: CGFloat }

    private var prefetchWindowHandles: [Int: [PrefetchHandle]] = [:]
    /// The sizes that are known: of what shows, what was prepared and what is kept.
    private var windowCache: [Int: CachedItem] = [:]
    private var previousPassDelta: CGFloat = 0
    private var previousPassItemCount: Int?
    private var hasUpdatedVisibleItemsOnce = false
    private var shouldRefillWindow = false
    private var itemsCount = 0

    private(set) var startIndex: [Int], endIndex: [Int]
    private var startSpace: [CGFloat], endSpace: [CGFloat]
    private var firstVisible: [Int], lastVisible: [Int]
    private var extraStart: [CGFloat], extraEnd: [CGFloat]
    private var lanes: Int { startIndex.count }

    init(_ cacheWindow: LazyLayoutCacheWindow, laneCount: @escaping () -> Int = { 1 }) {
        self.cacheWindow = cacheWindow; self.laneCount = laneCount
        let n = max(1, laneCount())
        startIndex = Array(repeating: .max, count: n); endIndex = Array(repeating: .min, count: n)
        startSpace = Array(repeating: 0, count: n); endSpace = startSpace
        firstVisible = Array(repeating: 0, count: n); lastVisible = firstVisible
        extraStart = startSpace; extraEnd = startSpace
    }

    private func handleLaneResize() {
        if lanes != max(1, laneCount()) { resetStrategy(); shouldRefillWindow = true }
    }

    // MARK: Called by the list

    /// `delta`: negative when it scrolls forward.
    func onScroll(_ scope: CacheWindowScope, _ delta: CGFloat) {
        handleLaneResize()
        if scope.hasVisibleItems {
            let viewport = scope.mainAxisViewportSize
            itemsCount = scope.totalItemsCount
            onKeepAround(scope, cacheWindow.calculateBehindWindow(viewport), delta)
            onPrefetchForward(scope, cacheWindow.calculateAheadWindow(viewport), delta, forward: delta <= 0)
        }
        previousPassDelta = delta
    }

    func onVisibleItemsUpdated(_ scope: CacheWindowScope) {
        handleLaneResize()
        if !hasUpdatedVisibleItemsOnce {
            if cacheWindow.isNonScrollCachingEnabled, cacheWindow.calculateAheadWindow(scope.mainAxisViewportSize) != 0 { shouldRefillWindow = true }
            hasUpdatedVisibleItemsOnce = true
        }
        if let previous = previousPassItemCount, previous != scope.totalItemsCount {
            shouldRefillWindow = true
            onDatasetChanged(scope)
        }
        itemsCount = scope.totalItemsCount
        if scope.hasVisibleItems {
            for i in 0..<scope.visibleItemsCount {
                let index = scope.getVisibleItemIndex(i)
                if index == InvalidIndex { continue }
                let key = scope.getVisibleItemKey(i), size = scope.getVisibleItemSize(i), lane = scope.getVisibleItemLane(i)
                if let known = windowCache[index], known.mainAxisSize != size || (known.key != nil && known.key != key) { shouldRefillWindow = true }
                windowCache[index] = CachedItem(key: key, mainAxisSize: size)
                startIndex[lane] = min(startIndex[lane], index)
                endIndex[lane] = max(endIndex[lane], index)
                prefetchWindowHandles.removeValue(forKey: index)?.forEach { $0.cancel() }      // it shows: nothing left to do
            }
            if shouldRefillWindow {
                let ahead = cacheWindow.calculateAheadWindow(scope.mainAxisViewportSize), forward = previousPassDelta <= 0
                if cacheWindow.isNonScrollCachingEnabled {
                    onPrefetchForward(scope, ahead, 0, forward: forward)
                } else {
                    resetAheadWindowBounds(scope, ahead, forward)
                }
                shouldRefillWindow = false
            }
        } else {
            resetStrategy()
        }
        previousPassItemCount = scope.totalItemsCount
    }

    /// The items (lines) to keep composed on both sides of what shows; nil while nothing is known.
    var hasValidBounds: Bool {
        handleLaneResize()
        return !startIndex.contains(.max) && !endIndex.contains(.min)
    }

    func resetStrategy() {
        let n = max(1, laneCount())
        startIndex = Array(repeating: .max, count: n); endIndex = Array(repeating: .min, count: n)
        startSpace = Array(repeating: 0, count: n); endSpace = startSpace
        if firstVisible.count != n {
            firstVisible = Array(repeating: 0, count: n); lastVisible = firstVisible
            extraStart = startSpace; extraEnd = startSpace
        }
        shouldRefillWindow = false
        windowCache.removeAll()
        let handles = prefetchWindowHandles
        prefetchWindowHandles.removeAll()
        for h in handles.values.joined() { h.cancel() }
    }

    // MARK: The window

    private func onDatasetChanged(_ scope: CacheWindowScope) {
        guard scope.hasVisibleItems else { return }
        let last = scope.getLastItemIndex()
        for lane in 0..<lanes {
            startIndex[lane] = max(startIndex[lane], 0)
            if last != InvalidIndex { endIndex[lane] = min(endIndex[lane], last) }
        }
        if previousPassDelta <= 0 {
            removeOutOfBoundsItems(scope.lastVisibleItemIndex + 1, max(itemsCount, scope.totalItemsCount) - 1)
        } else {
            removeOutOfBoundsItems(0, scope.firstVisibleItemIndex - 1)
        }
    }

    private func readEnd(_ scope: CacheWindowScope) {
        scope.updatePerLaneLastVisibleItemIndexes(&lastVisible)
        scope.updatePerLaneMainAxisExtraEndSpace(&extraEnd)
    }
    private func readStart(_ scope: CacheWindowScope) {
        scope.updatePerLaneFirstVisibleItemIndex(&firstVisible)
        scope.updatePerLaneMainAxisExtraStartSpace(&extraStart)
    }

    private func resetAheadWindowBounds(_ scope: CacheWindowScope, _ window: CGFloat, _ forward: Bool) {
        if forward {
            readEnd(scope)
            for lane in 0..<lanes { endIndex[lane] = lastVisible[lane]; endSpace[lane] = window - extraEnd[lane] }
            removeOutOfBoundsItems(endIndex.max()! + 1, itemsCount - 1)
        } else {
            readStart(scope)
            for lane in 0..<lanes { startIndex[lane] = firstVisible[lane]; startSpace[lane] = window - extraStart[lane] }
            removeOutOfBoundsItems(0, startIndex.min()! - 1)
        }
    }

    private func onPrefetchForward(_ scope: CacheWindowScope, _ window: CGFloat, _ delta: CGFloat, forward: Bool) {
        let restart = sign(delta) != sign(previousPassDelta) || shouldRefillWindow
        if forward {
            readEnd(scope)
            for lane in 0..<lanes {
                let remaining = window - extraEnd[lane]
                if restart { endIndex[lane] = lastVisible[lane]; endSpace[lane] = remaining }
                else { endSpace[lane] = min(endSpace[lane] + abs(delta), remaining) }
            }
            while let lane = widest(endSpace) {
                let final = scope.lastItemIndexInLine(endIndex[lane])
                if final == InvalidIndex || final >= itemsCount - 1 { endSpace[lane] = 0; continue }
                let next = scope.getNextEndItemIndexInLane(lane, endIndex[lane]), finalOfNext = scope.lastItemIndexInLine(next)
                if finalOfNext == InvalidIndex || finalOfNext >= itemsCount { endSpace[lane] = 0; continue }      // no more in this lane
                let isUrgent = delta != 0 && abs(delta) >= extraEnd[lane] && next == scope.getNextEndItemIndexInLane(lane, lastVisible[lane])
                guard let size = getItemSizeOrPrefetch(scope, lane, isUrgent, next) else { break }
                updateEnd(scope, lane, next, size)
            }
        } else {
            readStart(scope)
            for lane in 0..<lanes {
                let remaining = window - extraStart[lane]
                if restart { startIndex[lane] = firstVisible[lane]; startSpace[lane] = remaining }
                else { startSpace[lane] = min(startSpace[lane] + abs(delta), remaining) }
            }
            while let lane = widest(startSpace) {
                if startIndex[lane] <= 0 { startSpace[lane] = 0; continue }
                let next = scope.getNextStartItemIndexInLane(lane, startIndex[lane])
                if next == InvalidIndex { startSpace[lane] = 0; continue }
                let isUrgent = delta != 0 && abs(delta) >= extraStart[lane] && next == scope.getNextStartItemIndexInLane(lane, firstVisible[lane])
                guard let size = getItemSizeOrPrefetch(scope, lane, isUrgent, next) else { break }
                updateStart(scope, lane, next, size)
            }
        }
    }

    private func onKeepAround(_ scope: CacheWindowScope, _ window: CGFloat, _ delta: CGFloat) {
        if delta <= 0 {
            readStart(scope)
            for lane in 0..<lanes { startSpace[lane] = window - extraStart[lane]; startIndex[lane] = firstVisible[lane] }
            while let lane = widest(startSpace) {
                let next = scope.getNextStartItemIndexInLane(lane, startIndex[lane])
                guard next != InvalidIndex, let known = windowCache[next] else { startSpace[lane] = 0; continue }
                updateStart(scope, lane, next, known.mainAxisSize)
            }
            removeOutOfBoundsItems(0, startIndex.min()! - 1)
        } else {
            readEnd(scope)
            for lane in 0..<lanes { endSpace[lane] = window - extraEnd[lane]; endIndex[lane] = lastVisible[lane] }
            while let lane = widest(endSpace) {
                let next = scope.getNextEndItemIndexInLane(lane, endIndex[lane])
                guard next != InvalidIndex, scope.lastItemIndexInLine(endIndex[lane]) < itemsCount - 1, let known = windowCache[next] else {
                    endSpace[lane] = 0
                    continue
                }
                updateEnd(scope, lane, next, known.mainAxisSize)
            }
            removeOutOfBoundsItems(endIndex.max()! + 1, itemsCount - 1)
        }
    }

    /// The size when it is known; else asks for the item, and the window goes on when that is there.
    private func getItemSizeOrPrefetch(_ scope: CacheWindowScope, _ lane: Int, _ isUrgent: Bool, _ index: Int) -> CGFloat? {
        if let known = windowCache[index] { return known.mainAxisSize }
        if prefetchWindowHandles[index] == nil { schedule(scope, lane, index) }
        if isUrgent { prefetchWindowHandles[index]?.forEach { $0.markAsUrgent() } }
        return nil
    }

    private func schedule(_ scope: CacheWindowScope, _ lane: Int, _ index: Int) {
        prefetchWindowHandles[index] = scope.schedulePrefetch(lane, index) { [weak self, weak scope] size in
            guard let self, let scope, self.lanes > lane else { return }
            self.onItemPrefetched(scope, lane, index, size)
        }
    }

    private func onItemPrefetched(_ scope: CacheWindowScope, _ lane: Int, _ index: Int, _ size: CGFloat) {
        windowCache[index] = CachedItem(key: nil, mainAxisSize: size)
        if index > endIndex[lane] { updateEnd(scope, lane, index, size) } else if index < startIndex[lane] { updateStart(scope, lane, index, size) }
        scheduleNextItemIfNeeded(scope)
    }

    private func scheduleNextItemIfNeeded(_ scope: CacheWindowScope) {
        if previousPassDelta <= 0 {
            while let lane = widest(endSpace) {
                let next = scope.getNextEndItemIndexInLane(lane, endIndex[lane]), final = scope.lastItemIndexInLine(next)
                if final == InvalidIndex || final >= itemsCount { endSpace[lane] = 0; continue }
                if prefetchWindowHandles[next] == nil, windowCache[next] == nil { schedule(scope, lane, next) }
                return
            }
        } else {
            while let lane = widest(startSpace) {
                if startIndex[lane] <= 0 { startSpace[lane] = 0; continue }
                let next = scope.getNextStartItemIndexInLane(lane, startIndex[lane])
                if next == InvalidIndex || scope.lastItemIndexInLine(next) == InvalidIndex { startSpace[lane] = 0; continue }
                if prefetchWindowHandles[next] == nil, windowCache[next] == nil { schedule(scope, lane, next) }
                return
            }
        }
    }

    private func removeOutOfBoundsItems(_ start: Int, _ end: Int) {
        guard start <= end else { return }
        for i in windowCache.keys where i >= start && i <= end { windowCache[i] = nil }
        for i in prefetchWindowHandles.keys where i >= start && i <= end { prefetchWindowHandles.removeValue(forKey: i)?.forEach { $0.cancel() } }
    }

    /// An item over all lanes takes room in each.
    private func updateEnd(_ scope: CacheWindowScope, _ lane: Int, _ index: Int, _ size: CGFloat) {
        if lanes > 1, scope.isSpanItem(index) {
            let left = endSpace.min()! - size
            for l in 0..<lanes { endIndex[l] = index; endSpace[l] = left }
        } else { endIndex[lane] = index; endSpace[lane] -= size }
    }
    private func updateStart(_ scope: CacheWindowScope, _ lane: Int, _ index: Int, _ size: CGFloat) {
        if lanes > 1, scope.isSpanItem(index) {
            let left = startSpace.min()! - size
            for l in 0..<lanes { startIndex[l] = index; startSpace[l] = left }
        } else { startIndex[lane] = index; startSpace[lane] -= size }
    }

    /// The lane with the most room, when there is any.
    private func widest(_ space: [CGFloat]) -> Int? {
        var best = 0
        for i in space.indices where space[i] > space[best] { best = i }
        return space[best] > 0 ? best : nil
    }
    private func sign(_ x: CGFloat) -> Int { x > 0 ? 1 : (x < 0 ? -1 : 0) }
}
#endif
