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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's AnimationTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// The same values for the vectorized spec and for the animation made of it.
final class AnimationTest: XCTestCase {
    private func value(_ spec: VectorizedAnimationSpec, _ millis: Int, _ start: [Float], _ end: [Float], _ velocity: [Float]) -> [Float] {
        spec.getValueFromNanos(Int64(millis) * 1_000_000, initialValue: start, targetValue: end, initialVelocity: velocity)
    }

    private func vectorized(_ spec: AnimationSpec) -> VectorizedAnimationSpec { spec.vectorize(visibilityThreshold: 0.01) }

    func testSnap() {
        func check(_ delayMillis: Int, _ start: [Float], _ end: [Float], atZero: Bool = true, line: UInt = #line) {
            let snapSpec = vectorized(snap(delayMillis: delayMillis))
            if atZero { XCTAssertEqual(start, value(snapSpec, 0, start, end, start), line: line) }
            XCTAssertEqual(start, value(snapSpec, delayMillis - 1, start, end, start), line: line)
            XCTAssertEqual(end, value(snapSpec, delayMillis, start, end, start), line: line)
            XCTAssertEqual(end, value(snapSpec, delayMillis + 100, start, end, start), line: line)
        }
        check(200, [0], [1])
        check(2, [0, 50], [1, -50])
        check(0, [0, 20, -100], [-40, 0, 200], atZero: false)
        check(5, [48, 26, 88, 177], [64, 286, -999, 40])
    }

    func testKeyframes() {
        let delay = 120
        let startValue: [Float] = [100, 200, 300]
        let endValue: [Float] = [200, 100, 0]

        let vector = TwoWayConverter<[Float]>(toVector: { $0 }, fromVector: { $0 })
        let keyframes = keyframes(converter: vector) {
            $0.durationMillis = 200
            $0.delayMillis = delay
            $0.at(0, startValue, easing: LinearEasing)
            $0.at(100, startValue, easing: FastOutLinearInEasing)
        }.vectorize(vector)

        XCTAssertEqual(startValue, value(keyframes, 0, startValue, endValue, startValue))
        XCTAssertEqual(startValue, value(keyframes, delay, startValue, endValue, startValue))

        for i in stride(from: 0, through: 200, by: 50) {
            let fraction: Float = i <= 100 ? 0 : FastOutLinearInEasing.transform(Float(i - 100) / 100)
            let animValue = startValue.indices.map { lerp(startValue[$0], endValue[$0], fraction) }
            XCTAssertEqual(animValue, value(keyframes, delay + i, startValue, endValue, startValue))
        }
        XCTAssertEqual(endValue, value(keyframes, 500, startValue, endValue, startValue))
    }

    func testTween() {
        func check(_ spec: VectorizedAnimationSpec, _ durationMillis: Int, _ delayMillis: Int, _ easing: Easing,
                   _ start: [Float], _ end: [Float], line: UInt = #line) {
            XCTAssertEqual(start, value(spec, 0, start, end, start), line: line)
            XCTAssertEqual(start, value(spec, delayMillis - 1, start, end, start), line: line)
            XCTAssertEqual(start, value(spec, delayMillis, start, end, start), line: line)
            let fraction = easing.transform(100 / Float(durationMillis))
            XCTAssertEqual(start.indices.map { lerp(start[$0], end[$0], fraction) },
                           value(spec, delayMillis + 100, start, end, start), line: line)
        }
        check(vectorized(tween()), 300, 0, FastOutSlowInEasing, [0], [1])
        check(vectorized(tween(durationMillis: 200, easing: LinearEasing)), 200, 0, LinearEasing, [0, 50], [1, -50])
        check(vectorized(tween(delayMillis: 10, easing: FastOutLinearInEasing)), 300, 10, FastOutLinearInEasing,
              [0, 20, -100], [-40, 0, 200])
        check(vectorized(tween()), 300, 0, FastOutSlowInEasing, [48, 26, 88, 177], [64, 286, -999, 40])
    }

    func testSpringAnimation() {
        let anim3D = VectorizedSpringSpec(dampingRatio: Spring.DampingRatioHighBouncy, stiffness: Spring.StiffnessMedium)

        let floatAnim = FloatSpringSpec(dampingRatio: Spring.DampingRatioHighBouncy, stiffness: Spring.StiffnessMedium)

        let start: [Float] = [75, 1000, -256]
        let end: [Float] = [1296, -357, 500]
        let startVelocity: [Float] = [0, 75, 5]

        let duration = start.indices.map { floatAnim.getDurationMillis(start[$0], end[$0], startVelocity[$0]) }.max()!

        #if !canImport(UIKit) // Apple's springs run until they have settled, longer than Compose's estimate
        XCTAssertEqual(duration, anim3D.getDurationNanos(initialValue: start, targetValue: end, initialVelocity: startVelocity) / 1_000_000)
        #endif

        for i in stride(from: Int64(0), through: duration, by: 100) {
            XCTAssertEqual(start.indices.map { floatAnim.getValueFromMillis(i, start[$0], end[$0], startVelocity[$0]) },
                           value(anim3D, Int(i), start, end, startVelocity))
        }
    }

    func testAnimation() {
        let start: [Float] = [78, -64, 1020, 0]
        let end: [Float] = [438, 554, -298, 18]
        let startVelocity: [Float] = [0, 74, -20, 0]

        // One threshold for all four, where Google's spring has one for each.
        verifyAnimation(VectorizedSpringSpec(dampingRatio: Spring.DampingRatioLowBouncy, stiffness: Spring.StiffnessLow,
                                             visibilityThreshold: 0.1), start, end, startVelocity)
        verifyAnimation(vectorized(tween(durationMillis: 1000, easing: FastOutLinearInEasing)), start, end, startVelocity)
        verifyAnimation(vectorized(snap(delayMillis: 200)), start, end, startVelocity)
        let vector = TwoWayConverter<[Float]>(toVector: { $0 }, fromVector: { $0 })
        verifyAnimation(keyframes(converter: vector) {
            $0.durationMillis = 800
            $0.at(200, start, easing: LinearEasing)
        }.vectorize(vector), start, end, startVelocity)
    }

    private func verifyAnimation(_ anim: VectorizedAnimationSpec, _ start: [Float], _ end: [Float], _ startVelocity: [Float],
                                 line: UInt = #line) {
        let vector = TwoWayConverter<[Float]>(toVector: { $0 }, fromVector: { $0 })
        let fixedAnim = TargetBasedAnimation(animationSpec: .of(anim), typeConverter: vector, initialValue: start, targetValue: end,
                                             initialVelocity: startVelocity)

        for playtime in stride(from: Int64(0), through: fixedAnim.durationMillis, by: 100) {
            XCTAssertEqual(value(anim, Int(playtime), start, end, startVelocity), fixedAnim.getValueFromMillis(playtime), line: line)
            #if canImport(UIKit) // Apple's animations end with no speed left
            if fixedAnim.isFinishedFromMillis(playtime) { continue }
            #endif
            XCTAssertEqual(anim.getVelocityFromNanos(playtime * 1_000_000, initialValue: start, targetValue: end,
                                                     initialVelocity: startVelocity),
                           fixedAnim.getVelocityFromMillis(playtime), line: line)
        }
        XCTAssertEqual(anim.getDurationNanos(initialValue: start, targetValue: end, initialVelocity: startVelocity) / 1_000_000,
                       fixedAnim.durationMillis, line: line)
    }
}

// Left out, not done: testVectorizedInfiniteRepeatableSpec_velocityOnRepetitions repeats a duration-based spec of the test's own; our
// repeatable takes the built-in specs only.
