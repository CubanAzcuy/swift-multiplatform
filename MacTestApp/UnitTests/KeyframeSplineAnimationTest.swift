/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's KeyframeSplineAnimationTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
/// See MonoSplineTest to test the interpolation curves.
final class KeyframeSplineAnimationTest: XCTestCase {
    private func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private func spline(_ build: (KeyframesBuilder<CGPoint>) -> Void) -> AnimationSpec {
        keyframesWithSpline(converter: .point, build)
    }

    private func vectorized(_ build: (KeyframesBuilder<CGPoint>) -> Void) -> VectorizedAnimationSpec {
        spline(build).vectorize(TwoWayConverter<CGPoint>.point)
    }

    private func valueAt(_ animation: VectorizedAnimationSpec, _ millis: Int64, start: CGPoint = .zero,
                         end: CGPoint = CGPoint(x: 2, y: 2)) -> [Float] {
        animation.getValueFromNanos(millis * 1_000_000, initialValue: [Float(start.x), Float(start.y)],
                                    targetValue: [Float(end.x), Float(end.y)], initialVelocity: [0, 0])
    }

    private func velocityAt(_ animation: VectorizedAnimationSpec, _ millis: Int64, start: CGPoint = .zero,
                            end: CGPoint = CGPoint(x: 2, y: 2), initialVelocity: CGPoint = .zero) -> [Float] {
        animation.getVelocityFromNanos(millis * 1_000_000, initialValue: [Float(start.x), Float(start.y)],
                                       targetValue: [Float(end.x), Float(end.y)],
                                       initialVelocity: [Float(initialVelocity.x), Float(initialVelocity.y)])
    }

    func testInterpolatedValues() {
        let animation = vectorized {
            $0.durationMillis = 500

            $0.at(250, point(1, 2))
        }

        XCTAssertEqual([0.5, 1.25], valueAt(animation, 125))
        XCTAssertEqual([4, 10], velocityAt(animation, 125))
        XCTAssertEqual([1.5, 2], valueAt(animation, 375))
        XCTAssertEqual([4, 0], velocityAt(animation, 375))

        XCTAssertEqual([0.5, 1.25], valueAt(animation, 375, start: point(2, 2), end: point(0, 0)))
        XCTAssertEqual([-4, -10], velocityAt(animation, 375, start: point(2, 2), end: point(0, 0)))
    }

    func testInterpolatedValues_periodic() {
        func animation(_ bias: Float?) -> VectorizedAnimationSpec {
            keyframesWithSpline(periodicBias: bias) {
                $0.durationMillis = 1000

                $0.at(500, 1, easing: LinearEasing)
            }.vectorize(TwoWayConverter<Float>.float)
        }
        func startVelocity(_ spec: VectorizedAnimationSpec) -> Float {
            spec.getVelocityFromNanos(1, initialValue: [0], targetValue: [0], initialVelocity: [0])[0]
        }
        func endVelocity(_ spec: VectorizedAnimationSpec) -> Float {
            spec.getVelocityFromNanos(1000 * 1_000_000, initialValue: [0], targetValue: [0], initialVelocity: [0])[0]
        }
        let splineAnimation = animation(nil)
        let splineAnimationBalancedBias = animation(0.5)
        let splineAnimationStartBias = animation(0)
        let splineAnimationEndBias = animation(1)

        let regularV0 = startVelocity(splineAnimation)
        let regularV1 = endVelocity(splineAnimation)
        let balancedV0 = startVelocity(splineAnimationBalancedBias)
        let balancedV1 = endVelocity(splineAnimationBalancedBias)
        let startBiasV0 = startVelocity(splineAnimationStartBias)
        let startBiasV1 = endVelocity(splineAnimationStartBias)
        let endBiasV0 = startVelocity(splineAnimationEndBias)
        let endBiasV1 = endVelocity(splineAnimationEndBias)

        // Periodic splines should have the same velocity at the start and end
        XCTAssertEqual(balancedV0, balancedV1, accuracy: 0.0001)
        XCTAssertEqual(startBiasV0, startBiasV1, accuracy: 0.0001)
        XCTAssertEqual(endBiasV0, endBiasV1, accuracy: 0.001)

        // Balanced periodic spline should have an average velocity from the non-periodic
        let avg = (regularV0 + regularV1) / 2
        // (Google's compares exactly; the last digit depends on the processor.)
        XCTAssertEqual(avg, balancedV0, accuracy: 1e-6)
        XCTAssertEqual(avg, balancedV1, accuracy: 1e-6)

        // Start bias uses the non-periodic end velocity, end bias uses the start one
        XCTAssertEqual(startBiasV1, regularV1, accuracy: 0.00001)
        XCTAssertEqual(endBiasV0, regularV0, accuracy: 0.00001)
    }

    func testMultipleEasing() {
        let animation = vectorized {
            $0.durationMillis = 300

            $0.at(0, point(0, 0), easing: EaseInCubic)
            $0.at(100, point(1, 1), easing: EaseOutCubic)
            $0.at(200, point(2, 2), easing: LinearEasing)
            $0.at(300, point(3, 3), easing: LinearOutSlowInEasing)
        }

        // Initial curve uses EaseInCubic, so we expect the values to be slightly lower
        var valueVector = valueAt(animation, 50)
        XCTAssertTrue(valueVector[0] < 0.5)
        XCTAssertTrue(valueVector[1] < 0.5)

        // EaseOutCubic here, so values are slightly higher
        valueVector = valueAt(animation, 50 + 100)
        XCTAssertTrue(valueVector[0] > (0.5 + 1))
        XCTAssertTrue(valueVector[1] > (0.5 + 1))

        // Linear at the end
        valueVector = valueAt(animation, 50 + 200)
        XCTAssertEqual((0.5 + 2), valueVector[0], accuracy: 0.001)
        XCTAssertEqual((0.5 + 2), valueVector[1], accuracy: 0.001)
    }

    func testPossibleToOverrideStartAndEndValues() {
        let animation = vectorized {
            $0.durationMillis = 500

            $0.at(0, point(0, 0)) // Forcing start to 0f, 0f
            $0.at(250, point(1, 1))
            $0.at(500, point(2, 2)) // Forcing end to 2f, 2f
        }

        let startValue = valueAt(animation, 0, start: point(-1, -1), end: point(-1, -1))
        let endValue = valueAt(animation, 500, start: point(-1, -1), end: point(-1, -1))

        XCTAssertEqual([0, 0], startValue)
        XCTAssertEqual([2, 2], endValue)
    }

    func testInitialVelocityIgnored() {
        let animation = vectorized {
            $0.durationMillis = 500

            $0.at(250, point(1, 1))
        }
        let expectedVelocity: [Float] = [4, 4]
        let velZero = CGPoint.zero
        let velHundred = point(100, 100)

        XCTAssertEqual(expectedVelocity, velocityAt(animation, 0, initialVelocity: velZero))
        XCTAssertEqual(expectedVelocity, velocityAt(animation, 0, initialVelocity: velHundred))

        XCTAssertEqual(expectedVelocity, velocityAt(animation, 10, initialVelocity: velZero))
        XCTAssertEqual(expectedVelocity, velocityAt(animation, 10, initialVelocity: velHundred))
    }

    func testDelay() {
        let animation = vectorized {
            $0.durationMillis = 500
            $0.delayMillis = 100

            $0.at(250, point(1, 1))
        }

        // Value should be equal to initial value during delay
        XCTAssertEqual([0, 0], valueAt(animation, 0, start: .zero))
        XCTAssertEqual([3, 3], valueAt(animation, 50, start: point(3, 3)))
        XCTAssertEqual([5, 5], valueAt(animation, 100, start: point(5, 5)))

        XCTAssertEqual([0.5, 0.5], valueAt(animation, 100 + 125))
        XCTAssertEqual([1, 1], valueAt(animation, 100 + 250))
        XCTAssertEqual([2, 2], valueAt(animation, 100 + 500))
    }

    func testNotEquals1() {
        func spec(_ duration: Int, _ frames: [(Int, CGPoint)]) -> AnimationSpec {
            spline { builder in
                builder.durationMillis = duration
                for frame in frames { builder.at(frame.0, frame.1) }
            }
        }
        XCTAssertNotEqual(spec(400, [(200, point(1, 1))]), spec(401, [(200, point(1, 1))]))
        XCTAssertNotEqual(spec(400, [(200, point(1, -1))]), spec(400, [(200, point(-1, 1))]))
        XCTAssertNotEqual(spec(400, [(200, point(1, 1))]), spec(400, [(201, point(1, 1))]))
        XCTAssertNotEqual(spec(400, [(200, point(1, 1))]), spec(400, [(200, point(1, 1)), (201, point(1, 1))]))
    }
}
#endif

// Left out, Swift cannot express it: testNotEquals0 asks that specs built twice from the same frames are not equal, as Kotlin's objects are
// compared by identity; `AnimationSpec` is an enum, a value.
