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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's IntSizeTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class IntSizeTest: XCTestCase {
    func testConstructor() {
        let size = IntSize(width: 5, height: 10)
        XCTAssertEqual(size.width, 5)
        XCTAssertEqual(size.height, 10)

        let size2 = IntSize(width: Int(Int32.max), height: Int(Int32.min))
        XCTAssertEqual(size2.width, Int(Int32.max))
        XCTAssertEqual(size2.height, Int(Int32.min))
    }

    func testIntSizeTimesInt() {
        XCTAssertEqual(IntSize(2, 2) * 5, IntSize(10, 10))
        XCTAssertEqual(5 * IntSize(2, 2), IntSize(10, 10))
    }

    func testIntSizeDivInt() { XCTAssertEqual(IntSize(40, 40) / 4, IntSize(10, 10)) }

    func testSizeCenter() {
        let size = IntSize(width: 10, height: 20)
        XCTAssertEqual(size.center, IntOffset(5, 10))

        let negativeSize = IntSize(width: -10, height: -20)
        XCTAssertEqual(negativeSize.center, IntOffset(-5, -10))
        // Compose halves with a shift, which rounds down.
        XCTAssertEqual(IntSize(-5, -5).center, IntOffset(-3, -3))
    }

    func testComponents() {
        let size = IntSize(width: 10, height: 20)
        let (w, h) = (size.component1(), size.component2())
        XCTAssertEqual(w, 10)
        XCTAssertEqual(h, 20)
    }

    func testSizeToIntSizeRoundsDown() {
        let size = CGSize(width: 10.8, height: 12.5)
        let intSize = size.toIntSize()
        XCTAssertEqual(intSize.width, 10)
        XCTAssertEqual(intSize.height, 12)
    }

    func testSizeToIntSizeRounded() {
        let size = CGSize(width: 10.8, height: 12.5)
        let intSize = size.roundToIntSize()
        XCTAssertEqual(intSize.width, 11)
        XCTAssertEqual(intSize.height, 13)
    }
}
