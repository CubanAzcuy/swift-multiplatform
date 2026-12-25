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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's RestorationInVariousScenariosTest.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class RestorationInVariousScenariosTest: SaveableCompositionTestCase {
    private var states: [MutableState<Int>?] = [nil, nil]

    private func twoStatesAre(_ first: Int, _ second: Int, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(states[0]?.value, first, file: file, line: line)
        XCTAssertEqual(states[1]?.value, second, file: file, line: line)
    }

    private func restoreTwoStates(_ content: @escaping () -> Void) {
        setRestorableContent(content)

        twoStatesAre(0, 0)
        states[0]!.value = 1
        states[1]!.value = 2
        // we null it to ensure recomposition happened
        states = [nil, nil]

        emulateSavedInstanceStateRestore()

        twoStatesAre(1, 2)
    }

    func testInsideForLoop() {
        restoreTwoStates { [self] in
            for i in 0...1 {
                states[i] = rememberSaveable { mutableStateOf(0) }
            }
        }
    }

    func testInsideForLoop_withKey() {
        restoreTwoStates { [self] in
            for i in 0...1 {
                key(i) { states[i] = rememberSaveable { mutableStateOf(0) } }
            }
        }
    }

    func testInsideForLoop_withExtraFunction() {
        restoreTwoStates { [self] in
            for i in 0...1 {
                FunctionWithState(i)
            }
        }
    }

    func testChangingLoopCountWithExtraStateAfter() {
        var number = 2
        var stateOutside: MutableState<String>?
        setRestorableContent { [self] in
            for i in 0..<number { states[i] = rememberSaveable { mutableStateOf(0) } }
            stateOutside = rememberSaveable { mutableStateOf("0") }
        }

        states[0]!.value = 1
        states[0] = nil
        stateOutside!.value = "1"
        stateOutside = nil
        number = 1

        emulateSavedInstanceStateRestore()

        XCTAssertEqual(states[0]?.value, 1)
        XCTAssertEqual(stateOutside?.value, "1")
    }

    func testTwoStates() {
        restoreTwoStates { [self] in
            states[0] = rememberSaveable { mutableStateOf(0) }
            states[1] = rememberSaveable { mutableStateOf(0) }
        }
    }

    private func restoreSecondState(_ needFirst: @escaping () -> Void) {
        twoStatesAre(0, 0)
        states[1]!.value = 1
        // we null it to ensure recomposition happened
        states = [nil, nil]
        needFirst()

        emulateSavedInstanceStateRestore()

        XCTAssertNil(states[0])
        XCTAssertEqual(states[1]?.value, 1)
    }

    func testTwoStates_firstStateIsConditional() {
        var needFirst = true
        setRestorableContent { [self] in
            if needFirst {
                states[0] = rememberSaveable { mutableStateOf(0) }
            }
            states[1] = rememberSaveable { mutableStateOf(0) }
        }

        restoreSecondState { needFirst = false }
    }

    func testTwoStates_withExtraFunction() {
        restoreTwoStates { [self] in
            FunctionWithState(0)
            FunctionWithState(1)
        }
    }

    func testTwoStates_withExtraFunction_firstStateIsConditional() {
        var needFirst = true
        setRestorableContent { [self] in
            // Compose's compiler puts a group around the `if`; here `@Composable` salts the call in it, as written out.
            if needFirst {
                withCallSite(1) { FunctionWithState(0) }
            }
            FunctionWithState(1)
        }

        restoreSecondState { needFirst = false }
    }

    private func FunctionWithState(_ index: Int) {
        Composable([index]) { [self] in states[index] = rememberSaveable { mutableStateOf(0) } }
    }
}
