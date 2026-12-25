/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's RestartTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

private func RestartGroup(_ content: @escaping () -> Void) { Composable([content], content) }

private func Repeat(_ count: Int, _ block: @escaping (Int) -> Void) {
    Composable([count, block]) { for i in 0..<count { key(i) { block(i) } } }
}

private var useCountCalled = 0
private var useCount2Called = 0

private func RestartAndSkipTest(_ count: Int, _ data: MutableState<Int>) {
    Composable([count, data]) { RestartAndSkipTest_UseCount(count, data) }
}

private func RestartAndSkipTest_UseCount(_ count: Int, _ data: MutableState<Int>) {
    Composable([count, data]) {
        Text("Data: \(data.value), Count: \(count)")
        useCountCalled += 1
        RestartAndSkipTest_UseCount2(count)
    }
}

private func RestartAndSkipTest_UseCount2(_ count: Int) {
    Composable([count]) {
        Text("Count: \(count)")
        useCount2Called += 1
    }
}

final class RestartTests: CompositionTestCase {
    private let president = Person("George Washington", 57)

    func testRestart_changedClosureIsNotSkipped() {
        let which = mutableStateOf(0)
        func label(_ text: @escaping () -> String) { Composable([text]) { Text(text()) } }
        compose {
            let n = which.value
            label { "\(n)" }
        }
        validate { $0.Text("0") }
        which.value = 1
        expectChanges()
        validate { $0.Text("1") }
    }

    private func presidentSixteen() {
        president.name = "Abraham Lincoln"
        president.age = 52
    }

    func testRestart_PersonModel_lambda() {
        compose {
            RestartGroup {
                Text(self.president.name)
                Text("\(self.president.age)")
            }
        }

        func check() {
            validate { v in
                v.Text(self.president.name)
                v.Text("\(self.president.age)")
            }
        }
        check()

        presidentSixteen()

        expectChanges()
        check()
    }

    func testRestart_PersonModel_lambda_parameters() {
        compose {
            Repeat(5) { _ in
                Text(self.president.name)
                Text("\(self.president.age)")
            }
        }

        func check() {
            validate { v in
                for _ in 0..<5 {
                    v.Text(self.president.name)
                    v.Text("\(self.president.age)")
                }
            }
        }
        check()

        presidentSixteen()

        expectChanges()
        check()
    }

    func testRestart_PersonModel_function() {
        func PersonView() {
            Composable {
                Text(self.president.name)
                Text("\(self.president.age)")
            }
        }

        compose { PersonView() }

        func check() {
            validate { v in
                v.Text(self.president.name)
                v.Text("\(self.president.age)")
            }
        }
        check()

        presidentSixteen()

        expectChanges()
        check()
    }

    func testRestart_State_delete() {
        let state = mutableStateOf(true)

        func ShowSomething() {
            Composable { Text("State = \(state.value)") }
        }

        func ShowView() {
            Composable {
                if state.value {
                    // This is not correct code generation as this should be called in a call function,
                    // however, this tests the assumption that calling a function should produce an item
                    // (a key followed by a group).
                    ShowSomething()
                }
            }
        }

        compose { ShowView() }

        func check() {
            validate { v in
                if state.value {
                    v.Text("State = \(state.value)")
                }
            }
        }
        check()

        state.value = false
        expectChanges()
        check()

        state.value = true
        expectChanges()
        check()
    }

    func testRestart_PersonModel_function_parameters() {
        func PersonView(_ index: Int) {
            Composable([index]) {
                Text("\(index)")
                Text(self.president.name)
                Text("\(self.president.age)")
            }
        }

        compose { Repeat(5) { PersonView($0) } }

        func check() {
            validate { v in
                for index in 0..<5 {
                    v.Text("\(index)")
                    v.Text(self.president.name)
                    v.Text("\(self.president.age)")
                }
            }
        }
        check()

        presidentSixteen()
        expectChanges()
        check()
    }

    // Regression test for b/245806803
    func testRestart_and_skip() {
        let count = mutableStateOf(0)
        let data = mutableStateOf(0)
        useCountCalled = 0
        useCount2Called = 0

        compose { RestartAndSkipTest(count.value, data) }

        XCTAssertEqual(1, useCountCalled)
        XCTAssertEqual(1, useCount2Called)

        validate { v in
            v.Text("Data: \(data.value), Count: \(count.value)")
            v.Text("Count: \(count.value)")
        }

        count.value += 1

        expectChanges()
        revalidate()

        XCTAssertEqual(2, useCountCalled)
        XCTAssertEqual(2, useCount2Called)

        data.value += 1
        expectChanges()
        revalidate()

        XCTAssertEqual(3, useCountCalled)
        XCTAssertEqual(2, useCount2Called)
    }
}
