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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's RememberSaveableWithMutableStateTest.kt. A Codable value stands for Android's SavedState.
import XCTest
@testable import SwiftMultiplatformRuntime

final class RememberSaveableWithMutableStateTest: SaveableCompositionTestCase {
    /// One state: set, lose the reference, save and restore.
    private func restore<T>(_ make: @escaping () -> MutableState<T>, _ change: (MutableState<T>) -> Void) -> MutableState<T>? {
        var state: MutableState<T>?
        setRestorableContent { state = make() }

        change(state!)
        // we null it to ensure recomposition happened
        state = nil

        emulateSavedInstanceStateRestore()

        return state
    }

    func testSimpleRestore() {
        let state = restore({ rememberSaveable { mutableStateOf(0) } }) {
            XCTAssertEqual($0.value, 0)
            $0.value = 1
        }
        XCTAssertEqual(state?.value, 1)
    }

    func testSimpleRestoreList() {
        var state: SnapshotStateList<Int>?
        setRestorableContent { state = rememberSaveable { mutableStateListOf(0) } }

        XCTAssertEqual(state![0], 0)
        state![0] = 1
        state = nil

        emulateSavedInstanceStateRestore()

        XCTAssertEqual(state![0], 1)
    }

    func testSimpleRestoreSet() {
        var state: SnapshotStateSet<Int>?
        setRestorableContent { state = rememberSaveable { mutableStateSetOf(0) } }

        XCTAssertTrue(state!.contains(0))
        state!.remove(0)
        state!.insert(1)
        state = nil

        emulateSavedInstanceStateRestore()

        XCTAssertTrue(state!.contains(1))
        XCTAssertFalse(state!.contains(0), "replaced, not added to the initial set")
    }

    func testSimpleSerializable() {
        let state = restore({ rememberSerializable { mutableStateOf([String: Int]()) } }) {
            XCTAssertEqual($0.value, [:])
            $0.value = ["key": 1]
        }
        XCTAssertEqual(state?.value, ["key": 1])
    }

    func testRestoreWithSaver() {
        let state = restore({ rememberSaveable(stateSaver: holderSaver) { mutableStateOf(Holder(0)) } }) {
            XCTAssertEqual($0.value, Holder(0))
            $0.value.value = 1
        }
        XCTAssertEqual(state?.value, Holder(1))
    }

    func testRestoreWithSerializer() {
        let state = restore({ rememberSerializable { mutableStateOf(Holder(0)) } }) {
            XCTAssertEqual($0.value, Holder(0))
            $0.value.value = 1
        }
        XCTAssertEqual(state?.value, Holder(1))
    }

    func testNullableStateRestoresNonNullValue() {
        let state = restore({ rememberSaveable { mutableStateOf(nil as String?) } }) {
            XCTAssertNil($0.value)
            $0.value = "value"
        }
        XCTAssertEqual(state?.value, "value")
    }

    func testNullableStateRestoresNullValue() {
        let state = restore({ rememberSaveable { mutableStateOf("initial" as String?) } }) {
            XCTAssertEqual($0.value, "initial")
            $0.value = nil
        }
        XCTAssertNotNil(state)
        XCTAssertNil(state?.value)
    }

    func testStateSaverReturnsNull() {
        let saver = Saver<String, String>(save: { (_: String) -> String? in nil }, restore: { $0 })
        let state = restore({ rememberSaveable(stateSaver: saver) { mutableStateOf("value") } }) { $0.value = "changed" }
        XCTAssertEqual(state?.value, "value")
    }

    func testNullableSerializableStateRestoresNonNullValue() {
        let state = restore({ rememberSerializable { mutableStateOf(nil as String?) } }) {
            XCTAssertNil($0.value)
            $0.value = "value"
        }
        XCTAssertEqual(state?.value, "value")
    }

    func testNullableSerializableStateRestoresNullValue() {
        let state = restore({ rememberSerializable { mutableStateOf("initial" as String?) } }) {
            XCTAssertEqual($0.value, "initial")
            $0.value = nil
        }
        XCTAssertNotNil(state)
        XCTAssertNil(state?.value)
    }
}
