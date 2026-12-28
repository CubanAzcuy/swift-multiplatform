import Foundation
import XCTest
@testable import SwiftMultiplatformRuntime

/// Tests of the audit's findings in the runtime, second round.
final class AuditFindings2Tests: XCTestCase {
    func testObserversHearInTheOrderAdded() {
        let owner = LifecycleRegistryOwner(parent: nil, maxState: .created)
        var heard: [String] = []
        let tokens = (0..<5).map { i in owner.lifecycle.addObserver { heard.append("\(i) \($0)") } }
        heard = []
        owner.maxState = .resumed
        XCTAssertEqual(heard, (0..<5).map { "\($0) onStart" } + (0..<5).map { "\($0) onResume" })
        heard = []
        owner.maxState = .created
        XCTAssertEqual(heard, (0..<5).reversed().map { "\($0) onPause" } + (0..<5).reversed().map { "\($0) onStop" })
        tokens.forEach { $0.cancel() }
    }

    func testRemovingFromAStateListIsNoRead() {
        let list = SnapshotStateList([1, 2, 3, 2])
        var reads = 0
        Snapshot.observeReads({ _ in reads += 1 }) { _ = list.remove(2) }
        XCTAssertEqual(reads, 0)
        XCTAssertEqual(Array(list), [1, 3, 2])
    }

    func testAnEmptyRestoredListDoesNotStandBeforeTheLiveValue() {
        let registry = CodableSaveableStateRegistry(restored: ["k": [Data([1]), Data([2])]], schemaVersion: 2)
        _ = registry.registerProvider(key: "k") { Data([3]) }
        XCTAssertEqual(registry.performSave()["k"], [Data([3])])
        let back = CodableSaveableStateRegistry.restore(from: registry.performSaveBlob(), expectedSchemaVersion: 2)
        XCTAssertEqual(back.performSave()["k"], [Data([3])])
    }
}
