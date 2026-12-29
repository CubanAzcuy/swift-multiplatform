import XCTest
@testable import SwiftMultiplatformRuntime

/// Ids go on past what an `Int` of 32 bits holds: a new one is taken for every apply.
final class SnapshotIdRangeTests: XCTestCase {
    func testSnapshotsWorkPastTheIdsOfAnInt32() throws {
        let state = mutableStateOf(0)
        SnapshotEngine.withLock { SnapshotEngine.nextId = max(SnapshotEngine.nextId, .init(Int32.max) - 4) }
        Snapshot.sendApplyNotifications()
        for i in 0..<10 {
            state.value = i
            let snapshot = Snapshot.takeMutableSnapshot()
            defer { snapshot.dispose() }
            snapshot.enter { state.value += 100 }
            XCTAssertEqual(state.value, i)
            try snapshot.apply().check()
            XCTAssertEqual(state.value, i + 100)
            Snapshot.sendApplyNotifications()
        }
        XCTAssertGreaterThan(Int64(Snapshot.current.snapshotId), Int64(Int32.max))
    }
}
