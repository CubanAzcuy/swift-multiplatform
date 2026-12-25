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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's NewCodeGenTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

private final class StableCounter { var count = 0 }

private struct Phone: Hashable { let area: String, prefix: String, number: String }

private func PhoneView(_ phone: Phone, _ phoneCalled: StableCounter) {
    Composable([phone, phoneCalled]) {
        phoneCalled.count += 1
        Text("\(phone.area.isEmpty ? "" : "(\(phone.area)) ")\(phone.prefix)-\(phone.number)")
    }
}

private func AddView(_ left: Int, _ right: Int, _ addCalled: StableCounter) {
    Composable([left, right, addCalled]) {
        addCalled.count += 1
        Text("\(left) + \(right) = \(left + right)")
    }
}

final class NewCodeGenTests: CompositionTestCase {
    func testStaticComposition() {
        compose {
            Text("Hello world!")
            Linear { Text("Yellow world") }
        }

        validate { v in
            v.Text("Hello world!")
            v.Linear { $0.Text("Yellow world") }
        }
    }

    func testUpdatedComposition() {
        let text1 = mutableStateOf("Hello world!")
        let text2 = mutableStateOf("Yellow world")

        compose {
            Text(text1.value)
            Linear { Text(text2.value) }
        }

        func check() {
            validate { v in
                v.Text(text1.value)
                v.Linear { $0.Text(text2.value) }
            }
        }
        check()

        text1.value = "\(text1.value) (changed)"
        text2.value = "\(text2.value) (changed)"

        expectChanges()
        check()
    }

    func testSingleView() {
        let text = mutableStateOf("Hello world")

        compose { Text(text.value) }

        func check() { validate { $0.Text(text.value) } }
        check()

        text.value = "Salutations!"
        expectChanges()

        check()
    }

    func testViewGroup() {
        let text = mutableStateOf("Hello world")

        compose { Linear { Text(text.value) } }

        func check() { validate { v in v.Linear { $0.Text(text.value) } } }
        check()

        text.value = "Salutations!"
        expectChanges()

        check()
    }

    func testComposableFunctionInvocationOneParameter() {
        let phone = mutableStateOf(Phone(area: "123", prefix: "456", number: "7890"))
        let phoneCalled = StableCounter()
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            PhoneView(phone.value, phoneCalled)
        }

        XCTAssertEqual(1, phoneCalled.count)
        scope?.invalidate()
        advance()
        XCTAssertEqual(1, phoneCalled.count)

        phone.value = Phone(area: "124", prefix: "456", number: "7890")
        advance()
        XCTAssertEqual(2, phoneCalled.count)
    }

    func testComposableFunctionInvocationTwoParameters() {
        let left = mutableStateOf(0)
        let right = mutableStateOf(1)
        let addCalled = StableCounter()
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            AddView(left.value, right.value, addCalled)
        }

        func check() { validate { $0.Text("\(left.value) + \(right.value) = \(left.value + right.value)") } }
        check()
        XCTAssertEqual(1, addCalled.count)

        scope?.invalidate()
        advance()
        check()
        XCTAssertEqual(1, addCalled.count)

        left.value = 1
        advance()
        check()
        XCTAssertEqual(2, addCalled.count)

        scope?.invalidate()
        advance()
        check()
        XCTAssertEqual(2, addCalled.count)

        right.value = 41
        advance()
        check()
        XCTAssertEqual(3, addCalled.count)
    }

    func testMoveComponents() {
        let data = mutableStateOf([1, 2, 3, 4, 5])
        compose {
            Linear {
                for item in data.value {
                    key(item) { Text("\(item) View") }
                }
            }
        }

        func check() {
            validate { v in v.Linear { v in for item in data.value { v.Text("\(item) View") } } }
        }
        check()
        var moved = data.value
        moved.append(moved.removeFirst())
        data.value = moved
        advance()
        check()
    }
}
