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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's PhysicsAnimationTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Google's SpringSimulation is our SpringSolution.
final class PhysicsAnimationTest: XCTestCase {
    private func toSpring(_ spec: FloatSpringSpec, _ end: Float, _ start: Float, _ velocity: Float,
                          _ playTime: Int64) -> (value: Float, velocity: Float) {
        let state = SpringSolution(stiffness: spec.stiffness, dampingRatio: spec.dampingRatio)
            .state(x0: Double(start - end), v0: Double(velocity), t: Double(playTime) / 1000)
        return (end + Float(state.x), Float(state.v))
    }

    private func animation(_ spec: AnimationSpec, _ start: Float, _ end: Float, _ velocity: Float) -> TargetBasedAnimation<Float> {
        TargetBasedAnimation(animationSpec: spec, typeConverter: .float, initialValue: start, targetValue: end, initialVelocity: velocity)
    }

    func testVelocityCalculation() {
        let animation = FloatSpringSpec()
        let start: Float = 200
        let end: Float = 500
        let playTime: Int64 = 150
        let velocity = animation.getVelocityFromMillis(playTime, start, end, 0)

        let expectedVelocity = toSpring(animation, end, start, 0, playTime).velocity
        XCTAssertEqual(velocity, expectedVelocity)
        XCTAssertEqual(velocity, 202.43, accuracy: 0.1, "worked out from the equation of a critically damped spring")
    }

    func testVelocityCalculationForInts() {
        let start = 200
        let end = 500
        let playTime: Int64 = 150
        let animation = TargetBasedAnimation(animationSpec: spring(), typeConverter: .int, initialValue: start, targetValue: end,
                                             initialVelocity: 0)
        let velocity = animation.getVelocityFromMillis(playTime)

        let expected = toSpring(FloatSpringSpec(), Float(end), Float(start), 0, playTime).velocity
        XCTAssertEqual(velocity, TwoWayConverter<Int>.int.fromVector([expected]))
    }

    func testAnimationWithoutRangePreservesVelocity() {
        let start1: Float = 200
        let end1: Float = 500

        let interruptionTime: Int64 = 150
        let first = animation(spring(), start1, end1, 0)
        let interruptionValue = first.getValueFromMillis(interruptionTime)
        let interruptionVelocity = first.getVelocityFromMillis(interruptionTime)

        let start2 = interruptionValue
        let end2 = interruptionValue
        let animation2 = animation(spring(), start2, end2, interruptionVelocity)

        let playTime: Int64 = 15
        let resultValue = animation2.getValueFromMillis(playTime)
        let resultVelocity = animation2.getVelocityFromMillis(playTime)

        let motion = toSpring(FloatSpringSpec(), end2, start2, interruptionVelocity, playTime)
        XCTAssertEqual(resultValue, motion.value)
        XCTAssertEqual(resultVelocity, motion.velocity)
    }

    private func checkDuration(_ dampingRatio: Float, line: UInt = #line) {
        let startValue: Float = 100
        let endValue: Float = 0
        let startVelocity: Float = 3000
        let stiffness: Float = 100
        let delta = 1.0

        let spec = FloatSpringSpec(dampingRatio: dampingRatio, stiffness: stiffness, visibilityThreshold: 1)
        let wrapper = animation(.of(spec), startValue, endValue, startVelocity)

        XCTAssertEqual(estimateAnimationDurationMillis(stiffness: Double(stiffness), dampingRatio: Double(dampingRatio),
                                                       initialVelocity: Double(startVelocity), initialDisplacement: Double(startValue),
                                                       delta: delta),
                       wrapper.durationMillis, line: line)
    }

    func testCriticallydampedDuration() { checkDuration(1) }

    func testOverdampedDuration() { checkDuration(5) }

    func testUnderdampedDuration() { checkDuration(0.5) }

    func testEndSnapping() {
        let animation = animation(spring(), 0, 100, 0)
        XCTAssertEqual(0, animation.getVelocityVectorFromMillis(animation.durationMillis)[0])
        XCTAssertEqual(100, animation.getValueFromMillis(animation.durationMillis))
    }

    func testDurationWithZeroDampingRatio() {
        #if !canImport(UIKit) // Apple's springs are searched for their end, up to 30 s
        let initial: [Float] = [100]
        let target: [Float] = [0]
        let velocity: [Float] = [0]
        let infiniteSpringAnimation = VectorizedSpringSpec(dampingRatio: 0, stiffness: Spring.StiffnessMedium, visibilityThreshold: 1)

        let infiniteSpringDurationNanos = infiniteSpringAnimation.getDurationNanos(initialValue: initial, targetValue: target,
                                                                                   initialVelocity: velocity)
        XCTAssertTrue(Int64.max > infiniteSpringDurationNanos)
        XCTAssertTrue(infiniteSpringDurationNanos > (Int64.max - 1_000_000))
        XCTAssertEqual(1, infiniteSpringDurationNanos.signum())

        let veryLongSpringAnimationDurationNanos = VectorizedSpringSpec(dampingRatio: 0.001, stiffness: Spring.StiffnessMedium,
                                                                        visibilityThreshold: 1)
            .getDurationNanos(initialValue: initial, targetValue: target, initialVelocity: velocity)

        XCTAssertTrue(infiniteSpringDurationNanos > veryLongSpringAnimationDurationNanos)
        #else
        let endless = VectorizedSpringSpec(dampingRatio: 0, stiffness: Spring.StiffnessMedium, visibilityThreshold: 1)
            .getDurationNanos(initialValue: [100], targetValue: [0], initialVelocity: [0])
        XCTAssertEqual(Double(endless) / 1e9, 30, accuracy: 0.1, "the search gives up there")
        #endif
    }
}

// Left out, not done: testSpringVectorAnimationDuration and testSpringVectorAnimationValues give a spring a threshold for each value;
// ours has one.
