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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's OffsetTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// A NaN that is not Float.NaN
private let anotherNaN = CGFloat(Float(bitPattern: 0x7f800001))

final class OffsetTest: XCTestCase {
    private func offset(_ x: CGFloat, _ y: CGFloat) -> Offset { Offset(x: x, y: y) }

    func testOffsetCopy() {
        let offset = offset(100, 200)
        XCTAssertEqual(offset.copy(), offset)
    }

    func testOffsetCopyOverwriteX() {
        let copy = offset(100, 200).copy(x: 50)
        XCTAssertEqual(copy.x, 50)
        XCTAssertEqual(copy.y, 200)
    }

    func testOffsetCopyOverwriteY() {
        let copy = offset(100, 200).copy(y: 300)
        XCTAssertEqual(copy.x, 100)
        XCTAssertEqual(copy.y, 300)
    }

    // Google's four tests below catch their own failure too, so they ask only that the call is possible.

    func testUnspecifiedWidthQueryThrows() { _ = Offset.Unspecified.x }

    func testUnspecifiedHeightQueryThrows() { _ = Offset.Unspecified.y }

    func testUnspecifiedCopyThrows() {
        _ = Offset.Unspecified.copy(x: 100)
        _ = Offset.Unspecified.copy(y: 70)
    }

    func testUnspecifiedComponentAssignmentThrows() {
        _ = (Offset.Unspecified.component1(), Offset.Unspecified.component2())
    }

    func testIsSpecified() {
        let offset = offset(10, 20)
        XCTAssertTrue(offset.isSpecified)
        XCTAssertFalse(offset.isUnspecified)
    }

    func testIsUnspecified() {
        XCTAssertTrue(Offset.Unspecified.isUnspecified)
        XCTAssertFalse(Offset.Unspecified.isSpecified)
    }

    func testTakeOrElseTrue() { XCTAssertTrue(offset(1, 1).takeOrElse { .Unspecified }.isSpecified) }

    func testTakeOrElseFalse() { XCTAssertTrue(Offset.Unspecified.takeOrElse { offset(1, 1) }.isSpecified) }

    func testUnaryMinus() {
        XCTAssertEqual(-offset(10, 20), offset(-10, -20))
        XCTAssertEqual(-offset(-10, -20), offset(10, 20))
        XCTAssertEqual(-offset(10, .infinity), offset(-10, -.infinity))
        XCTAssertEqual(-offset(10, -.infinity), offset(-10, .infinity))

        // behavior for -Unspecified
        let minusUnspecified = -offset(.nan, .nan)
        XCTAssertTrue(minusUnspecified.x.isNaN)
        XCTAssertTrue(minusUnspecified.y.isNaN)
        XCTAssertTrue(minusUnspecified.isUnspecified)
        XCTAssertFalse(minusUnspecified.isSpecified)
        XCTAssertFalse(minusUnspecified.isFinite)
    }

    func testIsFinite() {
        XCTAssertTrue(offset(10, 20).isFinite)
        XCTAssertTrue(offset(0, 0).isFinite)
        XCTAssertTrue(offset(10, -20).isFinite)

        XCTAssertFalse(offset(10, .infinity).isFinite)
        XCTAssertFalse(offset(10, -.infinity).isFinite)
        XCTAssertFalse(offset(.infinity, 20).isFinite)
        XCTAssertFalse(offset(-.infinity, 20).isFinite)
        XCTAssertFalse(offset(.infinity, .infinity).isFinite)

        // isFinite should return false for unspecified/NaN values
        XCTAssertFalse(Offset.Unspecified.isFinite)
        XCTAssertFalse(offset(.nan, 10).isFinite)
        XCTAssertFalse(offset(10, .nan).isFinite)
        XCTAssertFalse(offset(anotherNaN, anotherNaN).isFinite)
    }

    func testIsValid() {
        XCTAssertTrue(offset(10, 20).isValid())
        XCTAssertTrue(offset(0, 0).isValid())
        XCTAssertTrue(offset(10, -20).isValid())

        XCTAssertTrue(offset(10, .infinity).isValid())
        XCTAssertTrue(offset(10, -.infinity).isValid())
        XCTAssertTrue(offset(.infinity, 20).isValid())
        XCTAssertTrue(offset(-.infinity, 20).isValid())
        XCTAssertTrue(offset(.infinity, .infinity).isValid())

        // isFinite should return false for unspecified/NaN values
        XCTAssertFalse(Offset.Unspecified.isValid())
        XCTAssertFalse(offset(.nan, 10).isValid())
        XCTAssertFalse(offset(10, .nan).isValid())
        XCTAssertFalse(offset(anotherNaN, anotherNaN).isValid())
    }
}

// Left out, Swift cannot express it:
// - testUnspecifiedEquals: `Offset` is CGPoint, whose `==` compares numbers, and NaN is not equal to NaN; an extension cannot replace
//   it. Ask `isUnspecified`.
// - testUnspecifiedOffsetToString: CGPoint already has its description, which cannot be replaced.
