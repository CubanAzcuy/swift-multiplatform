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
            let bytes = try PropertyListSerialization.data(fromPropertyList: registry.performSavePropertyList(), format: .binary, options: 0)
            saved = try PropertyListSerialization.propertyList(from: bytes, format: nil) as? [String: Any] ?? [:]
        } catch { XCTFail("not a property list: \(error)", file: file, line: line) }
        shouldEmitChildren.value = false
        advance()
        registry = SaveableStateRegistry(propertyList: saved)
        shouldEmitChildren.value = true
        advance()
    }
}
