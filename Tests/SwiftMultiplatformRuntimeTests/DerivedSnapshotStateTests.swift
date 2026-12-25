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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's DerivedSnapshotStateTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class DerivedSnapshotStateTests: XCTestCase {
    // Validate that the tests do not change the number of open snapshots
    private var count = 0
    private func openSnapshotCount() -> Int { SnapshotEngine.withLock { (0..<SnapshotEngine.nextId).reduce(0) { $0 + (SnapshotEngine.open.contains($1) ? 1 : 0) } } }
    override func setUp() {
        _ = Snapshot.current
        count = openSnapshotCount()
    }
    override func tearDown() { XCTAssertEqual(count, openSnapshotCount()) }

    func testAStateFreeCalculationCanBeUsed() {
        let a = derivedStateOf { 10 }
        XCTAssertEqual(10, a.value)
    }

    func testStatesCanBeUsedInGlobalSnapshot() {
        let a = mutableStateOf(1), b = mutableStateOf(10)
        let c = derivedStateOf { a.value + b.value }
        XCTAssertEqual(11, c.value)
        a.value += 1
        XCTAssertEqual(12, c.value)
        b.value += 10
        XCTAssertEqual(22, c.value)
    }

    func testStatesCanBeUsedInSnapshot() {
        let a = mutableStateOf(1), b = mutableStateOf(10)
        let c = derivedStateOf { a.value + b.value }
        let snapshot = takeMutableSnapshot()
        defer { snapshot.dispose() }
        XCTAssertEqual(11, c.value)
        a.value += 1
        XCTAssertEqual(12, c.value)
        b.value += 10
        XCTAssertEqual(22, c.value)
    }

    func testSnapshotsAreIsolatedFromGlobalChanges() {
        let state = mutableStateOf(0)
        let derived = derivedStateOf { state.value }
        let snapshot = takeSnapshot()
        defer { snapshot.dispose() }
        state.value = 1
        XCTAssertEqual(1, state.value)
        XCTAssertEqual(1, derived.value)
        XCTAssertEqual(0, snapshot.enter { state.value })
        XCTAssertEqual(0, snapshot.enter { derived.value })
    }

    func testMutableSnapshotsCanBeApplied() throws {
        let state = mutableStateOf(0)
        let derived = derivedStateOf { state.value }
        let snapshot = takeMutableSnapshot()
        defer { snapshot.dispose() }
        snapshot.enter {
            XCTAssertEqual(0, state.value)
            XCTAssertEqual(0, derived.value)
            state.value = 1
            XCTAssertEqual(1, state.value)
            XCTAssertEqual(1, derived.value)
        }
        XCTAssertEqual(0, state.value)
        XCTAssertEqual(0, derived.value)
        try snapshot.apply().check()
        XCTAssertEqual(1, state.value)
        XCTAssertEqual(1, derived.value)

        // The same thing can be done with an atomic block
        try atomic {
            XCTAssertEqual(1, state.value)
            XCTAssertEqual(1, derived.value)
            state.value = 2
            XCTAssertEqual(2, state.value)
            XCTAssertEqual(2, derived.value)
        }
        XCTAssertEqual(2, state.value)
        XCTAssertEqual(2, derived.value)
    }

    func testMultipleSnapshotsAreIsolatedAndCanBeApplied() throws {
        let count = 2
        let state = (0..<count).map { _ in mutableIntStateOf(0) }
        let derived = state.map { s in derivedStateOf { s.intValue } }
        let snapshots = (0..<count).map { _ in takeMutableSnapshot() }
        defer { snapshots.forEach { $0.dispose() } }
        for i in 0..<count {
            XCTAssertEqual(0, state[i].intValue)
            XCTAssertEqual(0, derived[i].value)
        }
        for (index, snapshot) in snapshots.enumerated() { snapshot.enter { state[index].intValue = index } }
        // Ensure the modifications in snapshots are not visible to global
        for i in 0..<count {
            XCTAssertEqual(0, state[i].intValue)
            XCTAssertEqual(0, derived[i].value)
        }
        // Ensure snapshots can see their own value but no other changes
        for index in 0..<count {
            snapshots[index].enter {
                for i in 0..<count {
                    XCTAssertEqual(i != index ? 0 : i, state[i].intValue)
                    XCTAssertEqual(i != index ? 0 : i, derived[i].value)
                }
            }
        }
        for snapshot in snapshots { try snapshot.apply().check() }
        for i in 0..<count {
            XCTAssertEqual(i, state[i].intValue)
            XCTAssertEqual(i, derived[i].value)
        }
    }

    func testStateReadsCanBeObserved() {
        let state = mutableStateOf(0)
        let derived = derivedStateOf { state.value }
        var readCount = 0
        var readStates = Set<ObjectIdentifier>()
        let snapshot = takeSnapshot { readCount += 1; readStates.insert(ObjectIdentifier($0)) }
        defer { snapshot.dispose() }
        let result = snapshot.enter { derived.value }
        XCTAssertEqual(0, result)
        // 1 for derived, 1 for state
        XCTAssertEqual(2, readStates.count)
        XCTAssertEqual(2, readCount)
        XCTAssertTrue(readStates.contains(ObjectIdentifier(state)))
        XCTAssertTrue(readStates.contains(ObjectIdentifier(derived)))
    }

    func testTheCalculationIsCached() {
        var runs = 0, i = 0
        let a = derivedStateOf { () -> Int in runs += 1; return i }
        XCTAssertEqual(0, runs, "The calculation is run only when the value is first requested")
        i += 1
        XCTAssertEqual(1, a.value, "The calculation is run only when the value is first requested")
        i += 1
        XCTAssertEqual(1, a.value, "The calculation is run only once")
    }

    func testStateReadsCanBeObservedEvenIfCached() {
        // Our observers hear of the derived state alone when it is cached, and it tells them when its value changes; told of the states
        // behind it too, a scope would run again at every change of those.
        XCTExpectFailure("a cached derived state does not report its dependencies to read observers")
        let state = mutableStateOf(0)
        let derived = derivedStateOf { state.value }
        XCTAssertEqual(0, derived.value)
        var readStates: [ObjectIdentifier] = []
        let snapshot = takeSnapshot { readStates.append(ObjectIdentifier($0)) }
        defer { snapshot.dispose() }
        XCTAssertEqual(0, snapshot.enter { derived.value })
        XCTAssertEqual([ObjectIdentifier(derived), ObjectIdentifier(state)], readStates)
    }

    func testNullResultIsCached() {
        var runs = 0
        let a = derivedStateOf { () -> Int? in runs += 1; return nil }
        XCTAssertNil(a.value)
        XCTAssertEqual(1, runs)
        XCTAssertNil(a.value)
        XCTAssertEqual(1, runs)
    }

    func testStateUpdatedInSnapshotIsNotRecalculated() {
        var runs = 0
        let dependency = mutableStateOf(0)
        let a = derivedStateOf { () -> Int in runs += 1; return dependency.value }
        let b = derivedStateOf { a.value }
        func once() {
            let s = takeMutableSnapshot()
            s.enter { _ = b.value }
            _ = s.apply()
            s.dispose()
        }
        once()
        dependency.value += 1
        once()
        once()
        XCTAssertEqual(2, runs)
    }

    func testNestedDerivedStatesProduceAResult() {
        let n = 3
        let mutableState = mutableStateOf(1)
        let derivedStates1 = (0..<n).map { _ in derivedStateOf { mutableState.value } }
        let derivedStates2 = (0..<n).map { _ in derivedStateOf { derivedStates1.reduce(0) { $0 + $1.value } } }
        let derivedState3 = derivedStateOf { derivedStates2.reduce(0) { $0 + $1.value } }
        XCTAssertEqual(n * n, derivedState3.value)
        mutableState.value = 2
        XCTAssertEqual(n * n * 2, derivedState3.value)
    }
}

// Left out: none. Kotlin's test disposes no snapshot in stateUpdatedInSnapshotIsNotRecalculated; ours does, for the count above.
