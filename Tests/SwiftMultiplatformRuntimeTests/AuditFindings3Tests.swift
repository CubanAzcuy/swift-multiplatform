import XCTest
@testable import SwiftMultiplatformRuntime

/// Tests of the audit's findings in the runtime, third round; the numbers are the audit's.
final class AuditFindings3Tests: XCTestCase {
    /// A double state that stays NaN is a new value each time, as with `==` in Kotlin.
    func testANaNWriteNotifies() {
        let state = mutableDoubleStateOf(.nan)
        var writes = 0
        let handle = Snapshot.registerGlobalWriteObserver { _ in writes += 1 }
        state.value = .nan
        handle.dispose()
        XCTAssertEqual(writes, 1)
    }
}
