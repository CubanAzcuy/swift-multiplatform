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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's InfiniteTransitionTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
private let MillisToNanos: Int64 = 1_000_000

final class InfiniteTransitionTest: XCTestCase {
    func testTransitionTest() throws {
        let red = Color(1, 0, 0), green = Color(0, 1, 0)
        let colorAnim = TargetBasedAnimation(animationSpec: tween(durationMillis: 1000), typeConverter: .color,
                                             initialValue: red, targetValue: green)
        // Animate from 0f to 0f for 1000ms
        let frames = keyframes(durationMillis: 1000) { k in k.at(0, 0); k.at(400, 200); k.at(1000, 1000) }
        let keyframesAnim = TargetBasedAnimation(animationSpec: frames, typeConverter: .float, initialValue: Float(0), targetValue: 0)
        let runAnimation = mutableStateOf(true)
        try runComposeUiTest { t in
            // Manually advance the clock to prevent the infinite transition from being cancelled
            t.mainClock.autoAdvance = false
            try t.setContent {
                let transition = rememberInfiniteTransition()
                if runAnimation.value {
                    let animFloat = transition.animateFloat(initialValue: 0, targetValue: 0,
                                                            animationSpec: infiniteRepeatable(frames, repeatMode: .reverse))
                    let animColor = transition.animateColor(initialValue: red, targetValue: green,
                                                            animationSpec: infiniteRepeatable(tween(durationMillis: 1000)))
                    LaunchedEffect(0) { _ in
                        let startTime = await withFrameNanos()
                        var playTime: Int64 = 0
                        while playTime < 2100 && !Task.isCancelled {
                            playTime = await withFrameNanos() - startTime
                            var iterationTime = playTime % (2000 * MillisToNanos)
                            if iterationTime > 1000 * MillisToNanos { iterationTime = 2000 * MillisToNanos - iterationTime }
                            let expectedFloat = keyframesAnim.getValueFromNanos(iterationTime)
                            let expectedColor = colorAnim.getValueFromNanos(playTime % (1000 * MillisToNanos))
                            XCTAssertEqual(expectedFloat, animFloat.value, accuracy: 0.01)
                            XCTAssertEqual(expectedColor, animColor.value)
                        }
                        runAnimation.value = false
                    }
                }
            }
            // Manually advance the clock
            var count = 0
            while runAnimation.value && count < 1000 {
                t.mainClock.advanceTimeByFrame()
                try t.waitForIdle()
                count += 1
            }
            XCTAssertFalse(runAnimation.value)
        }
    }
}
#endif
