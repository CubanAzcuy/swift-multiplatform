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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's FontScaleConverterTableTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class FontScaleConverterTableTest: XCTestCase {
    private let tolerance: Float = 0.05

    func testStraightInterpolation() {
        let table = createTable((8, 8), (10, 10), (20, 20))
        verifyConversionBothWays(table, 1, 1)
        verifyConversionBothWays(table, 8, 8)
        verifyConversionBothWays(table, 10, 10)
        verifyConversionBothWays(table, 30, 30)
        verifyConversionBothWays(table, 20, 20)
        verifyConversionBothWays(table, 5, 5)
        verifyConversionBothWays(table, 0, 0)
    }

    func testInterpolate200Percent() {
        let table = createTable((8, 16), (10, 20), (30, 60))
        verifyConversionBothWays(table, 2, 1)
        verifyConversionBothWays(table, 16, 8)
        verifyConversionBothWays(table, 20, 10)
        verifyConversionBothWays(table, 60, 30)
        verifyConversionBothWays(table, 40, 20)
        verifyConversionBothWays(table, 10, 5)
        verifyConversionBothWays(table, 0, 0)
    }

    func testInterpolate150Percent() {
        let table = createTable((2, 3), (10, 15), (20, 30), (100, 150))
        verifyConversionBothWays(table, 3, 2)
        verifyConversionBothWays(table, 1.5, 1)
        verifyConversionBothWays(table, 12, 8)
        verifyConversionBothWays(table, 15, 10)
        verifyConversionBothWays(table, 30, 20)
        verifyConversionBothWays(table, 75, 50)
        verifyConversionBothWays(table, 7.5, 5)
        verifyConversionBothWays(table, 0, 0)
    }

    func testPastEndsUsesLastScalingFactor() {
        let table = createTable((8, 16), (10, 20), (30, 60))
        verifyConversionBothWays(table, 200, 100)
        verifyConversionBothWays(table, 62, 31)
        verifyConversionBothWays(table, 2000, 1000)
        verifyConversionBothWays(table, 4000, 2000)
        verifyConversionBothWays(table, 20000, 10000)
    }

    func testNegativeSpIsNegativeDp() {
        let table = createTable((8, 16), (10, 20), (30, 60))
        verifyConversionBothWays(table, -2, -1)
        verifyConversionBothWays(table, -16, -8)
        verifyConversionBothWays(table, -20, -10)
        verifyConversionBothWays(table, -60, -30)
        verifyConversionBothWays(table, -40, -20)
        verifyConversionBothWays(table, -10, -5)
        verifyConversionBothWays(table, 0, -0.0)
    }

    private func createTable(_ pairs: (Float, Float)...) -> FontScaleConverterTable {
        FontScaleConverterTable(pairs.map { $0.0 }, pairs.map { $0.1 })
    }

    private func verifyConversionBothWays(_ table: FontScaleConverterTable, _ expectedDp: Float, _ spToConvert: Float,
                                          file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(table.convertSpToDp(spToConvert), expectedDp, accuracy: tolerance, "convertSpToDp", file: file, line: line)
        XCTAssertEqual(table.convertDpToSp(expectedDp), spToConvert, accuracy: tolerance, "inverse: convertDpToSp", file: file, line: line)
    }
}
