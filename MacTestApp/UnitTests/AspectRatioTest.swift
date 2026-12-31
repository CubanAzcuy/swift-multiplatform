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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's AspectRatioTest.kt. Not translated:
// testAspectRatioModifier_zeroRatio and _negativeRatio (a precondition, which a test cannot catch), testInspectableValue (our
// modifier elements are not InspectableValue).
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
final class AspectRatioTest: XCTestCase {
    func testTestAspectRatioModifier_intrinsicDimensions() throws {
        var measured = false
        try show({
            Layout(content: {
                Container(Modifier.empty.aspectRatio(2), width: 30, height: 40)
            }) { (scope: MeasureScope, measurables: [Measurable], _: Constraints) in
                let m = measurables[0]
                XCTAssertEqual(40, m.minIntrinsicWidth(20))
                XCTAssertEqual(40, m.maxIntrinsicWidth(20))
                XCTAssertEqual(20, m.minIntrinsicHeight(40))
                XCTAssertEqual(20, m.maxIntrinsicHeight(40))
                XCTAssertEqual(30, m.minIntrinsicWidth(.infinity))
                XCTAssertEqual(30, m.maxIntrinsicWidth(.infinity))
                XCTAssertEqual(40, m.minIntrinsicHeight(.infinity))
                XCTAssertEqual(40, m.maxIntrinsicHeight(.infinity))
                measured = true
                return scope.layout(0, 0)
            }
        }, then: { XCTAssertTrue(measured) })
    }

    func testTestAspectRatio_sizesCorrectly() throws {
        try expectSize(30, 30, 1, Constraints(maxW: 30))
        try expectSize(30, 15, 2, Constraints(maxW: 30))
        try expectSize(10, 10, 1, Constraints(maxW: 30, maxH: 10))
        try expectSize(20, 10, 2, Constraints(maxW: 30, maxH: 10))
        try expectSize(10, 5, 2, Constraints(minW: 10, minH: 5))
        try expectSize(20, 10, 2, Constraints(minW: 5, minH: 10))
        try expectSize(20, 10, 2, Constraints.fixed(width: 20, height: 20))
        try expectSize(50, 25, 2, Constraints(minW: 50, minH: 20))
    }

    func testTestAspectRatio_sizesCorrectly_forHeightFirst() throws {
        try expectSize(30, 30, 1, Constraints(maxH: 30), true)
        try expectSize(15, 30, 0.5, Constraints(maxH: 30), true)
        try expectSize(10, 10, 1, Constraints(maxW: 10, maxH: 30), true)
        try expectSize(10, 20, 0.5, Constraints(maxW: 10, maxH: 30), true)
        try expectSize(5, 10, 0.5, Constraints(minW: 5, minH: 10), true)
        try expectSize(10, 20, 0.5, Constraints(minW: 10, minH: 5), true)
        try expectSize(10, 20, 0.5, Constraints.fixed(width: 20, height: 20), true)
        try expectSize(25, 50, 0.5, Constraints(minW: 20, minH: 50), true)
    }

    private func expectSize(_ width: CGFloat, _ height: CGFloat, _ aspectRatio: CGFloat, _ childConstraints: Constraints,
                            _ matchHeightConstraintsFirst: Bool = false, line: UInt = #line) throws {
        let size = LayoutRef<CGSize>(), position = LayoutRef<CGPoint>()
        try show({
            Layout(content: {
                Container(Modifier.empty.aspectRatio(aspectRatio, matchHeightConstraintsFirst: matchHeightConstraintsFirst)
                    .saveLayoutInfo(size, position))
            }) { (scope: MeasureScope, measurables: [Measurable], incoming: Constraints) in
                let placeable = measurables[0].measure(childConstraints)
                return scope.layout(incoming.maxW, incoming.maxH) { _ in placeable.placeRelative(x: 0, y: 0) }
            }
        }, then: { XCTAssertEqual(CGSize(width: width, height: height), size.value, line: line) })
    }
}
#endif
