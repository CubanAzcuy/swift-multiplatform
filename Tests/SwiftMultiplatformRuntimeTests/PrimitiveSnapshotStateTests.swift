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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's PrimitiveSnapshotStateTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class PrimitiveSnapshotStateTests: XCTestCase {
    // ---- Int
    func testCreation_Int() { XCTAssertEqual(1, mutableIntStateOf(1).value) }
    func testReadValue_Int() { XCTAssertEqual(1, mutableIntStateOf(1).intValue) }
    func testWriteValue_Int() {
        let mutableState = mutableIntStateOf(1)
        mutableState.intValue = 2
        XCTAssertEqual(2, mutableState.intValue)
    }
    // ---- Long
    func testCreation_Long() { XCTAssertEqual(1, mutableLongStateOf(1).value) }
    func testReadValue_Long() { XCTAssertEqual(1, mutableLongStateOf(1).longValue) }
    func testWriteValue_Long() {
        let mutableState = mutableLongStateOf(1)
        mutableState.longValue = 2
        XCTAssertEqual(2, mutableState.longValue)
    }
    // ---- Float
    func testCreation_Float() { XCTAssertEqual(1, mutableFloatStateOf(1).value) }
    func testReadValue_Float() { XCTAssertEqual(1, mutableFloatStateOf(1).floatValue) }
    func testWriteValue_Float() {
        let mutableState = mutableFloatStateOf(1)
        mutableState.floatValue = 2
        XCTAssertEqual(2, mutableState.floatValue)
    }
    // ---- Double
    func testCreation_Double() { XCTAssertEqual(1, mutableDoubleStateOf(1).value) }
    func testReadValue_Double() { XCTAssertEqual(1, mutableDoubleStateOf(1).doubleValue) }
    func testWriteValue_Double() {
        let mutableState = mutableDoubleStateOf(1)
        mutableState.doubleValue = 2
        XCTAssertEqual(2, mutableState.doubleValue)
    }
}

// Left out: none.
