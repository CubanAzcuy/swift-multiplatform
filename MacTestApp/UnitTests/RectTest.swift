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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's RectTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class RectTest: XCTestCase {
    private let delta: CGFloat = 0.01

    private func rect(_ l: CGFloat, _ t: CGFloat, _ r: CGFloat, _ b: CGFloat) -> Rect { Rect(left: l, top: t, right: r, bottom: b) }

    func testRectAccessors() {
        let r = rect(1, 3, 5, 7)
        XCTAssertEqual(r.left, 1, accuracy: delta)
        XCTAssertEqual(r.top, 3, accuracy: delta)
        XCTAssertEqual(r.right, 5, accuracy: delta)
        XCTAssertEqual(r.bottom, 7, accuracy: delta)
    }

    func testRectCreatedByWidthAndHeight() {
        let r = Rect(offset: Offset(x: 1, y: 3), size: CGSize(width: 5, height: 7))
        XCTAssertEqual(r.left, 1, accuracy: delta)
        XCTAssertEqual(r.top, 3, accuracy: delta)
        XCTAssertEqual(r.right, 6, accuracy: delta)
        XCTAssertEqual(r.bottom, 10, accuracy: delta)
    }

    func testRectIntersection() {
        let r1 = rect(0, 0, 100, 100)
        let r2 = rect(50, 50, 200, 200)
        let r3 = r1.intersect(r2)
        XCTAssertEqual(r3.left, 50, accuracy: delta)
        XCTAssertEqual(r3.top, 50, accuracy: delta)
        XCTAssertEqual(r3.right, 100, accuracy: delta)
        XCTAssertEqual(r3.bottom, 100, accuracy: delta)
        let r4 = r2.intersect(r1)
        XCTAssertEqual(r3, r4)
    }

    func testRectWidth() { XCTAssertEqual(rect(70, 10, 280, 300).width, 210) }

    func testRectHeight() { XCTAssertEqual(rect(70, 10, 280, 300).height, 290) }

    func testRectSize() { XCTAssertEqual(rect(70, 10, 280, 300).size, CGSize(width: 210, height: 290)) }

    func testRectFinite() {
        XCTAssertTrue(rect(0, 1, 2, 3).isFinite)
        XCTAssertFalse(rect(0, 1, 2, .infinity).isFinite)
    }

    /// Without Google's rectangles whose right is left of their left (below).
    func testRectIsEmpty() {
        XCTAssertTrue(rect(0, 0, 0, 10).isEmpty)
        XCTAssertTrue(rect(0, 1, 10, 1).isEmpty)

        XCTAssertFalse(rect(0, 1, 2, 3).isEmpty)
    }

    func testRectTranslateOffset() {
        let shifted = rect(0, 5, 10, 15).translate(Offset(x: 10, y: 15))
        XCTAssertEqual(shifted, rect(10, 20, 20, 30))
    }

    func testRectTranslate() {
        let translated = rect(0, 5, 10, 15).translate(10, 15)
        XCTAssertEqual(translated, rect(10, 20, 20, 30))
    }

    func testRectInflate() { XCTAssertEqual(rect(5, 10, 10, 20).inflate(5), rect(0, 5, 15, 25)) }

    func testRectDeflate() { XCTAssertEqual(rect(0, 5, 15, 25).deflate(5), rect(5, 10, 10, 20)) }

    func testRectIntersect() { XCTAssertEqual(rect(0, 0, 20, 20).intersect(rect(10, 10, 30, 30)), rect(10, 10, 20, 20)) }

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

    func testRectMinDimension() { XCTAssertEqual(rect(0, 5, 100, 25).minDimension, 20) }

    func testRectMaxDimension() { XCTAssertEqual(rect(0, 5, 100, 25).maxDimension, 100) }

    func testRectTopLeft() { XCTAssertEqual(rect(27, 38, 100, 200).topLeft, Offset(x: 27, y: 38)) }

    func testRectTopCenter() { XCTAssertEqual(rect(100, 15, 200, 300).topCenter, Offset(x: 150, y: 15)) }

    func testRectTopRight() { XCTAssertEqual(rect(100, 15, 200, 300).topRight, Offset(x: 200, y: 15)) }

    func testRectCenterLeft() { XCTAssertEqual(rect(100, 10, 200, 300).centerLeft, Offset(x: 100, y: 155)) }

    func testRectCenter() { XCTAssertEqual(rect(100, 10, 200, 300).center, Offset(x: 150, y: 155)) }

    func testRectCenterRight() { XCTAssertEqual(rect(100, 10, 200, 300).centerRight, Offset(x: 200, y: 155)) }

    func testRectBottomLeft() { XCTAssertEqual(rect(100, 10, 200, 300).bottomLeft, Offset(x: 100, y: 300)) }

    func testRectBottomCenter() { XCTAssertEqual(rect(100, 10, 200, 300).bottomCenter, Offset(x: 150, y: 300)) }

    func testRectBottomRight() { XCTAssertEqual(rect(100, 10, 200, 300).bottomRight, Offset(x: 200, y: 300)) }

    func testRectContains() {
        let rect = rect(100, 10, 200, 300)
        let offset = Offset(x: 177, y: 288)
        XCTAssertTrue(rect.contains(offset))
    }

    func testRectDoesNotContain() {
        let rect = rect(100, 10, 200, 300)
        let offset1 = Offset(x: 201, y: 150)
        XCTAssertFalse(rect.contains(offset1))

        let offset2 = Offset(x: 200, y: 301)
        XCTAssertFalse(rect.contains(offset2))
    }

    func testRectFromOffsetAndSize() {
        let offset = Offset(x: 220, y: 300)
        let size = CGSize(width: 80, height: 200)
        XCTAssertEqual(Rect(offset: offset, size: size), rect(220, 300, 300, 500))
    }

    func testRectFromTopleftAndBottomRight() {
        let offset1 = Offset(x: 27, y: 38)
        let offset2 = Offset(x: 130, y: 280)
        XCTAssertEqual(Rect(topLeft: offset1, bottomRight: offset2), rect(27, 38, 130, 280))
    }

    func testRectFromCenterAndRadius() {
        let offset = Offset(x: 100, y: 50)
        let radius: CGFloat = 25
        XCTAssertEqual(Rect(center: offset, radius: radius), rect(75, 25, 125, 75))
    }

    func testRectLerp() {
        let rect1 = rect(0, 0, 100, 100)
        let rect2 = rect(50, 50, 200, 200)

        XCTAssertEqual(lerp(rect1, rect2, 0.5), rect(25, 25, 150, 150))
    }

    /// `testRectIsEmpty`'s crossed edges.
    func testCrossedEdgesAreEmpty() {
        XCTAssertTrue(CGRect(left: 10, top: 0, right: 0, bottom: 10).isEmpty)
        XCTAssertTrue(CGRect(left: 0, top: 10, right: 10, bottom: 0).isEmpty)
        XCTAssertEqual(CGRect(left: 10, top: 0, right: 0, bottom: 10).left, 10)
    }
}

// Left out, Swift cannot express it: `Rect` is CoreGraphics' CGRect, whose own members an extension cannot replace.
// - testRectInfinite: CGRect's `isInfinite` means "is CGRect.infinite", not "has an infinite edge".
// - In testRectIsEmpty, two rectangles with right < left or bottom < top: CGRect turns them around, so they are not empty.
