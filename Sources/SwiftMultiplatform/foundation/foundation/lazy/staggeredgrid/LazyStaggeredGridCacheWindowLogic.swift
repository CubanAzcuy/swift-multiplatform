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
// Modified for SwiftMultiplatform: translated to Swift. The grid's LazyStaggeredGridLaneInfo knows the lanes.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

/// A cache window with the lanes of a staggered grid.
final class LazyStaggeredGridCacheWindowLogic {
    let logic: CacheWindowLogic
    private let cacheWindowScope: LazyStaggeredGridCacheWindowScope
    init(_ cacheWindow: LazyLayoutCacheWindow, _ host: LazyListHost) {
        logic = CacheWindowLogic(cacheWindow) { [weak host] in host?.laneCount ?? 1 }
        cacheWindowScope = LazyStaggeredGridCacheWindowScope(host)
    }
    func onScroll(_ delta: CGFloat, _ layoutInfo: LazyListLayoutInfo) {
        cacheWindowScope.layoutInfo = layoutInfo
        logic.onScroll(cacheWindowScope, delta)
    }
    func onVisibleItemsUpdated(_ layoutInfo: LazyListLayoutInfo) {
        cacheWindowScope.layoutInfo = layoutInfo
        logic.onVisibleItemsUpdated(cacheWindowScope)
    }
}

final class LazyStaggeredGridCacheWindowScope: CacheWindowScope {
    private weak var host: LazyListHost?
    var layoutInfo = LazyListLayoutInfo()
    init(_ host: LazyListHost) { self.host = host }

    var totalItemsCount: Int { layoutInfo.totalItemsCount }
    var visibleItemsCount: Int { layoutInfo.visibleItemsInfo.count }
    var hasVisibleItems: Bool { !layoutInfo.visibleItemsInfo.isEmpty }
    var firstVisibleItemIndex: Int { layoutInfo.visibleItemsInfo.first!.index }
    var lastVisibleItemIndex: Int { layoutInfo.visibleItemsInfo.last!.index }
    var mainAxisViewportSize: CGFloat { layoutInfo.singleAxisViewportSize }

    /// The first and the last item that shows in each lane; one over all lanes is in each.
    private func item(_ lane: Int, last: Bool) -> LazyListItemInfo? {
        var found: LazyListItemInfo?       // no array: asked for every lane with every scroll
        for i in layoutInfo.visibleItemsInfo where i.lane == lane || isSpanItem(i.index) {
            if !last { return i }
            if found.map({ $0.offset + $0.size < i.offset + i.size }) ?? true { found = i }
        }
        return found
    }
    func updatePerLaneMainAxisExtraStartSpace(_ out: inout [CGFloat]) {
        for l in out.indices { out[l] = abs(min((item(l, last: false)?.offset ?? 0) + layoutInfo.beforeContentPadding, 0)) }
    }
    func updatePerLaneMainAxisExtraEndSpace(_ out: inout [CGFloat]) {
        for l in out.indices { out[l] = item(l, last: true).map { max(0, $0.offset + $0.size + layoutInfo.mainAxisItemSpacing - layoutInfo.viewportEndOffset) } ?? 0 }
    }
    func updatePerLaneFirstVisibleItemIndex(_ out: inout [Int]) { for l in out.indices { out[l] = item(l, last: false)?.index ?? firstVisibleItemIndex } }
    func updatePerLaneLastVisibleItemIndexes(_ out: inout [Int]) { for l in out.indices { out[l] = item(l, last: true)?.index ?? lastVisibleItemIndex } }

    func schedulePrefetch(_ lane: Int, _ itemIndex: Int, _ onItemPrefetched: @escaping (CGFloat) -> Void) -> [PrefetchHandle] {
        host.map { [$0.prefetchItem(itemIndex, lane, onItemPrefetched)] } ?? []
    }
    func getVisibleItemSize(_ i: Int) -> CGFloat { layoutInfo.visibleItemsInfo[i].size }
    func getVisibleItemIndex(_ i: Int) -> Int { layoutInfo.visibleItemsInfo[i].index }
    func getVisibleItemKey(_ i: Int) -> AnyHashable? { layoutInfo.visibleItemsInfo[i].key }
    func getVisibleItemLane(_ i: Int) -> Int { layoutInfo.visibleItemsInfo[i].lane }
    func lastItemIndexInLine(_ currentItemIndex: Int) -> Int { currentItemIndex }
    func getLastItemIndex() -> Int { max(0, totalItemsCount - 1) }
    /// The next item of the lane. It gets the lane here already, so that the other lanes go on to the ones after it.
    func getNextEndItemIndexInLane(_ lane: Int, _ currentItemIndex: Int) -> Int {
        guard let host, let info = host.staggeredLaneInfo else { return totalItemsCount }
        let next = info.findNextItemIndex(currentItemIndex, lane)
        if next < totalItemsCount { assign(info, next, lane) }
        return next
    }
    func getNextStartItemIndexInLane(_ lane: Int, _ currentItemIndex: Int) -> Int {
        guard let host, let info = host.staggeredLaneInfo, currentItemIndex >= host.laneCount else { return InvalidIndex }
        var previous = info.findPreviousItemIndex(currentItemIndex, lane)
        if previous == InvalidIndex { previous = max(0, currentItemIndex - 1) }
        assign(info, previous, lane)
        return previous
    }
    private func assign(_ info: LazyStaggeredGridLaneInfo, _ index: Int, _ lane: Int) {
        if isSpanItem(index) { info.setLane(index, LazyStaggeredGridLaneInfo.LaneFullSpan) }
        else if info.getLane(index) == LazyStaggeredGridLaneInfo.LaneUnset { info.setLane(index, lane) }
    }
    func isSpanItem(_ itemIndex: Int) -> Bool { host?.staggeredLane(itemIndex) == -1 }
}
#endif
