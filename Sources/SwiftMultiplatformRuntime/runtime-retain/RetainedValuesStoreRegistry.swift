/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.

/// A store for each child of something that shows one of several: pages, tabs. A child's values are kept while another one is shown.
public final class RetainedValuesStoreRegistry {
    private var isDisposed = false, childStores: [AnyHashable: ManagedRetainedValuesStore] = [:]
    public init() {}

    /// Provides the store of the child `key` to `content`.
    public func LocalRetainedValuesStoreProvider(_ key: AnyHashable, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
        SwiftMultiplatformRuntime.LocalRetainedValuesStoreProvider(getOrCreateRetainedValuesStoreForChild(key), file: file, line: line, column: column, content: content)
    }
    private func getOrCreateRetainedValuesStoreForChild(_ key: AnyHashable) -> RetainedValuesStore {
        precondition(!isDisposed, "Cannot get a RetainedValuesStore after a RetainedValuesStoreRegistry has been disposed.")
        if let s = childStores[key] { return s }
        let s = ManagedRetainedValuesStore()
        childStores[key] = s
        return s
    }
    /// The child won't come back: its values are retired.
    public func clearChild(_ key: AnyHashable) { childStores.removeValue(forKey: key)?.dispose() }
    public func clearChildren(_ predicate: (AnyHashable) -> Bool) { for key in childStores.keys.filter(predicate) { clearChild(key) } }
    public func dispose() { isDisposed = true; clearChildren { _ in true } }
}

public func retainRetainedValuesStoreRegistry(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> RetainedValuesStoreRegistry {
    retain(file: file, line: line, column: column) { RetainedValuesStoreRegistryWrapper() }.retainedValuesStoreRegistry
}
private final class RetainedValuesStoreRegistryWrapper: RetainObserver {
    let retainedValuesStoreRegistry = RetainedValuesStoreRegistry()
    func onRetired() { retainedValuesStoreRegistry.dispose() }
    func onUnused() { retainedValuesStoreRegistry.dispose() }
}
