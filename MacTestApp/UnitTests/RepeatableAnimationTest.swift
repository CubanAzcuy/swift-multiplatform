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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's RepeatableAnimationTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

private let delayDuration = 13
private let duration = 50

final class RepeatableAnimationTest: XCTestCase {
    private func float(_ spec: AnimationSpec) -> VectorizedAnimationSpec { spec.vectorize(TwoWayConverter<Float>.float) }

    private func animation(_ spec: AnimationSpec, _ from: Float, _ to: Float) -> TargetBasedAnimation<Float> {
        TargetBasedAnimation(animationSpec: spec, typeConverter: .float, initialValue: from, targetValue: to)
    }

    func testTwoRepeatsValuesCalculation() {
        let spec = AnimationSpec.repeatable(2, tween(durationMillis: duration))
        let repeating = float(spec)

        let animationWrapper = animation(spec, 0, 0)

        XCTAssertEqual(repeating.at(0), 0)
        XCTAssertGreaterThan(repeating.at(duration - 1), 0.9)
        XCTAssertLessThan(repeating.at(duration + 1), 0.1)
        XCTAssertGreaterThan(repeating.at(duration * 2 - 1), 0.9)
        XCTAssertEqual(repeating.at(duration * 2), 1)
        XCTAssertFalse(animationWrapper.isFinishedFromMillis(Int64(duration * 2 - 1)))
        XCTAssertTrue(animationWrapper.isFinishedFromMillis(Int64(duration * 2)))
    }

    func testRepeatedAnimationDuration() {
        let iters = 5
        let repeating = float(.repeatable(iters, tween(durationMillis: duration, delayMillis: delayDuration)))

        let total = repeating.getDurationNanos(initialValue: [0], targetValue: [0], initialVelocity: [0])

        XCTAssertEqual(Int64((delayDuration + duration) * iters) * 1_000_000, total)
    }

    func testRepeatModeReverse() {
        let spec = AnimationSpec.repeatable(9, tween(durationMillis: 100, easing: LinearEasing), repeatMode: .reverse)
        let repeatAnim = animation(spec, 0, 100)

        for playtime in 0...100 {
            XCTAssertEqual(Float(playtime), repeatAnim.getValueFromMillis(Int64(playtime)), accuracy: 0.01)
        }
        for playtime in 100...200 {
            XCTAssertEqual(200 - Float(playtime), repeatAnim.getValueFromMillis(Int64(playtime)), accuracy: 0.01)
        }
        XCTAssertEqual(100, repeatAnim.getValueFromMillis(100))
        XCTAssertEqual(99, repeatAnim.getValueFromMillis(101))
        XCTAssertEqual(0, repeatAnim.getValueFromMillis(200))
        XCTAssertEqual(100, repeatAnim.getValueFromMillis(300))
        XCTAssertEqual(80, repeatAnim.getValueFromMillis(880))
        XCTAssertEqual(100, repeatAnim.getValueFromMillis(900))
        XCTAssertEqual(100, repeatAnim.getValueFromMillis(901))
    }

    func testInfiniteRepeat() {
        let repeatShortAnimation = AnimationSpec.infiniteRepeatable(tween(durationMillis: 100, easing: LinearEasing), repeatMode: .reverse)

        let extraLongDurationNanos = 1_000_000_000

        let repeatLongAnimation = AnimationSpec.infiniteRepeatable(tween(durationMillis: extraLongDurationNanos, easing: LinearEasing),
                                                                   repeatMode: .restart)

        let vectorizedInfiniteRepeatingShort = float(repeatShortAnimation)
        let vectorizedInfiniteRepeatingLong = float(repeatLongAnimation)

        XCTAssertEqual(Int64.max, vectorizedInfiniteRepeatingShort.getDurationNanos(initialValue: [0], targetValue: [100], initialVelocity: [0]))
        XCTAssertEqual(Int64.max, vectorizedInfiniteRepeatingLong.getDurationNanos(initialValue: [0], targetValue: [100], initialVelocity: [0]))

        let repeatShort = animation(repeatShortAnimation, 0, 100)
        let repeatLong = animation(repeatLongAnimation, 0, Float(extraLongDurationNanos))

        XCTAssertEqual(repeatShort.durationNanos, Int64.max)
        XCTAssertEqual(repeatLong.durationNanos, Int64.max)

        XCTAssertFalse(repeatShort.isFinishedFromNanos(100_000_000_000_000_000))
        XCTAssertFalse(repeatShort.isFinishedFromNanos(100_000_000_000_000_000))

        // Also check on repeating value. Repeat mode: reverse
        XCTAssertEqual(31, repeatShort.getValueFromNanos(31 * 1_000_000))
        XCTAssertEqual(67, repeatShort.getValueFromNanos(133 * 1_000_000))

        // Also check on repeating value. Repeat mode: restart
        XCTAssertEqual(31, repeatLong.getValueFromNanos(31 * 1_000_000), accuracy: 0.1)
        XCTAssertEqual(31, repeatLong.getValueFromNanos(Int64(extraLongDurationNanos + 31) * 1_000_000), accuracy: 0.1)
    }

    func testStartOffsetRepeatable() {
        let duration = 600
        let offset = duration / 2
        // Kotlin's StartOffset(offset) waits, a negative offset here; StartOffsetType.FastForward is a positive one.
        func spec(_ start: Int) -> TargetBasedAnimation<Float> {
            animation(.repeatable(iterations: 5, animation: tween(durationMillis: duration, easing: LinearEasing), repeatMode: .restart,
                                  initialStartOffsetMillis: start), 0, 1000)
        }
        let repeating = spec(0)
        let delayedRepeatable = spec(-offset)
        let fastForwardedRepeatable = spec(offset)

        XCTAssertEqual(repeating.durationNanos, delayedRepeatable.durationNanos - Int64(offset) * 1_000_000)
        XCTAssertEqual(repeating.durationNanos, fastForwardedRepeatable.durationNanos + Int64(offset) * 1_000_000)

        for playtimeMillis in stride(from: 0, through: duration * 3, by: 17) {
            XCTAssertEqual(repeating.getValueFromMillis(Int64(playtimeMillis)),
                           delayedRepeatable.getValueFromMillis(Int64(playtimeMillis + offset)))
        }
        // Check that during the delayed time, the value is unchanged
        for playTimeMillis in stride(from: 0, through: offset, by: 10) {
            XCTAssertEqual(repeating.getValueFromNanos(0), delayedRepeatable.getValueFromMillis(Int64(playTimeMillis)))
        }

        for playtimeMillis in stride(from: 0, through: duration * 3, by: 17) {
            XCTAssertEqual(repeating.getValueFromMillis(Int64(playtimeMillis)),
                           fastForwardedRepeatable.getValueFromMillis(Int64(playtimeMillis - offset)))
        }
    }

    func testStartOffsetInfiniteRepeatable() {
        let duration = 600
        let offset = 31
        func spec(_ start: Int) -> TargetBasedAnimation<Float> {
            animation(.infiniteRepeatable(tween(durationMillis: duration), repeatMode: .restart, initialStartOffsetMillis: start), 0, 1000)
        }
        let repeating = spec(0)
        let delayedRepeatable = spec(-offset)
        let fastForwardedRepeatable = spec(offset)

        // Duration should be infinite for delay or fast forward
        XCTAssertEqual(repeating.durationNanos, delayedRepeatable.durationNanos)
        XCTAssertEqual(repeating.durationNanos, fastForwardedRepeatable.durationNanos)

        for playtimeMillis in stride(from: 0, through: duration * 3, by: 17) {
            XCTAssertEqual(repeating.getValueFromMillis(Int64(playtimeMillis)),
                           delayedRepeatable.getValueFromMillis(Int64(playtimeMillis + offset)))
        }
        // Check that during the delayed time, the value is unchanged
        for playTimeMillis in stride(from: 0, through: offset, by: 10) {
            XCTAssertEqual(repeating.getValueFromNanos(0), delayedRepeatable.getValueFromMillis(Int64(playTimeMillis)))
        }

        for playtimeMillis in stride(from: 0, through: duration * 3, by: 17) {
            XCTAssertEqual(repeating.getValueFromMillis(Int64(playtimeMillis)),
                           fastForwardedRepeatable.getValueFromMillis(Int64(playtimeMillis - offset)))
        }
    }
}

// Left out, Swift cannot express it: testInfiniteRepeatableZeroDuration, ...Snap, ...Keyframes, ...KeyframesWithSpline and ...Arc ask for
// an exception; ours is a precondition on Android and Linux, which ends the process, and a debug message on Apple.
