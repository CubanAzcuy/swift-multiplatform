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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's TweenAnimationTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class TweenAnimationTest: XCTestCase {
    private func vectorized(_ spec: AnimationSpec) -> VectorizedAnimationSpec { spec.vectorize(TwoWayConverter<Float>.float) }

    func testDelayCorrectness() {
        let testDelay = 100
        let testDuration = 200

        let animation = vectorized(tween(durationMillis: testDuration, delayMillis: 100, easing: LinearEasing))

        func atPlaytime(_ playTime: Int) -> Float { animation.getValue(playTime, start: 0, end: 1000, startVelocity: 0) }

        XCTAssertEqual(atPlaytime(0), 0)
        XCTAssertEqual(atPlaytime(testDelay / 2), 0)
        XCTAssertEqual(atPlaytime(testDelay), 0)
        XCTAssertNotEqual(atPlaytime(testDelay + 1), 0)
    }

    func testEasingIsApplied() {
        let totalDuration = 300

        let accelerateEasing = Easing { fraction in fraction * 2 }

        let animation = vectorized(tween(durationMillis: totalDuration, easing: accelerateEasing))

        let fraction: Float = 0.3
        let value = animation.at(Int(Float(totalDuration) * fraction))
        let expectedValue = accelerateEasing.transform(fraction)
        XCTAssertEqual(value, expectedValue)
    }

    func testEndValueCalculatedForPlaytimeOverDuration() {
        let testDuration = 200

        let animation = vectorized(tween(durationMillis: testDuration))

        XCTAssertEqual(animation.at(testDuration + 10), 1)
    }
}
