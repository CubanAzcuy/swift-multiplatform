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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's SizeTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class SizeTest: XCTestCase {
    private func size(_ width: CGFloat, _ height: CGFloat) -> CGSize { CGSize(width: width, height: height) }

    func testSizeTimesInt() {
        XCTAssertEqual(size(2.5, 2.5) * 4, size(10, 10))
        XCTAssertEqual(4 * size(2.5, 2.5), size(10, 10))
    }

    func testSizeDivInt() { XCTAssertEqual(size(40, 40) / 4, size(10, 10)) }

    func testSizeTimesFloat() {
        XCTAssertEqual(size(4, 4) * 2.5, size(10, 10))
        XCTAssertEqual(2.5 * size(4, 4), size(10, 10))
    }

    func testSizeDivFloat() { XCTAssertEqual(size(40, 40) / 4, size(10, 10)) }

    func testSizeTimesDouble() {
        XCTAssertEqual(size(4, 4) * 2.5, size(10, 10))
        XCTAssertEqual(2.5 * size(4, 4), size(10, 10))
    }

    func testSizeDivDouble() { XCTAssertEqual(size(40, 40) / 4.0, size(10, 10)) }

    func testSizeCopy() {
        let size = size(100, 200)
        XCTAssertEqual(size.copy(), size)
    }

    func testSizeCopyOverwriteWidth() {
        let copy = size(100, 200).copy(width: 50)
        XCTAssertEqual(copy.width, 50)
        XCTAssertEqual(copy.height, 200)
    }

    func testSizeCopyOverwriteHeight() {
        let copy = size(100, 200).copy(height: 300)
        XCTAssertEqual(copy.width, 100)
        XCTAssertEqual(copy.height, 300)
    }

    func testSizeLerp() { XCTAssertEqual(lerp(size(100, 200), size(300, 500), 0.5), size(200, 350)) }

    func testIsSpecified() {
        XCTAssertFalse(CGSize.Unspecified.isSpecified)
        XCTAssertTrue(size(1, 1).isSpecified)
    }

    func testIsUnspecified() {
        XCTAssertTrue(CGSize.Unspecified.isUnspecified)
        XCTAssertFalse(size(1, 1).isUnspecified)
    }

    func testTakeOrElseTrue() { XCTAssertTrue(size(1, 1).takeOrElse { .Unspecified }.isSpecified) }

    func testTakeOrElseFalse() { XCTAssertTrue(CGSize.Unspecified.takeOrElse { size(1, 1) }.isSpecified) }

    func testIsEmpty() {
        XCTAssertFalse(size(10, 20).isEmpty())
        XCTAssertFalse(size(10, .infinity).isEmpty())
        XCTAssertFalse(size(.infinity, 20).isEmpty())

        XCTAssertTrue(size(0, 20).isEmpty())
        XCTAssertTrue(size(10, 0).isEmpty())
        XCTAssertTrue(size(0, 0).isEmpty())
        XCTAssertTrue(size(-10, 20).isEmpty())
        XCTAssertTrue(size(10, -20).isEmpty())
        XCTAssertTrue(size(0, .infinity).isEmpty())
        XCTAssertTrue(size(.infinity, 0).isEmpty())
        XCTAssertTrue(size(0, -.infinity).isEmpty())
        XCTAssertTrue(size(-.infinity, 0).isEmpty())
        XCTAssertTrue(size(-.infinity, 20).isEmpty())
        XCTAssertTrue(size(10, -.infinity).isEmpty())
        XCTAssertFalse(size(1, 2).isEmpty())
        XCTAssertFalse(size(114.87094, 0.00793457).isEmpty())

        XCTAssertTrue(CGSize.Unspecified.isEmpty())
    }
}

// Left out, Swift cannot express it: `Size` is CGSize, which already has its description.
// - testUnspecifiedSizeToString, testSpecifiedSizeToString.
