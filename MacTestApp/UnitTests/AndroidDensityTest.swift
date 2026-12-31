/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's AndroidDensityTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
final class AndroidDensityTest: XCTestCase {
    private let density = Density(density: 2, fontScale: 3)

    func testDpToSp() { XCTAssertEqual(density.toSp(6.dp), 2.sp) }

    func testTextUnitToPx() { XCTAssertEqual(density.toPx(1.sp), 6, accuracy: 0.001) }

    func testTextRoundUnitToPx() {
        XCTAssertEqual(density.roundToPx(1.sp), 6)
        XCTAssertEqual(density.roundToPx(1.05.sp), 6)
        XCTAssertEqual(density.roundToPx(0.95.sp), 6)
    }

    func testTextUnitToDp() { XCTAssertEqual(density.toDp(1.sp), 3.dp) }
}
#endif

// Left out, Swift cannot express it:
// - testTextUnitToPxFail, testTextUnitRoundToPxFail ask for an exception; ours is a precondition, which ends the process.
// - testIntToSp, testFloatToSp: pixels and `Dp` are both numbers here (`Dp` is CGFloat), so `toSp` of a number is that of a Dp; pixels
//   go through `toDp` first.
