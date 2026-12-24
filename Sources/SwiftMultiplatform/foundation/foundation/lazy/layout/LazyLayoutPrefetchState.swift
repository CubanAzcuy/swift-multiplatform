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
// Modified for SwiftMultiplatform: translated to Swift. What composes an item is behind PrefetchItemHost, for the built-in lists and for LazyLayout; on Apple's platforms an item is composed at once, and applied ahead only when a list is in it or its size is asked for.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

/// A prefetch that was asked for.
public protocol PrefetchHandle: AnyObject {
    /// Gives up what it composed, if the item isn't shown by then.
    func cancel()
    /// The item is about to show: go on whatever time is left.
    func markAsUrgent()
}

/// An item that was composed and measured ahead.
public protocol PrefetchResultScope {
    var placeablesCount: Int { get }
    var index: Int { get }
    func getSize(_ placeableIndex: Int) -> CGSize
}

/// Asks for the items a list in a prefetched item shows first.
public final class NestedPrefetchScope {
    /// How many showed in such items before, or -1.
    public let nestedPrefetchItemCount: Int
    fileprivate private(set) var requests: [PrefetchRequest] = []
    private let state: LazyLayoutPrefetchState
    fileprivate init(_ count: Int, _ state: LazyLayoutPrefetchState) { nestedPrefetchItemCount = count; self.state = state }

    public func schedulePrecomposition(_ index: Int) {
        guard let host = state.host else { return }
        requests.append(HandleAndRequest(index, nil, host, state.metrics, nil))
    }
    public func schedulePrecompositionAndPremeasure(_ index: Int, _ constraints: Constraints) {
        guard let host = state.host else { return }
        requests.append(HandleAndRequest(index, constraints, host, state.metrics, nil))
    }
}

let UnspecifiedNestedPrefetchCount = -1

/// Compose's LazyLayoutPrefetchState: composes items of a lazy layout before they show, in the time between frames.
public final class LazyLayoutPrefetchState {
    public typealias PrefetchHandle = SwiftMultiplatform.PrefetchHandle
    public typealias PrefetchResultScope = SwiftMultiplatform.PrefetchResultScope

    let prefetchScheduler: PrefetchScheduler?
    private let onNestedPrefetch: ((NestedPrefetchScope) -> Void)?
    fileprivate let metrics = PrefetchMetrics()
    /// The layout it belongs to.
    weak var host: PrefetchItemHost?
    var realizedNestedPrefetchCount = UnspecifiedNestedPrefetchCount
    var idealNestedPrefetchCount = UnspecifiedNestedPrefetchCount
    private(set) var lastNumberOfNestedPrefetchItems = 0

    /// `onNestedPrefetch`: the layout is in an item that a list around it prefetches; it says which of its own items to prepare.
    public init(prefetchScheduler: PrefetchScheduler? = nil, onNestedPrefetch: ((NestedPrefetchScope) -> Void)? = nil) {
        self.prefetchScheduler = prefetchScheduler; self.onNestedPrefetch = onNestedPrefetch
    }

    @discardableResult
    public func schedulePrecomposition(_ index: Int) -> PrefetchHandle { schedule(index, nil, true, nil) }

    @discardableResult
    public func schedulePrecompositionAndPremeasure(_ index: Int, _ constraints: Constraints,
                                                    onItemPremeasured: ((PrefetchResultScope) -> Void)? = nil) -> PrefetchHandle {
        schedule(index, constraints, true, onItemPremeasured)
    }

    func schedule(_ index: Int, _ constraints: Constraints?, _ isHighPriority: Bool,
                  _ onItemPremeasured: ((PrefetchResultScope) -> Void)?) -> PrefetchHandle {
        guard let host else { return DummyHandle.shared }
        let request = HandleAndRequest(index, constraints, host, metrics, onItemPremeasured)
        let scheduler = prefetchScheduler ?? MainQueuePrefetchScheduler.standard
        if let s = scheduler as? PriorityPrefetchScheduler {
            if isHighPriority { s.scheduleHighPriorityPrefetch(request) } else { s.scheduleLowPriorityPrefetch(request) }
        } else { scheduler.schedulePrefetch(request) }
        return request
    }

    fileprivate func collectNestedPrefetchRequests() -> [PrefetchRequest] {
        guard let onNestedPrefetch else { return [] }
        let scope = NestedPrefetchScope(realizedNestedPrefetchCount, self)
        onNestedPrefetch(scope)
        lastNumberOfNestedPrefetchItems = scope.requests.count
        return scope.requests
    }
}

final class DummyHandle: PrefetchHandle {
    static let shared = DummyHandle()
    func cancel() {}
    func markAsUrgent() {}
}

/// An item on its way to be shown, in a layout that knows how to compose it.
protocol PrecomposedItem: AnyObject {
    var isComposed: Bool { get }
    var isApplied: Bool { get }
    /// It is shown, or its content failed: nothing more to do.
    var isOver: Bool { get }
    /// Whether something in it is laid out only when it is applied and measured.
    var hasNestedLazy: Bool { get }
    func compose(_ shouldPause: @escaping () -> Bool)
    func apply()
    var root: LayoutNode { get }
    func premeasure(_ constraints: Constraints) -> [CGSize]
    func dispose()
}

/// Kotlin's LazyLayoutItemContentFactory and SubcomposeLayoutState together.
protocol PrefetchItemHost: AnyObject {
    var prefetchItemCount: Int { get }
    func prefetchKey(_ index: Int) -> AnyHashable
    func prefetchContentType(_ index: Int) -> AnyHashable?
    /// Nil when the item is there already.
    func startPrecomposition(_ index: Int, _ key: AnyHashable) -> PrecomposedItem?
    /// The sizes of an item that is there already.
    func sizesOfPresent(_ key: AnyHashable) -> [CGSize]?
}

final class PrefetchMetrics {
    private var averagesByContentType: [AnyHashable?: Averages] = [:]
    func getAverage(_ contentType: AnyHashable?) -> Averages {
        if let a = averagesByContentType[contentType] { return a }
        let a = Averages()
        averagesByContentType[contentType] = a
        return a
    }
}

/// What the parts of a prefetch took for items of one kind: a part starts only when it is likely to fit.
final class Averages {
    var resumeTimeNanos: Int64 = 0, pauseTimeNanos: Int64 = 0, applyTimeNanos: Int64 = 0, measureTimeNanos: Int64 = 0
    var nestedPrefetchCount = UnspecifiedNestedPrefetchCount
    func save(_ time: Int64, _ part: ReferenceWritableKeyPath<Averages, Int64>) {
        let current = self[keyPath: part]
        self[keyPath: part] = current == 0 ? time : current / 4 * 3 + time / 4
    }
    func saveNestedPrefetchCount(_ count: Int) {
        nestedPrefetchCount = nestedPrefetchCount == UnspecifiedNestedPrefetchCount ? count : (nestedPrefetchCount * 3 + count) / 4
    }
}

/// Composes, applies and measures one item, each part when there is time for it.
private final class HandleAndRequest: PrefetchHandle, PrefetchRequest, PrefetchResultScope {
    let index: Int
    private let premeasureConstraints: Constraints?
    private weak var host: PrefetchItemHost?
    private let metrics: PrefetchMetrics
    private var onItemPremeasured: ((PrefetchResultScope) -> Void)?
    private var item: PrecomposedItem?
    private var sizes: [CGSize] = []
    private var isMeasured = false, isCanceled = false, isUrgent = false
    private var keyUsedForComposition: AnyHashable?
    private var hasResolvedNestedPrefetches = false
    private var nested: NestedPrefetchController?

    init(_ index: Int, _ constraints: Constraints?, _ host: PrefetchItemHost, _ metrics: PrefetchMetrics,
         _ onItemPremeasured: ((PrefetchResultScope) -> Void)?) {
        self.index = index; premeasureConstraints = constraints; self.host = host; self.metrics = metrics
        self.onItemPremeasured = onItemPremeasured
    }

    func cancel() {
        guard !isCanceled else { return }
        isCanceled = true
        cleanUp()
    }
    func markAsUrgent() { isUrgent = true }
    var placeablesCount: Int { sizes.count }
    func getSize(_ i: Int) -> CGSize { sizes[i] }

    private func cleanUp() {
        item?.dispose()
        item = nil; nested = nil; onItemPremeasured = nil
    }

    private var available: Int64 = 0, elapsed: Int64 = 0, startTime: Int64 = 0
    private func shouldExecute(_ average: Int64) -> Bool { available > (isUrgent ? 0 : average) }
    private func updateElapsedAndAvailableTime() {
        let now = nanoTime()
        elapsed = now - startTime
        startTime = now
        if available != .max { available -= elapsed }
    }

    func execute(_ scope: PrefetchRequestScope) -> Bool {
        guard !isCanceled, let host, index >= 0, index < host.prefetchItemCount else { cleanUp(); return false }
        let key = host.prefetchKey(index)
        if let used = keyUsedForComposition, used != key { cleanUp(); return false }
        if let item, item.isOver { cleanUp(); return false }
        let average = metrics.getAverage(host.prefetchContentType(index))
        available = scope.availableTimeNanos(); startTime = nanoTime(); elapsed = 0

        if item == nil {
            guard shouldExecute(average.resumeTimeNanos + average.pauseTimeNanos) else { return true }
            keyUsedForComposition = key
            item = host.startPrecomposition(index, key)
            guard item != nil else {
                // It is there already, for something else than showing.
                if let there = host.sizesOfPresent(key) { sizes = there; onItemPremeasured?(self) }
                cleanUp()
                return false
            }
        }
        guard let item else { return false }
        if !item.isComposed {
            guard shouldExecute(average.resumeTimeNanos + average.pauseTimeNanos) else { return true }
            var pauseRequested = false
            item.compose { [self] in
                if !pauseRequested {
                    updateElapsedAndAvailableTime()
                    average.save(elapsed, \.resumeTimeNanos)
                    pauseRequested = !shouldExecute(average.resumeTimeNanos + average.pauseTimeNanos)
                }
                return pauseRequested
            }
            updateElapsedAndAvailableTime()
            average.save(elapsed, pauseRequested ? \.pauseTimeNanos : \.resumeTimeNanos)
            if item.isOver { cleanUp(); return false }         // its content failed
            if !item.isComposed { return true }
            #if !(os(Android) || os(Linux))
            // Applying starts its effects: not before it shows, when nothing is gained by it. The rest in a turn of its own.
            return item.hasNestedLazy || onItemPremeasured != nil
            #endif
        }
        if !item.isApplied {
            guard shouldExecute(average.applyTimeNanos) else { return true }
            item.apply()
            updateElapsedAndAvailableTime()
            average.save(elapsed, \.applyTimeNanos)
            if item.isOver { cleanUp(); return false }
        }
        if !hasResolvedNestedPrefetches {
            guard available > 0 else { return true }
            hasResolvedNestedPrefetches = true
            var states: [LazyLayoutPrefetchState] = []
            HandleAndRequest.collect(item.root, &states)
            if !states.isEmpty { nested = NestedPrefetchController(states) }
        }
        if let nested {
            if nested.execute(scope, average.nestedPrefetchCount, isUrgent) { return true }
            if nested.executedNestedPrefetch { updateElapsedAndAvailableTime(); nested.executedNestedPrefetch = false }
        }
        if !isMeasured, let c = premeasureConstraints {
            guard shouldExecute(average.measureTimeNanos) else { return true }
            isMeasured = true
            sizes = item.premeasure(c)
            updateElapsedAndAvailableTime()
            average.save(elapsed, \.measureTimeNanos)
            if let nested {
                average.saveNestedPrefetchCount(nested.idealCount)
                // It took longer than it will with that many prepared.
                if nested.prefetchedCount < nested.idealCount { average.measureTimeNanos = 0 }
            }
            let done = onItemPremeasured
            onItemPremeasured = nil
            done?(self)
        }
        return false
    }

    private static func collect(_ node: LayoutNode, _ out: inout [LazyLayoutPrefetchState]) {
        for child in node.layoutChildren {
            if let s = child.prefetchState { out.append(s) } else { collect(child, &out) }
        }
    }
}

/// The lists in a prefetched item, one after another.
private final class NestedPrefetchController {
    private let states: [LazyLayoutPrefetchState]
    private var requestsByState: [[PrefetchRequest]?]
    private var stateIndex = 0, requestIndex = 0
    var executedNestedPrefetch = false
    init(_ states: [LazyLayoutPrefetchState]) { self.states = states; requestsByState = Array(repeating: nil, count: states.count) }

    func execute(_ scope: PrefetchRequestScope, _ nestedPrefetchCount: Int, _ isUrgent: Bool) -> Bool {
        guard stateIndex < states.count else { return false }
        for s in states { s.realizedNestedPrefetchCount = nestedPrefetchCount }
        while stateIndex < states.count {
            if requestsByState[stateIndex] == nil {
                if scope.availableTimeNanos() <= 0 { return true }
                requestsByState[stateIndex] = states[stateIndex].collectNestedPrefetchRequests()
            }
            let requests = requestsByState[stateIndex]!
            while requestIndex < requests.count {
                if isUrgent { (requests[requestIndex] as? HandleAndRequest)?.markAsUrgent() }
                executedNestedPrefetch = true
                if requests[requestIndex].execute(scope) { return true }
                requestIndex += 1
            }
            requestIndex = 0
            stateIndex += 1
        }
        return false
    }
    var idealCount: Int { states.map(\.idealNestedPrefetchCount).min() ?? 0 }
    var prefetchedCount: Int { states.map(\.lastNumberOfNestedPrefetchItems).min() ?? 0 }
}

/// Lets a list around the layout find what prepares its items (Compose's `Modifier.traversablePrefetchState`).
struct TraversablePrefetchStateModifierElement: ModifierNodeElement {
    let prefetchState: LazyLayoutPrefetchState
    static func == (a: Self, b: Self) -> Bool { a.prefetchState === b.prefetchState }
    func create() -> TraversablePrefetchStateNode { TraversablePrefetchStateNode() }
    func update(_ node: TraversablePrefetchStateNode) { node.prefetchState = prefetchState; node.owner?.prefetchState = prefetchState }
}
final class TraversablePrefetchStateNode: ModifierNode {
    var prefetchState: LazyLayoutPrefetchState?
    override func onAttach() { owner?.prefetchState = prefetchState }
    override func onDetach() { if owner?.prefetchState === prefetchState { owner?.prefetchState = nil } }
}

func nanoTime() -> Int64 { Int64(CACurrentMediaTime() * 1e9) }
#endif
