/*
 * Copyright 2018 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's DpTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// `Dp` is CGFloat, so only what we add to it is asked.
final class DpTest: XCTestCase {
    func testDpIntegerConstruction() {
        let dim = 10.dp
        XCTAssertEqual(dim, 10)
    }

    func testDpFloatConstruction() {
        let dim = Float(10).dp
        XCTAssertEqual(dim, 10)
    }

    func testDpDoubleConstruction() {
        let dim = 10.0.dp
        XCTAssertEqual(dim, 10)
    }

    func testHairline() { XCTAssertEqual(Dp.Hairline, 0) }

    func testInfinite() { XCTAssertEqual(Dp.Infinity, Dp(Float.infinity)) }

    func testIsFinite() {
        XCTAssertTrue(1.dp.isFinite)
        XCTAssertFalse(Dp.Unspecified.isFinite)
        XCTAssertFalse(Dp.Infinity.isFinite)
        XCTAssertFalse((-Float.infinity).dp.isFinite)
    }

    func testCoerceIn() {
        XCTAssertEqual(10.dp.coerceIn(0.dp, 20.dp), 10)
        XCTAssertEqual(20.dp.coerceIn(0.dp, 10.dp), 10)
        XCTAssertEqual(0.dp.coerceIn(10.dp, 20.dp), 10)
        // Google's last part, an exception for a range that ends before it begins, cannot be asked: a Swift precondition ends the process.
    }

    func testCoerceAtLeast() {
        XCTAssertEqual(0.dp.coerceAtLeast(10.dp), 10)
        XCTAssertEqual(10.dp.coerceAtLeast(5.dp), 10)
        XCTAssertEqual(10.dp.coerceAtLeast(10.dp), 10)
    }

    func testCoerceAtMost() {
        XCTAssertEqual(100.dp.coerceAtMost(10.dp), 10)
        XCTAssertEqual(10.dp.coerceAtMost(20.dp), 10)
        XCTAssertEqual(10.dp.coerceAtMost(10.dp), 10)
    }

    func testDpRectConstructor() {
        XCTAssertEqual(DpRect(left: 10.dp, top: 5.dp, right: 25.dp, bottom: 15.dp),
                       DpRect(origin: DpOffset(x: 10.dp, y: 5.dp), size: DpSize(width: 15.dp, height: 10.dp)))
    }

    func testDpRectWidth() {
        let dpRect = DpRect(left: 10.dp, top: 5.dp, right: 25.dp, bottom: 15.dp)
        XCTAssertEqual(dpRect.width, 15.dp)
    }

    func testDpRectHeight() {
        let dpRect = DpRect(left: 10.dp, top: 5.dp, right: 25.dp, bottom: 15.dp)
        XCTAssertEqual(dpRect.height, 10.dp)
    }

    func testIsSpecified() {
        XCTAssertFalse(Dp.Unspecified.isSpecified)
        XCTAssertTrue(Dp(1).isSpecified)
    }

    func testIsUnspecified() {
        XCTAssertTrue(Dp.Unspecified.isUnspecified)
        XCTAssertFalse(Dp(1).isUnspecified)
    }

    func testTakeOrElseTrue() { XCTAssertTrue(Dp(1).takeOrElse { Dp.Unspecified }.isSpecified) }

    func testTakeOrElseFalse() { XCTAssertTrue(Dp.Unspecified.takeOrElse { Dp(1) }.isSpecified) }
}

// Left out, `Dp` is CGFloat and these are Swift's own arithmetic: constructor, subtractOperator, addOperator, multiplyOperator,
// multiplyOperatorScalar, divideOperator, divideToScalar, compare, minTest, maxTest, testNegativeZeroEquality.
// Left out, Swift cannot express it: compareDp and testHashCode (`Dp.Unspecified` is NaN, which in Swift is not equal to itself),
// testDpOffsetLerpNegativeZero and testDpSizeLerpNegativeZero (Swift's `==` of numbers takes -0 and 0 as equal, so they ask nothing).
