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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's ActivityRecreationTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
/// Google's recreates an Activity; here StateRestorationTester takes the content away, sends what was saved through bytes and back,
/// and composes it anew. An `IntArray` changed in place is a box with its own saver.
private final class IntBox {
    var value: Int
    init(_ value: Int) { self.value = value }
    static let saver = Saver<IntBox, Int>(save: { (box: IntBox) in box.value }, restore: { IntBox($0) })
}

private struct Count: Equatable { let count: Int }
private let countSaver = Saver<Count, Int>(save: { (it: Count) in it.count }, restore: { Count(count: $0) })

final class ActivityRecreationTest: XCTestCase {
    private func recreation(_ content: @escaping () -> Void, _ test: (_ recreate: () throws -> Void) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            let tester = StateRestorationTester(t)
            try tester.setContent(content)
            try t.waitForIdle()
            try test { try tester.emulateSaveAndRestore() }
        }
    }

    func testValueStoredViaRememberIsLost() throws {
        var array: IntBox!
        try recreation({ array = remember { IntBox(0) } }) { recreate in
            XCTAssertEqual(array.value, 0)
            // change the value
            array.value = 1
            try recreate()
            XCTAssertEqual(array.value, 0)
        }
    }

    func testValueStoredViaRememberSavedInstanceStateRestored() throws {
        var array: IntBox!
        try recreation({ array = rememberSaveable(saver: IntBox.saver) { IntBox(0) } }) { recreate in
            XCTAssertEqual(array.value, 0)
            // change the value, so we can assert this change will be restored
            array.value = 1
            try recreate()
            XCTAssertEqual(array.value, 1)
        }
    }

    /// Two places in one composition, where Google's has two ComposeViews.
    func testValueStoredInTwoViewsBothRestored() throws {
        var array1: IntBox!
        var array2: IntBox!
        try recreation({
            Column {
                Box { array1 = rememberSaveable(saver: IntBox.saver) { IntBox(0) } }
                Box { array2 = rememberSaveable(saver: IntBox.saver) { IntBox(0) } }
            }
        }) { recreate in
            XCTAssertEqual(array1.value, 0)
            XCTAssertEqual(array2.value, 0)
            // change the value, so we can assert this change will be restored
            array1.value = 1
            array2.value = 2
            try recreate()
            XCTAssertEqual(array1.value, 1)
            XCTAssertEqual(array2.value, 2)
        }
    }

    func testValueStoredInMutableStateIsRestored() throws {
        var state: MutableState<Int>!
        try recreation({ state = rememberSaveable { mutableStateOf(0) } }) { recreate in
            XCTAssertEqual(state.value, 0)
            state.value = 1
            try recreate()
            XCTAssertEqual(state.value, 1)
        }
    }

    func testValueStoredInMutableStateInsideSaveableStateHolderIsRestored() throws {
        var state: MutableState<Int>!
        try recreation({
            let holder = rememberSaveableStateHolder()
            holder.SaveableStateProvider(0) { state = rememberSaveable { mutableStateOf(0) } }
        }) { recreate in
            XCTAssertEqual(state.value, 0)
            state.value = 1
            try recreate()
            XCTAssertEqual(state.value, 1)
        }
    }

    func testValueStoredInMutableStateWithCustomSaverInsideSaveableStateHolderIsRestored() throws {
        var state: MutableState<Count>!
        try recreation({
            let holder = rememberSaveableStateHolder()
            holder.SaveableStateProvider(0) {
                state = rememberSaveable(stateSaver: countSaver) { mutableStateOf(Count(count: 0)) }
            }
        }) { recreate in
            XCTAssertEqual(state.value, Count(count: 0))
            state.value = Count(count: 1)
            try recreate()
            XCTAssertEqual(state.value, Count(count: 1))
        }
    }

    func testStateInsidePopupIsRestored() throws {
        var valueInPopup1: Int?
        var valueInPopup2: Int?
        try recreation({
            Popup { valueInPopup1 = rememberSaveable { Int.random(in: .min ... .max) } }
            Popup { valueInPopup2 = rememberSaveable { Int.random(in: .min ... .max) } }
        }) { recreate in
            let initialValueInPopup1 = valueInPopup1
            let initialValueInPopup2 = valueInPopup2
            XCTAssertNotNil(initialValueInPopup1)
            XCTAssertNotNil(initialValueInPopup2)
            XCTAssertNotEqual(initialValueInPopup1, initialValueInPopup2)
            valueInPopup1 = nil
            valueInPopup2 = nil
            try recreate()
            XCTAssertEqual(valueInPopup1, initialValueInPopup1)
            XCTAssertEqual(valueInPopup2, initialValueInPopup2)
        }
    }

    func testStateInsideDialogIsRestored() throws {
        var valueInDialog1: Int?
        var valueInDialog2: Int?
        try recreation({
            Dialog(onDismissRequest: {}) { valueInDialog1 = rememberSaveable { Int.random(in: .min ... .max) } }
            Dialog(onDismissRequest: {}) { valueInDialog2 = rememberSaveable { Int.random(in: .min ... .max) } }
        }) { recreate in
            let initialValueInDialog1 = valueInDialog1
            let initialValueInDialog2 = valueInDialog2
            XCTAssertNotNil(initialValueInDialog1)
            XCTAssertNotNil(initialValueInDialog2)
            XCTAssertNotEqual(initialValueInDialog1, initialValueInDialog2)
            valueInDialog1 = nil
            valueInDialog2 = nil
            try recreate()
            XCTAssertEqual(valueInDialog1, initialValueInDialog1)
            XCTAssertEqual(valueInDialog2, initialValueInDialog2)
        }
    }

    func testMovableContentInAdaptiveLayoutUseCaseIsRestored() throws {
        var array: IntBox!
        var composedAsTabletUi = false
        var isTablet = false
        try recreation({
            let listContent = remember {
                movableContentOf {
                    array = rememberSaveable(saver: IntBox.saver) { IntBox(0) }
                    BasicText("List screen")
                }
            }
            if !isTablet {
                composedAsTabletUi = false
                listContent()
            } else {
                composedAsTabletUi = true
                Row {
                    Box(Modifier.weight(1).fillMaxHeight()) { listContent() }
                    Box(Modifier.weight(1).fillMaxHeight()) { BasicText("Details screen") }
                }
            }
        }) { recreate in
            XCTAssertFalse(composedAsTabletUi)
            XCTAssertEqual(array.value, 0)
            // change the value
            array.value = 1
            isTablet = true // the flag the Activity saves, so that the new one composes a tablet's UI
            try recreate()
            XCTAssertTrue(composedAsTabletUi)
            XCTAssertEqual(array.value, 1)
        }
    }
}
#endif

// Left out:
// - valuesStoredInTwoFragmentsRestored: there are no Fragments.
// - stateStoredViaListSaverOrMapSaverIsRestored, Swift cannot express it: it puts a MutableState itself into the list and the map; a
//   generic MutableState<T> cannot be made again from saved bytes, which do not name T.
