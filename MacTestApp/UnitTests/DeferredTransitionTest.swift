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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's DeferredTransitionTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
private enum TestStates { case A, B, C }

final class DeferredTransitionTest: XCTestCase {
    private typealias Made = (state: DeferredTransitionState<TestStates>, transition: DeferredTransition<TestStates>)

    /// `content` also gets what is made here, for the values and children a test reads.
    private func deferred(_ t: ComposeUiTest, _ content: @escaping (DeferredTransition<TestStates>) -> Void = { _ in }) throws -> () -> Made {
        var made: Made!
        try t.setContent {
            let state = remember { DeferredTransitionState(TestStates.A) }
            let transition = rememberDeferredTransition(state)
            made = (state, transition)
            content(transition)
        }
        return { made }
    }

    func testDeferredTransition_initialStateSetImmediately_updatesOnlyWhenReady() throws {
        try runComposeUiTest { t in
            let made = try deferred(t)
            // 1. Verify Initial state (Initial state cannot be deferred)
            try t.runOnIdle {
                XCTAssertEqual(.A, made().transition.targetState)
                XCTAssertNil(made().transition.pendingTargetState)
            }
            // 2. Update target while content is NOT ready
            try t.runOnIdle { made().state.defer(.B) }
            try t.runOnIdle {
                XCTAssertEqual(.A, made().transition.currentState)
                XCTAssertEqual(.A, made().transition.targetState)
                XCTAssertEqual(.B, made().transition.pendingTargetState)
            }
            // 3. Make content ready and verify update
            try t.runOnIdle { made().state.animateTo(.B) }
            try t.runOnIdle {
                XCTAssertEqual(.B, made().transition.targetState)
                XCTAssertNil(made().transition.pendingTargetState)
            }
        }
    }

    func testDeferredTransition_pendingState_isOverriddenByNewUpdates() throws {
        try runComposeUiTest { t in
            let made = try deferred(t)
            try t.runOnIdle { made().state.defer(.B) }
            try t.runOnIdle { XCTAssertEqual(.B, made().transition.pendingTargetState) }
            // Update target to C (Should override pending B)
            try t.runOnIdle { made().state.defer(.C) }
            try t.runOnIdle {
                XCTAssertEqual(.A, made().transition.currentState)
                XCTAssertEqual(.A, made().transition.targetState)
                XCTAssertEqual(.C, made().transition.pendingTargetState)
            }
        }
    }

    func testDeferredTransition_interruption_continuesCurrentAnimationUntilReady() throws {
        let animatedValue = mutableStateOf(-1)
        try runComposeUiTest { t in
            let made = try deferred(t) { transition in
                animatedValue.value = transition.animateInt(transitionSpec: { _ in tween(durationMillis: 1000, easing: LinearEasing) },
                                                            label: "val") { $0 == .A ? 0 : 1000 }.value
            }
            t.mainClock.autoAdvance = false
            try t.waitForIdle()
            // 1. Start animating A -> B
            try t.runOnIdle { made().state.animateTo(.B) }
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeBy(500)      // Advance to midpoint
            try t.waitForIdle()
            XCTAssertEqual(500, Float(animatedValue.value), accuracy: 20)
            // 2. Interrupt back to A, but defer it
            try t.runOnIdle { made().state.defer(.A) }
            t.mainClock.advanceTimeByFrame()
            try t.waitForIdle()
            // Verify animation still targets B because A isn't ready
            XCTAssertEqual(.A, made().transition.pendingTargetState)
            XCTAssertEqual(.B, made().transition.targetState)
            t.mainClock.advanceTimeBy(200)
            try t.waitForIdle()
            XCTAssertEqual(700, Float(animatedValue.value), accuracy: 20)      // Continues toward 1000
            // 3. Release A
            try t.runOnIdle { made().state.animateTo(.A) }
            t.mainClock.advanceTimeByFrame()
            try t.waitForIdle()
            // 4. Verify redirection toward A
            XCTAssertEqual(.A, made().transition.targetState)
            t.mainClock.advanceTimeBy(2000)
            try t.waitForIdle()
            XCTAssertEqual(0, animatedValue.value)
        }
    }

    func testDeferredTransition_childTransition_defersSimultaneouslyWithParent() throws {
        var child: Transition<Bool>!
        try runComposeUiTest { t in
            let made = try deferred(t) { child = $0.createChildTransition { $0 == .B } }
            // Defer target change
            try t.runOnIdle { made().state.defer(.B) }
            try t.runOnIdle {
                XCTAssertEqual(.B, made().transition.pendingTargetState)
                XCTAssertEqual(.A, made().transition.targetState)
                XCTAssertFalse(child.targetState, "Child should not have updated yet")
            }
            // Release
            try t.runOnIdle { made().state.animateTo(.B) }
            try t.runOnIdle {
                XCTAssertEqual(.B, made().transition.targetState)
                XCTAssertTrue(child.targetState, "Child should update to B (true)")
            }
        }
    }

    func testDeferredTransition_animateFloat_respectsTransitionSpecAfterRelease() throws {
        let value = mutableStateOf(Float(0))
        try runComposeUiTest { t in
            let made = try deferred(t) { transition in
                value.value = transition.animateFloat(transitionSpec: {
                    $0.isTransitioningTo(.A, .B) ? tween(durationMillis: 100, easing: LinearEasing) : snap()
                }) { $0 == .B ? 1 : 0 }.value
            }
            t.mainClock.autoAdvance = false
            try t.waitForIdle()
            // Defer change to B
            try t.runOnIdle { made().state.defer(.B) }
            t.mainClock.advanceTimeByFrame()
            try t.waitForIdle()
            XCTAssertEqual(0, value.value)
            // Release and check if tween(100) is used
            try t.runOnIdle { made().state.animateTo(.B) }
            t.mainClock.advanceTimeByFrame()
            try t.waitForIdle()
            t.mainClock.advanceTimeBy(50)
            XCTAssertTrue(value.value > 0 && value.value < 1, "Value should be mid-animation, was \(value.value)")
            t.mainClock.advanceTimeBy(100)
            XCTAssertEqual(1, value.value)
        }
    }

    func testDeferredTransition_childTransition_inheritsPendingState() throws {
        var child: Transition<Bool>!
        try runComposeUiTest { t in
            let made = try deferred(t) { child = $0.createChildTransition(label: "ChildTransition") { $0 == .B } }
            // 1. Initial state (No pending state)
            try t.runOnIdle {
                XCTAssertNil(made().transition.pendingTargetState)
                XCTAssertNil(child.pendingTargetState)
            }
            // 2. Set parent to pending state
            try t.runOnIdle { made().state.defer(.B) }
            try t.runOnIdle {
                XCTAssertEqual(.B, made().transition.pendingTargetState)
                XCTAssertEqual(true, child.pendingTargetState)
                XCTAssertEqual(false, child.targetState)
            }
            // 4. Release parent
            try t.runOnIdle { made().state.animateTo(.B) }
            try t.runOnIdle {
                XCTAssertNil(made().transition.pendingTargetState)
                XCTAssertNil(child.pendingTargetState)
                XCTAssertTrue(child.targetState)
            }
        }
    }

    func testDeferredTransition_animateToThirdState_overridesPendingState() throws {
        try runComposeUiTest { t in
            let made = try deferred(t)
            // 1. Defer A -> B
            try t.runOnIdle { made().state.defer(.B) }
            try t.runOnIdle { XCTAssertEqual(.B, made().transition.pendingTargetState) }
            // 2. animateTo(C) - bypassing B
            try t.runOnIdle { made().state.animateTo(.C) }
            // 3. Verify targetState is C and pendingTargetState is null
            try t.runOnIdle {
                XCTAssertEqual(.C, made().transition.targetState)
                XCTAssertNil(made().transition.pendingTargetState)
            }
        }
    }

    func testDeferredTransition_deferNewStateWhileAnimating() throws {
        let animatedValue = mutableStateOf(-1)
        try runComposeUiTest { t in
            let made = try deferred(t) { transition in
                animatedValue.value = transition.animateInt(transitionSpec: { _ in tween(durationMillis: 1000, easing: LinearEasing) },
                                                            label: "val") { $0 == .A ? 0 : 1000 }.value
            }
            t.mainClock.autoAdvance = false
            try t.waitForIdle()
            // 1. Start animating A -> B
            try t.runOnIdle { made().state.animateTo(.B) }
            t.mainClock.advanceTimeBy(500)
            try t.waitForIdle()
            XCTAssertEqual(500, Float(animatedValue.value), accuracy: 20)
            // 2. Call defer(C) mid-animation
            try t.runOnIdle { made().state.defer(.C) }
            t.mainClock.advanceTimeByFrame()
            try t.waitForIdle()
            // 3. Verify targetState remains B (animation continues) and pendingTargetState is C
            XCTAssertEqual(.B, made().transition.targetState)
            XCTAssertEqual(.C, made().transition.pendingTargetState)
            t.mainClock.advanceTimeBy(100)
            try t.waitForIdle()
            XCTAssertEqual(600, Float(animatedValue.value), accuracy: 20)      // Still moving toward B
        }
    }
}
#endif
