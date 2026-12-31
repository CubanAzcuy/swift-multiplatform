/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's DensityTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
final class DensityTest: XCTestCase {
    private let density = Density(density: 2, fontScale: 3)

    func testValues() {
        XCTAssertEqual(density.density, 2, accuracy: 0.001)
        XCTAssertEqual(density.fontScale, 3, accuracy: 0.001)
    }

    func testDpRoundToPx() {
        XCTAssertEqual(density.roundToPx(4.95.dp), 10)
        XCTAssertEqual(density.roundToPx(4.75.dp), 10)
        XCTAssertEqual(density.roundToPx(4.74.dp), 9)
    }

    func testDpRectToRect() {
        let rect = density.toRect(DpRect(left: 1.dp, top: 2.dp, right: 3.dp, bottom: 4.dp))
        XCTAssertEqual(rect.left, 2, accuracy: 0.001)
        XCTAssertEqual(rect.top, 4, accuracy: 0.001)
        XCTAssertEqual(rect.right, 6, accuracy: 0.001)
        XCTAssertEqual(rect.bottom, 8, accuracy: 0.001)
    }

    func testDpSizeToSize() { XCTAssertEqual(density.toSize(DpSize(width: 1.dp, height: 3.dp)), CGSize(width: 2, height: 6)) }

    func testSizeToDpSize() { XCTAssertEqual(density.toDpSize(CGSize(width: 2, height: 6)), DpSize(width: 1.dp, height: 3.dp)) }

    func testDpSizeUnspecifiedToSize() { XCTAssertTrue(density.toSize(DpSize.Unspecified).isUnspecified) }

    func testSizeUnspecifiedToDpSize() { XCTAssertTrue(density.toDpSize(CGSize.Unspecified).isUnspecified) }
}
#endif
