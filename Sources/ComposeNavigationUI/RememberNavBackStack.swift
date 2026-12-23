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
// Modified for MetalCompose: translated to Swift; the keys' types are registered, and the stack is saved as bytes.
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import UIKit
#else
import ComposeFoundation
#endif
import MetalComposeRuntime
import ComposeNavigation

#if canImport(UIKit)
private func raw(_ data: Data) -> [UInt8] { [UInt8](data) }
#else
private typealias Data = ComposeFoundation.Data
private func raw(_ data: Data) -> [UInt8] { data.bytes }
#endif

/// A back stack that survives a rotation and the death of the process.
public func rememberNavBackStack<K: NavKey>(_ elements: K..., file: StaticString = #fileID, line: UInt = #line,
                                            column: UInt = #column) -> NavBackStack {
    let registry = remember(file: file, line: line, column: column) { NavKeyRegistry() }
    registry.register(K.self)
    return rememberNavBackStack(keys: elements.map { AnyNavKey($0) }, registry: registry, file: file, line: line, column: column &+ 1)
}

/// For keys of several types: register each in `registry`.
public func rememberNavBackStack(keys: [AnyNavKey], registry: NavKeyRegistry, file: StaticString = #fileID,
                                 line: UInt = #line, column: UInt = #column) -> NavBackStack {
    let saver = Saver<NavBackStack, [UInt8]>(
        save: { (try? $0.save(using: registry)).map { raw($0) } },
        restore: { try? NavBackStack.restore(from: Data($0), using: registry) })
    return rememberSaveable(saver: saver, file: file, line: line, column: column) { NavBackStack(initial: keys) }.value
}

/// Results handed back between entries (`ResultStoreNavEntryDecorator`), saved with the screen's state.
public func rememberNavResultStore(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> NavResultStore {
    let saver = Saver<NavResultStore, [String: Any]>(
        save: { $0.performSave().mapValues { raw($0) as Any } },
        restore: { saved in NavResultStore.restore(from: saved.compactMapValues { ($0 as? [UInt8]).map { Data($0) } }) })
    return rememberSaveable(saver: saver, file: file, line: line, column: column) { NavResultStore() }.value
}
#endif
