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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's FloatingPointEqualityTest.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

// What decides skipping is asked: not a number is the same as itself there, as for Compose's `changed(Float)`.
final class FloatingPointEqualityTest: XCTestCase {
    private func assertEqualsWithNanFix<F: BinaryFloatingPoint>(_ a: F, _ b: F, line: UInt = #line) { XCTAssertTrue(areEqual(a, b), "\(a) == \(b) returned false, expected true", line: line) }
    private func assertNotEqualsWithNanFix<F: BinaryFloatingPoint>(_ a: F, _ b: F, line: UInt = #line) { XCTAssertFalse(areEqual(a, b), "\(a) == \(b) returned true, expected false", line: line) }

    func testFloat_arbitraryValueEquality() {
        assertEqualsWithNanFix(12345 as Float, 12345)
        assertEqualsWithNanFix(-98.076 as Float, -98.076)
        assertNotEqualsWithNanFix(12.34 as Float, 12.30)
    }
    func testFloat_inequalityFromLossOfPrecision() { let hundredth: Float = 0.01; assertNotEqualsWithNanFix(0.5, hundredth * 5) }
    func testFloat_nanConstant_equalsItself() { assertEqualsWithNanFix(Float.nan, Float.nan) }
    func testFloat_nonCanonicalNan_equalsItself() {
        let unconventionalNan = Float(bitPattern: 0x7FC0ABCD)
        assertEqualsWithNanFix(unconventionalNan, unconventionalNan)
    }
    func testFloat_negativeZero_doesEqualsPositiveZero() { assertEqualsWithNanFix(-0.0 as Float, 0) }
    func testFloat_negativeZero_equalsNegativeZero() { assertEqualsWithNanFix(-0.0 as Float, -0.0) }
    func testFloat_positiveZero_equalsPositiveZero() { assertEqualsWithNanFix(0 as Float, 0) }
    func testFloat_positiveInfinity_EqualsPositiveInfinity() { assertEqualsWithNanFix(Float.infinity, Float.infinity) }
    func testFloat_negativeInfinity_doesNotEqualPositiveInfinity() { assertNotEqualsWithNanFix(-Float.infinity, Float.infinity) }
    func testFloat_negativeInfinity_equalsNegativeInfinity() { assertEqualsWithNanFix(-Float.infinity, -Float.infinity) }
    func testAValueHoldingNaNIsTheSameAsItself() {
        struct Four: Equatable { var a = Float.nan, b = Float.nan, c = Float.nan, d = Float.nan }
        XCTExpectFailure("060-17: only a bare Double or Float gets the not-a-number rule, a struct holding one differs from itself") {
            XCTAssertTrue(areEqual(Four(), Four()))
        }
    }
    func testDouble_arbitraryValueEquality() {
        assertEqualsWithNanFix(12345 as Double, 12345)
        assertEqualsWithNanFix(-98.076 as Double, -98.076)
        assertNotEqualsWithNanFix(12.34 as Double, 12.30)
    }
    func testDouble_inequalityFromLossOfPrecision() { let hundredth: Double = 0.01; assertNotEqualsWithNanFix(0.5, hundredth * 5) }
    func testDouble_nanConstant_equalsItself() { assertEqualsWithNanFix(Double.nan, Double.nan) }
    func testDouble_nonCanonicalNan_equalsItself() {
        let unconventionalNan = Double(bitPattern: 0x7FF0ABCDEF123456)
        assertEqualsWithNanFix(unconventionalNan, unconventionalNan)
    }
    func testDouble_negativeZero_doesEqualsPositiveZero() { assertEqualsWithNanFix(-0.0 as Double, 0) }
    func testDouble_negativeZero_equalsNegativeZero() { assertEqualsWithNanFix(-0.0 as Double, -0.0) }
    func testDouble_positiveZero_equalsPositiveZero() { assertEqualsWithNanFix(0 as Double, 0) }
    func testDouble_positiveInfinity_EqualsPositiveInfinity() { assertEqualsWithNanFix(Double.infinity, Double.infinity) }
    func testDouble_negativeInfinity_doesNotEqualPositiveInfinity() { assertNotEqualsWithNanFix(-Double.infinity, Double.infinity) }
    func testDouble_negativeInfinity_equalsNegativeInfinity() { assertEqualsWithNanFix(-Double.infinity, -Double.infinity) }
}
