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
        let placeables = scope.subcompose(key) { provider.Item(index, key: key) }.map { $0.measure(constraints) }
        cache[index] = placeables
        return placeables
    }

    public func layout(_ width: CGFloat, _ height: CGFloat, alignmentLines: [AlignmentLine: CGFloat] = [:],
                       _ placementBlock: @escaping (PlacementScope) -> Void = { _ in }) -> MeasureResult {
        scope.layout(width, height, alignmentLines: alignmentLines, placementBlock)
    }
}

/// Compose's LazyLayoutPrefetchState (accepted for API parity; prefetching is driven by the built-in layouts).
public final class LazyLayoutPrefetchState {
    public init() {}
}

/// Compose's `LazyLayout(itemProvider, modifier, prefetchState, measurePolicy)`.
public func LazyLayout(itemProvider: @escaping () -> LazyLayoutItemProvider, _ modifier: Modifier = .empty,
                       prefetchState: LazyLayoutPrefetchState? = nil, maxSlotsToRetainForReuse: Int = 7,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       measurePolicy: @escaping (LazyLayoutMeasureScope, Constraints) -> MeasureResult) {
    let state = remember(file: file, line: line, column: column &+ 1) {
        SubcomposeLayoutState(slotReusePolicy: SubcomposeSlotReusePolicy(maxSlotsToRetainForReuse: maxSlotsToRetainForReuse))
    }
    SubcomposeLayout(modifier, state: state, file: file, line: line, column: column) { scope, constraints in
        measurePolicy(LazyLayoutMeasureScope(scope, itemProvider()), constraints)
    }
}
#endif
