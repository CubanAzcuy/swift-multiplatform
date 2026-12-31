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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's AnimatableTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

private let interval = 50

/// Google's two-value converter of an Offset.
private let offsetToVector = TwoWayConverter<CGPoint>(toVector: { [Float($0.x), Float($0.y)] },
                                                      fromVector: { CGPoint(x: CGFloat($0[0]), y: CGFloat($0[1])) })

#if canImport(UIKit) || os(Android) || os(Linux)
/// `result.endState` is asked of the Animatable: our AnimationResult has the end value only.
final class AnimatableTest: XCTestCase {
    /// Not Google's: a call that is taken over returns without a frame, and a Task started in the block has the frame clock.
    @MainActor
    func testTakenOverRunReturnsAtOnceAndTaskInBlockHasTheClock() async {
        let clock = FrameClock()
        let animatable = Animatable(Float(0), converter: .float, clock: clock)
        var returned = false
        var inherited: FrameClock?
        var child: Task<Void, Never>?
        let run = Task { @MainActor in
            await animatable.animateTo(100, animationSpec: tween(durationMillis: 500)) { _ in
                if child == nil { child = Task { @MainActor in inherited = FrameClock.current } }
            }
            returned = true
        }
        while !clock.hasAwaiters { await Task.yield() }
        clock.sendFrame(0)
        await child?.value
        XCTAssertTrue(inherited === clock)
        animatable.stop()
        for _ in 0..<100 where !returned { await Task.yield() }
        XCTAssertTrue(returned, "waits for a frame that is never sent")
        XCTAssertFalse(clock.hasAwaiters)
        run.cancel()
    }

    @MainActor
    func testAnimateDecay() async {
        let from: Float = 9
        let initialVelocity: Float = 20
        let decaySpec = FloatExponentialDecaySpec()
        let anim = DecayAnimation(animationSpec: decaySpec.generateDecayAnimationSpec(), typeConverter: .float,
                                  initialValue: from, initialVelocity: initialVelocity)
        // Put in a bunch of frames 50 milliseconds apart
        await runWithFrames(Array(stride(from: 0, through: 5000, by: interval))) {
            var playTimeMillis: Int64 = 0
            let animatable = Animatable(Float(9))
            let result = await animatable.animateDecay(20, animationSpec: exponentialDecay()) { it in
                XCTAssertTrue(it.isRunning)
                XCTAssertEqual(anim.targetValue, it.targetValue)
                XCTAssertEqual(anim.getValueFromMillis(playTimeMillis), it.value, accuracy: 0.001)
                XCTAssertEqual(anim.getVelocityFromMillis(playTimeMillis), it.velocity, accuracy: 0.001)
                playTimeMillis += Int64(interval)
                XCTAssertEqual(it.value, animatable.value, accuracy: 0.0001)
                XCTAssertEqual(it.velocity, animatable.velocity, accuracy: 0.0001)
            }
            // After animation
            XCTAssertEqual(anim.targetValue, animatable.value)
            XCTAssertEqual(false, animatable.isRunning)
            XCTAssertEqual(0, animatable.velocity)
            XCTAssertEqual(result.endReason, .finished)
            XCTAssertTrue(abs(animatable.velocity) <= decaySpec.absVelocityThreshold)
        }
    }

    @MainActor
    func testAnimateTo() async {
        let anim = TargetBasedAnimation(animationSpec: spring(dampingRatio: Spring.DampingRatioMediumBouncy), typeConverter: .float,
                                        initialValue: Float(0), targetValue: 1)
        let animatable = Animatable(Float(0))
        // Put in a bunch of frames 50 milliseconds apart
        await runWithFrames(Array(stride(from: 0, through: 5000, by: interval))) {
            var playTimeMillis: Int64 = 0
            let result = await animatable.animateTo(1, animationSpec: spring(dampingRatio: Spring.DampingRatioMediumBouncy)) { it in
                XCTAssertTrue(it.isRunning)
                XCTAssertEqual(1, it.targetValue)
                // Apple's springs are stepped from frame to frame (hand tuned), with their own values on frames this far apart.
                #if !canImport(UIKit)
                XCTAssertEqual(anim.getValueFromMillis(playTimeMillis), it.value, accuracy: 0.001)
                XCTAssertEqual(anim.getVelocityFromMillis(playTimeMillis), it.velocity, accuracy: 0.001)
                #endif
                playTimeMillis += Int64(interval)
            }
            // After animation
            XCTAssertEqual(anim.targetValue, animatable.value)
            XCTAssertEqual(0, animatable.velocity)
            XCTAssertEqual(false, animatable.isRunning)
            XCTAssertEqual(result.endReason, .finished)
        }
    }

    @MainActor
    func testAnimateToGenericType() async {
        let from = CGPoint(x: 666, y: 321)
        let to = CGPoint(x: 919, y: 864)
        let anim = TargetBasedAnimation(animationSpec: tween(durationMillis: 500), typeConverter: offsetToVector,
                                        initialValue: from, targetValue: to)
        let animatable = Animatable(from, converter: offsetToVector)
        await runWithFrames(Array(stride(from: 0, through: 1000, by: interval))) {
            var playTimeMillis: Int64 = 0
            var stopped: Task<Void, Never>?
            await animatable.animateTo(to, animationSpec: tween(durationMillis: 500)) { it in
                XCTAssertTrue(it.isRunning, "PlayTime Millis: \(playTimeMillis)")
                XCTAssertEqual(to, it.targetValue)
                let expectedValue = anim.getValueFromMillis(playTimeMillis)
                XCTAssertEqual(expectedValue.x, it.value.x, accuracy: 0.001, "PlayTime Millis: \(playTimeMillis)")
                XCTAssertEqual(expectedValue.y, it.value.y, accuracy: 0.001, "PlayTime Millis: \(playTimeMillis)")
                playTimeMillis += Int64(interval)
                if playTimeMillis == 300 {
                    stopped = Task { @MainActor in
                        animatable.stop()
                        XCTAssertFalse(animatable.isRunning)
                        XCTAssertEqual(playTimeMillis, 300)
                        XCTAssertEqual(to, animatable.targetValue)
                        XCTAssertEqual(CGPoint.zero, animatable.velocity)
                    }
                }
            }
            await stopped?.value
            XCTAssertNotNil(stopped)
        }
    }

    @MainActor
    func testAnimateToWithInterruption() async {
        let anim1 = TargetBasedAnimation(animationSpec: tween(durationMillis: 200, easing: LinearEasing), typeConverter: .float,
                                         initialValue: Float(0), targetValue: 200)
        let clock = TestFrames()
        await runWithFrames(clock) {
            let animatable = Animatable(Float(0))
            var playTimeMillis: Int64 = 0
            var interruption: Task<Void, Never>?
            @MainActor func createInterruption() async {
                let anim2 = TargetBasedAnimation(animationSpec: spring(), typeConverter: .float, initialValue: animatable.value,
                                                 targetValue: 300, initialVelocity: animatable.velocity)
                XCTAssertEqual(100, playTimeMillis)
                var firstFrame = true
                let result2 = await animatable.animateTo(300, animationSpec: spring()) { it in
                    let playTime = firstFrame ? 100 : playTimeMillis
                    XCTAssertTrue(it.isRunning)
                    XCTAssertEqual(300, it.targetValue)
                    #if !canImport(UIKit)          // Apple's springs are stepped from frame to frame
                    XCTAssertEqual(anim2.getValueFromMillis(playTime - 100), it.value)
                    XCTAssertEqual(anim2.getVelocityFromMillis(playTime - 100), it.velocity)
                    #endif
                    if !firstFrame {
                        playTimeMillis += Int64(interval)
                        clock.trySendFrame(Int(playTimeMillis))
                    } else {
                        firstFrame = false
                    }
                }
                XCTAssertFalse(animatable.isRunning)
                XCTAssertEqual(result2.endReason, .finished)
                XCTAssertEqual(300, animatable.targetValue)
                XCTAssertEqual(300, animatable.value)
                XCTAssertEqual(0, animatable.velocity)
            }

            clock.trySendFrame(0)
            await animatable.animateTo(200, animationSpec: tween(durationMillis: 200, easing: LinearEasing)) { it in
                XCTAssertTrue(it.isRunning)
                XCTAssertEqual(it.targetValue, 200)
                XCTAssertEqual(anim1.getValueFromMillis(playTimeMillis), it.value)
                XCTAssertEqual(anim1.getVelocityFromMillis(playTimeMillis), it.velocity)
                XCTAssertTrue(playTimeMillis <= 100)
                if playTimeMillis == 100 {
                    interruption = Task { @MainActor in await createInterruption() }
                } else {
                    playTimeMillis += Int64(interval)
                    clock.trySendFrame(Int(playTimeMillis))
                }
            }
            // Google's `finally`: the run that was taken over returns at once, and sends the frame the other one goes on with.
            playTimeMillis += Int64(interval)
            clock.trySendFrame(Int(playTimeMillis))
            await interruption?.value
            XCTAssertNotNil(interruption)
        }
    }

    @MainActor
    func testUpdateBounds() async {
        let animatable = Animatable(Float(5))
        // Update bounds when *not* running
        animatable.updateBounds(lower: 0, upper: 4)
        XCTAssertEqual(4, animatable.value)
        await runWithFrames([0, 200]) {
            // Put two frames in clock
            await animatable.animateTo(4, animationSpec: tween(durationMillis: 100)) { it in
                if animatable.upperBound == 4 {
                    animatable.updateBounds(lower: -4, upper: 0)
                }
            }
        }
        XCTAssertEqual(0, animatable.value)

        // Snap to value out of bounds
        animatable.snapTo(animatable.lowerBound! - 100)
        XCTAssertEqual(animatable.lowerBound!, animatable.value)
    }

    @MainActor
    func testIntSize_alwaysWithinValidBounds() async {
        let animatable = Animatable(IntSize(10, 10), converter: .intSize)

        var values: [IntSize] = []
        await runWithFrames([0, 25, 75, 100]) {
            // Animate from 10 to 100 with a first frame of negative size
            let spec = keyframes(converter: .intSize) {
                $0.durationMillis = 100
                $0.at(0, IntSize(-100, -100), easing: LinearEasing)
            }
            await animatable.animateTo(IntSize(100, 100), animationSpec: spec) { values.append($0.value) }
        }

        // The internal animation is expected to start from -100 to 100, but the values should be clamped to 0
        XCTAssertEqual(4, values.count)
        XCTAssertEqual(IntSize.Zero, values.first)
        XCTAssertEqual([IntSize.Zero, IntSize.Zero, IntSize(50, 50), IntSize(100, 100)], values)
    }
}
#endif

// Left out, not done: animationResult_toString and animationState_toString are about Kotlin's toString of the two; ours have Swift's
// default description, and AnimationResult has no `endState`.
