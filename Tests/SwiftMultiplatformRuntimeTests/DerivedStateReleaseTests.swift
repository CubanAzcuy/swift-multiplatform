import XCTest
@testable import SwiftMultiplatformRuntime

/// Derived states that go away around writes and recalculations. Their deinit must not need the engine's lock, which is not recursive (a precaution:
/// these passed before GoneDerivedStates too).
final class DerivedStateReleaseTests: XCTestCase {
    func testADerivedStateMadeInsideAnotherOnesCalculation() {
        let n = mutableStateOf(1)
        let outer = derivedStateOf { derivedStateOf { n.value * 2 }.value + 1 }
        for i in 1...5 {
            n.value = i
            Snapshot.sendApplyNotifications()
            XCTAssertEqual(outer.value, i * 2 + 1)
        }
    }

    func testADerivedStateHeldByAStateThatIsWritten() {
        let n = mutableStateOf(1)
        let holder: MutableState<DerivedState<Int>?> = mutableStateOf(nil)
        for i in 1...5 {
            holder.value = derivedStateOf { n.value + i }
            XCTAssertEqual(holder.value?.value, 1 + i)
            Snapshot.sendApplyNotifications()
        }
        holder.value = nil
    }

    func testStatesThatAreGoneLeaveTheLists() {
        let n = mutableStateOf(1)
        let id = ObjectIdentifier(n)
        for _ in 0..<50 { _ = derivedStateOf { n.value }.value }
        let last = derivedStateOf { n.value + 1 }
        XCTAssertEqual(last.value, 2)
        XCTAssertLessThanOrEqual(SnapshotEngine.withLock { SnapshotEngine.derivedByDependency[id]?.count ?? 0 }, 2)
    }
}
