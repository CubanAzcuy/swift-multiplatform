// SPDX-License-Identifier: Apache-2.0
// What Apple's XCTest and Swift have and Linux's don't.
#if os(Linux)
import SwiftMultiplatformFoundation

// XCTest brings Foundation in; the library's own types are the ones meant.
typealias NSObject = SwiftMultiplatformFoundation.NSObject
typealias Data = SwiftMultiplatformFoundation.Data

/// Linux's XCTest can't take a failure back, so what is known to differ from Google's is not checked here. Apple's runs check it.
struct XCTExpectedFailure { final class Options { var isStrict = true } }
func XCTExpectFailure(_ reason: String, options: XCTExpectedFailure.Options = .init(), failingBlock: () throws -> Void) {
    print("not checked on Linux: \(reason)")
}
func autoreleasepool<Result>(invoking body: () throws -> Result) rethrows -> Result { try body() }
#endif
