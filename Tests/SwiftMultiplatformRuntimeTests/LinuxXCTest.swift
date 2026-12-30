// SPDX-License-Identifier: Apache-2.0
// What Apple's XCTest and Swift have and Linux's and WebAssembly's don't.
#if os(Linux) || os(WASI)
import SwiftMultiplatformFoundation

// XCTest brings Foundation in; the library's own types are the ones meant. (WebAssembly's are in WasiXCTest.swift.)
#if os(Linux)
typealias NSObject = SwiftMultiplatformFoundation.NSObject
typealias Data = SwiftMultiplatformFoundation.Data
#endif

/// Linux's and WebAssembly's XCTest can't take a failure back, so what is known to differ from Google's is not checked here. Apple's runs check it.
struct XCTExpectedFailure { final class Options { var isStrict = true } }
func XCTExpectFailure(_ reason: String, options: XCTExpectedFailure.Options = .init(), failingBlock: () throws -> Void) {
    print("not checked here: \(reason)")
}
func autoreleasepool<Result>(invoking body: () throws -> Result) rethrows -> Result { try body() }
#endif
