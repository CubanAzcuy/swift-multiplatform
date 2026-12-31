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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's MutableRectTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class MutableRectTest: XCTestCase {
    private let delta: CGFloat = 0.01

    private func offset(_ x: CGFloat, _ y: CGFloat) -> Offset { Offset(x: x, y: y) }

    func testAccessors() {
        let r = MutableRect(1, 3, 5, 9)
        XCTAssertEqual(r.left, 1)
        XCTAssertEqual(r.top, 3)
        XCTAssertEqual(r.right, 5)
        XCTAssertEqual(r.bottom, 9)
        XCTAssertEqual(r.width, 4)
        XCTAssertEqual(r.height, 6)
        XCTAssertEqual(r.size, CGSize(width: 4, height: 6))
    }

    func testRectCreatedByWidthAndHeight() {
        let r = MutableRect(offset: offset(1, 3), size: CGSize(width: 5, height: 7))
        XCTAssertEqual(r.left, 1, accuracy: delta)
        XCTAssertEqual(r.top, 3, accuracy: delta)
        XCTAssertEqual(r.right, 6, accuracy: delta)
        XCTAssertEqual(r.bottom, 10, accuracy: delta)
    }

    func testRectWidth() { XCTAssertEqual(MutableRect(70, 10, 280, 300).width, 210) }

    func testRectHeight() { XCTAssertEqual(MutableRect(70, 10, 280, 300).height, 290) }

    func testRectSize() { XCTAssertEqual(MutableRect(70, 10, 280, 300).size, CGSize(width: 210, height: 290)) }

    func testRectInfinite() {
        XCTAssertTrue(MutableRect(.infinity, 10, 200, 500).isInfinite)
        XCTAssertTrue(MutableRect(10, .infinity, 200, 500).isInfinite)
        XCTAssertTrue(MutableRect(10, 200, .infinity, 500).isInfinite)
        XCTAssertTrue(MutableRect(10, 200, 500, .infinity).isInfinite)

        XCTAssertFalse(MutableRect(0, 1, 2, 3).isInfinite)
    }

    func testRectFinite() {
        XCTAssertTrue(MutableRect(0, 1, 2, 3).isFinite)
        XCTAssertFalse(MutableRect(0, 1, 2, .infinity).isFinite)
    }

    func testEmpty() {
        let r = MutableRect(1, 3, 5, 9)
        XCTAssertFalse(r.isEmpty)
        r.left = 5
        XCTAssertTrue(r.isEmpty)
        r.left = 1
        r.bottom = 3
        XCTAssertTrue(r.isEmpty)
    }

    func testRectTranslateOffset() {
        let shifted = MutableRect(0, 5, 10, 15)
        shifted.translate(offset(10, 15))
        XCTAssertEqual(shifted.toRect(), MutableRect(10, 20, 20, 30).toRect())
    }

    func testRectTranslate() {
        let translated = MutableRect(0, 5, 10, 15)
        translated.translate(10, 15)
        XCTAssertEqual(translated.toRect(), MutableRect(10, 20, 20, 30).toRect())
    }

    func testRectInflate() {
        let inflated = MutableRect(5, 10, 10, 20)
        inflated.inflate(5)
        XCTAssertEqual(inflated.toRect(), MutableRect(0, 5, 15, 25).toRect())
    }

    func testRectDeflate() {
        let deflated = MutableRect(0, 5, 15, 25)
        deflated.deflate(5)
        XCTAssertEqual(deflated.toRect(), MutableRect(5, 10, 10, 20).toRect())
    }

    func testRectIntersect() {
        let intersected = MutableRect(0, 0, 20, 20)
        intersected.intersect(10, 10, 30, 30)
        XCTAssertEqual(intersected.toRect(), MutableRect(10, 10, 20, 20).toRect())
    }

    func testRectOverlap() {
        let rect1 = MutableRect(0, 5, 10, 15)
        let rect2 = MutableRect(5, 10, 15, 20)
        XCTAssertTrue(rect1.overlaps(rect2))
        XCTAssertTrue(rect2.overlaps(rect1))
    }

    func testRectDoesNotOverlap() {
        let rect1 = MutableRect(0, 5, 10, 15)
        let rect2 = MutableRect(10, 5, 20, 15)
        XCTAssertFalse(rect1.overlaps(rect2))
        XCTAssertFalse(rect2.overlaps(rect1))
    }

    func testRectMinDimension() { XCTAssertEqual(MutableRect(0, 5, 100, 25).minDimension, 20) }

    func testRectMaxDimension() { XCTAssertEqual(MutableRect(0, 5, 100, 25).maxDimension, 100) }

    func testRectTopLeft() { XCTAssertEqual(MutableRect(27, 38, 100, 200).topLeft, offset(27, 38)) }

    func testRectTopCenter() { XCTAssertEqual(MutableRect(100, 15, 200, 300).topCenter, offset(150, 15)) }

    func testRectTopRight() { XCTAssertEqual(MutableRect(100, 15, 200, 300).topRight, offset(200, 15)) }

    func testRectCenterLeft() { XCTAssertEqual(MutableRect(100, 10, 200, 300).centerLeft, offset(100, 155)) }

    func testRectCenter() { XCTAssertEqual(MutableRect(100, 10, 200, 300).center, offset(150, 155)) }

    func testRectCenterRight() { XCTAssertEqual(MutableRect(100, 10, 200, 300).centerRight, offset(200, 155)) }

    /// Google's name is `restRectBottomLeft`.
    func testRestRectBottomLeft() { XCTAssertEqual(MutableRect(100, 10, 200, 300).bottomLeft, offset(100, 300)) }

    func testRectBottomCenter() { XCTAssertEqual(MutableRect(100, 10, 200, 300).bottomCenter, offset(150, 300)) }

    func testRectBottomRight() { XCTAssertEqual(MutableRect(100, 10, 200, 300).bottomRight, offset(200, 300)) }

    func testContains() {
        let r = MutableRect(1, 3, 5, 9)
        XCTAssertTrue(r.contains(offset(1, 3)))
        XCTAssertTrue(r.contains(offset(3, 3)))
        XCTAssertFalse(r.contains(offset(5, 3)))

        XCTAssertTrue(r.contains(offset(1, 6)))
        XCTAssertTrue(r.contains(offset(3, 6)))
        XCTAssertFalse(r.contains(offset(5, 6)))

        XCTAssertFalse(r.contains(offset(1, 9)))
        XCTAssertFalse(r.contains(offset(3, 9)))
        XCTAssertFalse(r.contains(offset(5, 9)))

        XCTAssertFalse(r.contains(offset(0, 0)))
        XCTAssertFalse(r.contains(offset(.infinity, .infinity)))
        XCTAssertFalse(r.contains(offset(-.infinity, -.infinity)))
    }

    func testIntersect() {
        let r = MutableRect(0, 0, 100, 100)
        r.intersect(50, 50, 200, 200)

        XCTAssertEqual(r.left, 50)
        XCTAssertEqual(r.top, 50)
        XCTAssertEqual(r.right, 100)
        XCTAssertEqual(r.bottom, 100)

        let r2 = MutableRect(50, 50, 200, 200)
        r2.intersect(0, 0, 100, 100)

        XCTAssertEqual(r2.left, 50)
        XCTAssertEqual(r2.top, 50)
        XCTAssertEqual(r2.right, 100)
        XCTAssertEqual(r2.bottom, 100)
    }

    func testSet() {
        let r = MutableRect(0, 0, 100, 100)
        r.set(10, 3, 20, 6)

        XCTAssertEqual(r.left, 10)
        XCTAssertEqual(r.top, 3)
        XCTAssertEqual(r.right, 20)
        XCTAssertEqual(r.bottom, 6)
    }
}
