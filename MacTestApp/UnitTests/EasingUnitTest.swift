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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's EasingUnitTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class EasingUnitTest: XCTestCase {
    func testCubicBezierStartsAt0() {
        let easing = FastOutSlowInEasing
        XCTAssertEqual(easing.transform(0), 0)
    }

    func testCubicBezierEndsAt1() {
        let easing = FastOutLinearInEasing
        XCTAssertEqual(easing.transform(1), 1.0)
    }

    func testCubicBezierDoesntExceed1() {
        let easing = CubicBezierEasing(0, 0, 0.15, 1)
        XCTAssertTrue(easing.transform(0.999999) <= 1.0)
    }

    func testCubicBezierDoesExceed1() {
        let easing = CubicBezierEasing(0.34, 1.56, 0.64, 1.0)
        XCTAssertGreaterThan(easing.transform(0.6), 1.0)
    }

    func testCubicBezierEquals() {
        let curve1 = CubicBezierEasing(1, 2, 3, 4)
        let curve1Dup = CubicBezierEasing(1, 2, 3, 4)
        let curve2 = CubicBezierEasing(0, 2, 3, 4)
        let curve3 = CubicBezierEasing(1, 0, 3, 4)
        let curve4 = CubicBezierEasing(1, 2, 0, 4)
        let curve5 = CubicBezierEasing(1, 2, 3, 0)
        let curve6 = CubicBezierEasing(4, 3, 2, 1)

        XCTAssertEqual(curve1, curve1Dup)
        XCTAssertNotEqual(curve1, curve2)
        XCTAssertNotEqual(curve1, curve3)
        XCTAssertNotEqual(curve1, curve4)
        XCTAssertNotEqual(curve1, curve5)
        XCTAssertNotEqual(curve1, curve6)

        XCTAssertEqual(curve1.hashValue, curve1Dup.hashValue)
        XCTAssertNotEqual(curve1.hashValue, curve2.hashValue)
        XCTAssertNotEqual(curve1.hashValue, curve3.hashValue)
        XCTAssertNotEqual(curve1.hashValue, curve4.hashValue)
        XCTAssertNotEqual(curve1.hashValue, curve5.hashValue)
        XCTAssertNotEqual(curve1.hashValue, curve6.hashValue)
    }

    func testCanSolveCubicForSmallFractions() {
        let curve = CubicBezierEasing(0.3, 0.0, 0.7, 1.0)

        let testValues: [UInt32] = [
            0x3e800000, // 0.25f
            0x3e000000, // 0.125f
            0x3d800000, // 0.0625f
            0x3a800000, // 0.0009765625f
            0x36000000, // 0.0000019073486328125f
            0x34800000, // 2.384185791015625e-7f
            // Values from here are below the epsilon we use in our computations
            0x34000000, // 1.1920928955078125e-7f
            0x34210fb0, // 1.50000005305628292263e-7f
            0x33800000, // 5.9604644775390625e-8f
            0x33000000, // 2.98023223876953125e-8f
            0x00000000, // 0.0f
        ]
        for i in testValues {
            let t = curve.transform(Float(bitPattern: i))
            XCTAssertTrue(t >= 0.0 && t <= 1.0)
        }
    }
}
