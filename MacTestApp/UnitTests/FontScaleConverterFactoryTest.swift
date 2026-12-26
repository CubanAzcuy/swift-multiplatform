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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's FontScaleConverterFactoryTest.kt.
import Dispatch
import XCTest
#if canImport(UIKit)
import Foundation
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform

private let conversionTolerance: Float = 0.05
private let interpolatedTolerance: Float = 0.3
private let wearFontScales: [Float] = [0.94, 1.0, 1.06, 1.12, 1.18, 1.24]
// 32 is added to check for an edge case
private let wearFontSizes: [Float] = [10, 12, 14, 15, 16, 20, 24, 30, 32, 34]

private func generateSequenceOfFractions(_ range: ClosedRange<Float>, step: Float) -> [Float] {
    let multiplier = 1 / step
    let start = Int((range.lowerBound * multiplier).rounded(.down))
    let endInclusive = Int((range.upperBound * multiplier).rounded(.up))
    return (start...endInclusive).map { Float($0) / multiplier }
}

private func fuzzFractions(_ fractions: [Float]) -> [Float] {
    fractions.flatMap { i in [i, i + 0.01, i + 0.054, i + 0.099, i + Float.random(in: 0..<1), i + Float.random(in: 0..<1)] }
}

final class FontScaleConverterFactoryTest: XCTestCase {
    // The tables made for other scales are kept, and one above the asked scale is interpolated to: a view with the largest
    // text size of an iPhone (3.12) shown by another test would change what is expected here.
    private var kept: [Int: any FontScaleConverter] = [:]
    override func setUp() {
        super.setUp()
        kept = FontScaleConverterFactory.lookupTables
        FontScaleConverterFactory.lookupTables = kept.filter { [115, 130, 150, 180, 200].contains($0.key) }
    }
    override func tearDown() { FontScaleConverterFactory.lookupTables = kept; super.tearDown() }

    private func converter(_ scale: Float) throws -> any FontScaleConverter { try XCTUnwrap(FontScaleConverterFactory.forScale(scale)) }

    private func check(_ table: any FontScaleConverter, _ sp: Float, _ dp: Float, _ tolerance: Float,
                       file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(table.convertSpToDp(sp), dp, accuracy: tolerance, file: file, line: line)
    }

    private func cached(_ scale: Float) -> Bool { FontScaleConverterFactory.lookupTables[Int(scale * 100)] != nil }

    func testScale200IsTwiceAtSmallSizes() throws {
        let table = try converter(2)
        check(table, 1, 2, conversionTolerance)
        check(table, 8, 16, conversionTolerance)
        check(table, 10, 20, conversionTolerance)
        check(table, 5, 10, conversionTolerance)
        check(table, 0, 0, conversionTolerance)
    }

    func testMissingLookupTablePastEnd_returnsLinear() throws {
        let table = try converter(3)
        // Google's also maps a sequence of fractions here, which being lazy asks nothing.
        check(table, 1, 3, conversionTolerance)
        check(table, 8, 24, conversionTolerance)
        check(table, 10, 30, conversionTolerance)
        check(table, 5, 15, conversionTolerance)
        check(table, 0, 0, conversionTolerance)
        check(table, 50, 150, conversionTolerance)
        check(table, 100, 300, conversionTolerance)
    }

    func testMissingLookupTable106_returnsInterpolated() throws {
        // Wear uses 1.06
        let table = try converter(1.06)
        check(table, 1, 1 * 1.06, interpolatedTolerance)
        check(table, 8, 8 * 1.06, interpolatedTolerance)
        check(table, 10, 10 * 1.06, interpolatedTolerance)
        XCTAssertLessThan(table.convertSpToDp(20), 20 * 1.06)
        XCTAssertLessThan(table.convertSpToDp(100), 100 * 1.06)
        check(table, 5, 5 * 1.06, interpolatedTolerance)
        check(table, 0, 0, interpolatedTolerance)
    }

    func testMissingLookupTable199_returnsInterpolated() throws {
        let table = try converter(1.9999)
        check(table, 1, 2, interpolatedTolerance)
        check(table, 8, 16, interpolatedTolerance)
        check(table, 10, 20, interpolatedTolerance)
        check(table, 5, 10, interpolatedTolerance)
        check(table, 0, 0, interpolatedTolerance)
    }

    func testMissingLookupTable160_returnsInterpolated() throws {
        let table = try converter(1.6)
        check(table, 1, 1 * 1.6, interpolatedTolerance)
        check(table, 8, 8 * 1.6, interpolatedTolerance)
        check(table, 10, 10 * 1.6, interpolatedTolerance)
        XCTAssertLessThan(table.convertSpToDp(20), 20 * 1.6)
        XCTAssertLessThan(table.convertSpToDp(100), 100 * 1.6)
        check(table, 5, 5 * 1.6, interpolatedTolerance)
        check(table, 0, 0, interpolatedTolerance)
    }

    func testMissingLookupTable_cachesInterpolated() {
        XCTAssertNotNil(FontScaleConverterFactory.forScale(1.6))
        XCTAssertTrue(cached(1.6))
        // Double check known existing values
        XCTAssertTrue(cached(1.5))
    }

    func testMissingLookupTablePastEnd_cachesLinear() {
        XCTAssertNotNil(FontScaleConverterFactory.forScale(3))
        XCTAssertTrue(cached(3))
        // Double check known existing values
        XCTAssertTrue(cached(1.5))
    }

    func testMissingLookupTableNegativeReturnsNull() { XCTAssertTrue(FontScaleConverterFactory.forScale(-1) == nil) }

    func testUnnecessaryFontScalesReturnsNull() {
        XCTAssertTrue(FontScaleConverterFactory.forScale(0) == nil)
        XCTAssertTrue(FontScaleConverterFactory.forScale(1) == nil)
        XCTAssertTrue(FontScaleConverterFactory.forScale(1.02) == nil)
        XCTAssertTrue(FontScaleConverterFactory.forScale(0.85) == nil)
    }

    func testTablesMatchAndAreMonotonicallyIncreasing() throws {
        func inStrictOrder(_ values: [Float]) -> Bool { zip(values, values.dropFirst()).allSatisfy { $0 < $1 } }
        for (_, lookupTable) in FontScaleConverterFactory.lookupTables {
            let table = try XCTUnwrap(lookupTable as? FontScaleConverterTable, "Didn't return a FontScaleConverterTable")
            XCTAssertEqual(table.toDp.count, table.fromSp.count)
            XCTAssertFalse(table.toDp.isEmpty)
            XCTAssertTrue(inStrictOrder(table.fromSp))
            XCTAssertTrue(inStrictOrder(table.toDp))
            XCTAssertEqual(Set(table.fromSp).count, table.fromSp.count)
            XCTAssertEqual(Set(table.toDp).count, table.toDp.count)
        }
    }

    func testIsNonLinearFontScalingActive() {
        for scale: Float in [1, 0, -1, 0.85, 1.02] { XCTAssertFalse(FontScaleConverterFactory.isNonLinearFontScalingActive(scale), "\(scale)") }
        for scale: Float in [1.03, 1.06, 1.10, 1.15, 1.1499999, 1.5, 2, 3] {
            XCTAssertTrue(FontScaleConverterFactory.isNonLinearFontScalingActive(scale), "\(scale)")
        }
    }

    func testWearFontScalesAreMonotonicAsScaleIncreases() {
        for fontSize in wearFontSizes {
            var lastDp: Float = 0
            for fontScale in wearFontScales {
                let currentDp = FontScaleConverterFactory.forScale(fontScale)?.convertSpToDp(fontSize) ?? (fontSize * fontScale)
                XCTAssertGreaterThanOrEqual(currentDp, lastDp, "Font Scale \(fontScale) and Size \(fontSize)")
                lastDp = currentDp
            }
        }
    }

    func testWearFontScalesAreMonotonicAsSpIncreases() {
        for fontScale in wearFontScales {
            let converter = FontScaleConverterFactory.forScale(fontScale)
            var lastDp: Float = 0
            for fontSize in wearFontSizes {
                let currentDp = converter?.convertSpToDp(fontSize) ?? (fontSize * fontScale)
                XCTAssertGreaterThanOrEqual(currentDp, lastDp, "Font Scale \(fontScale) and Size \(fontSize)")
                lastDp = currentDp
            }
        }
    }

    /// 130 million conversions, over the cores there are: on one it takes 34 s on a Mac and 49 s on a Pixel 3.
    func testAllFeasibleScalesAndConversionsDoNotCrash() {
        let sps = fuzzFractions(generateSequenceOfFractions(-2000...2000, step: 0.1))
        let scales = fuzzFractions(generateSequenceOfFractions(-10...10, step: 0.1))
        let sums = Sums(scales.count)
        DispatchQueue.concurrentPerform(iterations: scales.count) { k in
            guard let table = FontScaleConverterFactory.forScale(scales[k]) else { return }
            var sum: Float = 0 // finite only if every value is
            for sp in sps { sum += abs(table.convertSpToDp(sp)) * 1e-9 }
            sums.set(k, sum)
        }
        for (k, sum) in sums.all.enumerated() where FontScaleConverterFactory.isNonLinearFontScalingActive(scales[k]) {
            XCTAssertTrue(sum?.isFinite == true, "convertSpToDp on the table of scale \(scales[k])")
        }
    }

    private final class Sums: @unchecked Sendable {
        private let lock = NSLock()
        private(set) var all: [Float?]
        init(_ count: Int) { all = Array(repeating: nil, count: count) }
        func set(_ k: Int, _ v: Float) { lock.lock(); all[k] = v; lock.unlock() }
    }

    func testGenerateSequenceOfFractions() {
        let fractions = generateSequenceOfFractions(-1000...1000, step: 0.1)
        XCTAssertTrue(fractions.allSatisfy { $0 >= -1000 && $0 <= 1000 })
        XCTAssertTrue(zip(fractions, fractions.dropFirst()).allSatisfy { $0 < $1 })
        XCTAssertEqual(fractions.count, 1000 * 2 * 10 + 1) // Don't forget the 0 in the middle!
        let all = Set(fractions)
        for value: Float in [100, 500.1, 500.2, 0.2, 0, -10, -10, -10.3] { XCTAssertTrue(all.contains(value), "\(value)") }
        for value: Float in [-10.31, 0.35, 0.31, -0.35] { XCTAssertFalse(all.contains(value), "\(value)") }
    }

    func testFuzzFractions() {
        let numFuzzedFractions = 6
        let fractions = fuzzFractions(generateSequenceOfFractions(-1000...1000, step: 0.1))
        XCTAssertTrue(fractions.allSatisfy { $0 >= -1000 && $0 < 1001 })
        let numGeneratedFractions = 1000 * 2 * 10 + 1 // Don't forget the 0 in the middle!
        XCTAssertEqual(fractions.count, numGeneratedFractions * numFuzzedFractions)
        let all = Set(fractions)
        for value: Float in [100, 500.1, 500.2, 0.2, 0, -10, -10, -10.3] { XCTAssertTrue(all.contains(value), "\(value)") }
    }

    func testBuiltInTablesAreGoogles() throws {
        // FontScaleConverterFactory.android.kt, sp 8, 10, 12, 14, 18, 20, 24, 30, 100.
        let tables: [(Float, [Float])] = [(1.15, [9.2, 11.5, 13.8, 16.4, 19.8, 21.8, 25.2, 30, 100]), (1.3, [10.4, 13, 15.6, 18.8, 21.6, 23.6, 26.4, 30, 100]),
                                          (1.5, [12, 15, 18, 22, 24, 26, 28, 30, 100]), (1.8, [14.4, 18, 21.6, 24.4, 27.6, 30.8, 32.8, 34.8, 100]),
                                          (2, [16, 20, 24, 26, 30, 34, 36, 38, 100])]
        for (scale, dp) in tables {
            let table = try XCTUnwrap(try converter(scale) as? FontScaleConverterTable)
            XCTAssertEqual(table.fromSp, [8, 10, 12, 14, 18, 20, 24, 30, 100], "\(scale)")
            XCTAssertEqual(table.toDp, dp, "\(scale)")
        }
    }
}
