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
// Modified for SwiftMultiplatform: translated to Swift. The grid itself says which items a line has.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

/// A cache window as a grid's prefetch strategy: it counts in lines.
final class LazyGridCacheWindowPrefetchStrategy: LazyGridPrefetchStrategy {
    let logic: CacheWindowLogic
    private let cacheWindowScope: LazyGridCacheWindowScope
    init(_ cacheWindow: LazyLayoutCacheWindow, _ host: LazyListHost) {
        logic = CacheWindowLogic(cacheWindow)
        cacheWindowScope = LazyGridCacheWindowScope(host)
    }
    func onScroll(_ scope: LazyGridPrefetchScope, _ delta: CGFloat, _ layoutInfo: LazyGridLayoutInfo) {
        cacheWindowScope.set(layoutInfo); cacheWindowScope.prefetchScope = scope
        logic.onScroll(cacheWindowScope, delta)
    }
    func onVisibleItemsUpdated(_ scope: LazyGridPrefetchScope, _ layoutInfo: LazyGridLayoutInfo) {
        cacheWindowScope.set(layoutInfo); cacheWindowScope.prefetchScope = scope
        logic.onVisibleItemsUpdated(cacheWindowScope)
    }
    func onNestedPrefetch(_ scope: NestedPrefetchScope, _ firstVisibleItemIndex: Int) {
        for i in 0..<nestedPrefetchCount(scope) { scope.schedulePrecomposition(firstVisibleItemIndex + i) }
    }
}

private final class LazyGridCacheWindowScope: CacheWindowScope {
    private weak var host: LazyListHost?
    private var layoutInfo = LazyGridLayoutInfo()
    /// The lines that show: the longest item and the key of the first.
    private var lines: [(size: CGFloat, key: AnyHashable)] = []
    weak var prefetchScope: LazyGridPrefetchScope?
    init(_ host: LazyListHost) { self.host = host }

    func set(_ info: LazyGridLayoutInfo) {
        layoutInfo = info
        lines.removeAll(keepingCapacity: true)
        guard let first = info.visibleItemsInfo.first?.line else { return }
        for i in info.visibleItemsInfo {
            while lines.count <= i.line - first { lines.append((0, i.key)) }
            lines[i.line - first].size = max(lines[i.line - first].size, i.size)
        }
    }

    var totalItemsCount: Int { layoutInfo.totalItemsCount }
    var hasVisibleItems: Bool { !lines.isEmpty }
    var firstVisibleItemIndex: Int { layoutInfo.visibleItemsInfo.first!.line }
    var lastVisibleItemIndex: Int { layoutInfo.visibleItemsInfo.last!.line }
    var mainAxisViewportSize: CGFloat { layoutInfo.singleAxisViewportSize }
    var visibleItemsCount: Int { lines.count }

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
        prefetchScope?.scheduleLinePrefetch(itemIndex) { r in
            if let longest = r.mainAxisSizes.max() { onItemPrefetched(longest) }
        } ?? []
    }
    func getVisibleItemSize(_ i: Int) -> CGFloat { lines[i].size }
    func getVisibleItemIndex(_ i: Int) -> Int { firstVisibleItemIndex + i }
    func getVisibleItemKey(_ i: Int) -> AnyHashable? { lines[i].key }
    func lastItemIndexInLine(_ currentItemIndex: Int) -> Int { host?.itemsOfLine(currentItemIndex)?.last ?? InvalidIndex }
    func getLastItemIndex() -> Int { (host?.linesCount ?? 0) - 1 }
}
#endif
