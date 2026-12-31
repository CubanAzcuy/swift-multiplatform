/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's IntRectTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class IntRectTest: XCTestCase {
    private func rect(_ l: Int, _ t: Int, _ r: Int, _ b: Int) -> IntRect { IntRect(left: l, top: t, right: r, bottom: b) }

    func testRectCreatedByWidthAndHeight() {
        let r = IntRect(offset: IntOffset(1, 3), size: IntSize(5, 7))
        XCTAssertEqual(r.left, 1)
        XCTAssertEqual(r.top, 3)
        XCTAssertEqual(r.right, 6)
        XCTAssertEqual(r.bottom, 10)
    }

    func testRectIntersection() {
        let r1 = rect(0, 0, 100, 100)
        let r2 = rect(50, 50, 200, 200)
        let r3 = r1.intersect(r2)
        XCTAssertEqual(r3.left, 50)
        XCTAssertEqual(r3.top, 50)
        XCTAssertEqual(r3.right, 100)
        XCTAssertEqual(r3.bottom, 100)
        let r4 = r2.intersect(r1)
        XCTAssertEqual(r4, r3)
    }

    func testRectWidth() {
        XCTAssertEqual(rect(70, 10, 280, 300).width, 210)
    }

    func testRectHeight() {
        XCTAssertEqual(rect(70, 10, 280, 300).height, 290)
    }

    func testRectSize() {
        XCTAssertEqual(rect(70, 10, 280, 300).size, IntSize(210, 290))
    }

    func testRectIsEmpty() {
        XCTAssertTrue(rect(0, 0, 0, 10).isEmpty)
        XCTAssertTrue(rect(1, 0, 0, 10).isEmpty)
        XCTAssertTrue(rect(0, 1, 10, 0).isEmpty)
        XCTAssertTrue(rect(0, 1, 10, 1).isEmpty)

        XCTAssertFalse(rect(0, 1, 2, 3).isEmpty)
    }

    func testRectTranslateIntOffset() {
        let shifted = rect(0, 5, 10, 15).translate(IntOffset(10, 15))
        XCTAssertEqual(shifted, rect(10, 20, 20, 30))
    }

    func testRectTranslate() {
        let translated = rect(0, 5, 10, 15).translate(10, 15)
        XCTAssertEqual(translated, rect(10, 20, 20, 30))
    }

    func testRectInflate() {
        let inflated = rect(5, 10, 10, 20).inflate(5)
        XCTAssertEqual(inflated, rect(0, 5, 15, 25))
    }

    func testRectDeflate() {
        let deflated = rect(0, 5, 15, 25).deflate(5)
        XCTAssertEqual(deflated, rect(5, 10, 10, 20))
    }

    func testRectIntersect() {
        let intersected = rect(0, 0, 20, 20).intersect(rect(10, 10, 30, 30))
        XCTAssertEqual(intersected, rect(10, 10, 20, 20))
    }

    func testRectOverlap() {
        let rect1 = rect(0, 5, 10, 15)
        let rect2 = rect(5, 10, 15, 20)
        XCTAssertTrue(rect1.overlaps(rect2))
        XCTAssertTrue(rect2.overlaps(rect1))
    }

    func testRectDoesNotOverlap() {
        let rect1 = rect(0, 5, 10, 15)
        let rect2 = rect(10, 5, 20, 15)
        XCTAssertFalse(rect1.overlaps(rect2))
        XCTAssertFalse(rect2.overlaps(rect1))
    }

    func testRectMinDimension() {
        let rect = rect(0, 5, 100, 25)
        XCTAssertEqual(rect.minDimension, 20)
    }

    func testRectMaxDimension() {
        let rect = rect(0, 5, 100, 25)
        XCTAssertEqual(rect.maxDimension, 100)
    }

    func testRectTopLeft() {
        let rect = rect(27, 38, 100, 200)
        XCTAssertEqual(rect.topLeft, IntOffset(27, 38))
    }

    func testRectTopCenter() {
        let rect = rect(100, 15, 200, 300)
        XCTAssertEqual(rect.topCenter, IntOffset(150, 15))
    }

    func testRectTopRight() {
        let rect = rect(100, 15, 200, 300)
        XCTAssertEqual(rect.topRight, IntOffset(200, 15))
    }

    func testRectCenterLeft() {
        let rect = rect(100, 10, 200, 300)
        XCTAssertEqual(rect.centerLeft, IntOffset(100, 155))
    }

    func testRectCenter() {
        let rect = rect(100, 10, 200, 300)
        XCTAssertEqual(rect.center, IntOffset(150, 155))
    }

    func testRectCenterRight() {
        let rect = rect(100, 10, 200, 300)
        XCTAssertEqual(rect.centerRight, IntOffset(200, 155))
    }

    func testRectBottomLeft() {
        let rect = rect(100, 10, 200, 300)
        XCTAssertEqual(rect.bottomLeft, IntOffset(100, 300))
    }

    func testRectBottomCenter() {
        let rect = rect(100, 10, 200, 300)
        XCTAssertEqual(rect.bottomCenter, IntOffset(150, 300))
    }

    func testRectBottomRight() {
        let rect = rect(100, 10, 200, 300)
        XCTAssertEqual(rect.bottomRight, IntOffset(200, 300))
    }

    func testRectContains() {
        let rect = rect(100, 10, 200, 300)
        let offset = IntOffset(177, 288)
        XCTAssertTrue(rect.contains(offset))
    }

    func testRectDoesNotContain() {
        let rect = rect(100, 10, 200, 300)
        let offset1 = IntOffset(201, 150)
        XCTAssertFalse(rect.contains(offset1))

        let offset2 = IntOffset(200, 301)
        XCTAssertFalse(rect.contains(offset2))
        // The right and bottom edges are outside.
        XCTAssertFalse(rect.contains(IntOffset(200, 150)))
        XCTAssertFalse(rect.contains(IntOffset(150, 300)))
    }

    func testRectFromIntOffsetAndSize() {
        let offset = IntOffset(220, 300)
        let size = IntSize(80, 200)
        XCTAssertEqual(IntRect(offset: offset, size: size), rect(220, 300, 300, 500))
    }

    func testRectFromTopleftAndBottomRight() {
        let offset1 = IntOffset(27, 38)
        let offset2 = IntOffset(130, 280)
        XCTAssertEqual(IntRect(topLeft: offset1, bottomRight: offset2), rect(27, 38, 130, 280))
    }

    func testRectFromCenterAndRadius() {
        let offset = IntOffset(100, 50)
        let radius = 25
        XCTAssertEqual(IntRect(center: offset, radius: radius), rect(75, 25, 125, 75))
    }

    func testRectLerp() {
        let rect1 = rect(0, 0, 100, 100)
        let rect2 = rect(50, 50, 200, 200)

        XCTAssertEqual(lerp(rect1, rect2, 0.5), rect(25, 25, 150, 150))
    }

    func testToRect() {
        XCTAssertEqual(rect(25, 25, 150, 150).toRect(), Rect(left: 25, top: 25, right: 150, bottom: 150))
    }

    func testRoundRectToIntRect() {
        XCTAssertEqual(Rect(left: 2.4, top: 2.5, right: 3.9, bottom: 5.3).roundToIntRect(), rect(2, 3, 4, 5))
    }
}
