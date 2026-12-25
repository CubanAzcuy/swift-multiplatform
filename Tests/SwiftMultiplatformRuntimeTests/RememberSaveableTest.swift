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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's RememberSaveableTest.kt and Holder.kt. Our registry is a class and not an interface to delegate to: what a provider gives is read with performSave, which asks every provider.
import XCTest
@testable import SwiftMultiplatformRuntime

struct Holder: Equatable, Codable {
    var value: Int
    init(_ value: Int) { self.value = value }
}

let holderSaver = Saver<Holder, Int>(save: { (holder: Holder) in holder.value }, restore: { Holder($0) })

/// Google's HolderSaver with a Holder that is changed in place.
private final class HolderBox: Equatable {
    var value: Int
    init(_ value: Int) { self.value = value }
    static func == (a: HolderBox, b: HolderBox) -> Bool { a.value == b.value }
    static let saver = Saver<HolderBox, Int>(save: { (holder: HolderBox) in holder.value }, restore: { HolderBox($0) })
}

private final class CodableHolder: Codable, Equatable {
    var value: Int
    init(_ value: Int) { self.value = value }
    static func == (a: CodableHolder, b: CodableHolder) -> Bool { a.value == b.value }
}

final class RememberSaveableTest: SaveableCompositionTestCase {
    /// The values the registry's providers give now.
    private func provided(_ registry: SaveableStateRegistry) -> [Int] { registry.performSave().values.compactMap { $0 as? Int } }

    func testSimpleRestore() {
        var array: MutableState<[Int]>?
        setRestorableContent { array = rememberSaveable { mutableStateOf([0]) } }

        XCTAssertEqual(array?.value, [0])

        array!.value[0] = 1
        // we null it to ensure recomposition happened
        array = nil

        emulateSavedInstanceStateRestore()

        XCTAssertEqual(array?.value, [1])
    }

    func testRestoreWithSaver() {
        var holder: HolderBox?
        setRestorableContent { holder = rememberSaveable(saver: HolderBox.saver) { HolderBox(0) } }

        XCTAssertEqual(holder, HolderBox(0))

        holder!.value = 1
        holder = nil

        emulateSavedInstanceStateRestore()

        XCTAssertEqual(holder, HolderBox(1))
    }

    func testRestoreWithSerializer() {
        var holder: CodableHolder?
        setRestorableContent { holder = rememberSerializable { CodableHolder(0) } }

        XCTAssertEqual(holder, CodableHolder(0))

        holder!.value = 1
        holder = nil

        emulateSavedInstanceStateRestore()

        XCTAssertEqual(holder, CodableHolder(1))
    }

    func testCanBeSavedFromRegistryIsUsed() {
        var canBeSavedCalledWith: Any?
        let own = SaveableStateRegistry(canBeSaved: {
            canBeSavedCalledWith = $0
            return true
        })

        compose {
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(own)) {
                let v = rememberSaveable { 1 }
                XCTAssertEqual(1, v)
            }
        }

        _ = own.performSave()

        XCTAssertEqual(canBeSavedCalledWith as? Int, 1)
    }

    func testProviderProvidesCorrectlySavedValue() {
        setRestorableContent {
            let v = rememberSaveable { 2 }
            XCTAssertEqual(2, v)
        }

        emulateSavedInstanceStateRestore()

        XCTAssertEqual(provided(registry), [2])
    }

    func testProviderProvidesCorrectlySavedValueWithSaver() {
        setRestorableContent {
            _ = rememberSaveable(saver: HolderBox.saver) { HolderBox(4) }
        }

        emulateSavedInstanceStateRestore()

        XCTAssertEqual(provided(registry), [4])
    }

    func testUnregistersFromPrevProviderAndRegistersToTheNewOne() {
        let first = SaveableStateRegistry(), second = SaveableStateRegistry()
        let current = mutableStateOf(first)

        compose {
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(current.value)) {
                let v = rememberSaveable { 1 }
                XCTAssertEqual(1, v)
            }
        }
        let keys = Array(first.performSave().keys)
        XCTAssertEqual(provided(first), [1])

        current.value = second
        advance()

        XCTAssertEqual(provided(first), [], "unregistered from the previous registry")
        XCTAssertEqual(provided(second), [1])
        XCTAssertEqual(Array(second.performSave().keys), keys, "with the same key")
    }

    func testTheLatestPassedSaverIsUsed() {
        var latest = false
        let saver = mutableStateOf(Saver<Int, Int>(save: { (_: Int) in 1 }, restore: { _ in 1 }))

        setRestorableContent { _ = rememberSaveable(saver: saver.value) { 1 } }

        saver.value = Saver(save: { (_: Int) -> Int? in
            latest = true
            return 1
        }, restore: { _ in 1 })

        // Before anything composes again: composing afresh would save with the new saver whatever the holder had kept.
        advance()
        latest = false
        _ = registry.performSave()

        XCTAssertTrue(latest)
    }

    /// Two calls of one expanded body have the same line and column: the call site tells their keys apart.
    func testCodableCallsOfOneExpandedBodyHaveTheirOwnKeys() {
        let saved = CodableSaveableStateRegistry()
        compose {
            CompositionLocalProvider(LocalCodableSaveableStateRegistry.provides(saved)) {
                _ = withCallSite(1) { rememberSaveableCodable(file: "F", line: 1, column: 1) { 1 } }
                _ = withCallSite(2) { rememberSaveableCodable(file: "F", line: 1, column: 1) { 2 } }
            }
        }
        XCTAssertEqual(2, saved.performSave().count)
    }

    func testUnregistersWhenDisposed() {
        let doEmit = mutableStateOf(true)
        setRestorableContent {
            if doEmit.value {
                _ = rememberSaveable { 1 }
            }
        }

        XCTAssertEqual(provided(registry), [1])
        doEmit.value = false
        advance()

        XCTAssertEqual(provided(registry), [])
    }

    func testRestoreCorrectValueAfterInputChanges() {
        var counter = 0
        var composedValue: Int?
        let input = mutableStateOf(0)
        setRestorableContent {
            composedValue = rememberSaveable(input.value) {
                defer { counter += 1 }
                return counter
            }
        }

        XCTAssertEqual(composedValue, 0)
        input.value = 1 // this will reset the state
        advance()

        XCTAssertEqual(composedValue, 1)
        composedValue = nil // clear to make sure the restoration worked

        emulateSavedInstanceStateRestore()

        XCTAssertEqual(composedValue, 1)
    }

    func testChangingInputIsNotAffectingOrderOfRestoration() {
        var counter = 0
        func next() -> Int {
            defer { counter += 1 }
            return counter
        }
        let input = mutableStateOf(0)
        var withInput: Int?
        var withoutInput: String?

        setRestorableContent {
            withInput = rememberSaveable(input.value) { next() }
            withoutInput = rememberSaveable { String(next()) }
        }

        XCTAssertNotNil(withInput)
        withInput = nil
        input.value += 1
        advance()

        XCTAssertNotNil(withInput)
        XCTAssertNotNil(withoutInput)
        let expectedWithInput = withInput, expectedWithoutInput = withoutInput
        withInput = nil
        withoutInput = nil

        emulateSavedInstanceStateRestore()

        XCTAssertEqual(withInput, expectedWithInput)
        XCTAssertEqual(withoutInput, expectedWithoutInput)
    }
}

// Left out:
// - reregisterWhenTheKeyIsChanged, customKey, emptyKeyIsNotUsed: `rememberSaveable(key:)`, which Google has deprecated ("no longer
//   supported"); we have no such parameter.
