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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's EasingTest.android.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

private let ZeroEpsilon = Float(1).ulp * 2
private let OneEpsilon = 1 + Float(1).ulp * 2

/// Google's class EasingTestAndroid.
final class EasingTestAndroid: XCTestCase {
    func testCanSolveCubicForFractionsCloseToZeroOrOne() {
        let curves = [
            CubicBezierEasing(0.4, 0.0, 0.2, 1.0),
            Ease, EaseIn, EaseInBack, EaseInCirc, EaseInCubic, EaseInExpo, EaseInOut, EaseInOutCirc, EaseInOutCubic, EaseInOutExpo,
            EaseInOutQuad, EaseInOutQuart, EaseInOutQuint, EaseInOutSine, EaseInOutQuad, EaseInOutQuart, EaseInOutQuint, EaseInSine,
            EaseOut, EaseOutCirc, EaseOutCubic, EaseOutExpo, EaseOutQuad, EaseOutQuart, EaseOutQuint, EaseOutSine,
        ]

        for (index, curve) in curves.enumerated() {
            // The first failure of a curve says enough; Google's stops at it too.
            var outside: (Float, Float)?
            func check(_ bits: UInt32) {
                let fraction = Float(bitPattern: bits)
                let t = curve.transform(fraction)
                if outside == nil, !(t >= -ZeroEpsilon && t <= OneEpsilon) { outside = (fraction, t) }
            }
            // Test the last 25,000 values < 1.0f
            for i: UInt32 in 0x3f7f9d99...0x3f7fffff { check(i) }
            // Test the first 25,000 values > 0.0f
            for i: UInt32 in 0x0...0x6266 { check(i) }
            // Test a specific value that's known to have caused issues in the past
            check(0x3421b161)
            XCTAssertNil(outside, "f(\(outside?.0 ?? 0)) = \(outside?.1 ?? 0) out of range for curve \(index)")
        }
    }

    func testCanSolveOvershootingCurve() {
        var t = Float.leastNonzeroMagnitude
        for i: UInt32 in 0x3f7f9d99...0x3f7fffff {
            t = max(t, EaseOutBack.transform(Float(bitPattern: i)))
        }
        // Somewhere along the curve we'll end up with a value > 0f
        XCTAssertTrue(t > Float.leastNonzeroMagnitude)
    }
}
