/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's KeyframeArcAnimationTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
final class KeyframeArcAnimationTest: XCTestCase {
    private let timeMillis = 3000
    private let initialValue: Float = 0
    private let targetValue: Float = 600
    private let error: Float = 0.0001

    private func value(_ animation: VectorizedAnimationSpec, _ millis: Int64) -> [Float] {
        animation.getValueFromNanos(millis * 1_000_000, initialValue: [initialValue, initialValue], targetValue: [targetValue, targetValue],
                                    initialVelocity: [0, 0])
    }

    private func linearValueAt(_ timePercent: Float) -> [Float] {
        let value = timePercent * targetValue
        return [value, value]
    }

    private func point(_ x: Float, _ y: Float) -> CGPoint { CGPoint(x: CGFloat(x), y: CGFloat(y)) }

    func test2DArcKeyFrame_interpolatedValues() {
        var arcVector: [Float]
        var linearVector: [Float]

        // Test above, below, linear keyframes
        let keyframeAnimation = keyframes(converter: .point) { frames in
            frames.durationMillis = timeMillis

            frames.at(0, point(initialValue, initialValue), easing: LinearEasing, arcMode: .ArcAbove)
            frames.at(1000, point(200, 200), easing: LinearEasing, arcMode: .ArcBelow)
            frames.atFraction(2 / 3, point(400, 400), easing: LinearEasing, arcMode: .ArcLinear)
        }.vectorize(TwoWayConverter<CGPoint>.point)

        arcVector = value(keyframeAnimation, 500)
        linearVector = linearValueAt(1 / 6)
        XCTAssertTrue(arcVector[0] > linearVector[0]) // X is higher for ArcAbove (in this scenario)
        XCTAssertTrue(arcVector[1] < linearVector[1]) // Y is lower for ArcAbove (in this scenario)

        arcVector = value(keyframeAnimation, 1500)
        linearVector = linearValueAt(3 / 6)
        XCTAssertTrue(arcVector[0] < linearVector[0]) // X is lower for ArcBelow
        XCTAssertTrue(arcVector[1] > linearVector[1]) // Y is higher for ArcBelow

        arcVector = value(keyframeAnimation, 2500)
        linearVector = linearValueAt(5 / 6)
        XCTAssertEqual(linearVector[0], arcVector[0], accuracy: error) // X is equals for ArcLinear
        XCTAssertEqual(linearVector[1], arcVector[1], accuracy: error) // Y is equals for ArcLinear
    }

    func test2DArcKeyFrame_multipleEasing() {
        var arcVector: [Float]
        var linearVector: [Float]

        // We test different Easing curves using Linear arc mode
        let keyframeAnimation = keyframes(converter: .point) { frames in
            frames.durationMillis = timeMillis

            frames.at(0, .Zero, easing: EaseInCubic, arcMode: .ArcLinear)
            frames.at(1000, point(200, 200), easing: LinearEasing, arcMode: .ArcLinear)
            frames.atFraction(2 / 3, point(400, 400), easing: EaseOutCubic, arcMode: .ArcLinear)
        }.vectorize(TwoWayConverter<CGPoint>.point)

        // Start with EaseInCubic, which is always a lower value
        arcVector = value(keyframeAnimation, 500)
        linearVector = linearValueAt(1 / 6)
        // X & Y are lower for EaseInCubic
        XCTAssertTrue(arcVector[0] < linearVector[0])
        XCTAssertTrue(arcVector[1] < linearVector[1])

        // Then, LinearEasing, which is always equals
        arcVector = value(keyframeAnimation, 1500)
        linearVector = linearValueAt(3 / 6)
        XCTAssertEqual(linearVector[0], arcVector[0], accuracy: error) // X is equals with LinearEasing
        XCTAssertEqual(linearVector[1], arcVector[1], accuracy: error) // Y is equals with LinearEasing

        // Then, EaseOutCubic, which is always a higher value
        arcVector = value(keyframeAnimation, 2500)
        linearVector = linearValueAt(5 / 6)
        // X & Y are higher for EaseOutCubic
        XCTAssertTrue(arcVector[0] > linearVector[0])
        XCTAssertTrue(arcVector[1] > linearVector[1])
    }
}
#endif
