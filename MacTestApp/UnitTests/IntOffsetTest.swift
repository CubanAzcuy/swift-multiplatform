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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's IntOffsetTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class IntOffsetTest: XCTestCase {
    func testLerpPosition() {
        let a = IntOffset(3, 10)
        let b = IntOffset(5, 8)
        XCTAssertEqual(lerp(a, b, 0.5), IntOffset(4, 9))
        XCTAssertEqual(lerp(a, b, 0), IntOffset(3, 10))
        XCTAssertEqual(lerp(a, b, 1), IntOffset(5, 8))
    }

    func testPositionMinus() {
        let a = IntOffset(3, 10)
        let b = IntOffset(5, 8)
        XCTAssertEqual(a - b, IntOffset(-2, 2))
        XCTAssertEqual(b - a, IntOffset(2, -2))
    }

    func testPositionPlus() {
        let a = IntOffset(3, 10)
        let b = IntOffset(5, 8)
        XCTAssertEqual(a + b, IntOffset(8, 18))
        XCTAssertEqual(b + a, IntOffset(8, 18))
    }

    func testToOffset() { XCTAssertEqual(IntOffset(3, 10).toOffset(), Offset(x: 3, y: 10)) }
}
