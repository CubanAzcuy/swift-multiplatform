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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's TransitionTest.kt.
import Foundation
import XCTest
@testable import SwiftMultiplatform

#if canImport(UIKit) || os(Android)
private let MillisToNanos: Int64 = 1_000_000
/// Compose's Color is packed into 16-bit floats, so there two ways to the same colour are equal; ours are Floats.
/// A colour as text, without the last bits of a Float.
private func shown(_ c: Color) -> String { String(format: "%.3f %.3f %.3f", Double(c.red), Double(c.green), Double(c.blue)) }
private func assertColor(_ a: Color, _ b: Color, line: UInt = #line) {
    XCTAssertEqual(a.red, b.red, accuracy: 0.001, line: line); XCTAssertEqual(a.green, b.green, accuracy: 0.001, line: line)
    XCTAssertEqual(a.blue, b.blue, accuracy: 0.001, line: line); XCTAssertEqual(a.alpha, b.alpha, accuracy: 0.001, line: line)
}
private let pureRed = Color(1, 0, 0), pureGreen = Color(0, 1, 0), pureBlue = Color(0, 0, 1), pureYellow = Color(1, 1, 0)

private enum AnimStates { case From, To }

final class TransitionTest: XCTestCase {
    @MainActor
    func transitionTestBody(_ t: ComposeUiTest) throws {
        let target = mutableStateOf(AnimStates.From)
        let floatAnim1 = TargetBasedAnimation(animationSpec: spring(dampingRatio: Spring.DampingRatioHighBouncy), typeConverter: .float,
                                              initialValue: Float(0), targetValue: 1)
        let floatAnim2 = TargetBasedAnimation(animationSpec: spring(dampingRatio: Spring.DampingRatioLowBouncy, stiffness: Spring.StiffnessLow),
                                              typeConverter: .float, initialValue: Float(1), targetValue: 0)
        let colorAnim1 = TargetBasedAnimation(animationSpec: tween(durationMillis: 1000), typeConverter: .color,
                                              initialValue: pureRed, targetValue: pureGreen)
        let colorAnim2 = TargetBasedAnimation(animationSpec: tween(durationMillis: 1000), typeConverter: .color,
                                              initialValue: pureGreen, targetValue: pureRed)
        // Animate from 0f to 0f for 1000ms
        let keyframes1 = keyframes(durationMillis: 1000) { k in k.at(0, 0); k.at(400, 200); k.at(1000, 1000) }
        let keyframes2 = keyframes(durationMillis: 800) { k in k.at(0, 0); k.at(400, -500); k.at(800, -1000) }
        let keyframesAnim1 = TargetBasedAnimation(animationSpec: keyframes1, typeConverter: .float, initialValue: Float(0), targetValue: 0)
        let keyframesAnim2 = TargetBasedAnimation(animationSpec: keyframes2, typeConverter: .float, initialValue: Float(0), targetValue: 0)
        let animFloat = mutableStateOf(Float(-1))
        let animColor = mutableStateOf(Color.gray)
        let animFloatWithKeyframes = mutableStateOf(Float(-1))
        try t.setContent {
            let transition = updateTransition(target.value)
            animFloat.value = transition.animateFloat(transitionSpec: { segment in
                if segment.isTransitioningTo(.From, .To) { return spring(dampingRatio: Spring.DampingRatioHighBouncy) }
                return spring(dampingRatio: Spring.DampingRatioLowBouncy, stiffness: Spring.StiffnessLow)
            }) { it in it == .From ? 0 : 1 }.value

            animColor.value = transition.animateColor(transitionSpec: { _ in tween(durationMillis: 1000) }) { it in
                it == .From ? pureRed : pureGreen
            }.value

            // Same values for all states, but different transitions from state to state.
            animFloatWithKeyframes.value = transition.animateFloat(transitionSpec: { segment in
                segment.isTransitioningTo(.From, .To) ? keyframes1 : keyframes2
            }) { _ in 0 }.value

            if transition.isRunning {
                if transition.targetState == .To {
                    XCTAssertEqual(floatAnim1.getValueFromNanos(transition.playTimeNanos), animFloat.value, accuracy: 0.00001)
                    assertColor(colorAnim1.getValueFromNanos(transition.playTimeNanos), animColor.value)
                    XCTAssertEqual(keyframesAnim1.getValueFromNanos(transition.playTimeNanos), animFloatWithKeyframes.value, accuracy: 0.00001)
                    XCTAssertEqual(AnimStates.To, transition.segment.targetState)
                    XCTAssertEqual(AnimStates.From, transition.segment.initialState)
                } else {
                    XCTAssertEqual(floatAnim2.getValueFromNanos(transition.playTimeNanos), animFloat.value, accuracy: 0.00001)
                    assertColor(colorAnim2.getValueFromNanos(transition.playTimeNanos), animColor.value)
                    XCTAssertEqual(keyframesAnim2.getValueFromNanos(transition.playTimeNanos), animFloatWithKeyframes.value, accuracy: 0.00001)
                    XCTAssertEqual(AnimStates.From, transition.segment.targetState)
                    XCTAssertEqual(AnimStates.To, transition.segment.initialState)
                }
            }
        }

        XCTAssertEqual(0, animFloat.value)
        XCTAssertEqual(pureRed, animColor.value)
        try t.runOnIdle { target.value = .To }
        try t.waitForIdle()

        XCTAssertEqual(1, animFloat.value)
        XCTAssertEqual(pureGreen, animColor.value)

        // Animate back to the `from` state
        try t.runOnIdle { target.value = .From }
        try t.waitForIdle()

        XCTAssertEqual(0, animFloat.value)
        XCTAssertEqual(pureRed, animColor.value)
    }

    @MainActor
    func testTransitionTest() throws {
        try runComposeUiTest { try transitionTestBody($0) }
    }

    func testStartPulsingNextFrameTest() throws {
        let target = mutableStateOf(AnimStates.From)
        let playTime = mutableStateOf(Int64(0))
        try runComposeUiTest { t in
            try t.setContent {
                let transition = updateTransition(target.value)
                let actual = transition.animateFloat(transitionSpec: { _ in tween(durationMillis: 200) }) { it in it == .From ? 0 : 1000 }
                let anim = TargetBasedAnimation(animationSpec: tween(durationMillis: 200), typeConverter: .float,
                                                initialValue: Float(0), targetValue: 1000)
                if target.value == .To {
                    LaunchedEffect(ObjectIdentifier(transition)) { _ in
                        let startTime = await withFrameNanos()
                        XCTAssertEqual(0, actual.value)
                        repeat {
                            playTime.value = await withFrameNanos() - startTime
                            XCTAssertEqual(anim.getValueFromNanos(playTime.value), actual.value)
                        } while playTime.value <= 200 * MillisToNanos && !Task.isCancelled
                    }
                }
            }
            try t.runOnIdle { target.value = .To }
            try t.waitForIdle()
            XCTAssertGreaterThan(playTime.value, 200 * MillisToNanos)
        }
    }

    func testAddNewAnimationInFlightTest() throws {
        let target = mutableStateOf(AnimStates.From)
        let playTime = mutableStateOf(Int64(0))
        try runComposeUiTest { t in
            try t.setContent {
                let transition = updateTransition(target.value)
                _ = transition.animateFloat(transitionSpec: { _ in tween(durationMillis: 1000) }) { it in it == .From ? -100 : 0 }.value
                if transition.playTimeNanos > 0 {
                    let startTime = remember { transition.playTimeNanos }
                    let laterAdded = transition.animateFloat(transitionSpec: { _ in tween(durationMillis: 800) }) { it in it == .From ? 0 : 1000 }
                    let anim = TargetBasedAnimation(animationSpec: tween(durationMillis: 800), typeConverter: .float,
                                                    initialValue: Float(0), targetValue: 1000)
                    playTime.value = transition.playTimeNanos - startTime
                    XCTAssertEqual(anim.getValueFromNanos(playTime.value), laterAdded.value)
                }
            }
            try t.runOnIdle { target.value = .To }
            try t.waitForIdle()
            XCTAssertGreaterThan(playTime.value, 800 * MillisToNanos)
        }
    }

    func testInitialStateTest() throws {
        let target = MutableTransitionState(AnimStates.From)
        target.targetState = .To
        let playTime = mutableStateOf(Int64(0))
        var floatAnim: TransitionAnimationState<Float>?
        try runComposeUiTest { t in
            try t.setContent {
                let transition = rememberTransition(target)
                floatAnim = transition.animateFloat(transitionSpec: { _ in tween(durationMillis: 800) }) { it in it == .From ? 0 : 1000 }
                // Verify that animation starts right away
                LaunchedEffect(ObjectIdentifier(transition)) { _ in
                    let startTime = await withFrameNanos()
                    let anim = TargetBasedAnimation(animationSpec: tween(durationMillis: 800), typeConverter: .float,
                                                    initialValue: Float(0), targetValue: 1000)
                    while !anim.isFinishedFromNanos(playTime.value) && !Task.isCancelled {
                        playTime.value = await withFrameNanos() - startTime
                        XCTAssertEqual(anim.getValueFromNanos(playTime.value), floatAnim?.value)
                    }
                }
            }
            try t.waitForIdle()
            XCTAssertGreaterThanOrEqual(playTime.value, 800 * MillisToNanos)
            XCTAssertEqual(1000, floatAnim?.value)
        }
    }

    func testRecreatingMutableStatesAmidTransition() throws {
        let playTime = mutableStateOf(Int64(0))
        let targetRecreated = mutableStateOf(false)
        try runComposeUiTest { t in
            try t.setContent {
                let target = remember { mutableStateOf(MutableTransitionState(AnimStates.From)) }
                target.value.targetState = .To
                let transition = rememberTransition(target.value)
                let floatAnim = transition.animateFloat(transitionSpec: { _ in tween(durationMillis: 800) }) { it in it == .From ? 0 : 1000 }
                LaunchedEffect(0) { _ in
                    try? await delay(100)
                    target.value = MutableTransitionState(AnimStates.From)
                    target.value.targetState = .To
                    targetRecreated.value = true
                }
                if targetRecreated.value {
                    LaunchedEffect(ObjectIdentifier(transition)) { _ in
                        // Verify that animation restarted
                        XCTAssertEqual(0, floatAnim.value)
                        let startTime = await withFrameNanos()
                        let anim = TargetBasedAnimation(animationSpec: tween(durationMillis: 800), typeConverter: .float,
                                                        initialValue: Float(0), targetValue: 1000)
                        while !anim.isFinishedFromNanos(playTime.value) && !Task.isCancelled {
                            playTime.value = await withFrameNanos() - startTime
                            XCTAssertEqual(anim.getValueFromNanos(playTime.value), floatAnim.value)
                        }
                    }
                }
            }
            try t.waitForIdle()
            XCTAssertTrue(targetRecreated.value)
            XCTAssertGreaterThanOrEqual(playTime.value, 800 * MillisToNanos)
        }
    }

    func testMutableTransitionStateIsIdle() throws {
        let mutableTransitionState = MutableTransitionState(false)
        var transition: Transition<Bool>?
        try runComposeUiTest { t in
            try t.setContent {
                let made = rememberTransition(mutableTransitionState)
                _ = made.animateFloat { it in it ? 1 : 0 }
                transition = made
            }
            t.mainClock.autoAdvance = false
            try t.runOnIdle {
                XCTAssertTrue(mutableTransitionState.isIdle)
                mutableTransitionState.targetState = true
                XCTAssertFalse(mutableTransitionState.isIdle)
            }
            var frames = 0
            while transition?.currentState != true && frames < 1000 {
                // Animation has not finished or even started from Transition's perspective
                XCTAssertFalse(mutableTransitionState.isIdle)
                t.mainClock.advanceTimeByFrame()
                frames += 1
            }
            XCTAssertTrue(mutableTransitionState.isIdle)

            // Now that transition false -> true finished, go back to false
            try t.runOnIdle {
                XCTAssertTrue(mutableTransitionState.isIdle)
                mutableTransitionState.targetState = false
                XCTAssertFalse(mutableTransitionState.isIdle)
            }
            while transition?.currentState == true && frames < 2000 {
                XCTAssertFalse(mutableTransitionState.isIdle)
                t.mainClock.advanceTimeByFrame()
                frames += 1
            }
            XCTAssertTrue(mutableTransitionState.isIdle)
        }
    }

    func testTestCreateChildTransition() throws {
        let intState = mutableStateOf(1)
        let parentTransitionFloat = mutableStateOf(Float(1))
        let childTransitionFloat = mutableStateOf(Float(1))
        try runComposeUiTest { t in
            try t.setContent {
                let transition = updateTransition(intState.value)
                parentTransitionFloat.value = transition.animateFloat(transitionSpec: { _ in tween(durationMillis: 100) }) { it in
                    it == 0 ? 0 : it == 1 ? 1 : 2
                }.value
                let booleanTransition = transition.createChildTransition { $0 == 1 }
                childTransitionFloat.value = booleanTransition.animateFloat(transitionSpec: { _ in tween(durationMillis: 500) }) { it in
                    it ? 1 : 0
                }.value
                LaunchedEffect(intState.value) { _ in
                    while !Task.isCancelled {
                        if transition.targetState == transition.currentState { break }
                        _ = await withFrameNanos()
                        if intState.value == 0 {
                            // 1 -> 0
                            if transition.playTimeNanos > 0 && transition.playTimeNanos <= 500_000_000 {
                                XCTAssertTrue(transition.isRunning)
                                XCTAssertTrue(booleanTransition.isRunning)
                            }
                        } else if intState.value == 2 {
                            // 0 -> 2
                            XCTAssertFalse(booleanTransition.isRunning)
                            if transition.playTimeNanos > 120_000_000 {
                                XCTAssertFalse(transition.isRunning)
                            } else if transition.playTimeNanos > 0 {
                                XCTAssertTrue(transition.isRunning)
                            }
                        }
                    }
                }
            }
            try t.runOnIdle {
                XCTAssertEqual(1, parentTransitionFloat.value)
                XCTAssertEqual(1, childTransitionFloat.value)
                intState.value = 0
            }
            try t.runOnIdle {
                XCTAssertEqual(0, parentTransitionFloat.value)
                XCTAssertEqual(0, childTransitionFloat.value)
                intState.value = 2
            }
            try t.runOnIdle {
                XCTAssertEqual(2, parentTransitionFloat.value)
                XCTAssertEqual(0, childTransitionFloat.value)
            }
        }
    }

    func testAddAnimationToCompletedChildTransition() throws {
        var value1: Float = 0
        var value2: Float = 0
        var value3: Float = 0
        var coroutineScope: TaskScope!
        let state = MutableTransitionState(false)
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                coroutineScope = rememberCoroutineScope()
                let parent = rememberTransition(state)
                value1 = parent.animateFloat(transitionSpec: { _ in tween(durationMillis: 1600, easing: LinearEasing) }) { it in
                    it ? 1000 : 0
                }.value

                let child = parent.createChildTransition { $0 }
                value2 = child.animateFloat(transitionSpec: { _ in tween(durationMillis: 160, easing: LinearEasing) }) { it in
                    it ? 1000 : 0
                }.value

                if !parent.targetState {
                    value3 = child.animateFloat(transitionSpec: { _ in tween(durationMillis: 160, easing: LinearEasing) }) { it in
                        it ? 0 : 1000
                    }.value
                } else {
                    value3 = 0
                }
            }
            coroutineScope.launch { state.targetState = true }
            t.mainClock.advanceTimeByFrame()   // wait for composition
            try t.runOnIdle {
                XCTAssertEqual(0, value1)
                XCTAssertEqual(0, value2)
                XCTAssertEqual(0, value3)
            }
            t.mainClock.advanceTimeByFrame()   // latch the animation start value
            try t.runOnIdle {
                XCTAssertEqual(0, value1)
                XCTAssertEqual(0, value2)
                XCTAssertEqual(0, value3)
            }
            t.mainClock.advanceTimeByFrame()   // first frame of animation
            try t.runOnIdle {
                XCTAssertEqual(10, value1, accuracy: 0.1)
                XCTAssertEqual(100, value2, accuracy: 0.1)
                XCTAssertEqual(0, value3)      // hasn't started yet
            }
            t.mainClock.advanceTimeBy(160)
            try t.runOnIdle {
                XCTAssertEqual(110, value1, accuracy: 0.1)
                XCTAssertEqual(1000, value2)
                XCTAssertEqual(0, value3)      // hasn't started yet
            }
            coroutineScope.launch { state.targetState = false }
            t.mainClock.advanceTimeByFrame()   // compose the change
            try t.runOnIdle {
                XCTAssertEqual(120, value1, accuracy: 0.1)
                XCTAssertEqual(1000, value2)
                XCTAssertEqual(0, value3)
            }
            t.mainClock.advanceTimeByFrame()
            var prevValue1: Float = 120
            var prevValue2: Float = 1000
            try t.runOnIdle {
                // value1 and value2 have spring interrupted values, so we can't easily know their exact values
                XCTAssertTrue(value1 < prevValue1)
                prevValue1 = value1
                XCTAssertTrue(value2 < prevValue2)
                prevValue2 = value2
                XCTAssertEqual(100, value3, accuracy: 0.1)
            }
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle {
                XCTAssertTrue(value1 < prevValue1)
                XCTAssertTrue(value2 < prevValue2)
                XCTAssertEqual(200, value3, accuracy: 0.1)
            }
        }
    }

    func testSnapshotTotalDurationNanos() throws {
        var durations: [Int64] = []
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                let targetState = remember { mutableStateOf(false) }
                let transition = updateTransition(targetState.value, label: "")
                transition.AnimatedContent { _, _ in }
                LaunchedEffect(0) { _ in
                    try? await delay(200)
                    targetState.value = true
                    let flow: AsyncStream<Int64> = snapshotFlow { transition.totalDurationNanos }
                    for await duration in flow { durations.append(duration) }
                }
            }
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle { XCTAssertEqual(durations.count, 0) }
            t.mainClock.advanceTimeBy(200)
            try t.runOnIdle { XCTAssertGreaterThan(durations.count, 0) }
        }
    }

    /// Passing the Transition (and not its TransitionState) costs no extra recomposition: one for each new target.
    func testTestRecompositionCountWhenPassingTransition() throws {
        let showContent = mutableStateOf(false)
        let transitionState = MutableTransitionState(false)
        var recompositionCount = [0, 0]
        func animateContentAlpha(_ transition: Transition<Bool>) -> TransitionAnimationState<Float> {
            let animationSpec = tween(durationMillis: 2000)
            return transition.animateFloat(transitionSpec: { _ in animationSpec }, label: "background-scrim-alpha") { $0 ? 1 : 0 }
        }
        try runComposeUiTest { t in
            try t.setContent {
                let transition = rememberTransition(transitionState)
                let shouldShow = remember { derivedStateOf { showContent.value || transitionState.currentState } }
                Box(Modifier.fillMaxSize()) {}
                recompositionCount[shouldShow.value ? 1 : 0] += 1
                if shouldShow.value {
                    let contentAlpha = animateContentAlpha(transition)
                    Box(Modifier.fillMaxSize().graphicsLayer { $0.alpha = CGFloat(contentAlpha.value) }.background(pureRed)) {}
                }
            }
            try t.runOnIdle {
                showContent.value = true
                transitionState.targetState = true
            }
            try t.runOnIdle {
                XCTAssertEqual(1, recompositionCount[0])
                XCTAssertEqual(1, recompositionCount[1])
            }
        }
    }

    func testAnimateFloatCallerRecompositionCount() throws {
        var recompositionCount = 0
        let transitionState = MutableTransitionState(false)
        func TestAnimatedContent() {
            restartable(1, []) {
                recompositionCount += 1
                let transition = rememberTransition(transitionState)
                _ = transition.animateFloat { $0 ? 1 : 0 }
            }
        }
        try runComposeUiTest { t in
            try t.setContent {
                if transitionState.targetState { TestAnimatedContent() }
            }
            try t.runOnIdle { transitionState.targetState = true }
            try t.runOnIdle {
                XCTAssertEqual(1, recompositionCount)
                XCTAssertTrue(transitionState.currentState)
            }
        }
    }

    func testChildTransitionStartsUninterrupted_usingTransitionState() throws {
        let transitionState = MutableTransitionState(0)
        try runComposeUiTest { t in
            try t.setContent {
                let transition = rememberTransition(transitionState)
                let childTransition = transition.createChildTransition { $0 > 1 }
                // A keyframe that overrides the color at the start tells it apart from the interrupted spec.
                let color = childTransition.animateColor(transitionSpec: { _ in
                    keyframes(converter: .color) { $0.atFraction(0, pureYellow) }
                }) { $0 ? pureRed : pureBlue }
                Column {
                    Text(shown(color.value), modifier: Modifier.testTag("animatedColor"))
                    Text("\(transitionState.currentState)", modifier: Modifier.testTag("currentStateText"))
                }
            }
            try t.waitForIdle()
            try t.onNodeWithTag("animatedColor").assertTextEquals(shown(pureBlue))
            try t.onNodeWithTag("currentStateText").assertTextEquals("0")

            t.mainClock.autoAdvance = false
            // A state change that does not change the child transition starts no animation
            transitionState.targetState = 1
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            try t.onNodeWithTag("animatedColor").assertTextEquals(shown(pureBlue))
            try t.onNodeWithTag("currentStateText").assertTextEquals("1")

            // The first animated target state change (true in the child transition)
            transitionState.targetState = 2
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            try t.onNodeWithTag("animatedColor").assertTextEquals(shown(pureYellow))
            try t.onNodeWithTag("currentStateText").assertTextEquals("1")

            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            try t.onNodeWithTag("animatedColor").assertTextEquals(shown(pureRed))
            try t.onNodeWithTag("currentStateText").assertTextEquals("2")

            t.mainClock.autoAdvance = false
            transitionState.targetState = 3
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            try t.onNodeWithTag("animatedColor").assertTextEquals(shown(pureRed))
            try t.onNodeWithTag("currentStateText").assertTextEquals("3")

            // This change starts an animation, no interruption expected
            transitionState.targetState = 1
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            try t.onNodeWithTag("animatedColor").assertTextEquals(shown(pureYellow))
            try t.onNodeWithTag("currentStateText").assertTextEquals("3")
        }
    }

    func testChildTransitionStartsUninterrupted_usingSeekableTransition() throws {
        let transitionState = SeekableTransitionState(0)
        var coroutineScope: TaskScope!
        try runComposeUiTest { t in
            try t.setContent {
                coroutineScope = rememberCoroutineScope()
                let transition = rememberTransition(transitionState)
                let childTransition = transition.createChildTransition { $0 > 1 }
                let color = childTransition.animateColor(transitionSpec: { _ in
                    keyframes(converter: .color) { $0.atFraction(0, pureYellow) }
                }) { $0 ? pureRed : pureBlue }
                Column {
                    Text(shown(color.value), modifier: Modifier.testTag("animatedColor"))
                    Text("\(transitionState.currentState)", modifier: Modifier.testTag("currentStateText"))
                }
            }
            try t.waitForIdle()
            try t.onNodeWithTag("animatedColor").assertTextEquals(shown(pureBlue))
            try t.onNodeWithTag("currentStateText").assertTextEquals("0")

            t.mainClock.autoAdvance = false
            t.runOnUiThread { _ = coroutineScope.launch { await transitionState.animateTo(1) } }
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            #if canImport(UIKit)
            // Apple's own seeking waits up to three frames for a length before it takes a segment for empty; it must end then.
            var waited = 0
            while transitionState.currentState != 1, waited < 4 { t.mainClock.advanceTimeByFrame(); waited += 1 }
            print("WAITED \(waited) state \(transitionState.currentState) target \(transitionState.targetState) fraction \(transitionState.fraction)")
            #endif
            t.mainClock.advanceTimeByFrame()
            try t.onNodeWithTag("animatedColor").assertTextEquals(shown(pureBlue))
            try t.onNodeWithTag("currentStateText").assertTextEquals("1")

            t.runOnUiThread {
                _ = coroutineScope.launch {
                    await transitionState.seekTo(0, targetState: 2)
                    await transitionState.animateTo(2)
                }
            }
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            try t.onNodeWithTag("animatedColor").assertTextEquals(shown(pureYellow))
            try t.onNodeWithTag("currentStateText").assertTextEquals("1")

            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            try t.onNodeWithTag("animatedColor").assertTextEquals(shown(pureRed))
            try t.onNodeWithTag("currentStateText").assertTextEquals("2")
        }
    }

    func testRecreatedTransition_animatesAsExpected() throws {
        let animDuration = 10 * 16   // have to assume frame time duration
        var baseValue: Float = 0
        let transitionState = mutableStateOf(MutableTransitionState(AnimStates.From))
        func recreateTransitionState(_ initialState: AnimStates) { transitionState.value = MutableTransitionState(initialState) }
        func animationValueFor(_ animState: AnimStates) -> Float { animState == .From ? baseValue * 2 : baseValue * 2 + 1 }
        try runComposeUiTest { t in
            try t.setContent {
                let transition = rememberTransition(transitionState.value)
                let animatedFloat = transition.animateFloat(transitionSpec: { segment in
                    // The first is used if the segment is updated across recomposition; a stale one shows by the second.
                    segment.isTransitioningTo(.From, .To) ? tween(durationMillis: animDuration, easing: LinearEasing)
                        : tween(durationMillis: animDuration * 2, easing: LinearEasing)
                }) { animationValueFor($0) }
                Text("\(animatedFloat.value)", modifier: Modifier.testTag("text"))
            }
            try t.waitForIdle()
            try t.onNodeWithTag("text").assertTextEquals("0.0")
            XCTAssertEqual(AnimStates.From, transitionState.value.currentState)
            XCTAssertEqual(AnimStates.From, transitionState.value.targetState)

            // The Transition made anew with the same values
            recreateTransitionState(.From)
            t.mainClock.autoAdvance = false
            transitionState.value.targetState = .To
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()

            // Test at half duration
            try t.onNodeWithTag("text").assertTextEquals("0.0")
            t.mainClock.advanceTimeBy(Int64(animDuration / 2))
            try t.onNodeWithTag("text").assertTextEquals("0.5")

            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertFalse(transitionState.value.transition?.isRunning ?? false)
            XCTAssertEqual(AnimStates.To, transitionState.value.targetState)
            XCTAssertEqual(AnimStates.To, transitionState.value.currentState)

            t.mainClock.autoAdvance = false
            baseValue = 1
            recreateTransitionState(.From)
            // No animation: the new one is at rest in From
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            XCTAssertEqual(AnimStates.From, transitionState.value.targetState)
            XCTAssertEqual(AnimStates.From, transitionState.value.currentState)
            try t.onNodeWithTag("text").assertTextEquals("2.0")

            transitionState.value.targetState = .To
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeBy(Int64(animDuration / 2))
            XCTAssertEqual(AnimStates.To, transitionState.value.targetState)
            XCTAssertEqual(AnimStates.From, transitionState.value.currentState)
            try t.onNodeWithTag("text").assertTextEquals("2.5")
        }
    }

    func testTestLazyChildTransitionLabel() throws {
        var parentWithoutLabel: Transition<Int>!
        var defaultChildOfUnlabeledParent: Transition<Bool>!
        var customChildOfUnlabeledParent: Transition<Bool>!
        var parentWithLabel: Transition<Int>!
        var defaultChildOfLabeledParent: Transition<Bool>!
        var customChildOfLabeledParent: Transition<Bool>!
        var grandchild: Transition<Bool>!
        try runComposeUiTest { t in
            try t.setContent {
                parentWithoutLabel = updateTransition(1)
                defaultChildOfUnlabeledParent = parentWithoutLabel.createChildTransition { $0 == 1 }
                customChildOfUnlabeledParent = parentWithoutLabel.createChildTransition(label: "CustomChild") { $0 == 1 }
                parentWithLabel = updateTransition(1, label: "Parent")
                defaultChildOfLabeledParent = parentWithLabel.createChildTransition { $0 == 1 }
                customChildOfLabeledParent = parentWithLabel.createChildTransition(label: "CustomChild") { $0 == 1 }
                grandchild = customChildOfLabeledParent.createChildTransition(label: "Grandchild") { $0 }
            }
            try t.runOnIdle {
                XCTAssertNil(parentWithoutLabel.label)
                XCTAssertEqual(defaultChildOfUnlabeledParent.label, "ChildTransition")
                XCTAssertEqual(customChildOfUnlabeledParent.label, "CustomChild")
                XCTAssertEqual(parentWithLabel.label, "Parent")
                XCTAssertEqual(defaultChildOfLabeledParent.label, "Parent > ChildTransition")
                XCTAssertEqual(customChildOfLabeledParent.label, "Parent > CustomChild")
                XCTAssertEqual(grandchild.label, "Parent > CustomChild > Grandchild")
            }
        }
    }
}
#endif
