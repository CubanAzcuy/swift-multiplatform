/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(ObjectiveC)
import XCTest
@testable import SwiftMultiplatformRuntime

final class LoadedCopiesTests: XCTestCase {
    /// The check finds the runtime that is there, once.
    func testTheTestsHoldOneCopyOfTheRuntime() {
        XCTAssertEqual(LoadedCopies.runtimeImages().count, 1, "\(LoadedCopies.runtimeImages())")
        XCTAssertNil(LoadedCopies.message)
    }
}
#endif
