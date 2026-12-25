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

/// Keeps values from the moment its content leaves the composition until it is back. Turn it off when the content won't come back,
/// and `dispose()` it when nobody needs it any more.
public final class ManagedRetainedValuesStore: RetainedValuesStore {
    private var isEnabled = true, isDisposed = false, isContentComposed = false
    private var keptExitedValues: [AnyHashable: [Any?]] = [:]
    /// The keys as they were first saved. One that was taken back stays listed until all are: nothing is searched.
    private var order: [AnyHashable] = []

    public init() {}

    /// On, and its content isn't composed.
    public var isRetainingExitedValues: Bool { isEnabled && !isContentComposed }
    /// How many values it holds.
    var keptCount: Int { keptExitedValues.values.reduce(0) { $0 + $1.count } }

    public func enableRetainingExitedValues() {
        precondition(!isDisposed, "Cannot call enableRetainingExitedValues on a disposed store")
        isEnabled = true
    }
    /// Values that leave from now on are retired, and so are those it holds.
    public func disableRetainingExitedValues() {
        isEnabled = false
        purgeUnusedExitedValues()
    }
    public func dispose() {
        isDisposed = true
        disableRetainingExitedValues()
    }

    public func onContentExitComposition() {
        if isDisposed { return }
        precondition(isContentComposed, "ManagedValuesStore tried to leave composition twice. Is the store installed in multiple places?")
        precondition(keptExitedValues.isEmpty, "Attempted to start retaining exited values with pending exited values")
        isContentComposed = false
    }
    public func onContentEnteredComposition() {
        if isDisposed { return }
        precondition(!isContentComposed, "ManagedValuesStore tried to enter composition twice. Did you attempt to install the same store multiple times or into two compositions?")
        purgeUnusedExitedValues()
        isContentComposed = true
    }

    private func purgeUnusedExitedValues() {
        var lists: [[Any?]] = []
        for key in order.reversed() { if let list = keptExitedValues.removeValue(forKey: key) { lists.append(list) } }
        let all = lists.reversed().flatMap { $0 }
        keptExitedValues = [:]; order = []
        for v in all { (v as? RetainObserver)?.onRetired() }
    }
    public func consumeExitedValueOrDefault(key: AnyHashable, defaultValue: Any?) -> Any? {
        guard var list = keptExitedValues[key], let last = list.popLast() else { return defaultValue }
        if list.isEmpty { keptExitedValues[key] = nil; if keptExitedValues.isEmpty { order = [] } } else { keptExitedValues[key] = list }
        return last
    }
    public func saveExitingValue(key: AnyHashable, value: Any?) {
        guard isRetainingExitedValues else { (value as? RetainObserver)?.onRetired(); return }
        if keptExitedValues[key] == nil { order.append(key) }
        keptExitedValues[key, default: []].append(value)
    }
}

/// A store that is retained itself where this is called, and disposed when it is retired there.
public func retainManagedRetainedValuesStore(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> ManagedRetainedValuesStore {
    retain(file: file, line: line, column: column) { RetainManagedRetainedValuesStoreWrapper() }.retainedValuesStore
}
private final class RetainManagedRetainedValuesStoreWrapper: RetainObserver {
    let retainedValuesStore = ManagedRetainedValuesStore()
    func onRetired() { retainedValuesStore.dispose() }
    func onUnused() { retainedValuesStore.dispose() }
}
