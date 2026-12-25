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
// Modified for SwiftMultiplatform: translated to Swift; `save` can take the scope or only the value.

/// What a saver can ask about while it saves (Compose's SaverScope).
public protocol SaverScope {
    /// Whether the registry that gets the result can keep this value.
    func canBeSaved(_ value: Any) -> Bool
}

/// For a saver called by hand, away from a registry.
struct PropertyListSaverScope: SaverScope {
    func canBeSaved(_ value: Any) -> Bool { SwiftMultiplatformRuntime.canBeSaved(value) }
}

/// Turns a value into something that can be saved, and back. `save` returning nil saves nothing: `init` runs again next time.
public struct Saver<Original, Saveable> {
    private let scoped: (SaverScope, Original) -> Saveable?
    public let restore: (Saveable) -> Original?
    public init(save: @escaping (Original) -> Saveable?, restore: @escaping (Saveable) -> Original?) {
        self.scoped = { _, value in save(value) }
        self.restore = restore
    }
    /// Compose's form, whose `save` can ask the scope `canBeSaved`.
    public init(save: @escaping (SaverScope, Original) -> Saveable?, restore: @escaping (Saveable) -> Original?) {
        self.scoped = save
        self.restore = restore
    }
    public func save(_ value: Original) -> Saveable? { scoped(PropertyListSaverScope(), value) }
    public func save(_ value: Original, in scope: SaverScope) -> Saveable? { scoped(scope, value) }
}

/// Saves the value as it is.
public func autoSaver<T>() -> Saver<T, T> { Saver(save: { (value: T) -> T? in value }, restore: { $0 }) }
