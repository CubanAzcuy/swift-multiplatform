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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's VelocityTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class VelocityTest: XCTestCase {
    private let velocity1 = Velocity(3, -7)
    private let velocity2 = Velocity(5, 13)

    func testOperatorUnaryMinus() {
        XCTAssertEqual(-velocity1, Velocity(-3, 7))
        XCTAssertEqual(-velocity2, Velocity(-5, -13))
    }

    func testOperatorPlus() {
        XCTAssertEqual(velocity2 + velocity1, Velocity(8, 6))
        XCTAssertEqual(velocity1 + velocity2, Velocity(8, 6))
    }

    func testOperatorMinus() {
        XCTAssertEqual(velocity1 - velocity2, Velocity(-2, -20))
        XCTAssertEqual(velocity2 - velocity1, Velocity(2, 20))
    }

    func testOperatorDivide() { XCTAssertEqual(velocity1 / 10, Velocity(0.3, -0.7)) }

    func testOperatorTimes() { XCTAssertEqual(velocity1 * 10, Velocity(30, -70)) }

    func testOperatorRem() { XCTAssertEqual(velocity1 % 3, Velocity(0, -1)) }

    func testComponents() {
        let (x, y) = (velocity1.component1(), velocity1.component2())
        XCTAssertEqual(x, 3)
        XCTAssertEqual(y, -7)
    }

    func testXy() {
        XCTAssertEqual(velocity1.x, 3)
        XCTAssertEqual(velocity1.y, -7)
    }

    func testOffsetCopy() {
        let offset = Velocity(100, 200)
        XCTAssertEqual(offset.copy(), offset)
    }

    func testOffsetCopyOverwriteX() {
        let offset = Velocity(100, 200)
        let copy = offset.copy(x: 50)
        XCTAssertEqual(copy.x, 50)
        XCTAssertEqual(copy.y, 200)
    }

    func testOffsetCopyOverwriteY() {
        let offset = Velocity(100, 200)
        let copy = offset.copy(y: 300)
        XCTAssertEqual(copy.x, 100)
        XCTAssertEqual(copy.y, 300)
    }
}
