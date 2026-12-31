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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's KeyframeAnimationTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class KeyframeAnimationTest: XCTestCase {
    #if os(Android) || os(Linux)
    /// Not Google's: finished keyframes end with the speed of their last millisecond, so that a run that follows starts with it.
    func testFinishedKeyframesKeepTheirEndVelocity() {
        let spec = keyframes(durationMillis: 100) { k in k.at(0, 0); k.at(100, 50) }
        let anim = TargetBasedAnimation(animationSpec: spec, typeConverter: .float, initialValue: Float(0), targetValue: 50)
        XCTAssertEqual(500, anim.getVelocityVectorFromNanos(100_000_000)[0], accuracy: 1)
    }
    #endif

    private func float(_ spec: AnimationSpec) -> VectorizedAnimationSpec { spec.vectorize(TwoWayConverter<Float>.float) }

    func testEqualsStartAndEndValues() {
        let start: Float = 0
        let end = start // the same
        let fullTime = 400

        let animation = float(keyframes {
            $0.durationMillis = fullTime
            $0.at(100, start)
            $0.at(200, 0.5)
            $0.at(300, 0.8)
            $0.at(fullTime, end)
        })

        XCTAssertEqual(animation.at(0), start)
        XCTAssertEqual(animation.at(250), 0.65)
        XCTAssertEqual(animation.at(fullTime), end)
    }

    func testPossibleToOverrideStartAndEndValues() {
        let fullTime = 100

        let animation = float(keyframes {
            $0.durationMillis = fullTime
            $0.at(0, 1)
            $0.at(fullTime, 0)
        })

        XCTAssertEqual(animation.at(0), 1)
        XCTAssertEqual(animation.at(fullTime), 0)
    }

    func testWithEasingOnFullDuration() {
        let easing = FastOutSlowInEasing
        let animation = float(keyframes {
            $0.durationMillis = 100
            $0.at(0, 0, easing: easing)
            $0.at($0.durationMillis, 1)
        })

        XCTAssertEqual(animation.at(31), easing.transform(0.31))
    }

    func testEasingOnTheSecondPart() {
        let easing = FastOutSlowInEasing
        let animation = float(keyframes {
            $0.durationMillis = 200
            $0.at(100, 1, easing: easing)
            $0.at($0.durationMillis, 2)
        })

        XCTAssertEqual(animation.at(140), 1 + easing.transform(0.4))
    }

    func testFirstPartIsLinearWithEasingOnTheSecondPart() {
        let animation = float(keyframes {
            $0.durationMillis = 100
            $0.at(50, 0.5, easing: FastOutSlowInEasing)
            $0.at($0.durationMillis, 1)
        })

        XCTAssertEqual(animation.at(25), 0.25)
    }

    func testMultiDimensKeyframesWithEasing() {
        let easing = FastOutLinearInEasing
        let vector = TwoWayConverter<[Float]>(toVector: { $0 }, fromVector: { $0 })
        let animation = keyframes(converter: vector) {
            $0.durationMillis = 400

            $0.at(200, [200, 300], easing: easing)
        }.vectorize(vector)

        let start: [Float] = [0, 0]
        let end: [Float] = [200, 400]

        for time in stride(from: 0, through: 400, by: 50) {
            let v1: Float
            let v2: Float
            if time < 200 {
                v1 = lerp(Float(0), 200, Float(time) / 200)
                v2 = lerp(Float(0), 300, Float(time) / 200)
            } else {
                v1 = 200
                v2 = lerp(Float(300), 400, easing.transform(Float(time - 200) / 200))
            }
            XCTAssertEqual([v1, v2], animation.getValueFromNanos(Int64(time) * 1_000_000, initialValue: start, targetValue: end,
                                                                 initialVelocity: [0, 0]))
        }
    }

    func testNotEquals1() {
        let animation = keyframes {
            $0.durationMillis = 500
            $0.at(100, 0)
            $0.at(200, 0.5, easing: FastOutLinearInEasing)
            $0.at(300, 0.8)
            $0.at($0.durationMillis, 1)
        }

        let animationAlteredDuration = keyframes {
            $0.durationMillis = 700
            $0.at(100, 0)
            $0.at(200, 0.5, easing: FastOutLinearInEasing)
            $0.at(300, 0.8)
            $0.at($0.durationMillis, 1)
        }

        let animationAlteredEasing = keyframes {
            $0.durationMillis = 500
            $0.at(100, 0, easing: FastOutSlowInEasing)
            $0.at(200, 0.5)
            $0.at(300, 0.8)
            $0.at($0.durationMillis, 1)
        }

        let animationAlteredKeyframes = keyframes {
            $0.durationMillis = 500
            $0.at(100, 0)
            $0.at(200, 0.3, easing: FastOutLinearInEasing)
            $0.at(400, 0.8)
            $0.at($0.durationMillis, 1)
        }

        XCTAssertTrue(animation != animationAlteredDuration)
        XCTAssertTrue(animation != animationAlteredEasing)
        XCTAssertTrue(animation != animationAlteredKeyframes)
    }

    func testPercentageBasedKeyFrames() {
        let start: Float = 0
        let end = start // the same
        let fullTime = 400

        let animation = float(keyframes {
            $0.durationMillis = fullTime
            $0.atFraction(0.25, start)
            $0.atFraction(0.5, 0.5)
            $0.atFraction(0.75, 0.8)
            $0.atFraction(1, end)
        })

        XCTAssertEqual(animation.at(0), start)
        XCTAssertEqual(animation.at(250), 0.65)
        XCTAssertEqual(animation.at(fullTime), end)
    }

    func testPercentageBasedKeyframesWithEasing() {
        let animation = float(keyframes {
            $0.durationMillis = 100
            $0.atFraction(0.5, 0.5, easing: FastOutSlowInEasing)
            $0.atFraction(1, 1)
        })

        XCTAssertEqual(animation.at(25), 0.25)
    }

    func testOutOfRangeValuesOnly() {
        let duration = 100
        let delay = 200
        // Out of range values should be effectively ignored.
        // It should interpolate within the expected time range without issues
        let animation = float(keyframes {
            $0.durationMillis = duration
            $0.delayMillis = delay

            $0.at(-delay, -1, easing: LinearEasing)
            $0.at(-duration, -2, easing: LinearEasing)
            $0.at(duration + 50, -3, easing: LinearEasing)
        })

        // Within delay, should always return initial value unless it was overwritten
        XCTAssertEqual(animation.at(0), 0)
        XCTAssertEqual(animation.at(100), 0)
        XCTAssertEqual(animation.at(200), 0)

        // Within time range
        XCTAssertEqual(animation.at(delay), 0)
        XCTAssertEqual(animation.at((duration / 2) + delay), 0.5)
        XCTAssertEqual(animation.at(duration + delay), 1)

        // Out of range - past animation duration
        // Should always be the target value unless it was overwritten
        XCTAssertEqual(animation.at(delay + duration + 1), 1)
        XCTAssertEqual(animation.at(delay + duration + 50), 1)
    }

    func testOutOfRangeValues_withForcedInitialAndTarget() {
        let duration = 100
        let delay = 200
        // Out of range values should be effectively ignored.
        // It should interpolate within the expected time range without issues
        let animation = float(keyframes {
            $0.durationMillis = duration
            $0.delayMillis = delay

            $0.at(-delay, -1, easing: LinearEasing)
            $0.at(-duration, -2, easing: LinearEasing)
            $0.at(duration + 50, -3, easing: LinearEasing)

            // Force initial and target
            $0.at(0, 4, easing: LinearEasing)
            $0.at(duration, 5, easing: LinearEasing)
        })

        // Within delay, should always return initial value unless it was overwritten
        XCTAssertEqual(animation.at(0), 4)
        XCTAssertEqual(animation.at(100), 4)
        XCTAssertEqual(animation.at(200), 4)

        // Within time range
        XCTAssertEqual(animation.at(delay), 4)
        XCTAssertEqual(animation.at((duration / 2) + delay), 4.5)
        XCTAssertEqual(animation.at(duration + delay), 5)

        // Out of range - past animation duration
        // Should always be the target value unless it was overwritten
        XCTAssertEqual(animation.at(delay + duration + 1), 5)
        XCTAssertEqual(animation.at(delay + duration + 50), 5)
    }
}

// Left out, Swift cannot express it: testNotEquals0 asks that two keyframes built from the same block are not equal, as Kotlin's objects
// are compared by identity; `AnimationSpec` is an enum, a value, and equal frames make equal specs.
