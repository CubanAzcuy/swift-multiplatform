/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. An item that can't be saved is an error on Android and Linux, as in Compose;
// on Apple's platforms debug builds stop too, and release builds leave the list out when the screen is saved.

/// Saves a value as a list of things that can be saved. An empty list saves nothing.
public func listSaver<Original>(save: @escaping (Original) -> [Any], restore: @escaping ([Any]) -> Original?) -> Saver<Original, [Any]> {
    listSaver(save: { (_: SaverScope, value: Original) in save(value) }, restore: restore)
}

/// The same with the scope, to ask it `canBeSaved`.
public func listSaver<Original>(save: @escaping (SaverScope, Original) -> [Any], restore: @escaping ([Any]) -> Original?) -> Saver<Original, [Any]> {
    Saver(save: { (scope: SaverScope, value: Original) -> [Any]? in
        let list = save(scope, value)
        // Compose's `require`. Items it keeps as `Serializable` and we can't (an enum) are left out on Apple, as before.
        #if os(Android) || os(Linux) || os(WASI)
        for (index, item) in list.enumerated() { precondition(scope.canBeSaved(item), "item at index \(index) can't be saved: \(item)") }
        #else
        for (index, item) in list.enumerated() {
            requireSaveable(scope.canBeSaved(item) || SavedValue.serializableInCompose(item), "item at index \(index) can't be saved: \(item)")
        }
        #endif
        return list.isEmpty ? nil : list
    }, restore: restore)
}
