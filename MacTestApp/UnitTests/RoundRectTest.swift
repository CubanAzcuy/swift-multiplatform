/*
 * Copyright 2018 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's RoundRectTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class RoundRectTest: XCTestCase {
    private func contains(_ roundRect: RoundRect, _ x: CGFloat, _ y: CGFloat) -> Bool { roundRect.contains(Offset(x: x, y: y)) }

    private func checkContains(_ roundRect: RoundRect, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(contains(roundRect, 1.0, 1.0), file: file, line: line)
        XCTAssertFalse(contains(roundRect, 1.1, 1.1), file: file, line: line)
        XCTAssertTrue(contains(roundRect, 1.15, 1.15), file: file, line: line)
        XCTAssertFalse(contains(roundRect, 2.0, 1.0), file: file, line: line)
        XCTAssertFalse(contains(roundRect, 1.93, 1.07), file: file, line: line)
        XCTAssertFalse(contains(roundRect, 1.97, 1.7), file: file, line: line)
        XCTAssertTrue(contains(roundRect, 1.7, 1.97), file: file, line: line)
        XCTAssertTrue(contains(roundRect, 1.0, 1.99), file: file, line: line)
    }

    /// Kotlin's constructor with the four radii in turn.
    private func rr(_ left: CGFloat, _ top: CGFloat, _ right: CGFloat, _ bottom: CGFloat,
                    _ topLeft: CornerRadius, _ topRight: CornerRadius, _ bottomRight: CornerRadius, _ bottomLeft: CornerRadius) -> RoundRect {
        RoundRect(left: left, top: top, right: right, bottom: bottom, topLeftCornerRadius: topLeft, topRightCornerRadius: topRight,
                  bottomRightCornerRadius: bottomRight, bottomLeftCornerRadius: bottomLeft)
    }

    private func rr(_ left: CGFloat, _ top: CGFloat, _ right: CGFloat, _ bottom: CGFloat, _ radius: CornerRadius) -> RoundRect {
        RoundRect(left: left, top: top, right: right, bottom: bottom, cornerRadius: radius)
    }

    func testRoundRectContains() {
        checkContains(RoundRect(rect: Rect(left: 1, top: 1, right: 2, bottom: 2), topLeft: CornerRadius(0.5), topRight: CornerRadius(0.25),
                                bottomRight: CornerRadius(0.25, 0.75), bottomLeft: .Zero))
    }

    func testRoundRectContainsLargeRadii() {
        checkContains(RoundRect(rect: Rect(left: 1, top: 1, right: 2, bottom: 2), topLeft: CornerRadius(5000), topRight: CornerRadius(2500),
                                bottomRight: CornerRadius(2500, 7500), bottomLeft: .Zero))
    }

    func testRoundRectWidthComputation() {
        let left: CGFloat = 10, right: CGFloat = 30
        let roundRect = rr(10, 20, 30, 40, CornerRadius(5, 10), CornerRadius(15, 20), CornerRadius(25, 30), CornerRadius(35, 40))
        XCTAssertEqual(roundRect.width, right - left)
    }

    func testRoundRectHeightComputation() {
        let top: CGFloat = 20, bottom: CGFloat = 40
        let roundRect = rr(10, top, 30, bottom, CornerRadius(5, 10), CornerRadius(15, 20), CornerRadius(25, 30), CornerRadius(35, 40))
        XCTAssertEqual(roundRect.height, bottom - top)
    }

    func testRoundRectMatchingFloatConstructor() {
        let roundRect1 = RoundRect(left: 10, top: 15, right: 20, bottom: 25, radiusX: 30, radiusY: 30)
        let roundRect2 = rr(10, 15, 20, 25, CornerRadius(30, 30), CornerRadius(30, 30), CornerRadius(30, 30), CornerRadius(30, 30))
        XCTAssertEqual(roundRect1, roundRect2)
    }

    func testRoundRectRadiusConstructor() {
        let roundRect1 = rr(10, 15, 20, 25, CornerRadius(30))
        let roundRect2 = rr(10, 15, 20, 25, CornerRadius(30, 30), CornerRadius(30, 30), CornerRadius(30, 30), CornerRadius(30, 30))
        XCTAssertEqual(roundRect1, roundRect2)
    }

    func testRoundRectWithRectAndRadiusConstructor() {
        let roundRect1 = RoundRect(rect: Rect(left: 10, top: 15, right: 20, bottom: 25), cornerRadius: CornerRadius(30))
        let roundRect2 = rr(10, 15, 20, 25, CornerRadius(30, 30), CornerRadius(30, 30), CornerRadius(30, 30), CornerRadius(30, 30))
        XCTAssertEqual(roundRect1, roundRect2)
    }

    func testRoundRectWithRectAndSeparateRadii() {
        let roundRect1 = RoundRect(rect: Rect(left: 10, top: 15, right: 20, bottom: 25), topLeft: CornerRadius(1, 2),
                                   topRight: CornerRadius(3, 4), bottomRight: CornerRadius(5, 6), bottomLeft: CornerRadius(7, 8))
        let roundRect2 = rr(10, 15, 20, 25, CornerRadius(1, 2), CornerRadius(3, 4), CornerRadius(5, 6), CornerRadius(7, 8))
        XCTAssertEqual(roundRect1, roundRect2)
    }

    func testRadiusProperties() {
        let rr = rr(0, 0, 10, 10, CornerRadius(10, 15), CornerRadius(17, 20), CornerRadius(25, 30), CornerRadius(35, 40))
        XCTAssertEqual(rr.topLeftCornerRadius, CornerRadius(10, 15))
        XCTAssertEqual(rr.topRightCornerRadius, CornerRadius(17, 20))
        XCTAssertEqual(rr.bottomRightCornerRadius, CornerRadius(25, 30))
        XCTAssertEqual(rr.bottomLeftCornerRadius, CornerRadius(35, 40))
    }

    func testMinDimension() { XCTAssertEqual(rr(0, 0, 100, 50, CornerRadius(7, 8)).minDimension, 50) }

    func testMaxDimension() { XCTAssertEqual(rr(0, 0, 300, 100, CornerRadius(5, 10)).maxDimension, 300) }

    func testCenter() { XCTAssertEqual(rr(0, 0, 200, 100, .Zero).center, Offset(x: 100, y: 50)) }

    func testSafeInnerRect() {
        let insetFactor: CGFloat = 0.29289321881 // 1-cos(pi/4)
        let rr = rr(0, 0, 100, 100, CornerRadius(0, 5), CornerRadius(5, 10), CornerRadius(10, 15), CornerRadius(15, 20))
        XCTAssertEqual(rr.safeInnerRect, Rect(left: 15 * insetFactor, top: 10 * insetFactor, right: 100 - 10 * insetFactor,
                                              bottom: 100 - 20 * insetFactor))
    }

    func testBoundingRect() {
        XCTAssertEqual(rr(1, 2, 3, 4, CornerRadius(15, 10)).boundingRect, Rect(left: 1, top: 2, right: 3, bottom: 4))
    }

    func testIsEllipse() {
        let r = CornerRadius(16, 16)
        XCTAssertTrue(rr(0, 0, 32, 32, CornerRadius(16, 16)).isEllipse)
        XCTAssertTrue(rr(0, 0, 32, 32, CornerRadius(16, 24)).isEllipse)
        XCTAssertFalse(rr(0, 0, 33, 33, CornerRadius(16, 16)).isEllipse)
        XCTAssertFalse(rr(0, 0, 33, 33, r, CornerRadius(16, 17), r, r).isEllipse)
        XCTAssertFalse(rr(0, 0, 33, 33, CornerRadius(17, 16), r, r, r).isEllipse)
        XCTAssertFalse(rr(0, 0, 33, 33, r, r, CornerRadius(17, 16), r).isEllipse)
        XCTAssertFalse(rr(0, 0, 33, 33, r, r, r, CornerRadius(16, 17)).isEllipse)
        XCTAssertTrue(rr(0, 0, 12, 32, CornerRadius(16, 16)).isEllipse)
        XCTAssertTrue(rr(0, 0, 12, 32, CornerRadius(16, 24)).isEllipse)
    }
}
