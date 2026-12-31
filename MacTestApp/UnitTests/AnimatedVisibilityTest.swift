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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's AnimatedVisibilityTest.kt. Sizes are in dp, where
// Google's are in pixels. The first tests of the file are here; the seeking, lookahead, interruption and veil ones are not yet.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
private func mix(_ start: CGFloat, _ stop: CGFloat, _ fraction: Float) -> CGFloat { start + (stop - start) * CGFloat(fraction) }

final class AnimatedVisibilityTest: XCTestCase {
    private let frameDuration = 16

    /// Google's three passes over ten frames: in, out, in again. `check` gets the eased fraction.
    private func inOutIn(_ t: ComposeUiTest, _ visible: MutableState<Bool>, disposed: () -> Bool,
                         enterCheck: (Float) -> Void, exitCheck: (Float) -> Void) throws {
        func pass(_ easing: Easing, _ check: (Float) -> Void) throws {
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            for i in stride(from: 0, through: 160, by: frameDuration) {
                check(easing.transform(Float(i) / 160))
                t.mainClock.advanceTimeBy(Int64(frameDuration))
                try t.waitForIdle()
            }
        }
        try t.runOnIdle { visible.value = true }
        XCTAssertFalse(disposed())
        try pass(LinearOutSlowInEasing, enterCheck)
        try t.runOnIdle { visible.value = false }
        try pass(FastOutSlowInEasing, exitCheck)
        t.mainClock.autoAdvance = true
        try t.waitUntil(timeoutMillis: 1_000) { disposed() }
        t.mainClock.autoAdvance = false
        try t.runOnIdle { visible.value = true }
        try pass(LinearOutSlowInEasing, enterCheck)
    }

    func testAnimateVisibilityExpandShrinkTest() throws {
        let measured = TestModifier()
        let visible = mutableStateOf(false)
        let offset = mutableStateOf(CGPoint.zero)
        var disposed = false
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                CompositionLocalProvider(LocalDensity.provides(Density(density: 1))) {
                    AnimatedVisibility(visible.value, modifier: measured.modifier,
                                       enter: expandIn(animationSpec: tween(durationMillis: 160, easing: LinearOutSlowInEasing),
                                                       expandFrom: .bottomEnd) { full in
                                           CGSize(width: full.width / 4, height: full.height / 2)
                                       },
                                       exit: shrinkOut(animationSpec: tween(durationMillis: 160, easing: FastOutSlowInEasing),
                                                       shrinkTowards: .centerStart) { full in
                                           CGSize(width: full.width / 10, height: full.height / 5)
                                       }) { _ in
                        Box(Modifier.requiredSize(100, 100).onGloballyPositioned { offset.value = $0.localToRoot(.zero) }) {
                            DisposableEffect(0) { { disposed = true } }
                        }
                    }
                }
            }
            let full: CGFloat = 100
            try inOutIn(t, visible, disposed: { disposed }, enterCheck: { fraction in
                let width = mix(25, full, fraction), height = mix(50, full, fraction)
                XCTAssertEqual(width, measured.width, accuracy: 2)
                XCTAssertEqual(height, measured.height, accuracy: 2)
                XCTAssertEqual(width - full, offset.value.x, accuracy: 2)
                XCTAssertEqual(height - full, offset.value.y, accuracy: 2)
            }, exitCheck: { fraction in
                let width = mix(full, 10, fraction), height = mix(full, 20, fraction)
                XCTAssertEqual(width, measured.width, accuracy: 2)
                XCTAssertEqual(height, measured.height, accuracy: 2)
                XCTAssertEqual(0, offset.value.x, accuracy: 2)
                XCTAssertEqual((height - full) / 2, offset.value.y, accuracy: 2)
            })
        }
    }

    func testAnimateVisibilitySlideTest() throws {
        let measured = TestModifier()
        let visible = mutableStateOf(false)
        let offset = mutableStateOf(CGPoint.zero)
        var disposed = false
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                AnimatedVisibility(visible.value, modifier: measured.modifier,
                                   enter: slideIn(animationSpec: tween(durationMillis: 160, easing: LinearOutSlowInEasing)) { full in
                                       CGPoint(x: full.width / 4, y: -full.height / 2)
                                   },
                                   exit: slideOut(animationSpec: tween(durationMillis: 160, easing: FastOutSlowInEasing)) { full in
                                       CGPoint(x: -full.width / 10, y: full.height / 5)
                                   }) { _ in
                    Box(Modifier.requiredSize(100, 100).onGloballyPositioned { offset.value = $0.localToRoot(.zero) }) {
                        DisposableEffect(0) { { disposed = true } }
                    }
                }
            }
            try inOutIn(t, visible, disposed: { disposed }, enterCheck: { fraction in
                XCTAssertEqual(100, measured.width, accuracy: 2)
                XCTAssertEqual(100, measured.height, accuracy: 2)
                XCTAssertEqual(mix(25, 0, fraction), offset.value.x, accuracy: 2)
                XCTAssertEqual(mix(-50, 0, fraction), offset.value.y, accuracy: 2)
            }, exitCheck: { fraction in
                XCTAssertEqual(100, measured.width, accuracy: 2)
                XCTAssertEqual(100, measured.height, accuracy: 2)
                XCTAssertEqual(mix(0, -10, fraction), offset.value.x, accuracy: 2)
                XCTAssertEqual(mix(0, 20, fraction), offset.value.y, accuracy: 2)
            })
        }
    }

    func testAnimateVisibilityContentSizeChangeTest() throws {
        let size = mutableStateOf(CGFloat(40))
        let measured = TestModifier()
        let visible = mutableStateOf(true)
        try runComposeUiTest { t in
            try t.setContent {
                CompositionLocalProvider(LocalDensity.provides(Density(density: 1))) {
                    AnimatedVisibility(visible.value, modifier: measured.modifier) { _ in
                        Box(Modifier.size(size.value, size.value)) {}
                    }
                }
            }
            func expect(_ side: CGFloat, line: UInt = #line) {
                XCTAssertEqual(side, measured.height, line: line)
                XCTAssertEqual(side, measured.width, line: line)
            }
            try t.runOnIdle { expect(40); size.value = 60 }
            try t.runOnIdle { expect(60) }
            try t.runOnIdle { visible.value = false }
            try t.runOnIdle { visible.value = true }
            try t.runOnIdle { expect(60); size.value = 30 }
            try t.runOnIdle { expect(30) }
        }
    }

    /// The value of the transition whose label says `what` follows the easing of the way in (500 ms) and out (300 ms).
    private func followsEasing(_ what: String, enter: EnterTransition, exit: ExitTransition) throws {
        let visible = mutableStateOf(false)
        let easing = FastOutLinearInEasing, easingOut = FastOutSlowInEasing
        var seen: Float = 0
        try runComposeUiTest { t in
            try t.setContent {
                AnimatedVisibility(visible.value, enter: enter, exit: exit) { scope in
                    Box(Modifier.size(20, 20).background(Color.white)) {}
                    let enterExit = scope.transition
                    LaunchedEffect(visible.value) { _ in
                        var done = false
                        while !done && !Task.isCancelled {
                            // Inside the frame, before it composes: at the end the composition takes the animations away.
                            try? await withFrameNanos { _ in
                                let value = enterExit.animations.first { $0.label.lowercased().contains(what) }?.anyValue as? Float
                                let millis = Float(enterExit.playTimeNanos / 1_000_000)
                                if enterExit.targetState == .visible {
                                    seen = value ?? -1
                                    if enterExit.currentState != .visible {
                                        XCTAssertEqual(easing.transform(millis / 500), seen, accuracy: 0.01)
                                    } else {
                                        XCTAssertEqual(1, seen)
                                        done = true
                                    }
                                } else if enterExit.targetState == .postExit {
                                    seen = value ?? -1
                                    if enterExit.currentState != .postExit {
                                        XCTAssertEqual(1 - easingOut.transform(millis / 300), seen, accuracy: 0.01)
                                    } else {
                                        XCTAssertEqual(0, seen)
                                        done = true
                                    }
                                } else {
                                    done = enterExit.currentState == enterExit.targetState
                                }
                            }
                        }
                    }
                }
            }
            try t.runOnIdle { visible.value = true }
            try t.runOnIdle {
                XCTAssertEqual(1, seen)
                visible.value = false
            }
            try t.runOnIdle { XCTAssertEqual(0, seen) }
        }
    }

    func testAnimateVisibilityFadeTest() throws {
        try followsEasing("alpha", enter: fadeIn(animationSpec: tween(durationMillis: 500, easing: FastOutLinearInEasing)),
                          exit: fadeOut(animationSpec: tween(durationMillis: 300, easing: FastOutSlowInEasing)))
    }

    func testAnimateVisibilityScaleTest() throws {
        try followsEasing("scale", enter: scaleIn(animationSpec: tween(durationMillis: 500, easing: FastOutLinearInEasing)),
                          exit: scaleOut(animationSpec: tween(durationMillis: 300, easing: FastOutSlowInEasing)))
    }

    func testTestScaleInAndScaleOutDefaultVisibilityThreshold() {
        func threshold(_ spec: AnimationSpec?) -> Float? {
            if case let .spring(_, _, visibility)? = spec { return visibility }
            return nil
        }
        XCTAssertEqual(0.002, threshold(scaleIn().data.scale?.animationSpec))
        XCTAssertEqual(0.002, threshold(scaleOut().data.scale?.animationSpec))
    }

    func testTestEnterTransitionNoneAndExitTransitionNone() throws {
        let measured = TestModifier()
        let visible = MutableTransitionState(false)
        var disposed = false
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                CompositionLocalProvider(LocalDensity.provides(Density(density: 1))) {
                    AnimatedVisibility(visibleState: visible, modifier: measured.modifier, enter: .None, exit: .None) { _ in
                        Box(Modifier.requiredSize(100, 100)) {
                            DisposableEffect(0) { { disposed = true } }
                        }
                    }
                }
            }
            try t.runOnIdle {
                XCTAssertEqual(0, measured.width)
                XCTAssertEqual(0, measured.height)
                visible.targetState = true
            }
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle {
                XCTAssertEqual(100, measured.width)
                XCTAssertEqual(100, measured.height)
                visible.targetState = false
                XCTAssertFalse(disposed)
            }
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            try t.runOnIdle { XCTAssertTrue(disposed) }
        }
    }
}
#endif
