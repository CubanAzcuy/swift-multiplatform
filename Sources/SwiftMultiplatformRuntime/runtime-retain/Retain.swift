/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

// compose/runtime/runtime-retain: values that outlive their call site's time in the composition.
//
// `retain { }` is `remember { }` whose value can survive leaving the composition: when the call leaves
// while the current RetainedValuesStore is retaining (a back-stack entry that was navigated away from,
// content hidden by RetainedContentHost), the value is kept, and the same call site re-entering gets
// the same instance back. With the default store nothing is kept and `retain` behaves like `remember`.

/// Lifecycle callbacks for retained values (Compose's RetainObserver). All default to nothing.
public protocol RetainObserver: AnyObject {
    /// Created by `retain { }` (once per value).
    func onRetained()
    /// Its call site entered, or re-entered, the composition.
    func onEnteredComposition()
    /// Its call site left the composition; it may come back if the store keeps it.
    func onExitedComposition()
    /// Discarded for good.
    func onRetired()
    /// Created by a composition pass that was abandoned: never used.
    func onUnused()
}

public extension RetainObserver {
    func onRetained() {}
    func onEnteredComposition() {}
    func onExitedComposition() {}
    func onRetired() {}
    func onUnused() {}
}

/// Where values that leave the composition are kept (Compose's RetainedValuesStore).
public protocol RetainedValuesStore: AnyObject {
    /// True while values leaving the composition should be kept for their call site's return.
    var isRetainingExitedValues: Bool { get }
    /// Takes a kept value for `key` (nil if none).
    func consumeExitedValue(forKey key: AnyHashable) -> Any?
    /// Keeps a value that left the composition.
    func saveExitedValue(_ value: Any, forKey key: AnyHashable)
}

/// Never keeps anything: `retain` then behaves like `remember` (the default store).
public final class ForgetfulRetainedValuesStore: RetainedValuesStore {
    public static let shared = ForgetfulRetainedValuesStore()
    public init() {}
    public var isRetainingExitedValues: Bool { false }
    public func consumeExitedValue(forKey key: AnyHashable) -> Any? { nil }
    public func saveExitedValue(_ value: Any, forKey key: AnyHashable) { (value as? RetainObserver)?.onRetired() }
}

/// A store you switch on while content is away (Compose's ManagedRetainedValuesStore).
///
/// ```swift
/// store.enableRetainingExitedValues()     // before the content leaves (e.g. pushing a screen)
/// ...                                     // content composed again: values come back
/// store.disableRetainingExitedValues()    // values nobody took back are retired
/// ```
public final class ManagedRetainedValuesStore: RetainedValuesStore {
    public private(set) var isRetainingExitedValues = false
    private var kept: [AnyHashable: [Any]] = [:]
    public private(set) var isDisposed = false

    public init() {}

    public func enableRetainingExitedValues() {
        precondition(!isDisposed, "store is disposed")
        isRetainingExitedValues = true
    }

    /// Stops keeping exited values and retires the ones still kept.
    public func disableRetainingExitedValues() {
        isRetainingExitedValues = false
        retireAll()
    }

    /// Retires everything; the store can't be used afterwards.
    public func dispose() {
        isDisposed = true
        isRetainingExitedValues = false
        retireAll()
    }

    /// Number of values currently kept.
    public var keptCount: Int { kept.values.reduce(0) { $0 + $1.count } }

    public func consumeExitedValue(forKey key: AnyHashable) -> Any? {
        guard var list = kept[key], !list.isEmpty else { return nil }
        let v = list.removeFirst()
        kept[key] = list.isEmpty ? nil : list
        return v
    }

    public func saveExitedValue(_ value: Any, forKey key: AnyHashable) {
        guard isRetainingExitedValues, !isDisposed else {
            (value as? RetainObserver)?.onRetired()
            return
        }
        kept[key, default: []].append(value)
    }

    private func retireAll() {
        let all = kept.values.flatMap { $0 }
        kept.removeAll()
        for v in all { (v as? RetainObserver)?.onRetired() }
    }
}

/// The store `retain` uses (Compose's LocalRetainedValuesStore). Defaults to forgetful.
public let LocalRetainedValuesStore = staticCompositionLocalOf { ForgetfulRetainedValuesStore.shared as RetainedValuesStore }

/// Identity of a retained value: where it is in the composition, its keys and its type.
struct RetainKey: Hashable {
    let path: Int
    let keys: [AnyHashable]
    let type: ObjectIdentifier
}

final class RetainedHolder: RememberObserver {
    let value: Any
    let key: RetainKey
    weak var store: RetainedValuesStore?
    let restored: Bool

    init(store: RetainedValuesStore, key: RetainKey, calculation: () -> Any) {
        self.store = store
        self.key = key
        if let v = store.consumeExitedValue(forKey: key) {
            value = v
            restored = true
        } else {
            value = calculation()
            restored = false
        }
    }

    func onRemembered() {
        let o = value as? RetainObserver
        if !restored { o?.onRetained() }
        o?.onEnteredComposition()
    }

    func onForgotten() {
        (value as? RetainObserver)?.onExitedComposition()
        if let store, store.isRetainingExitedValues {
            store.saveExitedValue(value, forKey: key)
        } else {
            (value as? RetainObserver)?.onRetired()
        }
    }

    func onAbandoned() {
        if restored, let store {
            store.saveExitedValue(value, forKey: key)   // give it back: the pass that took it was dropped
        } else {
            (value as? RetainObserver)?.onUnused()
        }
    }
}

/// Compose's `retain { }`: like `remember`, but the value survives leaving the composition while the
/// current `LocalRetainedValuesStore` is retaining. Recomputed when `keys` change.
public func retain<T>(_ keys: AnyHashable..., file: StaticString = #fileID, line: UInt = #line,
                      column: UInt = #column, calculation: () -> T) -> T {
    let c = composer()
    let site = siteKey(file, line, column)
    let store = LocalRetainedValuesStore.current
    let key = RetainKey(path: c.currentCompositeKeyHash &* 31 &+ site, keys: keys, type: ObjectIdentifier(T.self))
    let holder = c.rememberImpl(site, keys: keys + [ObjectIdentifier(store)]) {
        RetainedHolder(store: store, key: key, calculation: { calculation() })
    }
    return holder.value as! T
}

/// Provides `store` to `retain` calls in `content`.
public func LocalRetainedValuesStoreProvider(_ store: RetainedValuesStore, file: StaticString = #fileID,
                                             line: UInt = #line, column: UInt = #column, content: () -> Void) {
    CompositionLocalProvider(LocalRetainedValuesStore.provides(store), file: file, line: line, column: column,
                             content: content)
}

/// A ManagedRetainedValuesStore owned by this call site, itself retained in the parent store; disposed
/// when retired (Compose's `retainManagedRetainedValuesStore`).
public func retainManagedRetainedValuesStore(file: StaticString = #fileID, line: UInt = #line,
                                             column: UInt = #column) -> ManagedRetainedValuesStore {
    retain(file: file, line: line, column: column) { ManagedStoreBox() }.store
}

final class ManagedStoreBox: RetainObserver {
    let store = ManagedRetainedValuesStore()
    func onRetired() { store.dispose() }
    func onUnused() { store.dispose() }
}

/// Compose's RetainedContentHost: while `active` is false the content leaves the composition, but the
/// values it retained are kept; when it becomes active again they come back.
public func RetainedContentHost(_ active: Bool, file: StaticString = #fileID, line: UInt = #line,
                                column: UInt = #column, content: () -> Void) {
    let c = composer()
    c.startGroup(siteKey(file, line, column))
    let store = withCallSite(1) { retainManagedRetainedValuesStore(file: file, line: line, column: column) }
    if active {
        withCallSite(2) { LocalRetainedValuesStoreProvider(store, file: file, line: line, column: column, content: content) }
        // After the content took back what it needed, anything left is retired.
        SideEffect { if store.isRetainingExitedValues { store.disableRetainingExitedValues() } }
    } else {
        // Set while composing so it holds when this pass's removals are applied (harmless if abandoned).
        store.enableRetainingExitedValues()
    }
    c.endGroup()
}
