/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's DeferredTargetAnimationTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
final class DeferredTargetAnimationTest: XCTestCase {
    @MainActor
    func testDeferredTargetAnimationValue() async {
        let clock = FrameClock()
        /// What the scheduler's runCurrent does: lets every task that can go on do so.
        func runCurrent() async { for _ in 0..<20 { await Task.yield() } }
        await FrameClock.$current.withValue(clock) {
            let scope = TaskScope()
            let animation = DeferredTargetAnimation(TwoWayConverter<CGPoint>.point)

            // Verify initial value is null
            XCTAssertNil(animation.value)

            // Initialize to 10f, 20f
            let initialVal = animation.updateTarget(Offset(x: 10, y: 20), coroutineScope: scope)
            XCTAssertEqual(initialVal, Offset(x: 10, y: 20))
            XCTAssertEqual(animation.value, Offset(x: 10, y: 20))
            await runCurrent()

            // Update to a new target
            animation.updateTarget(Offset(x: 100, y: 200), coroutineScope: scope)
            await runCurrent()

            // Value shouldn't change yet because no frame has ticked
            XCTAssertEqual(animation.value, Offset(x: 10, y: 20))

            // Tick a frame (first frame initializes startTimeNanos)
            var timeNanos: Int64 = 0
            clock.sendFrame(timeNanos)
            await runCurrent()
            XCTAssertEqual(animation.value, Offset(x: 10, y: 20))

            // Tick another frame (second frame computes new value based on time elapsed)
            timeNanos += 16_000_000
            clock.sendFrame(timeNanos)
            await runCurrent()

            // It should start animating, so it should be between 10f and 100f, etc.
            XCTAssertNotEqual(animation.value, Offset(x: 10, y: 20))
            XCTAssertNotEqual(animation.value, Offset(x: 100, y: 200))

            // Tick enough frames to finish animation
            for _ in 0..<100 {
                timeNanos += 16_000_000
                clock.sendFrame(timeNanos)
                await runCurrent()
            }
            XCTAssertEqual(animation.value, Offset(x: 100, y: 200))
        }
    }
}
#endif
