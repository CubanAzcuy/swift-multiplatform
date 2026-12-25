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
    func getIndex(_ key: AnyHashable) -> Int? { nil }
}

/// Compose's LazyLayoutMeasurePolicy.
public typealias LazyLayoutMeasurePolicy = (LazyLayoutMeasureScope, Constraints) -> MeasureResult

/// Compose's LazyLayoutMeasureScope.
public final class LazyLayoutMeasureScope: MeasureScopeDensity {
    public var fontScale: CGFloat { scope.fontScale }
    let scope: SubcomposeMeasureScope
    let provider: LazyLayoutItemProvider
    private var cache: [Int: [Placeable]] = [:]
    private var measurables: [Int: [Measurable]] = [:]
    private let saved: LazyLayoutSavedStates
    fileprivate init(_ scope: SubcomposeMeasureScope, _ provider: LazyLayoutItemProvider, _ saved: LazyLayoutSavedStates) {
        self.scope = scope; self.provider = provider; self.saved = saved
    }

    public var layoutDirection: LayoutDirection { scope.layoutDirection }
    public var density: CGFloat { scope.density }

    /// Composes (or reuses) item `index` without measuring it: its root nodes.
    public func compose(_ index: Int) -> [Measurable] {
        if let c = measurables[index] { return c }
        let key = provider.getKey(index)
        let provider = self.provider
        saved.types[key] = provider.getContentType(index)
        let composed = scope.subcompose(key, lazyItemContent(provider, index, key, saved))
        measurables[index] = composed
        return composed
    }

    /// Composes (or reuses) item `index` and measures its root nodes. Measuring the same index twice in one
    /// pass returns the first result, as Compose does.
    public func measure(_ index: Int, _ constraints: Constraints) -> [Placeable] {
        if let c = cache[index] { return c }
        let placeables = compose(index).map { $0.measure(constraints) }
        cache[index] = placeables
        return placeables
    }

    public func layout(_ width: CGFloat, _ height: CGFloat, alignmentLines: [AlignmentLine: CGFloat] = [:],
                       _ placementBlock: @escaping (PlacementScope) -> Void = { _ in }) -> MeasureResult {
        scope.layout(width, height, alignmentLines: alignmentLines, placementBlock)
    }
}

/// What `rememberSaveable` in the items that left holds, by key, and the content type of each key that has a slot.
private final class LazyLayoutSavedStates {
    var values: [AnyHashable: [Int: Any]] = [:]
    var types: [AnyHashable: AnyHashable] = [:]

    /// Compose's LazyLayoutItemReusePolicy: so many slots of each content type are kept, each for items of its type.
    func reusePolicy(_ maxPerType: Int) -> SubcomposeSlotReusePolicy {
        SubcomposeSlotReusePolicy(getSlotsToRetain: { [self] ids in
            var countPerType: [AnyHashable?: Int] = [:]
            ids.removeAll { id in
                let type = types[id], count = countPerType[type, default: 0]
                if count >= maxPerType { types[id] = nil; return true }
                countPerType[type] = count + 1
                return false
            }
        }, areCompatible: { [self] in types[$0] == types[$1] })
    }
}

/// Gives an item's values back to the holder when it leaves.
private final class LazyLayoutItemState: RememberObserver {
    let holder: LazyLayoutSavedStates, key: AnyHashable, registry: SaveableStateRegistry
    init(_ holder: LazyLayoutSavedStates, _ key: AnyHashable, _ registry: SaveableStateRegistry) { self.holder = holder; self.key = key; self.registry = registry }
    func onRemembered() { holder.values[key] = nil }
    func onForgotten() {
        let values = registry.performSave()
        if !values.isEmpty { holder.values[key] = values }
    }
    func onAbandoned() {}
}

/// The same closure ahead of time and when it is laid out, so the item isn't composed twice. Not inlined: a closure made in two
/// places has two descriptions of what it captured, and those are not found equal.
@inline(never)
private func lazyItemContent(_ provider: LazyLayoutItemProvider, _ index: Int, _ key: AnyHashable, _ saved: LazyLayoutSavedStates) -> () -> Void {
    {
        ReusableContent(key) {
            let registry = remember { SaveableStateRegistry(restored: saved.values[key] ?? [:]) }
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry)) { provider.Item(index, key: key) }
            // After the content, so it is forgotten first: the values are still registered when they are saved.
            _ = remember { LazyLayoutItemState(saved, key, registry) }
        }
    }
}

/// Composes the items a LazyLayoutPrefetchState asks for into the layout's slots.
private final class LazyLayoutPrefetchHost: PrefetchItemHost {
    let state: SubcomposeLayoutState
    var itemProvider: () -> LazyLayoutItemProvider
    let saved: LazyLayoutSavedStates
    init(_ state: SubcomposeLayoutState, _ saved: LazyLayoutSavedStates, _ itemProvider: @escaping () -> LazyLayoutItemProvider) {
        self.state = state; self.saved = saved; self.itemProvider = itemProvider
    }
    var prefetchItemCount: Int { itemProvider().itemCount }
    func prefetchKey(_ index: Int) -> AnyHashable { itemProvider().getKey(index) }
    func prefetchContentType(_ index: Int) -> AnyHashable? { itemProvider().getContentType(index) }
    func startPrecomposition(_ index: Int, _ key: AnyHashable) -> PrecomposedItem? {
        guard let host = state.host, host.present(key) == nil else { return nil }
        saved.types[key] = itemProvider().getContentType(index)
        return Item(state, key, lazyItemContent(itemProvider(), index, key, saved))
    }
    func sizesOfPresent(_ key: AnyHashable) -> [CGSize]? { state.host?.present(key)?.root.layoutChildren.map(\.measuredSize) }

    #if os(Android) || os(Linux)
    /// Composed over several frames (Compose's pausable precomposition).
    private final class Item: PrecomposedItem {
        private let state: SubcomposeLayoutState, key: AnyHashable
        private var content: (() -> Void)?
        private var paused: PausedPrecomposition?
        private var handle: PrecomposedSlotHandle?
        private(set) var root = LayoutNode(kind: .layoutGroup)
        init(_ state: SubcomposeLayoutState, _ key: AnyHashable, _ content: @escaping () -> Void) { self.state = state; self.key = key; self.content = content }
        var isComposed: Bool { content == nil && paused?.isComplete ?? true }
        var isApplied: Bool { content == nil && paused == nil }
        var hasNestedLazy: Bool { true }
        /// It is laid out by now.
        var isOver: Bool { isApplied && state.host?.present(key)?.isAhead != true }
        func compose(_ shouldPause: @escaping () -> Bool) {
            if let content {
                self.content = nil
                paused = state.createPausedPrecomposition(key, content: content)
                if let r = state.host?.present(key)?.root { root = r }
            }
            var pauses = false
            while let paused, !paused.isComplete, !pauses { paused.resume { pauses = shouldPause(); return pauses } }
        }
        func apply() {
            handle = paused?.apply() ?? handle
            paused = nil
        }
        func premeasure(_ c: Constraints) -> [CGSize] {
            guard let handle else { return [] }
            return (0..<handle.placeablesCount).map { handle.premeasure($0, c); return handle.getSize($0) }
        }
        func dispose() {
            if let paused { paused.cancel(); self.paused = nil } else { handle?.dispose() }
        }
    }
    #else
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
    #endif
}

/// Compose's `LazyLayout(itemProvider, modifier, prefetchState, measurePolicy)`.
public func LazyLayout(itemProvider: @escaping () -> LazyLayoutItemProvider, _ modifier: Modifier = .empty,
                       prefetchState: LazyLayoutPrefetchState? = nil, maxSlotsToRetainForReuse: Int = 7,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       measurePolicy: @escaping (LazyLayoutMeasureScope, Constraints) -> MeasureResult) {
    let saved = remember(file: file, line: line, column: column &+ 3) { LazyLayoutSavedStates() }
    let state = remember(file: file, line: line, column: column &+ 1) {
        SubcomposeLayoutState(slotReusePolicy: saved.reusePolicy(maxSlotsToRetainForReuse))
    }
    let prefetchHost = remember(file: file, line: line, column: column &+ 2) { LazyLayoutPrefetchHost(state, saved, itemProvider) }
    prefetchHost.itemProvider = itemProvider
    prefetchState?.host = prefetchHost
    let modifier = prefetchState.map { modifier.then(TraversablePrefetchStateModifierElement(prefetchState: $0)) } ?? modifier
    SubcomposeLayout(modifier, state: state, file: file, line: line, column: column) { scope, constraints in
        measurePolicy(LazyLayoutMeasureScope(scope, itemProvider(), prefetchHost.saved), constraints)
    }
}
#endif
