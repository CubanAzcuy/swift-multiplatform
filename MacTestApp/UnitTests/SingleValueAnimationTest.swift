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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's SingleValueAnimationTest.kt.
import XCTest
@testable import SwiftMultiplatform

#if canImport(UIKit) || os(Android)
private func mix(_ start: Float, _ stop: Float, _ fraction: Float) -> Float { (1 - fraction) * start + fraction * stop }

/// Kotlin's `do { withFrameNanos { } } while (...)`: `onFrame` with the time since the first frame, until that is past `nanos`.
@MainActor
private func everyFrame(upTo nanos: Int64, _ onFrame: (Int64) -> Void) async {
    let startTime = await withFrameNanos()
    var time: Int64 = 0
    repeat {
        time = await withFrameNanos() - startTime
        if Task.isCancelled { return }
        onFrame(time)
    } while time <= nanos
}

// Compose's test dispatcher runs what waits for a frame before the frame is composed, so its tests assert while composing. Ours
// composes first: the same values are compared in the effect, once `expected` is that of the frame.
private func millis(_ nanos: Int64, _ upper: Int64) -> Float { Float(min(max(nanos / 1_000_000, 0), upper)) }

final class SingleValueAnimationTest: XCTestCase {
    func testAnimate1DTest() throws {
        let enabled = mutableStateOf(false)
        let expected = mutableStateOf(Float(250))
        var check: () -> Void = {}      // what is asserted of this frame, see above
        try runComposeUiTest { t in
            try t.setContent {
                Box {
                    let animationValue = animateDpAsState(enabled.value ? 50 : 250, animationSpec: tween(durationMillis: 100, easing: FastOutSlowInEasing))
                    if enabled.value {
                        LaunchedEffect(0) { _ in
                            await everyFrame(upTo: 100_000_000) {
                                expected.value = mix(250, 50, FastOutSlowInEasing.transform(millis($0, 100) / 100))
                                check()
                            }
                            expected.value = 50     // Animation is finished at this point
                        }
                        check = {
                            XCTAssertEqual(CGFloat(expected.value), animationValue)
                        }
                        if !enabled.value { check() }
                    } else {
                        XCTAssertEqual(250, animationValue)
                    }
                }
            }
            XCTAssertEqual(250, expected.value)
            try t.runOnIdle { enabled.value = true }
            try t.waitForIdle()
            XCTAssertEqual(50, expected.value)
        }
    }

    func testAnimate1DOnCoroutineTest() throws {
        let enabled = mutableStateOf(false)
        let expected = mutableStateOf(Float(250))
        var check: () -> Void = {}      // what is asserted of this frame, see above
        try runComposeUiTest { t in
            try t.setContent {
                Box {
                    // Animate from 250f to 50f when enable flips to true
                    let animationValue = animateFloatAsState(enabled.value ? 50 : 250, animationSpec: tween(durationMillis: 200, easing: FastOutLinearInEasing))
                    if enabled.value {
                        LaunchedEffect(0) { _ in
                            await everyFrame(upTo: 200_000_000) {
                                expected.value = mix(250, 50, FastOutLinearInEasing.transform(millis($0, 200) / 200))
                                check()
                            }
                            expected.value = 50
                        }
                    }
                    check = {
                        XCTAssertEqual(expected.value, animationValue)
                    }
                    if !enabled.value { check() }
                }
            }
            try t.runOnIdle { enabled.value = true }
            try t.waitForIdle()
            XCTAssertEqual(50, expected.value)
        }
    }

    func testAnimate2DTest() throws {
        let startVal: [Float] = [120, 56], endVal: [Float] = [0, 77]
        let expected = mutableStateOf(startVal)
        let spec = tween(durationMillis: 100, easing: LinearEasing)
        let size = TwoWayConverter<CGSize>.size, offset = TwoWayConverter<CGPoint>.point
        let enabled = mutableStateOf(false)
        var check: () -> Void = {}      // what is asserted of this frame, see above
        try runComposeUiTest { t in
            try t.setContent {
                Box {
                    let sizeValue = animateSizeAsState(size.fromVector(enabled.value ? endVal : startVal), animationSpec: spec)
                    let pxPositionValue = animateOffsetAsState(offset.fromVector(enabled.value ? endVal : startVal), animationSpec: spec)
                    if enabled.value {
                        LaunchedEffect(0) { _ in
                            await everyFrame(upTo: 100_000_000) {
                                let fraction = millis($0, 100) / 100
                                expected.value = [mix(startVal[0], endVal[0], fraction), mix(startVal[1], endVal[1], fraction)]
                                check()
                            }
                            expected.value = endVal
                        }
                    }
                    check = {
                        XCTAssertEqual(size.fromVector(expected.value), sizeValue)
                        XCTAssertEqual(offset.fromVector(expected.value), pxPositionValue)
                    }
                    if !enabled.value { check() }
                }
            }
            try t.runOnIdle { enabled.value = true }
            try t.waitForIdle()
            XCTAssertEqual(endVal, expected.value)
        }
    }

    func testAnimate4DRectTest() throws {
        let startVal: [Float] = [30, -76, 280, 35], endVal: [Float] = [-42, 89, 77, 100]
        let spec = tween(durationMillis: 100, easing: LinearOutSlowInEasing)
        let rect = TwoWayConverter<CGRect>.rect
        let enabled = mutableStateOf(false)
        let expected = mutableStateOf(startVal)
        var check: () -> Void = {}      // what is asserted of this frame, see above
        try runComposeUiTest { t in
            try t.setContent {
                Box {
                    let pxBoundsValue = animateRectAsState(rect.fromVector(enabled.value ? endVal : startVal), animationSpec: spec)
                    if enabled.value {
                        LaunchedEffect(0) { _ in
                            await everyFrame(upTo: 100_000_000) {
                                let fraction = LinearOutSlowInEasing.transform(millis($0, 100) / 100)
                                expected.value = (0..<4).map { mix(startVal[$0], endVal[$0], fraction) }
                                check()
                            }
                            expected.value = endVal
                        }
                    }
                    // Check this every frame
                    check = {
                        XCTAssertEqual(rect.fromVector(expected.value), pxBoundsValue)
                    }
                    if !enabled.value { check() }
                }
            }
            try t.runOnIdle { enabled.value = true }
            try t.waitForIdle()
            XCTAssertEqual(endVal, expected.value)
        }
    }

    func testAnimateColorTest() throws {
        let cyan = Color(0, 1, 1)
        let enabled = mutableStateOf(false)
        let expected = mutableStateOf(Color.black)
        var check: () -> Void = {}      // what is asserted of this frame, see above
        try runComposeUiTest { t in
            try t.setContent {
                Box {
                    let value = animateColorAsState(enabled.value ? cyan : .black, animationSpec: tween(durationMillis: 100, easing: FastOutLinearInEasing))
                    if enabled.value {
                        LaunchedEffect(0) { _ in
                            await everyFrame(upTo: 100_000_000) {
                                expected.value = lerp(Color.black, cyan, FastOutLinearInEasing.transform(millis($0, 100) / 100))
                                check()
                            }
                            expected.value = cyan
                        }
                    }
                    // Check every frame
                    check = {
                        XCTAssertEqual(expected.value.red, value.red, accuracy: 1 / 255)
                        XCTAssertEqual(expected.value.green, value.green, accuracy: 1 / 255)
                        XCTAssertEqual(expected.value.blue, value.blue, accuracy: 1 / 255)
                        XCTAssertEqual(expected.value.alpha, value.alpha, accuracy: 1 / 255)
                    }
                    if !enabled.value { check() }
                }
            }
            try t.runOnIdle { enabled.value = true }
            try t.waitForIdle()
            XCTAssertEqual(cyan, expected.value)
        }
    }

    func testFrameByFrameInterruptionTest() throws {
        let enabled = mutableStateOf(false)
        let currentValue = mutableStateOf(CGPoint(x: -300, y: -300))
        try runComposeUiTest { t in
            try t.setContent {
                Box {
                    let destination = remember { mutableStateOf(CGPoint(x: 600, y: 600)) }
                    let offsetValue = animateValueAsState(enabled.value ? destination.value : .zero, converter: .point,
                                                          animationSpec: spring(), visibilityThreshold: CGPoint(x: 0.5, y: 0.5))
                    if enabled.value {
                        LaunchedEffect(enabled.value) { _ in
                            var startTime: Int64 = -1
                            while !Task.isCancelled {
                                let current = await withFrameMillis()
                                if startTime < 0 { startTime = current }
                                // The target is moved a little on every frame: the animation must not stay frozen.
                                destination.value = destination.value.x >= 600 ? CGPoint(x: 599, y: 599) : CGPoint(x: 601, y: 601)
                                currentValue.value = offsetValue.value
                                if current - startTime > 1000 { break }
                            }
                        }
                    }
                }
            }
            try t.runOnIdle {
                enabled.value = true
                XCTAssertEqual(CGPoint(x: -300, y: -300), currentValue.value)
            }
            try t.waitUntil(timeoutMillis: 1300) { currentValue.value.x > 300 && currentValue.value.y > 300 }
        }
    }

    func testVisibilityThresholdTest() throws {
        try thresholds(floatThreshold: 0.01, offsetThreshold: 0.5, ownSpecs: true)
    }

    func testDefaultVisibilityThresholdTest() throws {
        try thresholds(floatThreshold: 0.1, offsetThreshold: 0.5, ownSpecs: false)
    }

    /// Google's two tests differ in the specs the animations get and in how close they must be.
    private func thresholds(floatThreshold: Float, offsetThreshold: Float, ownSpecs: Bool) throws {
        let specForFloat = FloatSpringSpec(visibilityThreshold: floatThreshold)
        let specForOffset = FloatSpringSpec(visibilityThreshold: offsetThreshold)
        let expectedFloat = mutableStateOf(Float(0))
        let expectedOffset = mutableStateOf(CGPoint.zero)
        let enabled = mutableStateOf(false)
        var check: () -> Void = {}      // what is asserted of this frame, see above
        try runComposeUiTest { t in
            try t.setContent {
                Box {
                    let target = enabled.value ? CGPoint(x: 100, y: 100) : .zero
                    let offsetValue = ownSpecs ? animateOffsetAsState(target, animationSpec: spring(visibilityThreshold: 0.5))
                        : animateOffsetAsState(target)
                    let floatValue = ownSpecs ? animateFloatAsState(enabled.value ? 100 : 0, animationSpec: spring(visibilityThreshold: 0.01))
                        : animateFloatAsState(enabled.value ? 100 : 0)
                    let durationForFloat = specForFloat.getDurationNanos(initialValue: 0, targetValue: 100, initialVelocity: 0)
                    let durationForOffset = specForOffset.getDurationNanos(initialValue: 0, targetValue: 100, initialVelocity: 0)
                    if enabled.value {
                        LaunchedEffect(0) { _ in
                            await everyFrame(upTo: durationForFloat) { playTime in
                                expectedFloat.value = playTime < durationForFloat
                                    ? specForFloat.getValueFromNanos(playTime, initialValue: 0, targetValue: 100, initialVelocity: 0) : 100
                                if playTime < durationForOffset {
                                    let offset = CGFloat(specForOffset.getValueFromNanos(playTime, initialValue: 0, targetValue: 100, initialVelocity: 0))
                                    expectedOffset.value = CGPoint(x: offset, y: offset)
                                } else {
                                    expectedOffset.value = CGPoint(x: 100, y: 100)
                                }
                                check()
                            }
                            expectedFloat.value = 100
                        }
                    }
                    if ownSpecs {
                        // Apple's springs are stepped from frame to frame (hand tuned): as close, not the same bits.
                        check = {
                            #if canImport(UIKit)
                            XCTAssertEqual(expectedOffset.value.x, offsetValue.x, accuracy: 0.5)
                            XCTAssertEqual(expectedFloat.value, floatValue, accuracy: 0.5)
                            #else
                            XCTAssertEqual(expectedOffset.value, offsetValue)
                            XCTAssertEqual(expectedFloat.value, floatValue)
                            #endif
                        }
                        if !enabled.value { check() }
                    } else {
                        // Within the visibility threshold
                        check = {
                            XCTAssertEqual(expectedOffset.value.x, offsetValue.x, accuracy: 0.1)
                            XCTAssertEqual(expectedOffset.value.y, offsetValue.y, accuracy: 0.1)
                            XCTAssertEqual(expectedFloat.value, floatValue, accuracy: 0.5)
                        }
                        if !enabled.value { check() }
                    }
                }
            }
            try t.runOnIdle { enabled.value = true }
            try t.waitForIdle()
        }
    }

    func testCustomSpringSpecVisibilityThresholdTest() throws {
        try snapsAtThreshold(from: 0, to: 1, threshold: 0.1)
    }

    func testCustomSpringSpecLargeVisibilityThresholdTest() throws {
        try snapsAtThreshold(from: 200, to: 1000, threshold: 5)
    }

    /// A very slow spring: once within `threshold` of the target its value is the target.
    private func snapsAtThreshold(from: Float, to: Float, threshold: Float) throws {
        let customSpec = spring(stiffness: Spring.StiffnessVeryLow, visibilityThreshold: threshold)
        let target = mutableStateOf(from)
        var latestValue = from
        var isFinished = false
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                latestValue = animateFloatAsState(target.value, animationSpec: customSpec, finishedListener: { _ in isFinished = true })
            }
            try t.runOnIdle { target.value = to }
            // Advance the clock frame by frame and record values
            var values: [Float] = []
            while !isFinished && values.count <= 2000 {
                values.append(latestValue)
                t.mainClock.advanceTimeByFrame()
                try t.waitForIdle()
            }
            values.append(latestValue)
            XCTAssertTrue(isFinished, "Animation should be finished")
            XCTAssertEqual(to, values.last)
            for v in values where v != to {
                XCTAssertTrue(v <= to - threshold, "Value \(v) is within \(threshold) of \(to) and was not snapped")
            }
            XCTAssertTrue(values.count > 2, "Should have multiple values")
        }
    }

    func testUpdateAnimationSpecTest() throws {
        let duration = mutableStateOf(100)
        let firstRun = mutableStateOf(true)
        let enabled = mutableStateOf(false)
        let expected = mutableStateOf(Float(250))
        var check: () -> Void = {}      // what is asserted of this frame, see above
        try runComposeUiTest { t in
            try t.setContent {
                Box {
                    let animationValue = animateDpAsState(enabled.value ? 50 : 250,
                                                          animationSpec: tween(durationMillis: duration.value, easing: FastOutSlowInEasing))
                    check = {
                        XCTAssertEqual(CGFloat(expected.value), animationValue)
                    }
                    if firstRun.value { check() }
                    if !firstRun.value {
                        LaunchedEffect(enabled.value) { _ in
                            XCTAssertEqual(enabled.value ? 100 : 200, duration.value)
                            await everyFrame(upTo: Int64(duration.value) * 1_000_000) {
                                let fraction = FastOutSlowInEasing.transform(millis($0, Int64(duration.value)) / Float(duration.value))
                                expected.value = enabled.value ? mix(250, 50, fraction) : mix(50, 250, fraction)
                                check()
                            }
                            if !Task.isCancelled { expected.value = enabled.value ? 50 : 250 }
                        }
                    }
                }
            }
            try t.runOnIdle {
                enabled.value = true
                firstRun.value = false
            }
            try t.waitForIdle()
            XCTAssertEqual(50, expected.value)
            try t.runOnIdle {
                enabled.value = false
                duration.value = 200
            }
            try t.waitForIdle()
            XCTAssertEqual(250, expected.value)
        }
    }

    func testUpdateVisibilityThresholdTest() throws {
        let duration = mutableStateOf(100)
        let firstRun = mutableStateOf(true)
        let visibilityThreshold = mutableStateOf(CGFloat(0))
        let enabled = mutableStateOf(false)
        let expected = mutableStateOf(CGFloat(250))
        var finished = false
        var midpoint = false
        var check: () -> Void = {}      // what is asserted of this frame, see above
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                Box {
                    let animationValue = animateValueAsState(enabled.value ? 50 : 250, converter: .cgFloat,
                                                             animationSpec: tween(durationMillis: duration.value, easing: FastOutSlowInEasing),
                                                             visibilityThreshold: visibilityThreshold.value,
                                                             finishedListener: { _ in finished = true }).value
                    check = { XCTAssertEqual(expected.value, animationValue) }
                    if firstRun.value { check() }
                    if !firstRun.value {
                        LaunchedEffect(enabled.value) { _ in
                            XCTAssertEqual(enabled.value ? 100 : 200, duration.value)
                            await everyFrame(upTo: Int64(duration.value) * 1_000_000) {
                                let fraction = FastOutSlowInEasing.transform(millis($0, Int64(duration.value)) / Float(duration.value))
                                expected.value = CGFloat(enabled.value ? mix(250, 50, fraction) : mix(50, 250, fraction))
                                if fraction > 0.5 { midpoint = true }
                                check()
                            }
                            expected.value = enabled.value ? 50 : 250
                        }
                    }
                }
            }
            t.runOnUiThread {
                finished = false
                enabled.value = true
                firstRun.value = false
            }
            try t.mainClock.advanceTimeUntil { midpoint }
            t.runOnUiThread { visibilityThreshold.value = 10 }
            try t.mainClock.advanceTimeUntil { finished }
            XCTAssertEqual(50, expected.value)
        }
    }

    private struct Request<V> { let target: Int; let with: V }

    private func renderAnimatedValue(_ value: Int) { Box(Modifier.testTag("value-\(value)").size(16, 16)) }

    func testAnimateIntAsStateUpdatesRenderedValueWhenLabelAndTargetChange() throws {
        try intRequest(labels: false)
    }

    func testAnimateIntAsStateUpdatesRenderedValueWhenLabelChangesBeforeTargetChange() throws {
        try intRequest(labels: true)
    }

    private func intRequest(labels labelFirst: Bool) throws {
        let request = mutableStateOf(Request(target: 0, with: "first"))
        var finishedValue: Int?
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                self.renderAnimatedValue(animateIntAsState(request.value.target,
                                                           animationSpec: tween(durationMillis: 100, easing: LinearEasing),
                                                           label: request.value.with, finishedListener: { finishedValue = $0 }))
            }
            try t.onNodeWithTag("value-0").assertExists()
            if labelFirst {
                try t.runOnIdle { request.value = Request(target: 0, with: "second") }
                t.mainClock.advanceTimeByFrame()
                t.mainClock.advanceTimeByFrame()
                try t.waitForIdle()
            }
            try t.runOnIdle { request.value = Request(target: 100, with: "second") }
            t.mainClock.advanceTimeBy(160)
            try t.runOnIdle { XCTAssertEqual(100, finishedValue) }
            try t.onNodeWithTag("value-100").assertExists()
        }
    }

    func testAnimateValueAsStateUpdatesRenderedValueWhenTypeConverterAndTargetChange() throws {
        func intConverter() -> TwoWayConverter<Int> { TwoWayConverter(toVector: { [Float($0)] }, fromVector: { Int($0[0]) }) }
        let request = mutableStateOf(Request(target: 0, with: intConverter()))
        var finishedValue: Int?
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                self.renderAnimatedValue(animateValueAsState(request.value.target, converter: request.value.with,
                                                             animationSpec: tween(durationMillis: 100, easing: LinearEasing),
                                                             finishedListener: { finishedValue = $0 }).value)
            }
            try t.onNodeWithTag("value-0").assertExists()
            try t.runOnIdle { request.value = Request(target: 100, with: intConverter()) }
            t.mainClock.advanceTimeBy(160)
            try t.runOnIdle { XCTAssertEqual(100, finishedValue) }
            try t.onNodeWithTag("value-100").assertExists()
        }
    }
}
#endif
