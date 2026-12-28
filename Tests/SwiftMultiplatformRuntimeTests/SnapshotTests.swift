/*
 * Copyright 2020 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's SnapshotTests.kt.
import Foundation
import XCTest
@testable import SwiftMultiplatformRuntime

final class SnapshotTests: XCTestCase {
    private var openSnapshots = 0
    private func openSnapshotCount() -> Int { SnapshotEngine.withLock { var n = 0; SnapshotEngine.open.forEach { _ in n += 1 }; return n } }
    override func setUp() {
        _ = Snapshot.current
        openSnapshots = openSnapshotCount()
    }
    override func tearDown() {
        XCTAssertEqual(openSnapshotCount(), openSnapshots, "A snapshot was not disposed correctly")
    }

    func testASnapshotCanBeCreated() {
        let snapshot = takeSnapshot()
        snapshot.dispose()
    }

    func testAMutableStateCanBeCreated() {
        _ = mutableStateOf("")
    }

    func testAMutableStateCanBeReadOutsideASnapshot() {
        let state = mutableStateOf("")
        XCTAssertEqual("", state.value)
    }

    func testAMutableStateCanBeWrittenToOutsideASnapshot() {
        let state = mutableStateOf("0")
        XCTAssertEqual("0", state.value)
        state.value = "1"
        XCTAssertEqual("1", state.value)
    }

    func testSnapshotsAreIsolatedFromGlobalChanges() {
        let state = mutableStateOf("0")
        let snapshot = takeSnapshot()
        defer { snapshot.dispose() }
        state.value = "1"
        XCTAssertEqual("1", state.value)
        XCTAssertEqual("0", snapshot.enter { state.value })
    }

    func testMutableSnapshotsCanBeApplied() throws {
        let state = mutableIntStateOf(0)
        let snapshot = takeMutableSnapshot()
        do {
            defer { snapshot.dispose() }
            snapshot.enter {
                XCTAssertEqual(0, state.value)
                state.intValue = 1
                XCTAssertEqual(1, state.value)
            }
            XCTAssertEqual(0, state.value)
            try snapshot.apply().check()
            XCTAssertEqual(1, state.value)
        }

        // The same thing can be done with an atomic block
        try atomic {
            XCTAssertEqual(1, state.value)
            state.intValue = 2
            XCTAssertEqual(2, state.value)
        }
        XCTAssertEqual(2, state.value)
    }

    func testMultipleSnapshotsAreIsolatedAndCanBeApplied() throws {
        let count = 2
        let state = (0..<count).map { _ in mutableIntStateOf(0) }
        // Create count snapshots
        let snapshots = (0..<count).map { _ in takeMutableSnapshot() }
        // Dispose the snapshots
        defer { snapshots.forEach { $0.dispose() } }
        for (index, snapshot) in snapshots.enumerated() {
            snapshot.enter { state[index].intValue = index }
        }
        // Ensure the modifications in snapshots are not visible to global
        for i in 0..<count { XCTAssertEqual(0, state[i].value) }
        // Ensure snapshots can see their own value but no other changes
        for index in 0..<count {
            snapshots[index].enter {
                for i in 0..<count { XCTAssertEqual(i != index ? 0 : i, state[i].value) }
            }
        }
        // Apply all the snapshots
        for i in 0..<count { try snapshots[i].apply().check() }
        // Global should now be able to see all changes
        for i in 0..<count { XCTAssertEqual(i, state[i].value) }
    }

    func testApplyingASnapshotThatCollidesWithAGlobalChangeWillFail() {
        let state = mutableIntStateOf(0)
        let snapshot = snapshot { state.intValue = 1 }
        defer { snapshot.dispose() }
        state.intValue = 2
        XCTAssertFalse(snapshot.apply().succeeded)
        XCTAssertEqual(2, state.value)
    }

    func testApplyingCollidingSnapshotsWillFail() throws {
        let state = mutableIntStateOf(0)
        let snapshot1 = snapshot { state.intValue = 1 }
        let snapshot2 = snapshot { state.intValue = 2 }
        defer { snapshot1.dispose(); snapshot2.dispose() }
        XCTAssertEqual(0, state.value)
        try snapshot1.apply().check()
        XCTAssertEqual(1, state.value)
        XCTAssertFalse(snapshot2.apply().succeeded)
        XCTAssertEqual(1, state.value)
    }

    func testStateReadsCanBeObserved() {
        let state = mutableIntStateOf(0)
        var readStates: [StateObject] = []
        let snapshot = takeSnapshot { readStates.append($0) }
        defer { snapshot.dispose() }
        let result = snapshot.enter { state.value }
        XCTAssertEqual(0, result)
        XCTAssertEqual(1, readStates.count)
        XCTAssertTrue(state === readStates[0])
    }

    func testStateWritesCanBeObserved() {
        let state = mutableIntStateOf(0)
        var writtenStates: [StateObject] = []
        let snapshot = takeMutableSnapshot(writeObserver: { writtenStates.append($0) })
        do {
            defer { snapshot.dispose() }
            snapshot.enter {
                XCTAssertEqual(0, writtenStates.count)
                state.intValue = 2
                XCTAssertEqual(1, writtenStates.count)
            }
        }
        XCTAssertEqual(1, writtenStates.count)
        XCTAssertTrue(state === writtenStates[0])
    }

    func testAppliesCanBeObserved() throws {
        let state = mutableIntStateOf(0)
        var observedSnapshot: Snapshot?
        let unregister = Snapshot.registerApplyObserver { changed, snapshot in
            XCTAssertTrue(changed.contains(ObjectIdentifier(state)))
            observedSnapshot = snapshot
        }
        let snapshot = takeMutableSnapshot()
        defer { snapshot.dispose(); unregister.dispose() }
        snapshot.enter { state.intValue = 2 }
        XCTAssertNil(observedSnapshot)
        try snapshot.apply().check()
        XCTAssertTrue(snapshot === observedSnapshot)
    }

    func testGlobalChangesCanBeObserved() {
        let state = mutableIntStateOf(0)
        Snapshot.notifyObjectsInitialized()
        var applyObserved = false
        let unregister = Snapshot.registerApplyObserver { changed, _ in
            XCTAssertTrue(changed.contains(ObjectIdentifier(state)))
            applyObserved = true
        }
        defer { unregister.dispose() }
        state.intValue = 2
        // Nothing should have been observed yet.
        XCTAssertFalse(applyObserved)
        // Advance the global snapshot to send apply notifications
        Snapshot.sendApplyNotifications()
        XCTAssertTrue(applyObserved)
    }

    func testApplyObserverNotificationIsPendingWhileSendingApplyNotifications() {
        let state = mutableIntStateOf(0)
        var notificationsPendingWhileObserving = false
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))     // another test's off-main apply may still wait for the main thread
        Snapshot.sendApplyNotifications()
        let unregister = Snapshot.registerApplyObserver { _, _ in
            notificationsPendingWhileObserving = Snapshot.isApplyObserverNotificationPending
        }
        defer { unregister.dispose() }
        // Normally not pending
        XCTAssertFalse(Snapshot.isApplyObserverNotificationPending)
        state.intValue = 1
        Snapshot.sendApplyNotifications()
        // Was pending while sending apply notifications
        XCTAssertTrue(notificationsPendingWhileObserving)
        // Not pending afterwards
        XCTAssertFalse(Snapshot.isApplyObserverNotificationPending)
    }

    func testANestedSnapshotCanBeTaken() {
        let state = mutableIntStateOf(0)
        let snapshot = takeSnapshot()
        defer { snapshot.dispose() }
        let nested = snapshot.takeNestedSnapshot()
        defer { nested.dispose() }
        state.intValue = 1
        XCTAssertEqual(0, nested.enter { state.value })
    }

    func testANestedMutableSnapshotCanBeTaken() {
        let state = mutableIntStateOf(0)
        let snapshot = takeMutableSnapshot()
        defer { snapshot.dispose() }
        snapshot.enter { state.intValue = 1 }
        let nested = snapshot.takeNestedMutableSnapshot()
        defer { nested.dispose() }
        nested.enter { state.intValue = 2 }
        XCTAssertEqual(0, state.value)
        XCTAssertEqual(1, snapshot.enter { state.value })
        XCTAssertEqual(2, nested.enter { state.value })
    }

    func testANestedSnapshotOfAMutableSnapshotCanBeTaken() {
        let state = mutableIntStateOf(0)
        let snapshot = takeMutableSnapshot()
        defer { snapshot.dispose() }
        snapshot.enter { state.intValue = 1 }
        let nested = snapshot.takeNestedSnapshot()
        defer { nested.dispose() }
        snapshot.enter { state.intValue = 2 }
        XCTAssertEqual(0, state.value)
        XCTAssertEqual(2, snapshot.enter { state.value })
        XCTAssertEqual(1, nested.enter { state.value })
    }

    func testANestedMutableSnapshotCanBeAppliedToItsParent() throws {
        let state = mutableIntStateOf(0)
        let snapshot = takeMutableSnapshot()
        do {
            defer { snapshot.dispose() }
            snapshot.enter { state.intValue = 1 }
            let nested = snapshot.takeNestedMutableSnapshot()
            do {
                defer { nested.dispose() }
                nested.enter { state.intValue = 2 }
                XCTAssertEqual(0, state.value)
                XCTAssertEqual(1, snapshot.enter { state.value })
                XCTAssertEqual(2, nested.enter { state.value })
                try nested.apply().check()
            }
            XCTAssertEqual(0, state.value)
            XCTAssertEqual(2, snapshot.enter { state.value })
            try snapshot.apply().check()
        }
        XCTAssertEqual(2, state.value)
    }

    func testAParentSnapshotCanAccessAStatObjectedCreateByANestedSnapshot() throws {
        let snapshot = takeMutableSnapshot()
        let state: MutableState<Int>
        do {
            defer { snapshot.dispose() }
            let nested = snapshot.takeNestedMutableSnapshot()
            do {
                defer { nested.dispose() }
                Snapshot.notifyObjectsInitialized()
                state = nested.enter { mutableIntStateOf(1) }
                XCTAssertEqual(1, nested.enter { state.value })
                try nested.apply().check()
            }
            XCTAssertEqual(1, snapshot.enter { state.value })
            try snapshot.apply().check()
        }
        XCTAssertEqual(1, state.value)
    }

    func testAtomicChangesNest() throws {
        let state = mutableIntStateOf(0)
        try atomic {
            state.intValue = 1
            try atomic {
                state.intValue = 2
                XCTAssertEqual(0, Snapshot.global { state.value })
            }
            XCTAssertEqual(2, state.value)
            XCTAssertEqual(0, Snapshot.global { state.value })
        }
        XCTAssertEqual(2, state.value)
    }

    func testSiblingNestedMutableSnapshotsAreIsolatedFromEachOther() {
        let state = mutableIntStateOf(0)
        let snapshot = takeMutableSnapshot()
        do {
            defer { snapshot.dispose() }
            snapshot.enter { state.intValue = 10 }
            let nested1 = snapshot.takeNestedMutableSnapshot()
            defer { nested1.dispose() }
            nested1.enter { state.intValue = 1 }
            let nested2 = snapshot.takeNestedMutableSnapshot()
            defer { nested2.dispose() }
            nested2.enter { state.intValue = 2 }
            XCTAssertEqual(0, state.value)
            XCTAssertEqual(10, snapshot.enter { state.value })
            XCTAssertEqual(1, nested1.enter { state.value })
            XCTAssertEqual(2, nested2.enter { state.value })
        }
        XCTAssertEqual(0, state.value)
    }

    func testReadingInANestedSnapshotNotifiesTheParent() {
        let state = mutableIntStateOf(0)
        var read = Set<ObjectIdentifier>()
        let snapshot = takeSnapshot { read.insert(ObjectIdentifier($0)) }
        do {
            defer { snapshot.dispose() }
            let nested = snapshot.takeNestedSnapshot()
            defer { nested.dispose() }
            XCTAssertEqual(0, nested.enter { state.value })
        }
        XCTAssertTrue(read.contains(ObjectIdentifier(state)))
    }

    func testReadingInANestedSnapshotNotifiesNestedAndItsParent() {
        let state = mutableIntStateOf(0)
        var parentRead = Set<ObjectIdentifier>(), nestedRead = Set<ObjectIdentifier>()
        let snapshot = takeSnapshot { parentRead.insert(ObjectIdentifier($0)) }
        do {
            defer { snapshot.dispose() }
            let nested = snapshot.takeNestedSnapshot(readObserver: { nestedRead.insert(ObjectIdentifier($0)) })
            defer { nested.dispose() }
            XCTAssertEqual(0, nested.enter { state.value })
        }
        XCTAssertTrue(parentRead.contains(ObjectIdentifier(state)))
        XCTAssertTrue(nestedRead.contains(ObjectIdentifier(state)))
    }

    func testWritingToANestedSnapshotNotifiesTheParent() {
        let state = mutableIntStateOf(0)
        var written = Set<ObjectIdentifier>()
        let snapshot = takeMutableSnapshot(writeObserver: { written.insert(ObjectIdentifier($0)) })
        do {
            defer { snapshot.dispose() }
            let nested = snapshot.takeNestedMutableSnapshot()
            defer { nested.dispose() }
            nested.enter { state.intValue = 2 }
        }
        XCTAssertTrue(written.contains(ObjectIdentifier(state)))
    }

    func testWritingToANestedSnapshotNotifiesNestedAndItsParent() {
        let state = mutableIntStateOf(0)
        var parentWritten = Set<ObjectIdentifier>(), nestedWritten = Set<ObjectIdentifier>()
        let snapshot = takeMutableSnapshot(writeObserver: { parentWritten.insert(ObjectIdentifier($0)) })
        do {
            defer { snapshot.dispose() }
            let nested = snapshot.takeNestedMutableSnapshot(writeObserver: { nestedWritten.insert(ObjectIdentifier($0)) })
            defer { nested.dispose() }
            nested.enter { state.intValue = 2 }
        }
        XCTAssertTrue(parentWritten.contains(ObjectIdentifier(state)))
        XCTAssertTrue(nestedWritten.contains(ObjectIdentifier(state)))
    }

    func testCreatingAStateInANestedSnapshotAndMutatingInParentApplies() {
        var states: [MutableState<Int>] = []
        let snapshot = takeMutableSnapshot()
        do {
            defer { snapshot.dispose() }
            let nested = snapshot.takeNestedMutableSnapshot()
            do {
                defer { nested.dispose() }
                nested.enter { states.append(mutableIntStateOf(0)) }
                nested.apply()
            }
            snapshot.enter { for state in states { state.intValue += 1 } }
            snapshot.apply()
        }
        for state in states { XCTAssertEqual(1, state.value) }
    }

    func testSnapshotsChangesCanMerge() throws {
        let state = mutableIntStateOf(0)
        let snapshot1 = takeMutableSnapshot()
        let snapshot2 = takeMutableSnapshot()
        defer { snapshot1.dispose(); snapshot2.dispose() }
        // Change the state to the same value in both snapshots
        snapshot1.enter { state.intValue = 1 }
        snapshot2.enter { state.intValue = 1 }
        // Still 0 until one of the snapshots is applied
        XCTAssertEqual(0, state.value)
        // Apply snapshot 1 should change the value to 1
        try snapshot1.apply().check()
        XCTAssertEqual(1, state.value)
        // Applying snapshot 2 should succeed because it changed the value to the same value.
        try snapshot2.apply().check()
        XCTAssertEqual(1, state.value)
    }

    func testMergedSnapshotsDoNotRepeatChangeNotifications() throws {
        let state = mutableIntStateOf(0)
        let snapshot1 = takeMutableSnapshot()
        let snapshot2 = takeMutableSnapshot()
        defer { snapshot1.dispose(); snapshot2.dispose() }
        let changes = try changesOf(state) {
            snapshot1.enter { state.intValue = 1 }
            snapshot2.enter { state.intValue = 1 }
            try snapshot1.apply().check()
            try snapshot2.apply().check()
        }
        XCTAssertEqual(1, changes)
    }

    func testStatesWithStructuralEqualityPolicyMerge() throws {
        struct Value: Equatable { let v1: Int, v2: Int }
        let state = mutableStateOf(Value(v1: 1, v2: 2), policy: structuralEqualityPolicy())
        let snapshot1 = takeMutableSnapshot()
        let snapshot2 = takeMutableSnapshot()
        defer { snapshot1.dispose(); snapshot2.dispose() }
        snapshot1.enter { state.value = Value(v1: 3, v2: 4) }
        snapshot2.enter { state.value = Value(v1: 3, v2: 4) }
        try snapshot1.apply().check()
        try snapshot2.apply().check()
    }

    private final class Boxed { let i: Int; init(_ i: Int) { self.i = i } }

    func testStateUsingNeverEqualPolicyCannotBeMerged() {
        let value = Boxed(0), value2 = Boxed(1)
        XCTAssertThrowsError(try {
            let state = mutableStateOf(value, policy: neverEqualPolicy())
            let snapshot1 = takeMutableSnapshot()
            let snapshot2 = takeMutableSnapshot()
            defer { snapshot1.dispose(); snapshot2.dispose() }
            snapshot1.enter { state.value = value2 }
            snapshot2.enter { state.value = value2 }
            try snapshot1.apply().check()
            try snapshot2.apply().check()
        }()) { XCTAssertTrue($0 is SnapshotApplyConflictError) }
    }

    func testChangingAnEqualityPolicyStateToItsCurrentValueIsNotConsideredAChange() {
        let value = Boxed(0)
        let state = mutableStateOf(value, policy: referentialEqualityPolicy())
        let changes = changesOf(state) { state.value = value }
        XCTAssertEqual(0, changes)
    }

    func testChangingANeverEqualPolicyStateToItsCurrentValueIsConsideredAChange() {
        let value = Boxed(0)
        let state = mutableStateOf(value, policy: neverEqualPolicy())
        let changes = changesOf(state) { state.value = value }
        XCTAssertEqual(1, changes)
    }

    func testToStringOfMutableStateDoesNotTriggerReadObserver() {
        let state = mutableIntStateOf(0)
        let normalReads = readsOf { _ = state.value }
        XCTAssertEqual(1, normalReads)
        let toStringReads = readsOf { _ = state.description }
        XCTAssertEqual(0, toStringReads)
    }

    func testToStringOfDerivedStateDoesNotTriggerReadObservers() {
        let state = mutableIntStateOf(0)
        let derived = derivedStateOf { state.value + 1 }
        let toStringReads = readsOf { _ = derived.description }
        XCTAssertEqual(0, toStringReads)
    }

    func testToStringValueOfMutableState() {
        let state = mutableStateOf(10)
        let hash = ObjectIdentifier(state).hashValue
        XCTAssertEqual("MutableState(value=10)@\(hash)", state.description)
        state.value = 20
        XCTAssertEqual("MutableState(value=20)@\(hash)", state.description)
    }

    func testToStringValueOfDerivedState() {
        let state = mutableIntStateOf(10)
        let derivedState = derivedStateOf { state.value + 10 }
        let hash = ObjectIdentifier(derivedState).hashValue
        XCTAssertEqual("DerivedState(value=<Not calculated>)@\(hash)", derivedState.description)
        XCTAssertEqual(20, derivedState.value)
        XCTAssertEqual("DerivedState(value=20)@\(hash)", derivedState.description)
        state.intValue = 20
        XCTAssertEqual("DerivedState(value=<Not calculated>)@\(hash)", derivedState.description)
        XCTAssertEqual(30, derivedState.value)
        XCTAssertEqual("DerivedState(value=30)@\(hash)", derivedState.description)
    }

    // Regression test for b/181162478
    func testNestedSnapshotsAreIsolated() throws {
        let state1 = mutableIntStateOf(0)
        let state2 = mutableIntStateOf(0)
        let parent = takeMutableSnapshot()
        parent.enter { state1.intValue = 1 }
        try Snapshot.withMutableSnapshot { state2.intValue = 2 }
        let snapshot = parent.takeNestedSnapshot()
        try parent.apply().check()
        parent.dispose()
        snapshot.enter {
            XCTAssertEqual(1, state1.value)
            XCTAssertEqual(0, state2.value)
        }
        snapshot.dispose()
    }

    // Regression test for b/181159260
    func testReadOnlySnapshotValidAfterParentDisposed() throws {
        let state = mutableIntStateOf(0)
        let parent = takeMutableSnapshot()
        parent.enter { state.intValue = 1 }
        let child = parent.takeNestedSnapshot()
        try parent.apply().check()
        parent.dispose()
        child.enter { XCTAssertEqual(1, state.value) }
        var reads: [StateObject] = []
        let nestedChild = child.takeNestedSnapshot(readObserver: { reads.append($0) })
        nestedChild.enter { XCTAssertEqual(1, state.value) }
        child.dispose()
        nestedChild.dispose()
    }

    // Regression test for b/193006595
    func testTransparentSnapshotAdvancesCorrectly() throws {
        let state = try Snapshot.observe(readObserver: { _ in }) {
            Snapshot.notifyObjectsInitialized()
            let state = try atomic { mutableIntStateOf(0) }
            XCTAssertEqual(0, state.value)
            return state
        }
        XCTAssertEqual(0, state.value)
    }

    // Regression test for b/200575924
    func testNestedMutableSnapshotCanNotSeeOtherSnapshotChange() throws {
        let state = mutableIntStateOf(0)
        let snapshot1 = takeMutableSnapshot()
        let snapshot2 = takeMutableSnapshot()
        defer { snapshot1.dispose(); snapshot2.dispose() }
        snapshot2.enter { state.intValue = 1 }
        try snapshot1.enter { try Snapshot.withMutableSnapshot { XCTAssertEqual(0, state.value) } }
    }

    // Regression test for b/200575924
    func testNestedSnapshotCanNotSeeOtherSnapshotChange() {
        let state = mutableIntStateOf(0)
        let snapshot1 = takeMutableSnapshot()
        let snapshot2 = takeMutableSnapshot()
        defer { snapshot1.dispose(); snapshot2.dispose() }
        snapshot2.enter { state.intValue = 1 }
        snapshot1.enter {
            let nestedSnapshot = takeSnapshot()
            defer { nestedSnapshot.dispose() }
            nestedSnapshot.enter { XCTAssertEqual(0, state.value) }
        }
    }

    func testCanTakeNestedSnapshotsFromApplyObserver() throws {
        var takenSnapshot: Snapshot?
        Snapshot.sendApplyNotifications()
        let observer = Snapshot.registerApplyObserver { _, snapshot in
            if takenSnapshot != nil { XCTFail("already took a nested snapshot"); return }
            takenSnapshot = snapshot.takeNestedSnapshot()
        }
        defer { observer.dispose(); takenSnapshot?.dispose() }
        let state = mutableStateOf("initial")
        try Snapshot.withMutableSnapshot { state.value = "before observer snapshot" }
        state.value = "after observer snapshot"
        let observerSnapshot = try XCTUnwrap(takenSnapshot, "snapshot was not taken by observer")
        observerSnapshot.enter { XCTAssertEqual("before observer snapshot", state.value) }
    }

    func testCanTakeNestedMutableSnapshotsFromApplyObserver() throws {
        var takenSnapshot: MutableSnapshot?
        Snapshot.sendApplyNotifications()
        let observer = Snapshot.registerApplyObserver { _, snapshot in
            if takenSnapshot != nil { XCTFail("already took a nested snapshot"); return }
            guard let mutable = snapshot as? MutableSnapshot else { XCTFail("Applied snapshot was not mutable"); return }
            takenSnapshot = mutable.takeNestedMutableSnapshot()
        }
        defer { observer.dispose(); takenSnapshot?.dispose() }
        let state = mutableStateOf("initial")
        try Snapshot.withMutableSnapshot { state.value = "before observer snapshot" }
        state.value = "after observer snapshot"
        let observerSnapshot = try XCTUnwrap(takenSnapshot, "snapshot was not taken by observer")
        observerSnapshot.enter {
            XCTAssertEqual("before observer snapshot", state.value)
            state.value = "change made by observer snapshot"
        }
        XCTAssertFalse(observerSnapshot.apply().succeeded, "applying observer snapshot with conflicting change")
    }

    func testTestRecordsAreReusedCorrectly() throws {
        let value = mutableIntStateOf(0)
        try Snapshot.withMutableSnapshot { value.intValue += 1 }
        let mutable1 = takeMutableSnapshot()
        let readable1 = takeSnapshot()
        mutable1.enter { value.intValue += 1 }
        try mutable1.apply().check()
        try Snapshot.withMutableSnapshot { value.intValue += 1 }
        let v = readable1.enter { value.value }
        XCTAssertEqual(v, 1)
        readable1.dispose()
        mutable1.dispose()
    }

    func testTestUnsafeSnapshotEnterAndLeave() {
        let snapshot = takeSnapshot()
        defer { snapshot.dispose() }
        do {
            let oldSnapshot = snapshot.unsafeEnter()
            defer { snapshot.unsafeLeave(oldSnapshot) }
            XCTAssertTrue(snapshot === Snapshot.current, "expected taken snapshot to be current")
        }
        XCTAssertFalse(snapshot === Snapshot.current, "expected taken snapshot not to be current")
    }

    func testTestTransparentSnapshotMergedWithNestedReadObserver() {
        var outerChanges = 0, innerChanges = 0
        let state = mutableIntStateOf(0)
        Snapshot.observe(readObserver: { _ in outerChanges += 1 }) {
            let innerSnapshot = Snapshot.current.takeNestedSnapshot(readObserver: { _ in innerChanges += 1 })
            defer { innerSnapshot.dispose() }
            innerSnapshot.enter { _ = state.value }
        }
        XCTAssertEqual(1, outerChanges)
        XCTAssertEqual(1, innerChanges)
    }

    func testTestSimpleReclaimingState() throws {
        let state = mutableIntStateOf(0)
        XCTAssertEqual(1, usedRecords(state))
        try Snapshot.withMutableSnapshot {
            state.intValue = 1
            XCTAssertEqual(2, usedRecords(state))
        }
        XCTAssertEqual(1, usedRecords(state))
    }

    func testTestDeferredReclaimingState_Merged() {
        let state = mutableIntStateOf(0)
        XCTAssertEqual(1, usedRecords(state))
        let snapshot1 = takeMutableSnapshot()
        let snapshot2 = takeMutableSnapshot()
        let snapshot3 = takeMutableSnapshot()
        snapshot1.enter { state.intValue = 1 }
        snapshot2.enter { state.intValue = 1 }
        snapshot3.enter { state.intValue = 1 }
        snapshot1.apply()
        snapshot2.apply()
        snapshot3.apply()
        XCTAssertEqual(1, usedRecords(state))
        snapshot1.dispose(); snapshot2.dispose(); snapshot3.dispose()
    }

    func testTestDeferredReclaimingState_MultipleObjects() {
        let state1 = mutableIntStateOf(0)
        let state2 = mutableIntStateOf(0)
        let state3 = mutableIntStateOf(0)
        let readonlySnapshot = takeSnapshot()
        let snapshot1 = takeMutableSnapshot()
        let snapshot2 = takeMutableSnapshot()
        let snapshot3 = takeMutableSnapshot()
        snapshot1.enter { state1.intValue = 1 }
        snapshot2.enter { state2.intValue = 2 }
        snapshot3.enter { state3.intValue = 3 }
        snapshot1.apply()
        snapshot2.apply()
        readonlySnapshot.enter {
            XCTAssertEqual(0, state1.value)
            XCTAssertEqual(0, state2.value)
            XCTAssertEqual(0, state3.value)
        }
        readonlySnapshot.dispose()
        snapshot3.apply()
        XCTAssertEqual(1, usedRecords(state1))
        XCTAssertEqual(1, usedRecords(state2))
        XCTAssertEqual(1, usedRecords(state3))
        snapshot1.dispose(); snapshot2.dispose(); snapshot3.dispose()
    }

    func testTestWriteCount() {
        let state = mutableIntStateOf(0)
        var writtenStates: [StateObject] = []
        let snapshot = takeMutableSnapshot(writeObserver: { writtenStates.append($0) })
        do {
            defer { snapshot.dispose() }
            snapshot.enter {
                XCTAssertEqual(0, writtenStates.count)
                XCTAssertEqual(0, snapshot.writeCount)
                state.intValue = 2
                XCTAssertEqual(1, writtenStates.count)
                XCTAssertEqual(1, snapshot.writeCount)
            }
        }
        XCTAssertEqual(1, writtenStates.count)
        XCTAssertTrue(state === writtenStates[0])
        XCTAssertEqual(0, (Snapshot.current as? MutableSnapshot)?.writeCount)
    }

    func testTestSnapshotStateIsBornAccessible() throws {
        func test<T, V: Equatable>(_ create: () -> T, _ read: (T) -> V, _ update: (T) -> V) throws {
            let snapshot = takeMutableSnapshot()
            defer { snapshot.dispose() }
            _ = try observeChanges(snapshot) {
                let (state, initial) = snapshot.enter {
                    let state = create()
                    return (state, read(state))
                }
                XCTAssertEqual(initial, read(state))
                let newValue = snapshot.enter { update(state) }
                XCTAssertNotEqual(initial, newValue)
                XCTAssertEqual(initial, read(state))
                try snapshot.apply().check()
                XCTAssertEqual(newValue, read(state))
            }
        }
        try test({ mutableStateOf("A") }, { $0.value }, { $0.value = "B"; return "B" })
        try test({ mutableIntStateOf(1) }, { $0.value }, { $0.intValue = 2; return 2 })
        try test({ mutableLongStateOf(1) }, { $0.value }, { $0.longValue = 2; return 2 })
        try test({ mutableFloatStateOf(1) }, { $0.value }, { $0.floatValue = 2; return 2 })
        try test({ mutableDoubleStateOf(1) }, { $0.value }, { $0.doubleValue = 2; return 2 })
        try test({ SnapshotStateList<Int>([]) }, { $0.isEmpty }, { $0.append(1); return $0.isEmpty })
        try test({ SnapshotStateMap<Int, Int>([:]) }, { $0.isEmpty }, { $0[23] = 42; return $0.isEmpty })
    }

    func testReadObserverIsMergedOnNestedReadonlySnapshot() {
        var result: [Int] = []
        let state = mutableStateOf("")
        let snapshot = takeSnapshot { _ in result.append(1) }
        do {
            defer { snapshot.dispose() }
            snapshot.enter {
                Snapshot.observe(readObserver: { _ in result.append(2) }) {
                    Snapshot.observe(readObserver: { _ in result.append(3) }) { _ = state.value }
                }
            }
        }
        XCTAssertEqual([3, 2, 1], result)
    }

    func testThrowInWithMutableSnapshot() {
        XCTAssertThrowsError(try Snapshot.withMutableSnapshot { throw TestError(message: "Test error") })
    }

    func testThrowInApplyWithMutableSnapshot() {
        let state = mutableIntStateOf(0)
        XCTAssertThrowsError(try Snapshot.withMutableSnapshot {
            Snapshot.global { state.intValue = 1 }
            state.intValue = 2
        }) { XCTAssertTrue($0 is SnapshotApplyConflictError) }
    }

    func testReadOnly_returnsResultOfBlock() {
        let result = Snapshot.readOnly { 42 }
        XCTAssertEqual(42, result)
        let snapshot = takeMutableSnapshot()
        defer { snapshot.dispose() }
        let resultMutable = snapshot.enter { Snapshot.readOnly { "hello" } }
        XCTAssertEqual("hello", resultMutable)
    }

    func testReadOnly_exceptionInBlockReleasesReadOnly() {
        let state = mutableStateOf(0)
        XCTAssertThrowsError(try Snapshot.readOnly { throw TestError(message: "custom") })
        state.value = 1
        XCTAssertEqual(1, state.value)
    }

    // b/442791065 -- test adapted from the report.
    func testTestMergePolicy() {
        var mergeCalled = false
        var lastSeenPrevious = -1, lastSeenCurrent = -1, lastSeenApplied = -1
        let myPolicy = SnapshotMutationPolicy<Int>(equivalent: { $0 == $1 }, merge: { previous, current, applied in
            mergeCalled = true
            lastSeenPrevious = previous
            lastSeenCurrent = current
            lastSeenApplied = applied
            return applied
        })
        let initialValue = 0
        let state = mutableStateOf(initialValue, policy: myPolicy)
        let snapshots = (0..<4).map { _ in takeMutableSnapshot() }
        defer { snapshots.forEach { $0.dispose() } }
        for (i, s) in snapshots.enumerated() { s.enter { state.value = (i + 1) * 10 } }

        func testApply(_ expectedPrevious: Int, _ expectedCurrent: Int, _ expectedApplied: Int, _ snapshot: MutableSnapshot) {
            mergeCalled = false
            lastSeenPrevious = -1
            lastSeenCurrent = -1
            lastSeenApplied = -1
            snapshot.apply()
            XCTAssertTrue(mergeCalled)
            XCTAssertEqual(expectedPrevious, lastSeenPrevious)
            XCTAssertEqual(expectedCurrent, lastSeenCurrent)
            XCTAssertEqual(expectedApplied, lastSeenApplied)
            XCTAssertEqual(expectedApplied, state.value)
        }

        snapshots[0].apply()
        XCTAssertFalse(mergeCalled)
        testApply(initialValue, 10, 20, snapshots[1])
        testApply(initialValue, 20, 30, snapshots[2])
        testApply(initialValue, 30, 40, snapshots[3])
    }

    func testStateWrittenToBeforeSnapshotApplied() throws {
        var state: MutableState<Int>?
        let snapshot1 = takeMutableSnapshot()
        snapshot1.enter { state = mutableIntStateOf(0) }
        let snapshot2 = takeMutableSnapshot()
        var stateObserved = false
        let handle = Snapshot.registerApplyObserver { changed, _ in
            if changed.contains(ObjectIdentifier(state!)) { stateObserved = true }
        }
        defer { snapshot1.dispose(); snapshot2.dispose(); handle.dispose() }
        snapshot2.enter { state?.value = 1 }
        try snapshot1.apply().check()
        try snapshot2.apply().check()
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(1, state?.value)
        XCTAssertTrue(stateObserved, "Apply observer should have been triggered")
    }

    private func usedRecords(_ state: RecordStateObject) -> Int {
        var used = 0
        var current: StateRecord? = state.firstRecord
        while let record = current {
            if record.snapshotId > 0 { used += 1 }
            current = record.next
        }
        return used
    }
}

// Left out, as Swift or this runtime cannot have them:
// - testTakeSnapshotNested, cannotTakeSnapshotOfClosedSnapshotAfterApplyReturns, cannotApplyASnapshotTwice, cannotApplyAfterADispose,
//   testUnsafeSnapshotLeaveThrowsIfNotCurrent and the nine readOnly_*_prohibitsWrites*/insideReadOnlySnapshot/nestedReadOnlyBlocks
//   tests: they expect an IllegalStateException from a state's setter or from a misused snapshot. A Swift property setter cannot
//   throw; these are preconditions that stop the process.
// - earlyReturnWithMutableSnapshot, earlyReturnGlobal: Swift has no return that leaves a closure and the function around it.
// - testNestedWithinTransparentSnapshotDisposedCorrectly, testNestedWithinTransparentMutableSnapshotDisposedCorrectly,
//   testTransparentMutableSnapshotMergedWithNestedReadObserver, testTransparentSnapshotWriteCount,
//   testWithoutReadObservationReusesTransparentSnapshot, testNestedWithoutReadObservationReusedInPlace,
//   testObserveReusesTransparentSnapshot, testTransparentSnapshotReusedAcrossDifferentParentSnapshots,
//   testTransparentSnapshotDisposalCleansUpObservers, readOnly_clearsParentSnapshotOnRelease: they test the objects Google makes
//   for observing (TransparentObserverSnapshot, obtainTransparentReadOnlySnapshot). Here observers are a stack of the thread's,
//   without snapshot objects.
