import XCTest
@testable import SwiftMultiplatformRuntime

private final class Scope {}

/// An owner's reads of one scope are kept apart by which callback they are for, told by the code the callback runs.
final class SnapshotStateObserverCallbackTests: XCTestCase {
    /// Both callbacks are handed to `observeReads` through the same generic wrapper: only the code behind it tells them apart.
    func testTwoCallbacksOnOneScopeBothHearOfTheirReads() {
        let observer = SnapshotStateObserver { $0() }
        observer.start()
        defer { observer.stop() }
        let a = mutableStateOf(0), b = mutableStateOf(0), scope = Scope()
        var hits: [String] = []
        observer.observeReads(scope, onValueChangedForScope: { _ in hits.append("A") }) { _ = a.value }
        observer.observeReads(scope, onValueChangedForScope: { (_: Scope) in hits.append("B") }) { _ = b.value }
        a.value = 1; Snapshot.sendApplyNotifications()
        b.value = 1; Snapshot.sendApplyNotifications()
        XCTAssertEqual(hits, ["A", "B"])
    }

    /// The same code over another capture is the same callback: the new reads replace the old ones.
    func testACallbackOfOnePlaceReplacesItsOwnReads() {
        let observer = SnapshotStateObserver { $0() }
        observer.start()
        defer { observer.stop() }
        let a = mutableStateOf(0), b = mutableStateOf(0), scope = Scope()
        var hits: [String] = []
        for (name, state) in [("a", a), ("b", b)] {
            observer.observeReads(scope, onValueChangedForScope: { _ in hits.append(name) }) { _ = state.value }
        }
        a.value = 1; Snapshot.sendApplyNotifications()
        b.value = 1; Snapshot.sendApplyNotifications()
        XCTAssertEqual(hits, ["b"])
    }
}
