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
// Modified for SwiftMultiplatform: translated to Swift. The factory is .default(nestedPrefetchItemCount:), as a protocol can't share its name with a function; the scope is a parameter.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

/// Compose's LazyListPrefetchStrategy: which items get composed before they show. `cacheWindow:` of the lists does this without code.
public protocol LazyListPrefetchStrategy: AnyObject {
    var prefetchScheduler: PrefetchScheduler? { get }
    /// `delta`: how far it scrolled, negative toward higher items.
    func onScroll(_ scope: LazyListPrefetchScope, _ delta: CGFloat, _ layoutInfo: LazyListLayoutInfo)
    func onVisibleItemsUpdated(_ scope: LazyListPrefetchScope, _ layoutInfo: LazyListLayoutInfo)
    /// The list is in an item that a list around it prefetches.
    func onNestedPrefetch(_ scope: NestedPrefetchScope, _ firstVisibleItemIndex: Int)
}

public extension LazyListPrefetchStrategy { var prefetchScheduler: PrefetchScheduler? { nil } }

public protocol LazyListPrefetchScope: AnyObject {
    @discardableResult
    func schedulePrefetch(_ index: Int, _ onPrefetchFinished: ((LazyListPrefetchResultScope) -> Void)?) -> PrefetchHandle
}

public extension LazyListPrefetchScope {
    @discardableResult
    func schedulePrefetch(_ index: Int) -> PrefetchHandle { schedulePrefetch(index, nil) }
}

public struct LazyListPrefetchResultScope {
    public let index: Int
    public let mainAxisSize: CGFloat
}

/// The next item in the direction of the scroll.
public final class DefaultLazyListPrefetchStrategy: LazyListPrefetchStrategy {
    private let initialNestedPrefetchItemCount: Int
    public let prefetchScheduler: PrefetchScheduler?
    private var indexToPrefetch = -1
    private var currentPrefetchHandle: PrefetchHandle?
    private var wasScrollingForward = false
    private var previousPassItemCount: Int?
    private var previousPassDelta: CGFloat = 0

    public init(nestedPrefetchItemCount: Int = 2, scheduler: PrefetchScheduler? = nil) {
        initialNestedPrefetchItemCount = nestedPrefetchItemCount; prefetchScheduler = scheduler
    }

    public func onScroll(_ scope: LazyListPrefetchScope, _ delta: CGFloat, _ layoutInfo: LazyListLayoutInfo) {
        if let first = layoutInfo.visibleItemsInfo.first, let last = layoutInfo.visibleItemsInfo.last {
            let forward = delta < 0, index = next(layoutInfo, forward)
            if index >= 0, index < layoutInfo.totalItemsCount {
                if index != indexToPrefetch {
                    if wasScrollingForward != forward { resetPrefetchState() }
                    wasScrollingForward = forward
                    indexToPrefetch = index
                    currentPrefetchHandle = scope.schedulePrefetch(index)
                }
                let distance = forward ? last.offset + last.size + layoutInfo.mainAxisItemSpacing - layoutInfo.viewportEndOffset
                                       : layoutInfo.viewportStartOffset - first.offset
                if distance < abs(delta) { currentPrefetchHandle?.markAsUrgent() }
            }
        }
        previousPassDelta = delta
    }

    public func onVisibleItemsUpdated(_ scope: LazyListPrefetchScope, _ layoutInfo: LazyListLayoutInfo) {
        let count = layoutInfo.totalItemsCount, any = !layoutInfo.visibleItemsInfo.isEmpty
        if indexToPrefetch != -1, any, indexToPrefetch != next(layoutInfo, wasScrollingForward) { resetPrefetchState() }
        if let previous = previousPassItemCount, previousPassDelta != 0, previous != count, any {
            let index = next(layoutInfo, previousPassDelta < 0)
            if index >= 0, index < count {
                indexToPrefetch = index
                currentPrefetchHandle = scope.schedulePrefetch(index)
            }
        }
        previousPassItemCount = count
    }

    public func onNestedPrefetch(_ scope: NestedPrefetchScope, _ firstVisibleItemIndex: Int) {
        let n = scope.nestedPrefetchItemCount == UnspecifiedNestedPrefetchCount ? initialNestedPrefetchItemCount : scope.nestedPrefetchItemCount
        for i in 0..<max(0, n) { scope.schedulePrecomposition(firstVisibleItemIndex + i) }
    }

    private func resetPrefetchState() {
        indexToPrefetch = -1
        currentPrefetchHandle?.cancel()
        currentPrefetchHandle = nil
    }
    private func next(_ info: LazyListLayoutInfo, _ forward: Bool) -> Int {
        forward ? info.visibleItemsInfo.last!.index + 1 : info.visibleItemsInfo.first!.index - 1
    }
}

public extension LazyListPrefetchStrategy where Self == DefaultLazyListPrefetchStrategy {
    static func `default`(nestedPrefetchItemCount: Int = 2) -> DefaultLazyListPrefetchStrategy {
        DefaultLazyListPrefetchStrategy(nestedPrefetchItemCount: nestedPrefetchItemCount)
    }
}
#endif
