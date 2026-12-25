/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's SaveableStateRegistryTest.kt. The registry's keys are numbers, and one value of a key is saved on its own, not in a list of one.
import XCTest
@testable import SwiftMultiplatformRuntime

final class SaveableStateRegistryTest: XCTestCase {
    func testSaveSimpleValue() {
        let registry = createRegistry()

        _ = registry.register(1) { 10 }

        XCTAssertEqual(registry.performSave()[1] as? Int, 10)
    }

    func testUnregisteredValuesAreNotSaved() {
        let registry = createRegistry()

        let entry = registry.register(1) { 10 }
        registry.unregister(1, entry)

        XCTAssertNil(registry.performSave()[1])
    }

    func testRegisterAgainAfterUnregister() {
        let registry = createRegistry()

        let entry = registry.register(1) { "value1" }
        registry.unregister(1, entry)
        _ = registry.register(1) { "value2" }

        XCTAssertEqual(registry.performSave()[1] as? String, "value2")
    }

    func testRegisterMultipleValues() {
        let registry = createRegistry()

        _ = registry.register(1) { Int64(100) }
        let entry = registry.register(2) { 100 }
        _ = registry.register(3) { "value" }
        _ = registry.register(4) { ["item"] }
        registry.unregister(2, entry)

        let saved = registry.performSave()
        XCTAssertEqual(saved[1] as? Int64, 100)
        XCTAssertNil(saved[2])
        XCTAssertEqual(saved[3] as? String, "value")
        XCTAssertEqual(saved[4] as? [String], ["item"])
    }

    func testNullValuesAreNotSaved() {
        let registry = createRegistry()

        _ = registry.register(1) { nil }

        XCTAssertNil(registry.performSave()[1])
    }

    func testRestoreSimpleValues() {
        let registry = createRegistry([1: "value", 2: Float(2)])

        XCTAssertEqual(registry.consumeRestored(1) as? String, "value")
        XCTAssertEqual(registry.consumeRestored(2) as? Float, 2)
    }

    func testRestoreClearsTheStoredValue() {
        let registry = createRegistry([1: "value"])

        XCTAssertEqual(registry.consumeRestored(1) as? String, "value")
        XCTAssertNil(registry.consumeRestored(1))
    }

    func testUnusedRestoredValueSavedAgain() {
        let registry = createRegistry([1: "value"])

        _ = registry.register(2) { 1 }

        let saved = registry.performSave()
        XCTAssertEqual(saved[1] as? String, "value")
        XCTAssertEqual(saved[2] as? Int, 1)
    }

    func testCanBeSavedIsCallingOurCallback() {
        var canBeSavedCalled = false
        let registry = createRegistry {
            canBeSavedCalled = true
            return $0 is String
        }

        XCTAssertFalse(registry.canBeSaved(1))
        XCTAssertTrue(canBeSavedCalled)

        canBeSavedCalled = false
        XCTAssertTrue(registry.canBeSaved("test"))
        XCTAssertTrue(canBeSavedCalled)
    }

    func testRegisteringTheSameKeysTwice() {
        let registry = createRegistry()

        _ = registry.register(1) { Int64(100) }
        _ = registry.register(1) { Int64(200) }

        let restoredRegistry = createRegistry(registry.performSave())
        XCTAssertEqual(restoredRegistry.consumeRestored(1) as? Int64, 100)
        XCTAssertEqual(restoredRegistry.consumeRestored(1) as? Int64, 200)
        XCTAssertNil(restoredRegistry.consumeRestored(1))
    }

    func testRegisteringAndUnregisteringTheSameKeys() {
        let registry = createRegistry()

        _ = registry.register(1) { Int64(1) }
        let entry = registry.register(1) { Int64(2) }
        _ = registry.register(1) { Int64(3) }
        registry.unregister(1, entry)

        let restoredRegistry = createRegistry(registry.performSave())
        XCTAssertEqual(restoredRegistry.consumeRestored(1) as? Int64, 1)
        XCTAssertEqual(restoredRegistry.consumeRestored(1) as? Int64, 3)
    }

    func testARefusedValueIsLeftOutAndKeepsItsPlace() {
        let registry = createRegistry { $0 is String }
        _ = registry.register(1) { 10 }
        _ = registry.register(1) { "b" }
        let restored = createRegistry(registry.performSave())
        XCTAssertNil(restored.consumeRestored(1))
        XCTAssertEqual(restored.consumeRestored(1) as? String, "b")
    }

    private func createRegistry(_ restored: [Int: Any] = [:], canBeSaved: @escaping (Any) -> Bool = { _ in true }) -> SaveableStateRegistry {
        SaveableStateRegistry(restored: restored, canBeSaved: canBeSaved)
    }
}

// Left out:
// - emptyKeysAreNotAllowed, blankKeysAreNotAllowed, singleCharacterKeysAreAllowed: our registry's keys are numbers (the composite key
//   hash), so there is no text to be empty.
// - valueWhichCantBeSavedIsNotAllowed: we leave such a value out instead of failing (an enum in `rememberSaveable` is one Compose can
//   keep and a property list cannot), and a Swift precondition could not be caught.
