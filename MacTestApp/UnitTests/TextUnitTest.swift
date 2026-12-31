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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's TextUnitTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class TextUnitTest: XCTestCase {
    func testConstructSpFromFloat() {
        check(Float(5).sp, sp: true, unspecified: false, em: false, type: .Sp, value: 5)
    }

    func testConstructSpFromInt() {
        check(5.sp, sp: true, unspecified: false, em: false, type: .Sp, value: 5)
    }

    func testConstructSpFromDouble() {
        check(5.0.sp, sp: true, unspecified: false, em: false, type: .Sp, value: 5)
    }

    func testConstructSpFromFloatExtension() {
        check(Float(5).sp, sp: true, unspecified: false, em: false, type: .Sp, value: 5)
    }

    func testConstructSpFromIntExtension() {
        check(5.sp, sp: true, unspecified: false, em: false, type: .Sp, value: 5)
    }

    func testConstructSpFromDoubleExtension() {
        check(5.0.sp, sp: true, unspecified: false, em: false, type: .Sp, value: 5)
    }

    func testConstructEmFromFloat() {
        check(Float(5).em, sp: false, unspecified: false, em: true, type: .Em, value: 5)
    }

    func testConstructEmFromInt() {
        check(5.em, sp: false, unspecified: false, em: true, type: .Em, value: 5)
    }

    func testConstructEmFromDouble() {
        check(5.0.em, sp: false, unspecified: false, em: true, type: .Em, value: 5)
    }

    func testConstructEmFromFloatExtension() {
        check(Float(5).em, sp: false, unspecified: false, em: true, type: .Em, value: 5)
    }

    func testConstructEmFromIntExtension() {
        check(5.em, sp: false, unspecified: false, em: true, type: .Em, value: 5)
    }

    func testConstructEmFromDoubleExtension() {
        check(5.0.em, sp: false, unspecified: false, em: true, type: .Em, value: 5)
    }

    func testUnspecifiedTypeCheck() {
        check(TextUnit.Unspecified, sp: false, unspecified: true, em: false, type: .Unspecified)
    }

    func testMinusEm() {
        check(-(1.em), sp: false, unspecified: false, em: true, type: .Em, value: -1)
    }

    func testMinusSp() {
        check(-(1.sp), sp: true, unspecified: false, em: false, type: .Sp, value: -1)
    }

    func testDivideAndLerp() {
        check(6.sp / 4, sp: true, unspecified: false, em: false, type: .Sp, value: 1.5)
        check(lerp(2.em, 6.em, 0.25), sp: false, unspecified: false, em: true, type: .Em, value: 3)
    }

    func testMultiplySpFloat() {
        check(2.sp * 3, sp: true, unspecified: false, em: false, type: .Sp, value: 6)
    }

    func testMultiplySpDouble() {
        check(2.sp * 3.0, sp: true, unspecified: false, em: false, type: .Sp, value: 6)
    }

    func testMultiplySpInt() {
        check(2.sp * 3, sp: true, unspecified: false, em: false, type: .Sp, value: 6)
    }

    func testMultiplyFloatSp() {
        check(2 * 3.sp, sp: true, unspecified: false, em: false, type: .Sp, value: 6)
    }

    func testMultiplyDoubleSp() {
        check(2.0 * 3.sp, sp: true, unspecified: false, em: false, type: .Sp, value: 6)
    }

    func testMultiplyIntSp() {
        check(2 * 3.sp, sp: true, unspecified: false, em: false, type: .Sp, value: 6)
    }

    func testMultiplyFloatEm() {
        check(2 * 3.em, sp: false, unspecified: false, em: true, type: .Em, value: 6)
    }

    func testMultiplyDoubleEm() {
        check(2.0 * 3.em, sp: false, unspecified: false, em: true, type: .Em, value: 6)
    }

    func testMultiplyIntEm() {
        check(2 * 3.em, sp: false, unspecified: false, em: true, type: .Em, value: 6)
    }

    func testMultiplyEmFloat() {
        check(2.em * 3, sp: false, unspecified: false, em: true, type: .Em, value: 6)
    }

    func testMultiplyEmDouble() {
        check(2.em * 3.0, sp: false, unspecified: false, em: true, type: .Em, value: 6)
    }

    func testMultiplyEmInt() {
        check(2.em * 3, sp: false, unspecified: false, em: true, type: .Em, value: 6)
    }

    func testCompareSpSp() {
        XCTAssertFalse(1.sp > 2.sp)
        XCTAssertFalse(1.sp >= 2.sp)
        XCTAssertTrue(1.sp < 2.sp)
        XCTAssertTrue(1.sp <= 2.sp)
        XCTAssertFalse(1.sp == 2.sp)
        XCTAssertTrue(2.sp > 1.sp)
        XCTAssertTrue(2.sp >= 1.sp)
        XCTAssertFalse(2.sp < 1.sp)
        XCTAssertFalse(2.sp <= 1.sp)
        XCTAssertFalse(2.sp == 1.sp)
        XCTAssertFalse(2.sp > 2.sp)
        XCTAssertTrue(2.sp >= 2.sp)
        XCTAssertFalse(2.sp < 2.sp)
        XCTAssertTrue(2.sp <= 2.sp)
        XCTAssertTrue(2.sp == 2.sp)
    }

    func testCompareEmEm() {
        XCTAssertFalse(1.em > 2.em)
        XCTAssertFalse(1.em >= 2.em)
        XCTAssertTrue(1.em < 2.em)
        XCTAssertTrue(1.em <= 2.em)
        XCTAssertFalse(1.em == 2.em)
        XCTAssertTrue(2.em > 1.em)
        XCTAssertTrue(2.em >= 1.em)
        XCTAssertFalse(2.em < 1.em)
        XCTAssertFalse(2.em <= 1.em)
        XCTAssertFalse(2.em == 1.em)
        XCTAssertFalse(2.em > 2.em)
        XCTAssertTrue(2.em >= 2.em)
        XCTAssertFalse(2.em < 2.em)
        XCTAssertTrue(2.em <= 2.em)
        XCTAssertTrue(2.em == 2.em)
    }

    func testEqualsSpSp() {
        XCTAssertTrue(2.sp == 2.0.sp)
        XCTAssertFalse(2.sp == 1.0.sp)
    }

    func testEqualsEmEm() {
        XCTAssertTrue(2.em == 2.0.em)
        XCTAssertFalse(2.em == 1.0.em)
    }

    func testEqualsUnspecifiedUnspecified() {
        XCTAssertTrue(TextUnit.Unspecified == TextUnit.Unspecified)
    }

    func testEqualsSpEm() {
        XCTAssertFalse(2.sp == 2.0.em)
        XCTAssertFalse(2.sp == 1.0.em)
    }

    func testEqualsEmSp() {
        XCTAssertFalse(2.em == 2.0.sp)
        XCTAssertFalse(2.em == 1.0.sp)
    }

    func testEqualsSpUnspecified() {
        XCTAssertFalse(2.sp == TextUnit.Unspecified)
    }

    func testEqualsUnspecifiedSp() {
        XCTAssertFalse(TextUnit.Unspecified == 2.sp)
    }

    func testEqualsEmUnspecified() {
        XCTAssertFalse(2.em == TextUnit.Unspecified)
    }

    func testEqualsUnspecifiedEm() {
        XCTAssertFalse(TextUnit.Unspecified == 2.em)
    }

    func testUnspecifiedValueEqualsNan() {
        XCTAssertTrue(TextUnit.Unspecified.value.isNaN)
    }

    func testIsSpecified() {
        XCTAssertFalse(TextUnit.Unspecified.isSpecified)
        XCTAssertTrue(1.sp.isSpecified)
    }

    func testIsUnspecified() {
        XCTAssertTrue(TextUnit.Unspecified.isUnspecified)
        XCTAssertFalse(1.sp.isUnspecified)
    }

    func testTakeOrElseTrue() {
        XCTAssertTrue(1.sp.takeOrElse { TextUnit.Unspecified }.isSpecified)
    }

    func testTakeOrElseFalse() {
        XCTAssertTrue(TextUnit.Unspecified.takeOrElse { 1.sp }.isSpecified)
    }

    private func check(_ it: TextUnit, sp: Bool, unspecified: Bool, em: Bool, type: TextUnitType, value: CGFloat? = nil,
                       file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(it.isSp, sp, file: file, line: line)
        XCTAssertEqual(it.isUnspecified, unspecified, file: file, line: line)
        XCTAssertEqual(it.isEm, em, file: file, line: line)
        XCTAssertEqual(it.type, type, file: file, line: line)
        if let value { XCTAssertEqual(it.value, value, file: file, line: line) }
    }
}

// Left out, Swift cannot express it: these ask for an exception, and ours is a precondition, which ends the process:
// minus_unspecified, multiply_unspecified_float, multiply_unspecified_double, multiply_unspecified_int,
// multiply_float_unspecified, multiply_double_unspecified, multiply_int_unspecified, compare_sp_em, compare_em_sp,
// compare_unspecified_sp, compare_sp_unspecified, compare_unspecified_em, compare_em_unspecified, compare_unspecified_unspecified.
