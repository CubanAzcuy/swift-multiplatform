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
// Modified for SwiftMultiplatform: translated to Swift. One for each activity's number, as the view models. Views take their entries in the order they are made; the view's id isn't asked.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// What `retain` keeps while Android makes the activity again, for each of its ComposeViews.
final class LifecycleRetainedValuesStoreOwner {
    private var entries: [RetainedValuesStoreEntry] = []

    func getOrCreateRetainedValuesStoreEntry() -> RetainedValuesStoreEntry {
        let entry = entries.first { !$0.isInUse } ?? { let e = RetainedValuesStoreEntry(); entries.append(e); return e }()
        entry.isInUse = true
        return entry
    }
    func onCleared() { entries.forEach { $0.onCleared() }; entries = [] }

    final class RetainedValuesStoreEntry {
        private let store = LifecycleRetainedValuesStore()
        var retainedValuesStore: RetainedValuesStore { store }
        fileprivate(set) var isInUse = false
        private var ending = 0

        func startRetainingExitedValues() {
            ending += 1
            if !store.isRetainingExitedValues { store.startLifecycleTransition() }
        }
        /// `atFrameEnd` runs its block once the content that comes back has taken its values.
        func stopRetainingExitedValues(_ atFrameEnd: (@escaping () -> Void) -> Void) {
            guard store.isRetainingExitedValues else { return }
            ending += 1
            let mine = ending
            atFrameEnd { [weak self] in
                guard let self, mine == self.ending, self.store.isRetainingExitedValues else { return }
                self.store.endLifecycleTransition()
            }
        }
        func onCleared() { ending += 1; store.dispose() }
        func release() { isInUse = false }
    }
}

final class LifecycleRetainedValuesStore: RetainedValuesStore {
    private let delegate = ManagedRetainedValuesStore()
    init() { delegate.onContentEnteredComposition() }
    var isRetainingExitedValues: Bool { delegate.isRetainingExitedValues }
    func startLifecycleTransition() { delegate.onContentExitComposition() }
    func endLifecycleTransition() { delegate.onContentEnteredComposition() }
    func dispose() { delegate.dispose() }
    func consumeExitedValueOrDefault(key: AnyHashable, defaultValue: Any?) -> Any? { delegate.consumeExitedValueOrDefault(key: key, defaultValue: defaultValue) }
    func saveExitingValue(key: AnyHashable, value: Any?) { delegate.saveExitingValue(key: key, value: value) }
    func onContentEnteredComposition() {}
    func onContentExitComposition() {}
}
#endif
