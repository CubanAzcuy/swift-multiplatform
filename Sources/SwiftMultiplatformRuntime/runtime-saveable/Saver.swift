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
// Modified for SwiftMultiplatform: translated to Swift; no SaverScope, `canBeSaved` is a function anybody can call.

/// Turns a value into something that can be saved, and back. `save` returning nil saves nothing: `init` runs again next time.
public struct Saver<Original, Saveable> {
    public let save: (Original) -> Saveable?
    public let restore: (Saveable) -> Original?
    public init(save: @escaping (Original) -> Saveable?, restore: @escaping (Saveable) -> Original?) {
        self.save = save
        self.restore = restore
    }
}

/// Saves the value as it is.
public func autoSaver<T>() -> Saver<T, T> { Saver(save: { $0 }, restore: { $0 }) }
