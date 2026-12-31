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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's ArcAnimationTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
private let timeMillis = 1000
private let initialValue: Float = 0
private let targetValue: Float = 300
private let error: Float = 0.01

final class ArcAnimationTest: XCTestCase {
    private struct Arc {
        let spec: VectorizedAnimationSpec, size: Int
        func at(_ timePercent: Float, _ read: (VectorizedAnimationSpec, Int64, [Float], [Float], [Float]) -> [Float]) -> [Float] {
            read(spec, Int64(Float(timeMillis) * timePercent) * 1_000_000, [Float](repeating: initialValue, count: size),
                 [Float](repeating: targetValue, count: size), [Float](repeating: 0, count: size))
        }
        func valueAt(_ timePercent: Float) -> [Float] {
            at(timePercent) { $0.getValueFromNanos($1, initialValue: $2, targetValue: $3, initialVelocity: $4) }
        }
        func velocityAt(_ timePercent: Float) -> [Float] {
            at(timePercent) { $0.getVelocityFromNanos($1, initialValue: $2, targetValue: $3, initialVelocity: $4) }
        }
    }

    private func createArcAnimation(_ size: Int, _ mode: ArcMode, _ easing: Easing = LinearEasing) -> Arc {
        let spec = ArcAnimationSpec(mode: mode, durationMillis: timeMillis, easing: easing)
        let vector = TwoWayConverter<[Float]>(toVector: { $0 }, fromVector: { $0 })
        return Arc(spec: spec.vectorize(vector), size: size)
    }

    private func linearValueAt(_ size: Int, _ timePercent: Float) -> [Float] {
        [Float](repeating: timePercent * targetValue, count: size)
    }

    private func checkAbove(_ size: Int, line: UInt = #line) {
        let animation = createArcAnimation(size, .ArcAbove)
        // Test values at 25%, 50%, 75%
        for t: Float in [0.25, 0.5, 0.75] {
            let arcValue = animation.valueAt(t), linearValue = linearValueAt(size, t)
            XCTAssertTrue(arcValue[0] > linearValue[0], line: line)
            XCTAssertTrue(arcValue[1] < linearValue[1], line: line)
        }
        // The curve should be symmetric
        XCTAssertEqual(targetValue - animation.valueAt(0.25)[0], animation.valueAt(0.75)[1], accuracy: error, line: line)

        // Test that velocity at 50% is equal on both components
        var arcVelocity = animation.velocityAt(0.5)
        XCTAssertEqual(arcVelocity[0], arcVelocity[1], accuracy: error, line: line)

        // Test that at 0%, the Y velocity is zero, and at 100% the X one
        arcVelocity = animation.velocityAt(0.0)
        XCTAssertEqual(0, arcVelocity[1], accuracy: error, line: line)
        XCTAssertTrue(arcVelocity[0] > error, line: line)
        arcVelocity = animation.velocityAt(1)
        XCTAssertEqual(0, arcVelocity[0], accuracy: error, line: line)
        XCTAssertTrue(arcVelocity[1] > error, line: line)
    }

    func test2DInterpolation_withArcAbove() { checkAbove(2) }

    func test2DInterpolation_withArcBelow() {
        let animation = createArcAnimation(2, .ArcBelow)
        for t: Float in [0.25, 0.5, 0.75] {
            let arcValue = animation.valueAt(t), linearValue = linearValueAt(2, t)
            XCTAssertTrue(arcValue[0] < linearValue[0])
            XCTAssertTrue(arcValue[1] > linearValue[1])
        }
        XCTAssertEqual(targetValue - animation.valueAt(0.25)[1], animation.valueAt(0.75)[0], accuracy: error)

        var arcVelocity = animation.velocityAt(0.5)
        XCTAssertEqual(arcVelocity[0], arcVelocity[1], accuracy: error)

        arcVelocity = animation.velocityAt(0.0)
        XCTAssertEqual(0, arcVelocity[0], accuracy: error)
        XCTAssertTrue(arcVelocity[1] > error)
        arcVelocity = animation.velocityAt(1)
        XCTAssertEqual(0, arcVelocity[1], accuracy: error)
        XCTAssertTrue(arcVelocity[0] > error)
    }

    func test2DInterpolation_withLinearArc() {
        let animation = createArcAnimation(2, .ArcLinear)
        for t: Float in [0.25, 0.5, 0.75] { XCTAssertEqual(linearValueAt(2, t), animation.valueAt(t)) }
        for t: Float in [0.25, 0.5, 0.75] {
            let arcVelocity = animation.velocityAt(t)
            XCTAssertEqual(0, arcVelocity[0] - arcVelocity[1], accuracy: error)
        }
    }

    func test2DInterpolation_withEasing() {
        let animation = createArcAnimation(2, .ArcLinear)
        let easedAnimation = createArcAnimation(2, .ArcLinear, FastOutSlowInEasing)

        var arcValue = animation.valueAt(0.15)
        var easedArcValue = easedAnimation.valueAt(0.15)
        XCTAssertTrue(arcValue[0] > easedArcValue[0])
        XCTAssertTrue(arcValue[1] > easedArcValue[1])

        arcValue = animation.valueAt(0.26)
        easedArcValue = easedAnimation.valueAt(0.26)
        XCTAssertEqual(arcValue[0], easedArcValue[0], accuracy: 1)
        XCTAssertEqual(arcValue[1], easedArcValue[1], accuracy: 1)

        arcValue = animation.valueAt(0.5)
        easedArcValue = easedAnimation.valueAt(0.5)
        XCTAssertTrue(arcValue[0] < easedArcValue[0])
        XCTAssertTrue(arcValue[1] < easedArcValue[1])
    }

    func test1DInterpolation_isAlwaysLinear() {
        for arcMode: ArcMode in [.ArcAbove, .ArcBelow, .ArcLinear] {
            let animation = createArcAnimation(1, arcMode)
            for t: Float in [0.25, 0.5, 0.75] { XCTAssertEqual(animation.valueAt(t), linearValueAt(1, t)) }
        }
    }

    func test3DInterpolation_firstPairAsArc() { checkAbove(3) }

    func test4DInterpolation_twoPairsAsArcs() {
        let animation = createArcAnimation(4, .ArcAbove)
        for t: Float in [0.25, 0.5, 0.75] {
            let arcValue = animation.valueAt(t), linearValue = linearValueAt(4, t)
            XCTAssertTrue(arcValue[0] > linearValue[0])
            XCTAssertTrue(arcValue[1] < linearValue[1])
            XCTAssertTrue(arcValue[2] > linearValue[2])
            XCTAssertTrue(arcValue[3] < linearValue[3])
        }
    }

    func testEquals() {
        var animationA = ArcAnimationSpec(mode: .ArcAbove)
        var animationB = ArcAnimationSpec(mode: .ArcAbove)
        XCTAssertEqual(animationA, animationB)

        animationA = ArcAnimationSpec(mode: .ArcBelow, durationMillis: 13, delayMillis: 17, easing: EaseInOut)
        animationB = ArcAnimationSpec(mode: .ArcBelow, durationMillis: 13, delayMillis: 17,
                                      easing: CubicBezierEasing(0.42, 0.0, 0.58, 1.0)) // Re-declared EasInOut
        XCTAssertEqual(animationA, animationB)
    }

    func testNotEquals() {
        var animationA = ArcAnimationSpec(mode: .ArcAbove)
        var animationB = ArcAnimationSpec(mode: .ArcBelow)
        XCTAssertNotEqual(animationA, animationB)

        animationA = ArcAnimationSpec(mode: .ArcLinear, durationMillis: 5)
        animationB = ArcAnimationSpec(mode: .ArcLinear, durationMillis: 7)
        XCTAssertNotEqual(animationA, animationB)

        animationA = ArcAnimationSpec(mode: .ArcLinear, delayMillis: 9)
        animationB = ArcAnimationSpec(mode: .ArcLinear, delayMillis: 11)
        XCTAssertNotEqual(animationA, animationB)

        animationA = ArcAnimationSpec(mode: .ArcLinear, easing: EaseInOut)
        animationB = ArcAnimationSpec(mode: .ArcLinear, easing: FastOutSlowInEasing)
        XCTAssertNotEqual(animationA, animationB)
    }

    func testArcSplineGraph_overallCurve() {
        let expectX = """
            |*******************                                         | 0.0
            |                   ******                                   |
            |                          *****                             |
            |                               *****                        |
            |                                    ***                     |
            |                                       ***                  | 71.429
            |                                          ***               |
            |                                             ***            |
            |                                                **          |
            |                                                 * *        |
            |                                                    **      | 142.857
            |                                                      **    |
            |                                                        **  |
            |                                                          * |
            |                                                           *| 200.0
            0.0                                                        5.0
            """
        let expectY = """
            |****                                                        | 0.0
            |    ***                                                     |
            |       ****                                                 |
            |           ***                                              |
            |              ****                                          |
            |                  ****                                      | 142.857
            |                      ***                                   |
            |                        * ***                               |
            |                             ****                           |
            |                                 ***                        |
            |                                    ****                    | 285.714
            |                                        *****               |
            |                                             *****          |
            |                                                 * ******** |
            |                                                           *| 400.0
            0.0                                                        5.0
            """
        assertArcSplineCurve(0, 1, expectX, expectY)
    }

    func testArcSplineGraph_startOfCurve() {
        let expectX = """
            |****************                                            | 0.0
            |                *******                                     |
            |                       *****                                |
            |                            ***                             |
            |                                ****                        |
            |                                    ***                     | 2.116
            |                                       ***                  |
            |                                          ***               |
            |                                             ***            |
            |                                                **          |
            |                                                  ***       | 4.232
            |                                                     **     |
            |                                                       **   |
            |                                                         ** |
            |                                                           *| 5.925
            0.0                                                        1.0
            """
        let expectY = """
            |*****                                                       | 0.0
            |     ****                                                   |
            |         ****                                               |
            |             ****                                           |
            |                 *****                                      |
            |                      ****                                  | 34.515
            |                          ****                              |
            |                              * **                          |
            |                                  ****                      |
            |                                      *****                 |
            |                                           ****             | 69.029
            |                                               ****         |
            |                                                   ****     |
            |                                                       **** |
            |                                                           *| 96.641
            0.0                                                        1.0
            """
        assertArcSplineCurve(0, 1 / 5, expectX, expectY)
    }

    func testArcSplineGraph_endOfCurve() {
        let expectX = """
            |******                                                      | 113.9
            |      ****                                                  |
            |          ****                                              |
            |              **** *                                        |
            |                    ****                                    |
            |                        ****                                | 144.65
            |                            ***                             |
            |                               *****                        |
            |                                    * **                    |
            |                                        ****                |
            |                                            ****            | 175.4
            |                                                * *         |
            |                                                   ****     |
            |                                                       ** **|
            |                                                            | 200.0
            4.0                                                        5.0
            """
        let expectY = """
            |***                                                         | 361.036
            |   ***                                                      |
            |      **                                                    |
            |        ***                                                 |
            |          ***                                               |
            |             ***                                            | 374.952
            |                ** *                                        |
            |                    ***                                     |
            |                       ***                                  |
            |                          ****                              |
            |                             ****                           | 388.868
            |                                 **** *                     |
            |                                       ******               |
            |                                             **** ******* * |
            |                                                           *| 400.0
            4.0                                                        5.0
            """
        assertArcSplineCurve(4 / 5, 1, expectX, expectY)
    }

    private func assertArcSplineCurve(_ startPercent: Float, _ endPercent: Float, _ expectGraphX: String, _ expectGraphY: String,
                                      line: UInt = #line) {
        let startTime: Float = 0
        let endTime: Float = 5
        let arcSpline = ArcSpline(arcModes: [ArcSpline.arcBelow], timePoints: [startTime, endTime], y: [[0, 0], [200, 400]])
        func plot(_ dimension: Int) -> String {
            let count = 60
            let start = endTime * startPercent, end = endTime * endPercent
            let x = (0..<count).map { start + (end - start) * Float($0) / Float(count - 1) }
            return drawTextGraph(count, count / 4, x, x.map { arcSpline.getPos($0)[dimension] }, false)
        }
        XCTAssertEqual(expectGraphX, plot(0), "Graph on X dimension not equals", line: line)
        XCTAssertEqual(expectGraphY, plot(1), "Graph on Y dimension not equals", line: line)
    }
}
#endif
