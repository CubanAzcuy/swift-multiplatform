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
// Modified for SwiftMultiplatform: translated to Swift; `Codable` is the serializer.
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// `rememberSaveable` for a `Codable` value.
public func rememberSerializable<T: Codable>(_ inputs: AnyHashable..., file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, init initial: () -> T) -> T {
    let coder = serializableSaver(T.self)
    return rememberSaveableImpl(inputs, file, line, column, save: { value, _ in coder.save(value) }, restore: { ($0 as? Data).flatMap(coder.restore).map { .value($0) } }, initial)
}

/// `rememberSaveable` for a `MutableState` of a `Codable` value.
public func rememberSerializable<T: Codable>(_ inputs: AnyHashable..., file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                             init initial: () -> MutableState<T>) -> MutableState<T> {
    let coder = serializableSaver(T.self)
    return rememberSaveableImpl(inputs, file, line, column, save: { state, _ in coder.save(state.untrackedValue) }, restore: { saved in
        (saved as? Data).flatMap(coder.restore).map { v in .into { $0.value = v; return $0 } }
    }, initial)
}

/// In an array: JSON on its own has no numbers or words at the top on older systems.
private func serializableSaver<T: Codable>(_: T.Type) -> Saver<T, Data> {
    let codec = DefaultSaveableCodec()
    // Compose's serializer throws; here the screen starts from `init`, and the log says why.
    return Saver(save: { do { return try codec.encode([$0]) } catch { NSLog("rememberSerializable: %@", "\(error)"); return nil } },
                 restore: { do { return try codec.decode([T].self, from: $0).first } catch { NSLog("rememberSerializable: %@", "\(error)"); return nil } })
}
