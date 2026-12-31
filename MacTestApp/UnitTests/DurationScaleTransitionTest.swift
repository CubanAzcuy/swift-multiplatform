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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's DurationScaleTransitionTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
/// Google's gives the test a MotionDurationScale in `effectContext`; here it is the scale of the test's own frame clock, set once
/// there is content. A `seekTo` is a Task whose end is seen by a flag, for Google's `Deferred.isCompleted`.
final class DurationScaleTransitionTest: XCTestCase {
    private func linear(_ it: Int) -> Float { it == 0 ? 0 : 1000 }

    /// Not Google's. In an activity every test's view has the window's recomposer: what one test sets on its clock must not reach the next.
    func testAMotionScaleEndsWithItsTest() throws {
        try runComposeUiTest { t in
            try t.setContent {}
            t.view!.recomposer.frameClock.motionDurationScale = 4
        }
        try runComposeUiTest { t in
            try t.setContent {}
            XCTAssertNil(t.view!.recomposer.frameClock.motionDurationScale)
        }
    }

    func testChildTransitionWithDurationScale() throws {
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            let state = MutableTransitionState(0)
            var value1: Float = -1
            var value2: Float = -1
            let withChild = mutableStateOf(false)
            try t.setContent {
                let transition = rememberTransition(state)
                value1 = transition.animateFloat(transitionSpec: { _ in tween(durationMillis: 160, easing: LinearEasing) }) { self.linear($0) }.value
                if withChild.value {
                    let child = transition.createChildTransition { $0 }
                    value2 = child.animateFloat(transitionSpec: { _ in tween(durationMillis: 160, easing: LinearEasing) }) { self.linear($0) }.value
                }
            }
            t.view!.recomposer.frameClock.motionDurationScale = 4
            t.mainClock.advanceTimeByFrame()     // let everything settle
            state.targetState = 1
            t.mainClock.advanceTimeByFrame()     // recompose
            t.mainClock.advanceTimeByFrame()     // lock in animation clock
            XCTAssertEqual(value1, 0)
            XCTAssertEqual(value2, -1)           // not set until withChild = true

            t.mainClock.advanceTimeBy(320)       // half way through transition
            XCTAssertEqual(value1, 500, accuracy: 0.1)
            XCTAssertEqual(value2, -1)

            withChild.value = true
            t.mainClock.advanceTimeByFrame()     // recomposed after withChild changed
            XCTAssertEqual(value2, 0)

            // Now the transition will progress from here with value2 taking 1000ms more
            t.mainClock.advanceTimeBy(320)
            XCTAssertEqual(value1, 1000)
            XCTAssertEqual(value2, 500, accuracy: 0.1)
            t.mainClock.advanceTimeBy(320)
            XCTAssertEqual(value2, 1000)
        }
    }

    #if os(Android) || os(Linux)
    // Apple keeps its own seeking (tuned): it starts a frame later than Google's, and a child added during a seek does not change its length.
    func testChildTransitionWithDurationScaleSeekableTransition() throws {
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            let state = SeekableTransitionState(0)
            var value1: Float = -1
            var value2: Float = -1
            let withChild = mutableStateOf(false)
            var coroutineScope: TaskScope!
            try t.setContent {
                coroutineScope = rememberCoroutineScope()
                let transition = rememberTransition(state)
                value1 = transition.animateFloat(transitionSpec: { _ in tween(durationMillis: 160, easing: LinearEasing) }) { self.linear($0) }.value
                if withChild.value {
                    let child = transition.createChildTransition { $0 }
                    value2 = child.animateFloat(transitionSpec: { _ in tween(durationMillis: 160, easing: LinearEasing) }) { self.linear($0) }.value
                }
            }
            t.view!.recomposer.frameClock.motionDurationScale = 4
            t.mainClock.advanceTimeByFrame()     // let everything settle
            var sought = false
            coroutineScope.launch { await state.seekTo(0, targetState: 1); sought = true }
            t.mainClock.advanceTimeByFrame()     // recompose
            XCTAssertTrue(sought)

            XCTAssertEqual(value1, 0)
            XCTAssertEqual(value2, -1)

            coroutineScope.launch { await state.animateTo(1) }
            t.mainClock.advanceTimeByFrame()     // lock in the animation clock
            t.mainClock.advanceTimeBy(320)       // half way through transition
            XCTAssertEqual(value1, 500, accuracy: 0.1)
            XCTAssertEqual(value2, -1)

            withChild.value = true
            t.mainClock.advanceTimeByFrame()
            XCTAssertEqual(value2, 0)

            t.mainClock.advanceTimeBy(320)
            XCTAssertEqual(value1, 1000)
            XCTAssertEqual(value2, 500, accuracy: 0.1)
            t.mainClock.advanceTimeBy(320)
            XCTAssertEqual(value2, 1000)
        }
    }

    func testChildTransitionWithDurationScaleSeekTransition() throws {
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            let state = SeekableTransitionState(0)
            var value1: Float = -1
            var value2: Float = -1
            let withChild = mutableStateOf(false)
            var coroutineScope: TaskScope!
            try t.setContent {
                coroutineScope = rememberCoroutineScope()
                let transition = rememberTransition(state)
                value1 = transition.animateFloat(transitionSpec: { _ in tween(durationMillis: 160, easing: LinearEasing) }) { self.linear($0) }.value
                if withChild.value {
                    let child = transition.createChildTransition { $0 }
                    value2 = child.animateFloat(transitionSpec: { _ in tween(durationMillis: 160, easing: LinearEasing) }) { self.linear($0) }.value
                }
            }
            t.view!.recomposer.frameClock.motionDurationScale = 4
            t.mainClock.advanceTimeByFrame()     // let everything settle
            var sought = false
            coroutineScope.launch { await state.seekTo(0.5, targetState: 1); sought = true }
            t.mainClock.advanceTimeByFrame()     // recompose
            XCTAssertTrue(sought)

            XCTAssertEqual(value1, 500)
            XCTAssertEqual(value2, -1)

            withChild.value = true
            t.mainClock.advanceTimeByFrame()     // recomposed after withChild changed
            t.mainClock.advanceTimeByFrame()     // allow seekToFrame() to run after total duration change

            // Now we're 50% of the way to 1500ms = 750ms
            XCTAssertEqual(value1, 750, accuracy: 0.1)
            XCTAssertEqual(value2, 250, accuracy: 0.1)

            coroutineScope.launch { await state.seekTo(0.75) }       // 1125ms
            t.mainClock.advanceTimeByFrame()
            XCTAssertEqual(value1, 1000)
            XCTAssertEqual(value2, 625, accuracy: 0.1)

            coroutineScope.launch { await state.seekTo(1) }
            t.mainClock.advanceTimeByFrame()
            XCTAssertEqual(value1, 1000)
            XCTAssertEqual(value2, 1000)
        }
    }
    #endif
}
#endif
