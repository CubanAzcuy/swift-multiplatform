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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's PathEasingTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
final class PathEasingTest: XCTestCase {
    private func path(_ build: (Path) -> Void) -> Path {
        let path = Path()
        build(path)
        return path
    }

    func testPathEasing_Emphasized_BoundsCheck() {
        let path = path {
            $0.moveTo(0, 0)
            $0.cubicTo(0.05, 0, 0.133333, 0.06, 0.166666, 0.4)
            $0.cubicTo(0.208333, 0.82, 0.25, 1, 1, 1)
        }
        let easing = PathEasing(path)

        XCTAssertEqual(easing.transform(0), 0)
        XCTAssertEqual(easing.transform(1), 1)

        XCTAssertEqual(0.77283, easing.transform(0.25), accuracy: 1e-4)
        XCTAssertEqual(0.95061, easing.transform(0.50), accuracy: 1e-4)
        XCTAssertEqual(0.99139, easing.transform(0.75), accuracy: 1e-4)
    }

    func testPathEasing_CompareToCubicEasing() {
        let cubicEasing = CubicBezierEasing(0.4, 0.0, 0.2, 1.0)
        let path = path { $0.cubicTo(0.4, 0.0, 0.2, 1.0, 1.0, 1.0) }
        let easing = PathEasing(path)

        for i in 0...256 {
            let fraction = Float(i) / 256
            XCTAssertEqual(cubicEasing.transform(fraction), easing.transform(fraction), accuracy: 1e-6)
        }
    }

    func testPathEasing_NonContinuousPath() {
        let path = path {
            $0.moveTo(0.00, 0.10)
            $0.lineTo(0.25, 0.10)
            $0.moveTo(0.50, 0.40)
            $0.lineTo(0.75, 0.40)
            $0.moveTo(0.75, 1.00)
            $0.lineTo(1.00, 1.00)
        }

        let easing = PathEasing(path)
        XCTAssertEqual(0.1, easing.transform(0.2))
        // Google then asks that transform(0.4) throws; ours stops the app there, which a test cannot catch.
    }

    func testPathEasing_Overlapping_Curves() {
        let path = path {
            $0.moveTo(0.00, 0.10)
            $0.lineTo(0.25, 0.10)
            $0.moveTo(0.10, 0.30) // Overlaps with the previous line
            $0.lineTo(0.60, 0.30) // and the next line
            $0.moveTo(0.50, 0.40)
            $0.lineTo(0.75, 0.40)
            $0.moveTo(0.75, 1.00)
            $0.lineTo(1.00, 1.00)
        }

        let easing = PathEasing(path)
        XCTAssertTrue([0.10, 0.30].contains(easing.transform(0.2)))
    }

    private func checkRises(_ path: Path, line: UInt = #line) {
        let easing = PathEasing(path)

        var previousFraction = -Float.greatestFiniteMagnitude
        for i in 0...256 {
            let fraction = Float(i) / 256
            let newFraction = easing.transform(fraction)

            XCTAssertGreaterThanOrEqual(newFraction, 0.0, line: line)
            XCTAssertGreaterThan(newFraction, previousFraction, line: line)

            previousFraction = newFraction
        }
    }

    func testPathEasing_QuadTo() { checkRises(path { $0.quadraticTo(1.0, 0.0, 1.0, 1.0) }) }

    func testPathEasing_QuadTo_OneToZero() {
        checkRises(path {
            $0.moveTo(1.0, 1.0)
            $0.quadraticTo(1.0, 0.0, 0.0, 0.0)
        })
    }

    func testPathEasing_Overshoots() {
        let path = path { $0.cubicTo(0.34, 1.56, 0.64, 1.0, 1.0, 1.0) }
        XCTAssertGreaterThan(PathEasing(path).transform(0.6), 1.0)
    }

    func testPathEasing_Undershoots() {
        let path = path { $0.cubicTo(0.68, -0.6, 0.32, 1.6, 1.0, 1.0) }
        XCTAssertLessThan(PathEasing(path).transform(0.1), 0.0)
    }
}
#endif

// Left out, Swift cannot express it: pathEasing_EmptyPath_InvalidPath, pathEasing_DoesNotStartAtZero, pathEasing_DoesNotEndAtOne and
// pathEasing_ClosedPath ask for an exception; ours is a precondition, which stops the app.
