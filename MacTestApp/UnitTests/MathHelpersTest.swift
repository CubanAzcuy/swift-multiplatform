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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's MathHelpersTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Kotlin's Int and Long are both `Int` here.
final class MathHelpersTest: XCTestCase {
    // `f = 16777216f` is the first value where `f + 1 == f` due to float imprecision, so that's
    // where testing floating point errors becomes interesting
    private let testStart = 16777216
    private var testEnd: Int { testStart + 1000 }

    func testLerpLargeFloats() {
        let from: Float = 1
        for x in testStart..<testEnd {
            let to = Float(x)
            XCTAssertEqual(lerp(from, to, Float(0)), from)
            XCTAssertEqual(lerp(from, to, Float(1)), to)
        }
    }

    private func largeInts() {
        let from = 1
        for to in testStart..<testEnd {
            XCTAssertEqual(lerp(from, to, Float(0)), from)
            XCTAssertEqual(lerp(from, to, Float(1)), to)
        }
    }

    func testLerpLargeInts() { largeInts() }

    func testLerpLargeLongs() { largeInts() }

    func testLerpSimpleFloats() {
        let from: Float = 0
        for multiplier in 1...1000 {
            let to = Float(4 * multiplier)
            for quarter in 0...4 {
                XCTAssertEqual(lerp(from, to, Float(quarter) * 0.25), Float(quarter * multiplier))
            }
        }
    }

    private func simpleInts() {
        let from = 0
        for multiplier in 1...1000 {
            let to = 4 * multiplier
            for quarter in 0...4 {
                XCTAssertEqual(lerp(from, to, Float(quarter) * 0.25), quarter * multiplier)
            }
        }
    }

    func testLerpSimpleInts() { simpleInts() }

    func testLerpSimpleLongs() { simpleInts() }
}

// Left out: testNegativeFastCbrt, testNonFiniteFastCbrt, testZeroFastCbrt, testFastCbrtError, testCosSinAtRightAngles,
// testNonFiniteCosSin, testCosSinError, testIsFinite are about the JVM's faster forms of math functions (fastCbrt,
// normalizedAngleCos/Sin, fastIsFinite), which we have no counterpart of: Swift calls the C library.
