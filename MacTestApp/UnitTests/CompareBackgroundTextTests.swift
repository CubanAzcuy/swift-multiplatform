import XCTest
@testable import SwiftMultiplatform
import SwiftMultiplatformRuntime

/// BasicText.android.kt's background text measurement: what decides it. The measuring itself is Android's.
@MainActor final class CompareBackgroundTextTests: XCTestCase {
    func testLengthLimits() {
        for (length, wanted) in [(0, false), (7, false), (8, true), (999, true), (1000, false), (5000, false)] {
            XCTAssertEqual(shouldPrefetch(length, apiLevel: 34, coreCount: 8), wanted, "length \(length)")
        }
    }

    func testAndroidVersionAndCores() {
        XCTAssertFalse(shouldPrefetch(100, apiLevel: 27, coreCount: 8))
        XCTAssertTrue(shouldPrefetch(100, apiLevel: 28, coreCount: 4))
        XCTAssertFalse(shouldPrefetch(100, apiLevel: 34, coreCount: 3))
    }

    func testOffByDefault() {
        XCTAssertNil(LocalBackgroundTextMeasurementExecutor.defaultValue)
    }
}
