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

    public init() { savedStates = [:] }
    fileprivate init(_ savedStates: [AnyHashable: [Int: Any]]) { self.savedStates = savedStates }

    /// Every key it has state for, shown or not. Composition that reads it follows it.
    public var keys: Set<AnyHashable> {
        if _keys == nil { _keys = SnapshotStateSet(Set(registries.keys).union(savedStates.keys)) }
        return _keys!.elements
    }

    /// `rememberSaveable` in `content` has its values again when the same key is shown again. A key can only be shown once at a time.
    public func SaveableStateProvider(_ key: AnyHashable, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
        SwiftMultiplatformRuntime.key(key, file: file, line: line, column: column) {
            let registry = remember(file: file, line: line, column: column) { SaveableStateRegistry(restored: savedStates[key] ?? [:]) }
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry), content: content)
            // After the content, so it is forgotten first: the values are still registered when they are saved.
            _ = remember(file: file, line: line, column: column &+ 1) { Shown(self, key, registry) }
        }
    }

    /// Forgets what is kept for the key. Content that is shown stays as it is, and is not kept when it leaves.
    public func removeState(_ key: AnyHashable) {
        _keys?.remove(key)
        if registries.removeValue(forKey: key) == nil { savedStates[key] = nil }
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
            holder.savedStates[key] = nil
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
        let all: [Any] = holder.performSave().compactMap { key, values in
            canBeSaved(key.base) ? [key.base, SaveableStateRegistry(restored: values).performSavePropertyList()] as [Any] : nil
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
    rememberSaveable(saver: SaveableStateHolder.saver, file: file, line: line, column: column) { SaveableStateHolder() }
}
