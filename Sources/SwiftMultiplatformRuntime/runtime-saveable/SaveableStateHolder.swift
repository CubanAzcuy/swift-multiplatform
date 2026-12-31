/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; a class anybody can make, not an interface.

/// Keeps the saved state of content that is shown in turn, by its key: pages, tabs.
public final class SaveableStateHolder {
    private var registries: [AnyHashable: SaveableStateRegistry] = [:]
    private var savedStates: [AnyHashable: [Int: Any]]
    private var _keys: SnapshotStateSet<AnyHashable>?
    /// The registry around the holder: what it can keep, the pages' registries can.
    weak var parentSaveableStateRegistry: SaveableStateRegistry?

    #if os(Android)
    /// Gives a page's content what the platform keeps beside its saved values (Compose's SaveableStateRegistryWrapper). Set by the UI.
    public nonisolated(unsafe) static var aroundPage: ((SaveableStateRegistry, () -> Void) -> Void)?
    #endif

    public init() { savedStates = [:] }
    fileprivate init(_ savedStates: [AnyHashable: [Int: Any]]) { self.savedStates = savedStates }

    /// Every key it has state for, shown or not. Composition that reads it follows it.
    public var keys: Set<AnyHashable> {
        if _keys == nil { _keys = SnapshotStateSet(Set(registries.keys).union(savedStates.keys)) }
        return _keys!.elements
    }

    /// `rememberSaveable` in `content` has its values again when the same key is shown again. A key can only be shown once at a time.
    public func SaveableStateProvider(_ key: AnyHashable, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
        keyed(key, file: file, line: line, column: column) {
            let registry = remember(file: file, line: line, column: column) {
                #if os(Android) || os(Linux) || os(WASI)
                precondition((parentSaveableStateRegistry?.canBeSaved(key.base) ?? true) || SaveableStateHolder.writtenName(key) != nil, "Type of the key \(key) is not supported: it can't be saved.")
                #endif
                let page = SaveableStateRegistry(restored: restoredState(key) ?? [:], canBeSaved: { [weak parentSaveableStateRegistry] in
                    parentSaveableStateRegistry?.canBeSaved($0) ?? SwiftMultiplatformRuntime.canBeSaved($0)
                })
                // A page under a registry that leaves refused values out does the same; else it keeps all of them, as in memory they can be.
                page.asks = parentSaveableStateRegistry?.asks ?? false
                return page
            }
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry)) {
                #if os(Android)
                if let around = SaveableStateHolder.aroundPage { around(registry, content) } else { content() }
                #else
                content()
                #endif
            }
            // After the content, so it is forgotten first: the values are still registered when they are saved.
            _ = remember(file: file, line: line, column: column &+ 1) { Shown(self, key, registry) }
        }
    }

    /// Compose's ReusableContent: another key at the same place reuses the nodes. On Apple's platforms it stays a group of its own,
    /// new nodes and all, as what is animated there was tuned with, unless the holder is told otherwise.
    private func keyed(_ key: AnyHashable, file: StaticString, line: UInt, column: UInt, content: () -> Void) {
        #if os(Android) || os(Linux) || os(WASI)
        ReusableContent(key, file: file, line: line, column: column, content: content)
        #else
        if reusesNodes { ReusableContent(key, file: file, line: line, column: column, content: content) }
        else { SwiftMultiplatformRuntime.key(key, file: file, line: line, column: column, content: content) }
        #endif
    }
    /// On Apple's platforms: another key at the same place takes the nodes over, as everywhere else. A lazy layout's items want it.
    public var reusesNodes = false

    /// The string a key is saved as that isn't itself something a property list holds: an enum case without associated values (Compose
    /// saves it, it is Serializable) or a key that says its own name, as a lazy layout's for an item without one (Compose's
    /// DefaultLazyKey, a Parcelable). The holder that is restored knows its keys by these until they are shown again.
    private static func writtenName(_ key: AnyHashable) -> String? {
        if let named = key.base as? StableKeyConvertible { return "SwiftMultiplatform.key:" + named.stableKey }
        let mirror = Mirror(reflecting: key.base)
        guard mirror.displayStyle == .enum, mirror.children.isEmpty else { return nil }
        return "SwiftMultiplatform.enum:\(String(reflecting: type(of: key.base))).\(String(reflecting: key.base))"
    }
    private func restoredState(_ key: AnyHashable) -> [Int: Any]? {
        savedStates[key] ?? SaveableStateHolder.writtenName(key).flatMap { savedStates[AnyHashable($0)] }
    }
    private func forgetRestored(_ key: AnyHashable) {
        savedStates[key] = nil
        if let written = SaveableStateHolder.writtenName(key) { savedStates[AnyHashable(written)] = nil; _keys?.remove(AnyHashable(written)) }
    }

    /// Forgets what is kept for the key. Content that is shown stays as it is, and is not kept when it leaves.
    public func removeState(_ key: AnyHashable) {
        _keys?.remove(key)
        if registries.removeValue(forKey: key) == nil { forgetRestored(key) }
    }

    /// Everything it holds.
    public func performSave() -> [AnyHashable: [Int: Any]] {
        var out = savedStates
        for (k, r) in registries { out[k] = r.performSave() }
        return out.filter { !$0.value.isEmpty }
    }

    private final class Shown: RememberObserver {
        let holder: SaveableStateHolder, key: AnyHashable, registry: SaveableStateRegistry
        init(_ holder: SaveableStateHolder, _ key: AnyHashable, _ registry: SaveableStateRegistry) { self.holder = holder; self.key = key; self.registry = registry }
        func onRemembered() {
            precondition(holder.registries[key] == nil, "Key \(key) was used multiple times")
            holder.forgetRestored(key)
            holder._keys?.insert(key)
            holder.registries[key] = registry
        }
        func onForgotten() {
            guard holder.registries[key] === registry else { return }
            holder.registries[key] = nil
            holder.savedStates[key] = registry.performSave()
        }
    }

    /// Pairs of a key and its values, for keys that can be saved.
    fileprivate static let saver = Saver<SaveableStateHolder, [Any]>(save: { holder in
        let all: [Any] = holder.performSave().compactMap { (key: AnyHashable, values: [Int: Any]) -> Any? in
            var written: Any = key.base
            if !canBeSaved(key.base) {
                guard let name = SaveableStateHolder.writtenName(key) else { return nil }
                written = name
            }
            return [written, SaveableStateRegistry(restored: values).performSavePropertyList()] as [Any]
        }
        return all.isEmpty ? nil : all
    }, restore: { saved in
        var states: [AnyHashable: [Int: Any]] = [:]
        for pair in saved {
            guard let pair = pair as? [Any], pair.count == 2, let key = pair[0] as? AnyHashable, let values = pair[1] as? [String: Any] else { continue }
            states[key] = SaveableStateRegistry.restored(values)
        }
        return SaveableStateHolder(states)
    })
}

/// A holder that is saved with the screen, so the pages have their state again when the app is started again.
public func rememberSaveableStateHolder(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SaveableStateHolder {
    let holder = rememberSaveable(saver: SaveableStateHolder.saver, file: file, line: line, column: column) { SaveableStateHolder() }
    holder.parentSaveableStateRegistry = LocalSaveableStateRegistry.current
    return holder
}
