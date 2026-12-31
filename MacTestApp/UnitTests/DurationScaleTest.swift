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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's DurationScaleTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class DurationScaleTest: XCTestCase {
    @MainActor
    func testAnimatable() async {
        await MotionDurationScale.$override.withValue(5) {
            await runWithFrames(Array(stride(from: 0, through: 500, by: 10))) {
                var playTime = 0
                await animate(initialValue: 0, targetValue: 500, animationSpec: tween(durationMillis: 100, easing: LinearEasing)) { value, _ in
                    XCTAssertEqual(Float(playTime), value)
                    playTime += 10
                }
                XCTAssertEqual(playTime, 510)
            }
        }

        await MotionDurationScale.$override.withValue(0) {
            await runWithFrames([0, 0]) {
                var calls = 0
                await animate(initialValue: 0, targetValue: 500, animationSpec: tween(durationMillis: 100, easing: LinearEasing)) { value, _ in
                    // This should finish right away
                    XCTAssertEqual(500, value)
                    calls += 1
                }
                XCTAssertGreaterThan(calls, 0)
                var frames = 0
                await animate(initialValue: 0, targetValue: 100, animationSpec: .infiniteRepeatable(tween(durationMillis: 100))) { value, _ in
                    // This should finish right away
                    XCTAssertEqual(100, value)
                    frames += 1
                    if frames > 1 { withUnsafeCurrentTask { $0?.cancel() } } // not to run for ever where it does not
                }
                XCTAssertEqual(frames, 1)
            }
        }
    }
}
