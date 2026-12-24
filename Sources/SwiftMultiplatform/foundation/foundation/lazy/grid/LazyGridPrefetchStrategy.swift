/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The factory is .default(nestedPrefetchItemCount:); the scope is a parameter.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

/// Compose's LazyGridPrefetchStrategy: which lines get composed before they show. `cacheWindow:` of the grids does this without code.
public protocol LazyGridPrefetchStrategy: AnyObject {
    var prefetchScheduler: PrefetchScheduler? { get }
    /// `delta`: how far it scrolled, negative toward higher items.
    func onScroll(_ scope: LazyGridPrefetchScope, _ delta: CGFloat, _ layoutInfo: LazyGridLayoutInfo)
    func onVisibleItemsUpdated(_ scope: LazyGridPrefetchScope, _ layoutInfo: LazyGridLayoutInfo)
    /// The grid is in an item that a list around it prefetches.
    func onNestedPrefetch(_ scope: NestedPrefetchScope, _ firstVisibleItemIndex: Int)
}

public extension LazyGridPrefetchStrategy { var prefetchScheduler: PrefetchScheduler? { nil } }

public protocol LazyGridPrefetchScope: AnyObject {
    /// Every item of the line; `onPrefetchFinished` when the last one is there.
    @discardableResult
    func scheduleLinePrefetch(_ lineIndex: Int, _ onPrefetchFinished: ((LazyGridPrefetchResultScope) -> Void)?) -> [PrefetchHandle]
}

public extension LazyGridPrefetchScope {
    @discardableResult
    func scheduleLinePrefetch(_ lineIndex: Int) -> [PrefetchHandle] { scheduleLinePrefetch(lineIndex, nil) }
}

public struct LazyGridPrefetchResultScope {
    public let lineIndex: Int
    let mainAxisSizes: [CGFloat]
    public var lineItemCount: Int { mainAxisSizes.count }
    public func getMainAxisSize(_ itemIndexInLine: Int) -> CGFloat { mainAxisSizes[itemIndexInLine] }
}

/// The next line in the direction of the scroll.
public final class DefaultLazyGridPrefetchStrategy: LazyGridPrefetchStrategy {
    private let initialNestedPrefetchItemCount: Int
    private var lineToPrefetch = -1
    private var currentLinePrefetchHandles: [PrefetchHandle] = []
    private var wasScrollingForward = false
    private var previousPassItemCount: Int?
    private var previousPassDelta: CGFloat = 0

    public init(nestedPrefetchItemCount: Int = 2) { initialNestedPrefetchItemCount = nestedPrefetchItemCount }

    public func onScroll(_ scope: LazyGridPrefetchScope, _ delta: CGFloat, _ layoutInfo: LazyGridLayoutInfo) {
        if let first = layoutInfo.visibleItemsInfo.first, let last = layoutInfo.visibleItemsInfo.last {
            let forward = delta < 0, line = next(layoutInfo, forward), item = forward ? last.index + 1 : first.index - 1
            if item >= 0, item < layoutInfo.totalItemsCount {
                if line != lineToPrefetch, line >= 0 {
                    if wasScrollingForward != forward { currentLinePrefetchHandles.forEach { $0.cancel() } }
                    wasScrollingForward = forward
                    lineToPrefetch = line
                    currentLinePrefetchHandles = scope.scheduleLinePrefetch(line)
                }
                let distance = forward ? last.offset + last.size + layoutInfo.mainAxisItemSpacing - layoutInfo.viewportEndOffset
                                       : layoutInfo.viewportStartOffset - first.offset
                if distance < abs(delta) { currentLinePrefetchHandles.forEach { $0.markAsUrgent() } }
            }
        }
        previousPassDelta = delta
    }

    public func onVisibleItemsUpdated(_ scope: LazyGridPrefetchScope, _ layoutInfo: LazyGridLayoutInfo) {
        let count = layoutInfo.totalItemsCount
        if let first = layoutInfo.visibleItemsInfo.first, let last = layoutInfo.visibleItemsInfo.last {
            if lineToPrefetch != -1, lineToPrefetch != next(layoutInfo, wasScrollingForward) {
                lineToPrefetch = -1
                currentLinePrefetchHandles.forEach { $0.cancel() }
                currentLinePrefetchHandles = []
            }
            if let previous = previousPassItemCount, previousPassDelta != 0, previous != count {
                let forward = previousPassDelta < 0, line = next(layoutInfo, forward), item = forward ? last.index + 1 : first.index - 1
                if item >= 0, item < count, line != lineToPrefetch, line >= 0 {
                    lineToPrefetch = line
                    currentLinePrefetchHandles = scope.scheduleLinePrefetch(line)
                }
            }
        }
        previousPassItemCount = count
    }

    public func onNestedPrefetch(_ scope: NestedPrefetchScope, _ firstVisibleItemIndex: Int) {
        let n = scope.nestedPrefetchItemCount == UnspecifiedNestedPrefetchCount ? initialNestedPrefetchItemCount : scope.nestedPrefetchItemCount
        for i in 0..<max(0, n) { scope.schedulePrecomposition(firstVisibleItemIndex + i) }
    }

    private func next(_ info: LazyGridLayoutInfo, _ forward: Bool) -> Int {
        forward ? info.visibleItemsInfo.last!.line + 1 : info.visibleItemsInfo.first!.line - 1
    }
}

public extension LazyGridPrefetchStrategy where Self == DefaultLazyGridPrefetchStrategy {
    static func `default`(nestedPrefetchItemCount: Int = 2) -> DefaultLazyGridPrefetchStrategy {
        DefaultLazyGridPrefetchStrategy(nestedPrefetchItemCount: nestedPrefetchItemCount)
    }
}
#endif
