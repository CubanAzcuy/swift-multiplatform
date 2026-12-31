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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's TypeConverterTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class TypeConverterTest: XCTestCase {
    func testFloatToVectorConverter() {
        let converter = TwoWayConverter<Float>.float
        XCTAssertEqual(converter.toVector(15)[0], 15)
        XCTAssertEqual(converter.fromVector([5]), 5)
    }

    func testIntToVectorConverter() {
        XCTAssertEqual(TwoWayConverter<Int>.int.toVector(100)[0], 100)
        XCTAssertEqual(TwoWayConverter<Int>.int.fromVector([5]), 5)
    }
}
