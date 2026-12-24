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
// Modified for SwiftMultiplatform: translated to Swift. 
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

/// A cache window as a list's prefetch strategy.
final class LazyListCacheWindowStrategy: LazyListPrefetchStrategy {
    let logic: CacheWindowLogic
    private let cacheWindowScope = LazyListCacheWindowScope()
    init(_ cacheWindow: LazyLayoutCacheWindow) { logic = CacheWindowLogic(cacheWindow) }

    func onScroll(_ scope: LazyListPrefetchScope, _ delta: CGFloat, _ layoutInfo: LazyListLayoutInfo) {
        cacheWindowScope.layoutInfo = layoutInfo; cacheWindowScope.prefetchScope = scope
        logic.onScroll(cacheWindowScope, delta)
    }
    func onVisibleItemsUpdated(_ scope: LazyListPrefetchScope, _ layoutInfo: LazyListLayoutInfo) {
        cacheWindowScope.layoutInfo = layoutInfo; cacheWindowScope.prefetchScope = scope
        logic.onVisibleItemsUpdated(cacheWindowScope)
    }
    func onNestedPrefetch(_ scope: NestedPrefetchScope, _ firstVisibleItemIndex: Int) {
        for i in 0..<nestedPrefetchCount(scope) { scope.schedulePrecomposition(firstVisibleItemIndex + i) }
    }
}

func nestedPrefetchCount(_ scope: NestedPrefetchScope) -> Int {
    scope.nestedPrefetchItemCount == UnspecifiedNestedPrefetchCount ? 2 : max(0, scope.nestedPrefetchItemCount)
}

final class LazyListCacheWindowScope: CacheWindowScope {
    var layoutInfo = LazyListLayoutInfo()
    weak var prefetchScope: LazyListPrefetchScope?

    var totalItemsCount: Int { layoutInfo.totalItemsCount }
    var hasVisibleItems: Bool { !layoutInfo.visibleItemsInfo.isEmpty }
    var firstVisibleItemIndex: Int { layoutInfo.visibleItemsInfo.first!.index }
    var lastVisibleItemIndex: Int { layoutInfo.visibleItemsInfo.last!.index }
    var mainAxisViewportSize: CGFloat { layoutInfo.singleAxisViewportSize }
    var visibleItemsCount: Int { layoutInfo.visibleItemsInfo.count }

    func updatePerLaneMainAxisExtraStartSpace(_ out: inout [CGFloat]) {
        out[0] = abs(min(layoutInfo.visibleItemsInfo.first!.offset + layoutInfo.beforeContentPadding, 0))
    }
    func updatePerLaneMainAxisExtraEndSpace(_ out: inout [CGFloat]) {
        let last = layoutInfo.visibleItemsInfo.last!
        out[0] = abs(last.offset + last.size + layoutInfo.mainAxisItemSpacing - layoutInfo.viewportEndOffset)
    }
    func updatePerLaneFirstVisibleItemIndex(_ out: inout [Int]) { out[0] = firstVisibleItemIndex }
    func updatePerLaneLastVisibleItemIndexes(_ out: inout [Int]) { out[0] = lastVisibleItemIndex }

    func schedulePrefetch(_ lane: Int, _ itemIndex: Int, _ onItemPrefetched: @escaping (CGFloat) -> Void) -> [PrefetchHandle] {
        prefetchScope.map { [$0.schedulePrefetch(itemIndex) { onItemPrefetched($0.mainAxisSize) }] } ?? []
    }
    func getVisibleItemSize(_ i: Int) -> CGFloat { layoutInfo.visibleItemsInfo[i].size }
    func getVisibleItemIndex(_ i: Int) -> Int { layoutInfo.visibleItemsInfo[i].index }
    func getVisibleItemKey(_ i: Int) -> AnyHashable? { layoutInfo.visibleItemsInfo[i].key }
    func lastItemIndexInLine(_ currentItemIndex: Int) -> Int { currentItemIndex }
    func getLastItemIndex() -> Int { totalItemsCount - 1 }
}
#endif
