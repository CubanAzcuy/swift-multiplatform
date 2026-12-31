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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's DpOffsetTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class DpOffsetTest: XCTestCase {
    private func offset(_ x: Dp, _ y: Dp) -> DpOffset { DpOffset(x: x, y: y) }

    func testConstructor() {
        let size = DpOffset(x: 5.dp, y: 10.dp)
        XCTAssertEqual(size.x, 5.dp)
        XCTAssertEqual(size.y, 10.dp)
    }

    func testCopy() {
        let position = offset(12.dp, 27.dp)
        XCTAssertEqual(position.copy(), position)
    }

    func testCopyOverwritesX() {
        let position = offset(15.dp, 32.dp)
        let copy = position.copy(x: 59.dp)
        XCTAssertEqual(copy.x, 59.dp)
        XCTAssertEqual(copy.y, 32.dp)
    }

    func testCopyOverwritesY() {
        let position = offset(19.dp, 42.dp)
        let copy = position.copy(y: 67.dp)
        XCTAssertEqual(copy.x, 19.dp)
        XCTAssertEqual(copy.y, 67.dp)
    }

    func testDpOffsetPlusDpOffset() {
        let a = offset(3.dp, 10.dp)
        let b = offset(5.dp, 8.dp)
        XCTAssertEqual(a + b, offset(8.dp, 18.dp))
        XCTAssertEqual(b + a, offset(8.dp, 18.dp))
    }

    func testDpOffsetMinusDpOffset() {
        let a = offset(3.dp, 10.dp)
        let b = offset(5.dp, 8.dp)
        XCTAssertEqual(a - b, offset((-2).dp, 2.dp))
        XCTAssertEqual(b - a, offset(2.dp, (-2).dp))
    }

    func testLerp() {
        let a = offset(3.dp, 10.dp)
        let b = offset(5.dp, 8.dp)
        XCTAssertEqual(lerp(a, b, 0.5), offset(4.dp, 9.dp))
        XCTAssertEqual(lerp(a, b, 0.0), offset(3.dp, 10.dp))
        XCTAssertEqual(lerp(a, b, 1.0), offset(5.dp, 8.dp))
    }

    func testIsSpecified() {
        XCTAssertFalse(DpOffset.Unspecified.isSpecified)
        XCTAssertTrue(offset(1.dp, 1.dp).isSpecified)
    }

    func testIsUnspecified() {
        XCTAssertTrue(DpOffset.Unspecified.isUnspecified)
        XCTAssertFalse(offset(1.dp, 1.dp).isUnspecified)
    }

    func testTakeOrElseTrue() { XCTAssertTrue(offset(1.dp, 1.dp).takeOrElse { DpOffset.Unspecified }.isSpecified) }

    func testTakeOrElseFalse() { XCTAssertTrue(DpOffset.Unspecified.takeOrElse { offset(1.dp, 1.dp) }.isSpecified) }
}

// Left out, Swift cannot express it: testToString, testUnspecifiedToString (`DpOffset` is CGPoint, which has its description).
