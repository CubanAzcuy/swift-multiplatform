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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's DecayAnimationTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

private let epsilon: Float = 0.00001

final class DecayAnimationTest: XCTestCase {
    private func createAnimation(_ spec: FloatDecayAnimationSpec, _ value: Float, _ velocity: Float) -> DecayAnimation<Float> {
        DecayAnimation(animationSpec: spec.generateDecayAnimationSpec(), typeConverter: .float, initialValue: value, initialVelocity: velocity)
    }

    func testExponentialDecay() {
        let anim = FloatExponentialDecaySpec(absVelocityThreshold: 2.0)
        let startValue: Float = 200
        let startVelocity: Float = -800
        let animWrapper = createAnimation(anim, startValue, startVelocity)
        // Obtain finish value by passing in an absurdly large playtime.
        let finishValue = animWrapper.getValueFromNanos(Int64(Int32.max))
        let finishTimeNanos = animWrapper.durationMillis * 1_000_000

        for playTimeMillis in stride(from: Int64(0), through: 4000, by: 200) {
            let playTimeNanos = playTimeMillis * 1_000_000
            let value = anim.getValueFromNanos(playTimeNanos, initialValue: startValue, initialVelocity: startVelocity)
            let velocity = anim.getVelocityFromNanos(playTimeNanos, initialValue: startValue, initialVelocity: startVelocity)
            let finished = playTimeNanos >= finishTimeNanos
            XCTAssertTrue(finished == animWrapper.isFinishedFromNanos(playTimeNanos))

            if !finished {
                // Before the animation finishes, absolute velocity is above the threshold
                XCTAssertTrue(abs(velocity) >= 2.0)
                XCTAssertEqual(value, animWrapper.getValueFromNanos(playTimeNanos), accuracy: epsilon)
                XCTAssertEqual(velocity, animWrapper.getVelocityVectorFromNanos(playTimeNanos)[0], accuracy: epsilon)
                XCTAssertTrue(playTimeNanos < finishTimeNanos)
            } else {
                // When the animation is finished, expect absolute velocity < threshold
                XCTAssertTrue(abs(velocity) < 2.0)

                // Once the animation is finished, the value should not change any more
                XCTAssertEqual(finishValue, animWrapper.getValueFromNanos(playTimeNanos), accuracy: epsilon)

                XCTAssertTrue(playTimeNanos >= finishTimeNanos)
            }
        }
    }

    func testDecayThreshold() {
        // TODO: Use parameterized tests
        let threshold: Float = 500
        let anim1 = FloatExponentialDecaySpec(absVelocityThreshold: threshold)
        let anim2 = FloatExponentialDecaySpec(absVelocityThreshold: 0)

        let startValue: Float = 2000
        let startVelocity: Float = 800
        let fullAnim = createAnimation(FloatExponentialDecaySpec(absVelocityThreshold: 0), startValue, startVelocity)
        let finishValue = fullAnim.getValueFromNanos(Int64(Int32.max))

        let finishValue1 = createAnimation(anim1, startValue, startVelocity).getValueFromNanos(Int64(Int32.max))
        let finishVelocity1 = createAnimation(anim1, startValue, startVelocity).getVelocityVectorFromNanos(Int64(Int32.max))[0]

        // Apple's flings end with no speed left (hand tuned).
        #if !canImport(UIKit)
        // Verify that the finish velocity is at the threshold
        XCTAssertEqual(threshold, finishVelocity1, accuracy: epsilon)

        // Feed in the finish value from anim1 to anim2
        let finishValue2 = createAnimation(anim2, finishValue1, finishVelocity1).getValueFromNanos(Int64(Int32.max))

        XCTAssertEqual(finishValue, finishValue2, accuracy: 2)
        #else
        XCTAssertEqual(finishVelocity1, 0, accuracy: epsilon)
        #endif
    }
}
