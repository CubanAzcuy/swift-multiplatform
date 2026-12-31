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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's SuspendAnimationTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

private let interval = 50

/// Google's two-value converter of an Offset.
private let offsetToVector = TwoWayConverter<CGPoint>(toVector: { [Float($0.x), Float($0.y)] },
                                                      fromVector: { CGPoint(x: CGFloat($0[0]), y: CGFloat($0[1])) })

final class SuspendAnimationTest: XCTestCase {
    private let from = CGPoint(x: 666, y: 321)
    private let to = CGPoint(x: 919, y: 864)

    @MainActor
    func testAnimateFloatVariant() async {
        let anim = TargetBasedAnimation(animationSpec: spring(dampingRatio: Spring.DampingRatioMediumBouncy), typeConverter: .float,
                                        initialValue: Float(0), targetValue: 1)

        // Put in a bunch of frames 50 milliseconds apart
        await runWithFrames(Array(stride(from: 0, through: 5000, by: interval))) {
            var playTimeMillis: Int64 = 0
            await animate(initialValue: 0, targetValue: 1, initialVelocity: 0,
                          animationSpec: spring(dampingRatio: Spring.DampingRatioMediumBouncy)) { value, velocity in
                XCTAssertEqual(anim.getValueFromMillis(playTimeMillis), value, accuracy: 0.001)
                XCTAssertEqual(anim.getVelocityFromMillis(playTimeMillis), velocity, accuracy: 0.001)
                playTimeMillis += Int64(interval)
            }
            XCTAssertGreaterThan(playTimeMillis, Int64(interval) * 2, "the frames came")
        }
    }

    @MainActor
    func testAnimateGenericsVariant() async {
        let anim = TargetBasedAnimation(animationSpec: tween(durationMillis: 500), typeConverter: offsetToVector,
                                        initialValue: from, targetValue: to)

        // Put in a bunch of frames 50 milliseconds apart
        await runWithFrames(Array(stride(from: 0, through: 500, by: interval))) {
            var playTimeMillis: Int64 = 0
            await animate(typeConverter: offsetToVector, initialValue: from, targetValue: to,
                          animationSpec: tween(durationMillis: 500)) { value, _ in
                let expectedValue = anim.getValueFromMillis(playTimeMillis)
                XCTAssertEqual(expectedValue.x, value.x, accuracy: 0.001)
                XCTAssertEqual(expectedValue.y, value.y, accuracy: 0.001)
                playTimeMillis += Int64(interval)
            }
            XCTAssertGreaterThan(playTimeMillis, Int64(interval) * 2, "the frames came")
        }
    }

    @MainActor
    func testAnimateDecay() async {
        let from: Float = 666
        let velocity: Float = 999
        let anim = DecayAnimation(animationSpec: FloatExponentialDecaySpec().generateDecayAnimationSpec(), typeConverter: .float,
                                  initialValue: from, initialVelocity: velocity)

        // Put in a bunch of frames 50 milliseconds apart
        await runWithFrames(Array(stride(from: 0, through: 5000, by: interval))) {
            var playTimeMillis: Int64 = 0
            await animateDecay(initialValue: from, initialVelocity: velocity, animationSpec: FloatExponentialDecaySpec()) { value, velocity in
                XCTAssertEqual(anim.getValueFromMillis(playTimeMillis), value, accuracy: 0.001)
                XCTAssertEqual(anim.getVelocityFromMillis(playTimeMillis), velocity, accuracy: 0.001)
                playTimeMillis += Int64(interval)
            }
            XCTAssertGreaterThan(playTimeMillis, Int64(interval) * 2, "the frames came")
        }
    }

    @MainActor
    func testAnimateTo() async {
        let anim = TargetBasedAnimation(animationSpec: tween(durationMillis: 500), typeConverter: offsetToVector,
                                        initialValue: from, targetValue: to)
        let animationState = AnimationState(typeConverter: offsetToVector, initialValue: from, lastFrameTimeNanos: 0)
        // Put in a bunch of frames 50 milliseconds apart
        await runWithFrames(Array(stride(from: 100, through: 1000, by: interval))) {
            // The first frame should start at 100ms
            var playTimeMillis: Int64 = 0
            await animationState.animateTo(to, animationSpec: tween(durationMillis: 500), sequentialAnimation: true) { scope in
                XCTAssertTrue(animationState.isRunning)
                XCTAssertTrue(scope.isRunning)
                let expectedValue = anim.getValueFromMillis(playTimeMillis)
                XCTAssertEqual(expectedValue.x, scope.value.x, accuracy: 0.001)
                XCTAssertEqual(expectedValue.y, scope.value.y, accuracy: 0.001)
                #if canImport(UIKit)
                // Apple's runs start at the next frame, also a sequential one (hand-tuned gestures).
                playTimeMillis += Int64(interval)
                #else
                if playTimeMillis == 0 {
                    // First invocation to block when starting from last frame is always
                    // playtime = 0
                    playTimeMillis = 100
                } else {
                    playTimeMillis += Int64(interval)
                }
                #endif
                if playTimeMillis == 300 {
                    // Prematurely cancel the animation and check corresponding states
                    scope.cancelAnimation()
                    XCTAssertFalse(animationState.isRunning)
                    XCTAssertFalse(scope.isRunning)
                }
            }
            // Check that no more frames happened after cancel()
            XCTAssertEqual(playTimeMillis, 300)
            XCTAssertFalse(animationState.isRunning)
        }
    }

    @MainActor
    func testAnimateDecayOnAnimationState() async {
        let from: Float = 9
        let initialVelocity: Float = 20
        let anim = DecayAnimation(animationSpec: FloatExponentialDecaySpec().generateDecayAnimationSpec(), typeConverter: .float,
                                  initialValue: from, initialVelocity: initialVelocity)
        // Put in a bunch of frames 50 milliseconds apart
        await runWithFrames(Array(stride(from: 0, through: 5000, by: interval))) {
            var playTimeMillis: Int64 = 0
            let state = AnimationState(9, initialVelocity: 20)
            await state.animateDecay(FloatExponentialDecaySpec().generateDecayAnimationSpec()) { scope in
                XCTAssertEqual(anim.getValueFromMillis(playTimeMillis), scope.value, accuracy: 0.001)
                XCTAssertEqual(anim.getVelocityFromMillis(playTimeMillis), scope.velocity, accuracy: 0.001)
                playTimeMillis += Int64(interval)
                XCTAssertEqual(scope.value, state.value, accuracy: 0.0001)
                XCTAssertEqual(scope.velocity, state.velocity, accuracy: 0.0001)
            }
            XCTAssertGreaterThan(playTimeMillis, Int64(interval) * 2, "the frames came")
        }
    }
}
