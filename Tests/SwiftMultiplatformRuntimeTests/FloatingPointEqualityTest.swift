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

final class FloatingPointEqualityTest: XCTestCase {
    private func assertEqualsWithNanFix<F: BinaryFloatingPoint>(_ a: F, _ b: F, line: UInt = #line) { XCTAssertTrue(a == b, "\(a) == \(b) returned false, expected true", line: line) }
    private func assertNotEqualsWithNanFix<F: BinaryFloatingPoint>(_ a: F, _ b: F, line: UInt = #line) { XCTAssertFalse(a == b, "\(a) == \(b) returned true, expected false", line: line) }

    func testFloat_arbitraryValueEquality() {
        assertEqualsWithNanFix(12345 as Float, 12345)
        assertEqualsWithNanFix(-98.076 as Float, -98.076)
        assertNotEqualsWithNanFix(12.34 as Float, 12.30)
    }
    func testFloat_inequalityFromLossOfPrecision() { let hundredth: Float = 0.01; assertNotEqualsWithNanFix(0.5, hundredth * 5) }
    func testFloat_nanConstant_doesNotEqualItself() { assertNotEqualsWithNanFix(Float.nan, Float.nan) }
    func testFloat_nonCanonicalNans_areNotEqual() {
        let unconventionalNan = Float(bitPattern: 0x7FC0ABCD)
        assertNotEqualsWithNanFix(unconventionalNan, unconventionalNan)
    }
    func testFloat_negativeZero_doesEqualsPositiveZero() { assertEqualsWithNanFix(-0.0 as Float, 0) }
    func testFloat_negativeZero_equalsNegativeZero() { assertEqualsWithNanFix(-0.0 as Float, -0.0) }
    func testFloat_positiveZero_equalsPositiveZero() { assertEqualsWithNanFix(0 as Float, 0) }
    func testFloat_positiveInfinity_EqualsPositiveInfinity() { assertEqualsWithNanFix(Float.infinity, Float.infinity) }
    func testFloat_negativeInfinity_doesNotEqualPositiveInfinity() { assertNotEqualsWithNanFix(-Float.infinity, Float.infinity) }
    func testFloat_negativeInfinity_equalsNegativeInfinity() { assertEqualsWithNanFix(-Float.infinity, -Float.infinity) }
    func testDouble_arbitraryValueEquality() {
        assertEqualsWithNanFix(12345 as Double, 12345)
        assertEqualsWithNanFix(-98.076 as Double, -98.076)
        assertNotEqualsWithNanFix(12.34 as Double, 12.30)
    }
    func testDouble_inequalityFromLossOfPrecision() { let hundredth: Double = 0.01; assertNotEqualsWithNanFix(0.5, hundredth * 5) }
    func testDouble_nanConstant_doesNotEqualItself() { assertNotEqualsWithNanFix(Double.nan, Double.nan) }
    func testDouble_nonCanonicalNans_areNotEqual() {
        let unconventionalNan = Double(bitPattern: 0x7FF0ABCDEF123456)
        assertNotEqualsWithNanFix(unconventionalNan, unconventionalNan)
    }
    func testDouble_negativeZero_doesEqualsPositiveZero() { assertEqualsWithNanFix(-0.0 as Double, 0) }
    func testDouble_negativeZero_equalsNegativeZero() { assertEqualsWithNanFix(-0.0 as Double, -0.0) }
    func testDouble_positiveZero_equalsPositiveZero() { assertEqualsWithNanFix(0 as Double, 0) }
    func testDouble_positiveInfinity_EqualsPositiveInfinity() { assertEqualsWithNanFix(Double.infinity, Double.infinity) }
    func testDouble_negativeInfinity_doesNotEqualPositiveInfinity() { assertNotEqualsWithNanFix(-Double.infinity, Double.infinity) }
    func testDouble_negativeInfinity_equalsNegativeInfinity() { assertEqualsWithNanFix(-Double.infinity, -Double.infinity) }
}
