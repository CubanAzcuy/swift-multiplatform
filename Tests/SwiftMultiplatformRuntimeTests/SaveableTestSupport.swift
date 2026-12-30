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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's SaveableTestSupport: Google's StateRestorationTester (ui-test) without a UI.
import XCTest
#if os(Linux)
import Foundation
#endif
@testable import SwiftMultiplatformRuntime

/// Saved state as a property list's bytes and back. On Linux the library has its own `Data`, which Foundation's lists don't know.
func throughBytes(_ saved: [String: Any]) throws -> [String: Any] {
    #if os(WASI)
    // WebAssembly's Foundation refuses every array in a property list, so only what a list does to the types is done: what
    // is restored is checked there, the bytes are not.
    return asRead(saved) as? [String: Any] ?? [:]
    #else
    let bytes = try PropertyListSerialization.data(fromPropertyList: foundationValue(saved), format: .binary, options: 0)
    return ownValue(try PropertyListSerialization.propertyList(from: bytes, format: nil)) as? [String: Any] ?? [:]
    #endif
}

#if os(WASI)
/// As read back from a list: an array of any one type is an array of anything.
private func asRead(_ value: Any) -> Any {
    switch value {
    case let a as [Any]: return a.map(asRead)
    case let o as [String: Any]: return o.mapValues(asRead)
    default: return value
    }
}
#endif

private func foundationValue(_ value: Any) -> Any {
    #if os(Linux)
    switch value {
    case let d as Data: return Foundation.Data([UInt8](d))
    case let a as [Any]: return a.map(foundationValue)
    case let o as [String: Any]: return o.mapValues(foundationValue)
    default: return value
    }
    #else
    return value
    #endif
}

private func ownValue(_ value: Any) -> Any {
    #if os(Linux)
    switch value {
    case let d as Foundation.Data: return Data([UInt8](d))
    case let a as [Any]: return a.map(ownValue)
    case let o as [String: Any]: return o.mapValues(ownValue)
    default: return value
    }
    #else
    return value
    #endif
}

/// Google's `StateRestorationTester` for the mock composition: the values are saved, go through a property list as they would to the
/// system, the content is taken down and made again.
class SaveableCompositionTestCase: CompositionTestCase {
    private(set) var registry = SaveableStateRegistry()
    private let shouldEmitChildren = mutableStateOf(true)

    func setRestorableContent(_ content: @escaping () -> Void) {
        compose { [self] in
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry)) {
                if shouldEmitChildren.value { content() }
            }
        }
    }

    func emulateSavedInstanceStateRestore(file: StaticString = #filePath, line: UInt = #line) {
        advance()
        var saved: [String: Any] = [:]
        do {
            saved = try throughBytes(registry.performSavePropertyList())
        } catch { XCTFail("not a property list: \(error)", file: file, line: line) }
        shouldEmitChildren.value = false
        advance()
        registry = SaveableStateRegistry(propertyList: saved)
        shouldEmitChildren.value = true
        advance()
    }
}
