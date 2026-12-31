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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's SpDeviceTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
/// Google's takes the density of an Activity; here one with a large font, which Android scales by its tables.
final class SpDeviceTest: XCTestCase {
    func testConvertSpDp() {
        let density = Density(density: 2.625, fontScale: 1.3)
        let px10InDp = density.toDp(CGFloat(10))
        let px10InSp = density.toSp(px10InDp)
        XCTAssertEqual(density.toDp(px10InSp), px10InDp, accuracy: 0.01)
        XCTAssertLessThan(px10InSp.value, Density(density: 2.625, fontScale: 1).toSp(px10InDp).value, "a larger font: fewer sp for the same dp")
    }
}
#endif

// Left out: convertSpPx compares with Android's TypedValue, which there is no way to ask from Swift. The same for
// DpDeviceTest.dimensionCalculation.
