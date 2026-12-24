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

// Compose's LazyLayout: the building block for custom lazy layouts. Items are composed on demand during
// measure (`LazyLayoutMeasureScope.measure(index, constraints)`), keyed by the provider's keys, and slots
// that leave the layout are kept for reuse (SubcomposeLayout's reuse policy).

/// Compose's LazyLayoutItemProvider.
public protocol LazyLayoutItemProvider: AnyObject {
    var itemCount: Int { get }
    /// Composes item `index` (called inside the item's own composition).
    func Item(_ index: Int, key: AnyHashable)
    func getKey(_ index: Int) -> AnyHashable
    func getContentType(_ index: Int) -> AnyHashable?
    func getIndex(_ key: AnyHashable) -> Int?
}

public extension LazyLayoutItemProvider {
    func getKey(_ index: Int) -> AnyHashable { AnyHashable(DefaultLazyKey(index: index)) }
    func getContentType(_ index: Int) -> AnyHashable? { nil }
    func getIndex(_ key: AnyHashable) -> Int? {
        for i in 0..<itemCount where getKey(i) == key { return i }
        return nil
    }
}

/// Compose's LazyLayoutMeasureScope.
public final class LazyLayoutMeasureScope {
    let scope: SubcomposeMeasureScope
    let provider: LazyLayoutItemProvider
    private var cache: [Int: [Placeable]] = [:]
    init(_ scope: SubcomposeMeasureScope, _ provider: LazyLayoutItemProvider) { self.scope = scope; self.provider = provider }

    public var layoutDirection: LayoutDirection { scope.layoutDirection }
    public var density: CGFloat { scope.density }

    /// Composes (or reuses) item `index` and measures its root nodes. Measuring the same index twice in one
    /// pass returns the first result, as Compose does.
    public func measure(_ index: Int, _ constraints: Constraints) -> [Placeable] {
        if let c = cache[index] { return c }
        let key = provider.getKey(index)
        let provider = self.provider
        let placeables = scope.subcompose(key, lazyItemContent(provider, index, key)).map { $0.measure(constraints) }
        cache[index] = placeables
        return placeables
    }

    public func layout(_ width: CGFloat, _ height: CGFloat, alignmentLines: [AlignmentLine: CGFloat] = [:],
                       _ placementBlock: @escaping (PlacementScope) -> Void = { _ in }) -> MeasureResult {
        scope.layout(width, height, alignmentLines: alignmentLines, placementBlock)
    }
}

/// The same closure ahead of time and when it is laid out, so the item isn't composed twice.
private func lazyItemContent(_ provider: LazyLayoutItemProvider, _ index: Int, _ key: AnyHashable) -> () -> Void {
    { provider.Item(index, key: key) }
}

/// Composes the items a LazyLayoutPrefetchState asks for into the layout's slots.
private final class LazyLayoutPrefetchHost: PrefetchItemHost {
    let state: SubcomposeLayoutState
    var itemProvider: () -> LazyLayoutItemProvider
    init(_ state: SubcomposeLayoutState, _ itemProvider: @escaping () -> LazyLayoutItemProvider) { self.state = state; self.itemProvider = itemProvider }
    var prefetchItemCount: Int { itemProvider().itemCount }
    func prefetchKey(_ index: Int) -> AnyHashable { itemProvider().getKey(index) }
    func prefetchContentType(_ index: Int) -> AnyHashable? { itemProvider().getContentType(index) }
    func startPrecomposition(_ index: Int, _ key: AnyHashable) -> PrecomposedItem? {
        guard let host = state.host, host.present(key) == nil else { return nil }
        return Item(state, key, lazyItemContent(itemProvider(), index, key))
    }
    func sizesOfPresent(_ key: AnyHashable) -> [CGSize]? { state.host?.present(key)?.root.layoutChildren.map(\.measuredSize) }

    private final class Item: PrecomposedItem {
        private let state: SubcomposeLayoutState, key: AnyHashable
        private var content: (() -> Void)?
        private var handle: PrecomposedSlotHandle?
        private(set) var root = LayoutNode(kind: .layoutGroup)
        init(_ state: SubcomposeLayoutState, _ key: AnyHashable, _ content: @escaping () -> Void) { self.state = state; self.key = key; self.content = content }
        var isComposed: Bool { content == nil }
        var isApplied: Bool { content == nil }
        var hasNestedLazy: Bool { true }
        /// It is laid out by now.
        var isOver: Bool { handle != nil && state.host?.present(key)?.isAhead != true }
        func compose(_ shouldPause: @escaping () -> Bool) {
            guard let content else { return }
            self.content = nil
            handle = state.precompose(key, content: content)
            if let r = state.host?.present(key)?.root { root = r }
        }
        func apply() {}
        func premeasure(_ c: Constraints) -> [CGSize] {
            guard let handle else { return [] }
            return (0..<handle.placeablesCount).map { handle.premeasure($0, c); return handle.getSize($0) }
        }
        func dispose() { handle?.dispose() }
    }
}

/// Compose's `LazyLayout(itemProvider, modifier, prefetchState, measurePolicy)`.
public func LazyLayout(itemProvider: @escaping () -> LazyLayoutItemProvider, _ modifier: Modifier = .empty,
                       prefetchState: LazyLayoutPrefetchState? = nil, maxSlotsToRetainForReuse: Int = 7,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       measurePolicy: @escaping (LazyLayoutMeasureScope, Constraints) -> MeasureResult) {
    let state = remember(file: file, line: line, column: column &+ 1) {
        SubcomposeLayoutState(slotReusePolicy: SubcomposeSlotReusePolicy(maxSlotsToRetainForReuse: maxSlotsToRetainForReuse))
    }
    let prefetchHost = remember(file: file, line: line, column: column &+ 2) { LazyLayoutPrefetchHost(state, itemProvider) }
    prefetchHost.itemProvider = itemProvider
    prefetchState?.host = prefetchHost
    let modifier = prefetchState.map { modifier.then(TraversablePrefetchStateModifierElement(prefetchState: $0)) } ?? modifier
    SubcomposeLayout(modifier, state: state, file: file, line: line, column: column) { scope, constraints in
        measurePolicy(LazyLayoutMeasureScope(scope, itemProvider()), constraints)
    }
}
#endif
