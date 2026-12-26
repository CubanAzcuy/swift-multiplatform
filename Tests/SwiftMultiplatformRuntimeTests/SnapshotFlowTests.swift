/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's SnapshotFlowTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

/// Where Kotlin launches on runTest's dispatcher and yields, a task on the main actor is left to run; where it launches unconfined, the
/// same, since a Swift flow is collected by a task.
@MainActor
final class SnapshotFlowTests: XCTestCase {
    private func yieldAll() async {
        for _ in 0..<5 { try? await Task.sleep(nanoseconds: 2_000_000) }
    }

    private func collect<T>(_ flow: SnapshotFlow<T>, _ each: @escaping (T) -> Void) -> Task<Void, Never> {
        Task { @MainActor in for await v in flow { each(v) } }
    }

    private func change(_ block: () -> Void) { XCTAssertNoThrow(try Snapshot.withMutableSnapshot(block)) }

    func testObserveBasicChanges() async {
        let state = mutableStateOf(1)
        var result = 0
        let collector = collect(snapshotFlow { state.value * 2 }) { result = $0 }
        await yieldAll()
        XCTAssertEqual(2, result, "value after initial run")
        change { state.value = 5 }
        await yieldAll()
        XCTAssertEqual(10, result, "value after snapshot update")
        collector.cancel()
    }

    func testCoalesceChanges() async {
        let state = mutableStateOf(1)
        var runCount = 0
        let collector = collect(snapshotFlow { state.value }) { _ in runCount += 1 }
        XCTAssertEqual(0, runCount, "initial value - snapshot collector hasn't run yet")
        await yieldAll()
        XCTAssertEqual(1, runCount, "snapshot collector initial run")
        change { state.value += 1 }
        await yieldAll()
        XCTAssertEqual(2, runCount, "made one change")
        change { state.value += 1 }
        change { state.value += 1 }
        await yieldAll()
        XCTAssertEqual(3, runCount, "coalesced two changes")
        collector.cancel()
    }

    func testIgnoreUnrelatedChanges() async {
        let state = mutableStateOf(1), unrelatedState = mutableStateOf(1)
        var runCount = 0
        // The block's runs: an equal result is never emitted, so emissions would not show it running again.
        let collector = collect(snapshotFlow { () -> Int in runCount += 1; return state.value }) { _ in }
        await yieldAll()
        XCTAssertEqual(1, runCount, "initial run")
        change { unrelatedState.value += 1 }
        await yieldAll()
        XCTAssertEqual(1, runCount, "after changing unrelated state")
        collector.cancel()
    }

    func testACancelledFlowNoLongerRuns() async {
        let state = mutableStateOf(1)
        var runs = 0
        let collector = collect(snapshotFlow { () -> Int in runs += 1; return state.value }) { _ in }
        await yieldAll()
        collector.cancel()
        await yieldAll()
        change { state.value = 2 }
        await yieldAll()
        XCTAssertEqual(1, runs)
    }

    func testNestedDerivedStateWorks() async {
        let truth = mutableStateOf(true)
        let derived1 = derivedStateOf { truth.value }
        let derived2 = derivedStateOf { derived1.value }
        var results: [Int] = []
        let collector1 = collect(snapshotFlow { derived2.value }) { _ in results.append(1) }
        await yieldAll()
        let collector2 = collect(snapshotFlow { derived2.value }) { _ in results.append(2) }
        await yieldAll()
        truth.value = false
        Snapshot.sendApplyNotifications()
        await yieldAll()
        // Google's collectors share a thread, so theirs also come in this order the second time; ours wait on the pool's threads.
        XCTAssertEqual([1, 2], Array(results.prefix(2)))
        XCTAssertEqual([1, 2], results.dropFirst(2).sorted())
        collector1.cancel()
        collector2.cancel()
    }

    func testSharingOneSnapshotFlowManager_watchingSameStateObject() async {
        let state = mutableStateOf(false)
        let manager = SnapshotFlowManager()
        var result1: [Bool] = [], result2: [Bool] = []
        let collector1 = collect(snapshotFlow(manager) { state.value }) { result1.append($0) }
        let collector2 = collect(snapshotFlow(manager) { state.value }) { result2.append($0) }
        await yieldAll()
        state.value = true
        Snapshot.sendApplyNotifications()
        await yieldAll()
        XCTAssertEqual([false, true], result1)
        XCTAssertEqual([false, true], result2)
        collector1.cancel()
        collector2.cancel()
    }

    func testSharingOneSnapshotFlowManager_watchingDifferentStateObjects() async {
        let state1 = mutableIntStateOf(0), state2 = mutableIntStateOf(0)
        let manager = SnapshotFlowManager()
        var result1: [Int] = [], seen2 = 0
        let collector1 = collect(snapshotFlow(manager) { state1.intValue }) { result1.append($0) }
        let collector2 = collect(snapshotFlow(manager) { state2.intValue }) { seen2 = $0 }
        await yieldAll()
        state1.intValue += 1
        Snapshot.sendApplyNotifications()
        await yieldAll()
        state2.intValue += 1
        Snapshot.sendApplyNotifications()
        await yieldAll()
        state1.intValue += 1
        state2.intValue += 1
        Snapshot.sendApplyNotifications()
        await yieldAll()
        XCTAssertEqual(2, seen2)
        XCTAssertEqual([0, 1, 2], result1)
        collector1.cancel()
        collector2.cancel()
    }

    /// Google's regression test b/508270881: a collector writes and notifies from inside the manager's own delivery.
    func testSnapshotFlowManagerApplyObserverCorruption() async {
        let state = mutableIntStateOf(0)
        let manager = SnapshotFlowManager()
        var last = 0
        let collector1 = collect(snapshotFlow(manager) { state.intValue }) { _ in }
        let collector2 = collect(snapshotFlow(manager) { state.intValue }) { it in
            last = it
            if it == 1 {
                state.intValue = 2
                Snapshot.sendApplyNotifications()
            }
        }
        await yieldAll()
        state.intValue = 1
        Snapshot.sendApplyNotifications()
        await yieldAll()
        XCTAssertEqual(2, last)
        collector1.cancel()
        collector2.cancel()
    }

    func testCancelSoleManagedSnapshotFlowThenReuseManager() async {
        let state = mutableStateOf(false)
        let manager = SnapshotFlowManager()
        var results: [Bool] = []
        let collector1 = collect(snapshotFlow(manager) { state.value }) { results.append($0) }
        await yieldAll()
        state.value = true
        Snapshot.sendApplyNotifications()
        await yieldAll()
        collector1.cancel()
        let collector2 = collect(snapshotFlow(manager) { state.value }) { results.append($0) }
        let collector3 = collect(snapshotFlow(manager) { state.value }) { results.append($0) }
        await yieldAll()
        state.value = false
        Snapshot.sendApplyNotifications()
        await yieldAll()
        XCTAssertEqual([false, true, true, true, false, false], results)
        collector2.cancel()
        collector3.cancel()
    }

    func testTwoSnapshotFlowsWithDistinctManagers() async {
        let state = mutableStateOf(false)
        var result1: [Bool] = [], result2: [Bool] = []
        let collector1 = collect(snapshotFlow { state.value }) { result1.append($0) }
        let collector2 = collect(snapshotFlow { state.value }) { result2.append($0) }
        await yieldAll()
        state.value = true
        Snapshot.sendApplyNotifications()
        await yieldAll()
        XCTAssertEqual([false, true], result1)
        XCTAssertEqual([false, true], result2)
        collector1.cancel()
        collector2.cancel()
    }
}

// Left out: none.
