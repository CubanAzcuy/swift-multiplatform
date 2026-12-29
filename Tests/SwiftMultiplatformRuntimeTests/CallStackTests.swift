#if os(Android) || os(Linux)
import XCTest
@testable import SwiftMultiplatformRuntime

/// The unwinder is found by name and called as C.
final class CallStackTests: XCTestCase {
    func testTheCallStackNamesItsFunctions() {
        let lines = callStackSymbols()
        XCTAssertGreaterThan(lines.count, 3)
        XCTAssertFalse(lines.contains { $0.hasPrefix("0x") }, "\(lines)")
        XCTAssertTrue(lines.contains { $0.contains(" + ") }, "\(lines)")
    }
}
#endif
