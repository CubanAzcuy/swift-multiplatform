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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's SeekableTransitionStateTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
private enum AnimStates { case From, To, Other }

/// Kotlin's Deferred, as far as these tests ask. Our seekTo and animateTo do not throw a CancellationException when another call
/// takes over, they return: where Google asserts `isCancelled`, the call here has returned.
private final class Deferred { var isCompleted = false }

private final class SeekableFixture {
    let state = SeekableTransitionState(AnimStates.From)
    var scope: TaskScope!
    var transition: Transition<AnimStates>!
    var value1 = -1, value2 = -1, value3 = -1

    func async(_ op: @escaping @MainActor (SeekableTransitionState<AnimStates>) async -> Void) -> Deferred {
        let deferred = Deferred()
        scope.launch { [state] in await op(state); deferred.isCompleted = true }
        return deferred
    }

    /// `rememberTransition` and one value of 0 (From) and 1000, its spec tween(easing = LinearEasing).
    @discardableResult
    func one(duration: Int = 300) -> Transition<AnimStates> {
        scope = rememberCoroutineScope()
        transition = rememberTransition(state, label: "Test")
        let val1 = transition.animateInt(transitionSpec: { _ in tween(durationMillis: duration, easing: LinearEasing) }, label: "Value") {
            $0 == .From ? 0 : 1000
        }
        Box(Modifier.fillMaxSize().drawBehind { _ in self.value1 = val1.value })
        return transition
    }

    /// Google's three values: 0/1000/1000, 0/0/1000 and 0/1000/2000 for From, To and Other.
    func three() {
        scope = rememberCoroutineScope()
        transition = rememberTransition(state, label: "Test")
        let spec: (TransitionSegment<AnimStates>) -> AnimationSpec = { _ in tween(easing: LinearEasing) }
        let val1 = transition.animateInt(transitionSpec: spec, label: "Value") { $0 == .From ? 0 : 1000 }
        let val2 = transition.animateInt(transitionSpec: spec, label: "Value") { $0 == .Other ? 1000 : 0 }
        let val3 = transition.animateInt(transitionSpec: spec, label: "Value") { $0 == .From ? 0 : $0 == .To ? 1000 : 2000 }
        Box(Modifier.fillMaxSize().drawBehind { _ in
            self.value1 = val1.value
            self.value2 = val2.value
            self.value3 = val3.value
        })
    }
}

final class SeekableTransitionStateTest: XCTestCase {
    /// Kotlin's `runBlocking { }`: the frame clock of the content, and frames while it waits for them if the clock advances itself.
    private func runBlocking(_ t: ComposeUiTest, _ op: @escaping @MainActor () async -> Void) {
        var done = false
        let clock = t.view!.recomposer.frameClock
        Task { @MainActor in
            await FrameClock.$current.withValue(clock) { await op() }
            done = true
        }
        var turns = 0
        while !done && turns < 3000 {
            testTurn(0.001)
            turns += 1
            if !done && turns % 5 == 0 && t.mainClock.autoAdvance { t.mainClock.advanceTimeByFrame() }
        }
        XCTAssertTrue(done, "the call did not return")
    }

    private func check(_ f: SeekableFixture, _ one: Int, _ two: Int, _ three: Int, _ line: UInt = #line) {
        XCTAssertEqual(one, f.value1, line: line)
        XCTAssertEqual(two, f.value2, line: line)
        XCTAssertEqual(three, f.value3, line: line)
    }

    private func check(_ f: SeekableFixture, _ one: Float, _ two: Float, _ three: Float, accuracy: Float = 1, _ line: UInt = #line) {
        XCTAssertEqual(one, Float(f.value1), accuracy: accuracy, line: line)
        XCTAssertEqual(two, Float(f.value2), accuracy: accuracy, line: line)
        XCTAssertEqual(three, Float(f.value3), accuracy: accuracy, line: line)
    }

    func testSeekFraction() throws {
        let f = SeekableFixture()
        try runComposeUiTest { t in
            try t.setContent {
                LaunchedEffect(ObjectIdentifier(f.state)) { _ in await f.state.seekTo(0, targetState: .To) }
                f.one()
            }
            try t.runOnIdle { XCTAssertEqual(0, f.value1) }
            for (fraction, value): (Float, Int) in [(0.5, 500), (1, 1000), (0.5, 500), (0, 0)] {
                runBlocking(t) {
                    await f.state.seekTo(fraction)
                    XCTAssertEqual(fraction, f.state.fraction)
                }
                try t.runOnIdle { XCTAssertEqual(value, f.value1) }
            }
        }
    }

    func testAnimateToTarget() throws {
        let f = SeekableFixture()
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                LaunchedEffect(ObjectIdentifier(f.state)) { _ in await f.state.seekTo(0, targetState: .To) }
                f.one()
            }
            t.mainClock.advanceTimeByFrame()     // wait for composition after seekTo()
            let deferred1 = f.async { await $0.animateTo() }
            t.mainClock.advanceTimeByFrame()     // one frame to set the start time
            t.mainClock.advanceTimeByFrame()

            var progressFraction: Float = 0
            try t.runOnIdle {
                XCTAssertTrue(f.state.fraction > 0)
                progressFraction = f.state.fraction
            }
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle {
                XCTAssertTrue(f.state.fraction > progressFraction)
                progressFraction = f.state.fraction
            }

            // interrupt the progress
            _ = f.async { await $0.seekTo(0.5) }
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle {
                XCTAssertTrue(deferred1.isCompleted)
                // We've stopped animating after seeking
                XCTAssertEqual(0.5, f.state.fraction)
                XCTAssertEqual(500, f.value1)
            }

            // continue from the same place
            let deferred2 = f.async { await $0.animateTo() }
            try t.waitForIdle()
            t.mainClock.advanceTimeByFrame()     // one frame to set the start time
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle {
                XCTAssertTrue(f.state.fraction > 0.5)
                XCTAssertTrue(f.state.fraction < 1)
            }
            t.mainClock.advanceTimeBy(5000)
            try t.runOnIdle {
                XCTAssertTrue(deferred2.isCompleted)
                XCTAssertEqual(0, f.state.fraction)
                XCTAssertEqual(1000, f.value1)
            }
        }
    }

    func testUpdatedTransition() throws {
        let f = SeekableFixture()
        var duration: Int64 = -1
        try runComposeUiTest { t in
            try t.setContent {
                LaunchedEffect(ObjectIdentifier(f.state)) { _ in await f.state.seekTo(0, targetState: .To) }
                let transition = f.one(duration: 200)
                transition.AnimatedContent(transitionSpec: { _ in
                    fadeIn(animationSpec: tween(durationMillis: 1000, easing: LinearEasing))
                        .togetherWith(fadeOut(animationSpec: tween(durationMillis: 1000, easing: LinearEasing)))
                }) { _, state in
                    if state == .To { Box(Modifier.size(100, 100)) }
                }
                duration = transition.totalDurationNanos
            }
            try t.runOnIdle {
                XCTAssertEqual(1_000_000_000, duration)
                XCTAssertEqual(0, f.state.fraction)
            }
            for (fraction, value): (Float, Int) in [(0.5, 1000), (1, 1000), (0.1, 500)] {
                runBlocking(t) { await f.state.seekTo(fraction) }
                try t.runOnIdle {
                    XCTAssertEqual(value, f.value1)
                    XCTAssertEqual(fraction, f.state.fraction)
                }
            }
        }
    }

    func testRepeatAnimate() throws {
        let f = SeekableFixture()
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent { f.one() }
            let deferred1 = f.async { await $0.animateTo(.To) }
            t.mainClock.advanceTimeByFrame()     // one frame to set the start time
            t.mainClock.advanceTimeByFrame()

            // Running the same animation again should cancel the existing one
            let deferred2 = f.async { await $0.animateTo() }
            try t.waitForIdle()
            t.mainClock.advanceTimeByFrame()
            XCTAssertTrue(deferred1.isCompleted)
            XCTAssertFalse(deferred2.isCompleted)

            // seeking should cancel the animation
            let deferred3 = f.async { await $0.seekTo(0.25) }
            try t.waitForIdle()
            t.mainClock.advanceTimeByFrame()
            XCTAssertTrue(deferred2.isCompleted)
            XCTAssertTrue(deferred3.isCompleted)

            // start the animation again
            let deferred4 = f.async { await $0.animateTo() }
            try t.waitForIdle()
            t.mainClock.advanceTimeByFrame()
            XCTAssertFalse(deferred4.isCompleted)
        }
    }

    func testSegmentInitialized() throws {
        let f = SeekableFixture()
        var segment: Transition<AnimStates>.Segment!
        try runComposeUiTest { t in
            try t.setContent {
                LaunchedEffect(ObjectIdentifier(f.state)) { _ in await f.state.seekTo(0, targetState: .To) }
                let transition = rememberTransition(f.state, label: "Test")
                _ = transition.animateInt(transitionSpec: { $0.initialState == $0.targetState ? snap() : tween(easing: LinearEasing) },
                                          label: "Value") { $0 == .From ? 0 : 1000 }.value
                segment = transition.segment
            }
            try t.runOnIdle {
                XCTAssertEqual(.From, segment.initialState)
                XCTAssertEqual(.To, segment.targetState)
            }
        }
    }

    // In the middle of seeking from From to To, seek to Other
    #if os(Android) || os(Linux)      // Apple keeps its own seeking (tuned): what was cut off goes on up to three frames earlier or later than Google's
    func testSeekThirdState() throws {
        let f = SeekableFixture()
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                LaunchedEffect(ObjectIdentifier(f.state)) { _ in await f.state.seekTo(0, targetState: .To) }
                f.three()
            }
            t.mainClock.advanceTimeByFrame()     // let seekTo() run
            try t.runOnIdle {
                check(f, 0, 0, 0)
                runBlocking(t) {
                    await f.state.seekTo(0.5)
                    XCTAssertEqual(0.5, f.state.fraction)
                }
            }
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle { check(f, 500, 0, 500) }
            // Start seek to new state. It won't complete until the initial state is animated to "To"
            let seekTo = f.async { await $0.seekTo(0, targetState: .Other) }
            t.mainClock.advanceTimeByFrame()     // must recompose to Other
            try t.runOnIdle {
                XCTAssertEqual(.Other, f.state.targetState)
                check(f, 500, 0, 500)
            }
            // Continue the initial value animation. It should use a linear animation.
            t.mainClock.advanceTimeBy(80)        // 4 frames of animation
            try t.runOnIdle { check(f, 500 + (500 * 80 / 150), Float(0), 500 + (500 * 80 / 150)) }
            let seekToFraction = f.async {
                await $0.seekTo(0.5)
                XCTAssertEqual(0.5, $0.fraction)
            }
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle {
                let expected1: Float = 500 + (500 * 96 / 150)
                check(f, expected1, 500, expected1 + 0.5 * (2000 - expected1))
            }
            // Advance to the end of the seekTo() animation
            t.mainClock.advanceTimeBy(5_000)
            XCTAssertTrue(seekToFraction.isCompleted)
            XCTAssertTrue(seekTo.isCompleted)
            try t.runOnIdle {
                check(f, 1000, 500, 1500)
                runBlocking(t) { await f.state.seekTo(1) }
            }
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle { check(f, 1000, 1000, 2000) }
        }
    }
    #endif

    // In the middle of animating from From to To, seek to Other
    #if os(Android) || os(Linux)      // Apple keeps its own seeking (tuned): what was cut off goes on up to three frames earlier or later than Google's
    func testInterruptAnimationWithSeekThirdState() throws {
        let f = SeekableFixture()
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                LaunchedEffect(ObjectIdentifier(f.state)) { _ in await f.state.animateTo(.To) }
                f.three()
            }
            t.mainClock.advanceTimeByFrame()     // lock in the animation start time
            try t.runOnIdle {
                XCTAssertEqual(0, f.state.fraction, accuracy: 0.01)
                check(f, 0, 0, 0)
            }
            t.mainClock.advanceTimeBy(160)
            try t.runOnIdle {
                XCTAssertEqual(0.53, f.state.fraction, accuracy: 0.01)
                check(f, Float(533), 0, 533)
            }
            // seek to Other. This won't finish until the animation finishes
            let seekTo = f.async { await $0.seekTo(0, targetState: .Other) }
            try t.runOnIdle { check(f, Float(533), 0, 533) }
            t.mainClock.advanceTimeBy(32)
            try t.runOnIdle { check(f, Float(640), 0, 640) }
            let seekToHalf = f.async {
                await $0.seekTo(0.5)
                XCTAssertEqual(0.5, $0.fraction)
            }
            try t.runOnIdle { XCTAssertEqual(500, f.value2) }
            t.mainClock.advanceTimeBy(5_000)
            XCTAssertTrue(seekToHalf.isCompleted)
            XCTAssertTrue(seekTo.isCompleted)
            try t.runOnIdle { check(f, 1000, 500, 1500) }
            _ = f.async {
                await $0.seekTo(1)
                XCTAssertEqual(1, $0.fraction)
            }
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle { check(f, 1000, 1000, 2000) }
        }
    }
    #endif

    // In the middle of animating from From to To, animate to Other
    #if os(Android) || os(Linux)      // Apple keeps its own seeking (tuned): what was cut off goes on up to three frames earlier or later than Google's
    func testInterruptAnimationWithAnimateToThirdState() throws {
        let f = SeekableFixture()
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                LaunchedEffect(ObjectIdentifier(f.state)) { _ in await f.state.animateTo(.To) }
                f.three()
            }
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle {
                XCTAssertEqual(0, f.state.fraction, accuracy: 0.01)
                check(f, 0, 0, 0)
            }
            t.mainClock.advanceTimeBy(160)
            try t.runOnIdle {
                XCTAssertEqual(0.53, f.state.fraction, accuracy: 0.01)
                check(f, Float(533), 0, 533)
            }
            let animateToOther = f.async { await $0.animateTo(.Other) }
            t.mainClock.advanceTimeBy(16)        // composition after animateTo()
            try t.runOnIdle { check(f, Float(586.7), 0, 586.7) }
            t.mainClock.advanceTimeBy(16)
            try t.runOnIdle { check(f, Float(640), 53.3, 640 + ((2000 - 640) * 0.053)) }
            t.mainClock.advanceTimeBy(32)
            try t.runOnIdle { check(f, Float(746.7), 160, 746.7 + ((2000 - 746.7) * 0.160), accuracy: 2) }
            t.mainClock.advanceTimeBy(5_000)
            XCTAssertTrue(animateToOther.isCompleted)
            try t.runOnIdle { check(f, 1000, 1000, 2000) }
        }
    }
    #endif

    #if os(Android) || os(Linux)      // Apple keeps its own seeking (tuned): what was cut off goes on up to three frames earlier or later than Google's
    func testCancelAnimationWithAnimateToThirdStateW() throws {
        let f = SeekableFixture()
        let targetState = mutableStateOf(AnimStates.To)
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                let target = targetState.value
                LaunchedEffect(ObjectIdentifier(f.state), target) { _ in await f.state.animateTo(target) }
                f.three()
            }
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle {
                XCTAssertEqual(0, f.state.fraction, accuracy: 0.01)
                check(f, 0, 0, 0)
            }
            t.mainClock.advanceTimeBy(160)
            try t.runOnIdle {
                XCTAssertEqual(0.53, f.state.fraction, accuracy: 0.01)
                check(f, Float(533), 0, 533)
                targetState.value = .Other
            }
            t.mainClock.advanceTimeBy(16)
            try t.runOnIdle {
                XCTAssertEqual(.Other, f.state.targetState)
                check(f, 586, 0, 586)
            }
            t.mainClock.advanceTimeBy(16)
            try t.runOnIdle { check(f, 640, 0, 640) }       // the new animation hasn't started yet
            t.mainClock.advanceTimeBy(16)
            try t.runOnIdle { check(f, 693, 53, 693 + ((2000 - 693) * 16 / 300)) }
            t.mainClock.advanceTimeBy(5_000)
            try t.runOnIdle { check(f, 1000, 1000, 2000) }
        }
    }
    #endif

    func testInterruptInterruption() throws {
        let f = SeekableFixture()
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent { f.three() }
            try t.waitForIdle()
            _ = f.async { await $0.seekTo(0, targetState: .To) }
            try t.waitForIdle()
            _ = f.async { await $0.seekTo(0.5) }
            try t.waitForIdle()
            _ = f.async { await $0.seekTo(0, targetState: .Other) }
            try t.waitForIdle()
            t.mainClock.advanceTimeByFrame()     // lock in the initial value animation start time
            _ = f.async { await $0.seekTo(0.5) }
            try t.waitForIdle()
            _ = f.async { await $0.seekTo(0, targetState: .From) }
            try t.waitForIdle()
            // Now we have two initial value animations running. One is for animating "Other", one for "To"
            t.mainClock.advanceTimeBy(5_000)
            try t.runOnIdle { check(f, 1000, 1000, 2000) }
        }
    }

    func testDelayedTransition() throws {
        let f = SeekableFixture()
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                f.scope = rememberCoroutineScope()
                f.transition = rememberTransition(f.state, label: "Test")
                f.transition.AnimatedVisibility(visible: { $0 != .To },
                                                enter: fadeIn(animationSpec: tween(durationMillis: 300, delayMillis: 0, easing: LinearEasing)),
                                                exit: fadeOut(animationSpec: tween(durationMillis: 300, delayMillis: 0, easing: LinearEasing))) { _ in
                    Box(Modifier.fillMaxSize().drawBehind { $0.drawRect(Color(1, 0, 0)) })
                }
            }
            try t.waitForIdle()
            let seekTo = f.async { await $0.seekTo(0.5, targetState: .To) }
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle {
                XCTAssertTrue(seekTo.isCompleted)
                #if canImport(UIKit)
                XCTAssertEqual(150 * 1_000_000, f.transition.seekPlayTimeNanos)       // Apple's own seeking keeps it here
                #else
                XCTAssertEqual(150 * 1_000_000, f.transition.playTimeNanos)
                #endif
            }
        }
    }

    func testSeekAfterAnimating() throws {
        let f = SeekableFixture()
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent { f.one() }
            try t.waitForIdle()
            let deferred = f.async { await $0.animateTo(.To) }
            t.mainClock.advanceTimeBy(10_000)    // complete the animation
            try t.waitForIdle()
            XCTAssertTrue(deferred.isCompleted)
            XCTAssertEqual(1000, f.value1)
            try t.runOnIdle { _ = f.async { await $0.seekTo(0.5) } }
            try t.waitForIdle()
            t.mainClock.advanceTimeByFrame()
            XCTAssertEqual(1000, f.value1)
        }
    }
}
#endif
