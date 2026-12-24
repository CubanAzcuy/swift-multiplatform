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

/// Values that survive their composition being torn down (Compose's SaveableStateRegistry).
/// Lazy lists keep one per item key, so `rememberSaveable` state comes back when an item scrolls away
/// and back; hosts can also persist `performSave()` output for state restoration.
public final class SaveableStateRegistry {
    private var restored: [Int: Any]
    /// Usually one provider per key: a small array, not a dictionary per key.
    private var providers: [Int: [(token: Int, fn: () -> Any)]] = [:]
    /// Monotonic across `reset`, so a stale token from a previous item never removes a new provider.
    private var nextToken = 0
    private var uuidTokens: [UUID: Int] = [:]

    public init(restored: [Int: Any] = [:]) { self.restored = restored }

    /// Reuses this registry for different content (lazy item recycling): drops providers and restored
    /// values without allocating a new registry.
    public func reset(restored: [Int: Any]) {
        self.restored = restored
        providers.removeAll(keepingCapacity: true)
        uuidTokens.removeAll()
    }

    /// The next restored value of `key`. A key that several entries share (one call site in a loop) holds them all, and
    /// they come back in the order they were registered, as in Compose.
    public func consumeRestored(_ key: Int) -> Any? {
        guard !restored.isEmpty, let value = restored.removeValue(forKey: key) else { return nil }
        guard var list = SaveableStateRegistry.values(value), let first = list.first else { return value }
        list.removeFirst()
        if !list.isEmpty { restored[key] = SaveableStateRegistry.stored(list) }
        return first
    }

    /// How several values of one key are kept: a dictionary, so that it stays a property list.
    private static let listKey = "SwiftMultiplatform.values"
    fileprivate static func values(_ v: Any) -> [Any]? { (v as? [String: Any]).flatMap { $0.count == 1 ? $0[listKey] as? [Any] : nil } }
    fileprivate static func stored(_ list: [Any]) -> Any { list.count == 1 ? list[0] : [listKey: list] }

    func registerToken(_ key: Int, provider: @escaping () -> Any) -> Int {
        nextToken &+= 1
        providers[key, default: []].append((nextToken, provider))
        return nextToken
    }

    func unregisterToken(_ key: Int, _ token: Int) {
        guard var list = providers[key] else { return }
        list.removeAll { $0.token == token }
        providers[key] = list.isEmpty ? nil : list
    }

    public func register(_ key: Int, provider: @escaping () -> Any) -> UUID {
        let id = UUID()
        uuidTokens[id] = registerToken(key, provider: provider)
        return id
    }

    public func unregister(_ key: Int, _ id: UUID) {
        if let t = uuidTokens.removeValue(forKey: id) { unregisterToken(key, t) }
    }

    /// Current values of every registered entry (plus restored values never consumed).
    public func performSave() -> [Int: Any] {
        if providers.isEmpty { return restored }
        var out = restored
        for (key, entries) in providers {
            if !entries.isEmpty { out[key] = SaveableStateRegistry.stored(entries.map { $0.fn() }) }
        }
        return out
    }
}

public let LocalSaveableStateRegistry = staticCompositionLocalOf { nil as SaveableStateRegistry? }

/// Lets a saved value be written back into an object that `init` created (e.g. MutableState).
public protocol RestorableValue: AnyObject {
    var savedValue: Any { get }
    func restore(from saved: Any)
}

extension MutableState: RestorableValue {
    public var savedValue: Any { untrackedValue }
    public func restore(from saved: Any) {
        if let v = saved as? T { value = v }
    }
}

final class SaveableEntry<T>: RememberObserver {
    let value: T
    let key: Int
    private(set) weak var registry: SaveableStateRegistry?
    private var token: Int?

    init(value: T, key: Int, registry: SaveableStateRegistry?) {
        self.value = value
        self.key = key
        self.registry = registry
    }

    func onRemembered() {
        let value = self.value
        token = registry?.registerToken(key) { (value as? RestorableValue)?.savedValue ?? value }
    }

    func onForgotten() {
        if let token { registry?.unregisterToken(key, token) }
        token = nil
    }

    /// Movable content moved under another registry.
    func move(to registry: SaveableStateRegistry?) {
        onForgotten()
        self.registry = registry
        onRemembered()
    }
}

/// A change of registry at one place (a recycled or re-keyed provider) starts over from what the new one saved. Movable
/// content keeps its values and takes them to the new registry, as in Compose.
private func saveableRegistryKey(_ registry: SaveableStateRegistry?, _ c: Composer) -> AnyHashable {
    if c.isInMovableContent { return AnyHashable(1) }
    return registry.map { AnyHashable(ObjectIdentifier($0)) } ?? AnyHashable(0)
}

/// `remember` that survives the composition being disposed or recycled, when a SaveableStateRegistry
/// is provided (lazy list items get one per key). `rememberSaveable { mutableStateOf(false) }` works:
/// the state's value is saved and written back into the new state on restore.
public func rememberSaveable<T>(_ inputs: AnyHashable..., file: StaticString = #fileID, line: UInt = #line,
                                column: UInt = #column, init initial: () -> T) -> T {
    guard let c = Composer.current else { preconditionFailure("rememberSaveable outside composition") }
    let registry = LocalSaveableStateRegistry.current
    let site = siteKey(file, line, column)
    let key = c.currentCompositeKeyHash &* 31 &+ site
    let registryKey = saveableRegistryKey(registry, c)
    let entry = c.rememberImpl(site, keys: inputs + [registryKey]) { () -> SaveableEntry<T> in
        var v = initial()
        if let saved = registry?.consumeRestored(key) {
            if let r = v as? RestorableValue { r.restore(from: saved) } else if let typed = saved as? T { v = typed }
        }
        return SaveableEntry(value: v, key: key, registry: registry)
    }
    if entry.registry !== registry { c.recordSideEffect { entry.move(to: registry) } }
    return entry.value
}

// MARK: - Saver API

/// Converts a value to something the registry can persist and back (Compose's Saver).
public struct Saver<Original, Saveable> {
    public let save: (Original) -> Saveable?
    public let restore: (Saveable) -> Original?
    public init(save: @escaping (Original) -> Saveable?, restore: @escaping (Saveable) -> Original?) {
        self.save = save
        self.restore = restore
    }
}

/// Stores the value as-is (Compose's autoSaver).
public func autoSaver<T>() -> Saver<T, T> { Saver(save: { $0 }, restore: { $0 }) }

/// Saves as an array of property-list values.
public func listSaver<Original>(save: @escaping (Original) -> [Any], restore: @escaping ([Any]) -> Original?) -> Saver<Original, [Any]> {
    Saver(save: save, restore: restore)
}

/// Saves as a string-keyed dictionary.
public func mapSaver<Original>(save: @escaping (Original) -> [String: Any], restore: @escaping ([String: Any]) -> Original?) -> Saver<Original, [String: Any]> {
    Saver(save: save, restore: restore)
}

/// True for values that a property list (and so NSUserActivity / scene state restoration) can hold.
public func canBeSaved(_ value: Any) -> Bool {
    let mirror = Mirror(reflecting: value)
    if mirror.displayStyle == .optional {
        guard let wrapped = mirror.children.first?.value else { return true }   // nil
        return canBeSaved(wrapped)
    }
    #if os(Android) || os(Linux)
    if type(of: value) == [UInt8].self { return true }
    #endif
    switch value {
    case is String, is Int, is Double, is Float, is Bool, is Date, is Data, is Int64, is Int32, is UInt, is CGFloat:
        return true
    case let a as [Any]: return a.allSatisfy(canBeSaved)
    case let d as [String: Any]: return d.values.allSatisfy(canBeSaved)
    default: return false
    }
}

extension SaveableStateRegistry {
    /// `performSave()` restricted to property-list values, ready to put in `NSUserActivity.userInfo`
    /// (keys are launch-stable composite key hashes).
    public func performSavePropertyList() -> [String: Any] {
        var out: [String: Any] = [:]
        for (k, v) in performSave() {
            // Of a shared key, the values up to the first that can't be saved keep their places.
            if let list = SaveableStateRegistry.values(v) {
                let kept = Array(list.prefix(while: canBeSaved))
                if !kept.isEmpty { out[String(k)] = SaveableStateRegistry.stored(kept) }
            } else if canBeSaved(v) { out[String(k)] = v }
        }
        return out
    }

    /// Restored value for `key` without consuming it (for containers that hand it to children lazily).
    func peekRestored(_ key: Int) -> Any? { restored[key] }

    public convenience init(propertyList: [String: Any]) {
        var restored: [Int: Any] = [:]
        for (k, v) in propertyList { if let i = Int(k) { restored[i] = v } }
        self.init(restored: restored)
    }
}

final class SaverEntry<T, S>: RememberObserver {
    let state: MutableState<T>
    let key: Int
    let saver: Saver<T, S>
    private(set) weak var registry: SaveableStateRegistry?
    private var token: UUID?

    init(state: MutableState<T>, key: Int, saver: Saver<T, S>, registry: SaveableStateRegistry?) {
        self.state = state; self.key = key; self.saver = saver; self.registry = registry
    }

    func onRemembered() {
        let state = self.state, saver = self.saver
        token = registry?.register(key) { saver.save(state.untrackedValue) as Any }
    }

    func onForgotten() {
        if let token { registry?.unregister(key, token) }
        token = nil
    }

    /// Movable content moved under another registry.
    func move(to registry: SaveableStateRegistry?) {
        onForgotten()
        self.registry = registry
        onRemembered()
    }
}

/// `rememberSaveable` with a custom Saver; returns a MutableState (Compose's
/// `rememberSaveable(stateSaver = ...) { mutableStateOf(...) }`).
public func rememberSaveable<T, S>(_ inputs: AnyHashable..., saver: Saver<T, S>, file: StaticString = #fileID,
                                   line: UInt = #line, column: UInt = #column, init initial: () -> T) -> MutableState<T> {
    guard let c = Composer.current else { preconditionFailure("rememberSaveable outside composition") }
    let registry = LocalSaveableStateRegistry.current
    let site = siteKey(file, line, column)
    let key = c.currentCompositeKeyHash &* 31 &+ site
    let registryKey = saveableRegistryKey(registry, c)
    let entry = c.rememberImpl(site, keys: inputs + [registryKey]) { () -> SaverEntry<T, S> in
        var v = initial()
        if let saved = registry?.consumeRestored(key) as? S, let r = saver.restore(saved) { v = r }
        return SaverEntry(state: MutableState(v, policy: { areEqual($0, $1) }), key: key, saver: saver, registry: registry)
    }
    if entry.registry !== registry { c.recordSideEffect { entry.move(to: registry) } }
    return entry.state
}

// MARK: - SaveableStateHolder

/// Keeps saved state for content that leaves the composition, per key (navigation entries, tabs, pages).
/// Compose's `rememberSaveableStateHolder()` / `SaveableStateProvider(key)` / `removeState(key)`.
public final class SaveableStateHolder {
    private var registries: [AnyHashable: SaveableStateRegistry] = [:]
    private var saved: [AnyHashable: [Int: Any]] = [:]
    weak var parent: SaveableStateRegistry?

    public init() {}

    func registry(for key: AnyHashable) -> SaveableStateRegistry {
        if let r = registries[key] { return r }
        let r = SaveableStateRegistry(restored: saved.removeValue(forKey: key) ?? [:])
        registries[key] = r
        return r
    }

    /// Called when the keyed content leaves: snapshot its values for the next time it appears.
    func release(_ key: AnyHashable) {
        guard let r = registries.removeValue(forKey: key) else { return }
        saved[key] = r.performSave()
    }

    public func removeState(_ key: AnyHashable) {
        registries[key] = nil
        saved[key] = nil
    }

    /// Everything held, for persisting through the parent registry.
    public func performSave() -> [AnyHashable: [Int: Any]] {
        var out = saved
        for (k, r) in registries { out[k] = r.performSave() }
        return out
    }
}

extension SaveableStateHolder {
    /// Keys that are strings are persisted; values that can't be saved are left out.
    static var saver: Saver<SaveableStateHolder, [String: Any]> {
        Saver(save: { holder in
            var out: [String: Any] = [:]
            for (key, values) in holder.performSave() {
                if let key = key.base as? String { out[key] = SaveableStateRegistry(restored: values).performSavePropertyList() }
            }
            return out
        }, restore: { saved in
            let holder = SaveableStateHolder()
            for (key, values) in saved {
                guard let values = values as? [String: Any] else { continue }
                holder.saved[AnyHashable(key)] = Dictionary(uniqueKeysWithValues: values.compactMap { k, v in Int(k).map { ($0, v) } })
            }
            return holder
        })
    }
}

final class HolderEntryObserver: RememberObserver {
    let holder: SaveableStateHolder
    let key: AnyHashable
    init(_ holder: SaveableStateHolder, _ key: AnyHashable) { self.holder = holder; self.key = key }
    func onRemembered() {}
    func onForgotten() { holder.release(key) }
}

public func rememberSaveableStateHolder(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SaveableStateHolder {
    // Saved with the screen's state, so the pages keep theirs when the process is killed, as in Compose.
    let holder = rememberSaveable(saver: SaveableStateHolder.saver, file: file, line: line, column: column) { SaveableStateHolder() }.value
    holder.parent = LocalSaveableStateRegistry.current
    return holder
}

public extension SaveableStateHolder {
    /// Provides a per-key registry to `content`; state inside comes back when the same key reappears.
    func SaveableStateProvider(_ key: AnyHashable, file: StaticString = #fileID, line: UInt = #line,
                               column: UInt = #column, content: () -> Void) {
        SwiftMultiplatformRuntime.key(key, file: file, line: line, column: column) {
            let c = composer()
            let site = siteKey(file, line, column)
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry(for: key)), content: content)
            // Remembered after the content so it is forgotten first (forgetting runs in reverse):
            // the content's values are still registered when we snapshot them.
            _ = c.rememberImpl(site, keys: []) { HolderEntryObserver(self, key) }
        }
    }
}
