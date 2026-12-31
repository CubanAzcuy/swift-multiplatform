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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's CornerRadiusTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class CornerRadiusTest: XCTestCase {
    func testRadiusCopy() {
        let radius = CornerRadius(100, 200)
        XCTAssertEqual(radius.copy(), radius)
    }

    func testRadiusCopyOverwriteX() {
        let copy = CornerRadius(100, 200).copy(x: 50)
        XCTAssertEqual(copy.x, 50)
        XCTAssertEqual(copy.y, 200)
    }

    func testRadiusCopyOverwriteY() {
        let copy = CornerRadius(100, 200).copy(y: 300)
        XCTAssertEqual(copy.x, 100)
        XCTAssertEqual(copy.y, 300)
    }

    func testDestructuringAssignment() {
        let radius = CornerRadius(17, 42)
        let (x, y) = (radius.component1(), radius.component2())
        XCTAssertEqual(x, 17)
        XCTAssertEqual(y, 42)
    }
}
