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

/// What `retain` remembers: the value, and the store it goes to when its call leaves.
final class RetainedValueHolder: RememberObserver {
    let key: AnyHashable, value: Any?
    private(set) var owner: RetainedValuesStore
    private var isNewlyRetained: Bool

    init(key: AnyHashable, value: Any?, owner: RetainedValuesStore, isNewlyRetained: Bool) {
        precondition(!(value is RememberObserver) || value is RetainObserver,
                     "Retained a value that implements RememberObserver but not RetainObserver. To receive the correct callbacks, the retained value must also implement RetainObserver.")
        self.key = key; self.value = value; self.owner = owner; self.isNewlyRetained = isNewlyRetained
    }
    func readopt(under newStore: RetainedValuesStore) { owner = newStore }

    func onRemembered() {
        guard let o = value as? RetainObserver else { return }
        if isNewlyRetained { isNewlyRetained = false; o.onRetained() }
        o.onEnteredComposition()
    }
    func onForgotten() {
        (value as? RetainObserver)?.onExitedComposition()
        owner.saveExitingValue(key: key, value: value)
    }
    func onAbandoned() { (value as? RetainObserver)?.onUnused() }
}
