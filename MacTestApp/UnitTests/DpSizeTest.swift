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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's DpSizeTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class DpSizeTest: XCTestCase {
    private func size(_ width: Dp, _ height: Dp) -> DpSize { DpSize(width: width, height: height) }

    func testConstructor() {
        let size = DpSize(width: 5.dp, height: 10.dp)
        XCTAssertEqual(size.width, 5.dp)
        XCTAssertEqual(size.height, 10.dp)
    }

    func testDpSizeTimesInt() {
        XCTAssertEqual(size(2.dp, 2.dp) * 5, size(10.dp, 10.dp))
        XCTAssertEqual(5 * size(2.dp, 2.dp), size(10.dp, 10.dp))
    }

    func testDpSizeTimesFloat() {
        XCTAssertEqual(size(2.dp, 2.dp) * 5.0, size(10.dp, 10.dp))
        XCTAssertEqual(5.0 * size(2.dp, 2.dp), size(10.dp, 10.dp))
    }

    func testDpSizeDivInt() { XCTAssertEqual(size(40.dp, 40.dp) / 4, size(10.dp, 10.dp)) }

    func testDpSizeDivFloat() { XCTAssertEqual(size(40.dp, 40.dp) / 4.0, size(10.dp, 10.dp)) }

    func testSizeCenter() {
        let size = DpSize(width: 10.dp, height: 20.dp)
        XCTAssertEqual(size.center, DpOffset(x: 5.dp, y: 10.dp))
    }

    func testComponents() {
        let size = DpSize(width: 10.dp, height: 20.dp)
        let (w, h) = (size.component1(), size.component2())
        XCTAssertEqual(w, 10.dp)
        XCTAssertEqual(h, 20.dp)
    }

    func testLerp() {
        XCTAssertEqual(lerp(size(1.dp, 2.dp), size(10.dp, 5.dp), 0.0), size(1.dp, 2.dp))
        XCTAssertEqual(lerp(size(1.dp, 2.dp), size(10.dp, 5.dp), 1.0), size(10.dp, 5.dp))
        XCTAssertEqual(lerp(size((-10).dp, (-5).dp), size(10.dp, 5.dp), 0.5), size(0.dp, 0.dp))
    }

    func testDpRectSize() { XCTAssertEqual(DpRect(left: 2.dp, top: 3.dp, right: 12.dp, bottom: 8.dp).size, size(10.dp, 5.dp)) }

    func testIsSpecified() {
        XCTAssertFalse(DpSize.Unspecified.isSpecified)
        XCTAssertTrue(size(1.dp, 1.dp).isSpecified)
    }

    func testIsUnspecified() {
        XCTAssertTrue(DpSize.Unspecified.isUnspecified)
        XCTAssertFalse(size(1.dp, 1.dp).isUnspecified)
    }

    func testTakeOrElseTrue() { XCTAssertTrue(size(1.dp, 1.dp).takeOrElse { DpSize.Unspecified }.isSpecified) }

    func testTakeOrElseFalse() { XCTAssertTrue(DpSize.Unspecified.takeOrElse { size(1.dp, 1.dp) }.isSpecified) }
}

// Left out, Swift cannot express it: testToString, testUnspecifiedToString (`DpSize` is CGSize, which has its description).
