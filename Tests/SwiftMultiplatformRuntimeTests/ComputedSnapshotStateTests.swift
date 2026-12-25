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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's ComputedSnapshotStateTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class ComputedSnapshotStateTests: XCTestCase {
    // Validate that the tests do not change the number of open snapshots
    private var count = 0
    private func openSnapshotCount() -> Int { SnapshotEngine.withLock { var n = 0; SnapshotEngine.open.forEach { _ in n += 1 }; return n } }
    override func setUp() {
        _ = Snapshot.current
        count = openSnapshotCount()
    }
    override func tearDown() { XCTAssertEqual(count, openSnapshotCount()) }

    func testAStateFreeCalculationCanBeUsed() {
        let a = computedStateOf { 10 }
        XCTAssertEqual(10, a.value)
    }

    func testStatesCanBeUsedInGlobalSnapshot() {
        let a = mutableStateOf(1), b = mutableStateOf(10)
        let c = computedStateOf { a.value + b.value }
        XCTAssertEqual(11, c.value)
        a.value += 1
        XCTAssertEqual(12, c.value)
        b.value += 10
        XCTAssertEqual(22, c.value)
    }

    func testStatesCanBeUsedInSnapshot() {
        let a = mutableStateOf(1), b = mutableStateOf(10)
        let c = computedStateOf { a.value + b.value }
        let snapshot = takeMutableSnapshot()
        defer { snapshot.dispose() }
        snapshot.enter {
            XCTAssertEqual(11, c.value)
            a.value += 1
            XCTAssertEqual(12, c.value)
            b.value += 10
            XCTAssertEqual(22, c.value)
        }
        XCTAssertEqual(11, c.value, "not applied")
    }

    func testSnapshotsAreIsolatedFromGlobalChanges() {
        let state = mutableStateOf(0)
        let computed = computedStateOf { state.value }
        let snapshot = takeSnapshot()
        defer { snapshot.dispose() }
        state.value = 1
        XCTAssertEqual(1, state.value)
        XCTAssertEqual(1, computed.value)
        XCTAssertEqual(0, snapshot.enter { state.value })
        XCTAssertEqual(0, snapshot.enter { computed.value })
    }

    func testMutableSnapshotsCanBeApplied() throws {
        let state = mutableStateOf(0)
        let computed = computedStateOf { state.value }
        let snapshot = takeMutableSnapshot()
        defer { snapshot.dispose() }
        snapshot.enter {
            XCTAssertEqual(0, state.value)
            XCTAssertEqual(0, computed.value)
            state.value = 1
            XCTAssertEqual(1, state.value)
            XCTAssertEqual(1, computed.value)
        }
        XCTAssertEqual(0, state.value)
        XCTAssertEqual(0, computed.value)
        try snapshot.apply().check()
        XCTAssertEqual(1, state.value)
        XCTAssertEqual(1, computed.value)

        // The same thing can be done with an atomic block
        try atomic {
            XCTAssertEqual(1, state.value)
            XCTAssertEqual(1, computed.value)
            state.value = 2
            XCTAssertEqual(2, state.value)
            XCTAssertEqual(2, computed.value)
        }
        XCTAssertEqual(2, state.value)
        XCTAssertEqual(2, computed.value)
    }

    func testMultipleSnapshotsAreIsolatedAndCanBeApplied() throws {
        let count = 2
        let state = (0..<count).map { _ in mutableIntStateOf(0) }
        let computed = state.map { s in computedStateOf { s.intValue } }
        let snapshots = (0..<count).map { _ in takeMutableSnapshot() }
        defer { snapshots.forEach { $0.dispose() } }
        for i in 0..<count {
            XCTAssertEqual(0, state[i].intValue)
            XCTAssertEqual(0, computed[i].value)
        }
        for (index, snapshot) in snapshots.enumerated() { snapshot.enter { state[index].intValue = index } }
        // Ensure the modifications in snapshots are not visible to global
        for i in 0..<count {
            XCTAssertEqual(0, state[i].intValue)
            XCTAssertEqual(0, computed[i].value)
        }
        // Ensure snapshots can see their own value but no other changes
        for index in 0..<count {
            snapshots[index].enter {
                for i in 0..<count {
                    XCTAssertEqual(i != index ? 0 : i, state[i].intValue)
                    XCTAssertEqual(i != index ? 0 : i, computed[i].value)
                }
            }
        }
        for snapshot in snapshots { try snapshot.apply().check() }
        for i in 0..<count {
            XCTAssertEqual(i, state[i].intValue)
            XCTAssertEqual(i, computed[i].value)
        }
    }

    func testStateReadsCanBeObserved() {
        let state = mutableStateOf(0)
        let computed = computedStateOf { state.value }
        var readCount = 0
        var readStates = Set<ObjectIdentifier>()
        let snapshot = takeSnapshot { readCount += 1; readStates.insert(ObjectIdentifier($0)) }
        defer { snapshot.dispose() }
        let result = snapshot.enter { computed.value }
        XCTAssertEqual(0, result)
        // 1 for computed, 1 for state
        XCTAssertEqual(2, readStates.count)
        XCTAssertEqual(2, readCount)
        XCTAssertTrue(readStates.contains(ObjectIdentifier(state)))
        XCTAssertTrue(readStates.contains(ObjectIdentifier(computed)))
    }

    func testTheCalculationIsRecomputedEachInvocation() {
        var runs = 0, i = 0
        let a = computedStateOf { () -> Int in runs += 1; return i }
        XCTAssertEqual(0, runs, "The calculation is run only when the value is first requested")
        i += 1
        XCTAssertEqual(1, a.value, "Calculation should return updated value")
        XCTAssertEqual(1, runs, "Calculation should be run once per read")
        i += 1
        XCTAssertEqual(2, a.value, "Calculation should return updated value")
        XCTAssertEqual(2, runs, "Calculation should be run once per read")
    }

    func testNestedComputedStatesProduceAResult() {
        let n = 3
        let mutableState = mutableStateOf(1)
        let computedStates1 = (0..<n).map { _ in computedStateOf { mutableState.value } }
        let computedStates2 = (0..<n).map { _ in computedStateOf { computedStates1.reduce(0) { $0 + $1.value } } }
        let computedState3 = computedStateOf { computedStates2.reduce(0) { $0 + $1.value } }
        XCTAssertEqual(n * n, computedState3.value)
        mutableState.value = 2
        XCTAssertEqual(n * n * 2, computedState3.value)
    }

    func testCalculationIsExecutedOnEveryReadEvenIfUnchanged() {
        var runs = 0
        let state = mutableStateOf(0)
        let computed = computedStateOf { () -> Int in runs += 1; return state.value }
        XCTAssertEqual(0, runs)
        for i in 1...3 {
            XCTAssertEqual(0, computed.value)
            XCTAssertEqual(i, runs)
        }
    }

    func testNullResultIsEvaluatedEveryTime() {
        var runs = 0
        let computed = computedStateOf { () -> Int? in runs += 1; return nil }
        XCTAssertNil(computed.value)
        XCTAssertEqual(1, runs)
        XCTAssertNil(computed.value)
        XCTAssertEqual(2, runs)
    }

    func testSnapshotReadOnlyDoesNotUpdateRecord() {
        let state = mutableStateOf(0)
        let computed = computedStateOf { state.value }
        let readOnlySnapshot = takeSnapshot()
        defer { readOnlySnapshot.dispose() }
        XCTAssertEqual(0, readOnlySnapshot.enter { computed.value })
    }

    func testMultipleReadsInSameSnapshotWithDifferentValuesSetMultipleUniqueValues() {
        let state = mutableStateOf(1)
        let computed = computedStateOf { state.value }
        let snapshot = takeMutableSnapshot()
        defer { snapshot.dispose() }
        snapshot.enter {
            XCTAssertEqual(1, computed.value)
            state.value = 2
            XCTAssertEqual(2, computed.value)
        }
    }

    func testCustomMutationPolicyStructuralEquality() {
        let state = mutableStateOf(["a"])
        let computed = computedStateOf(policy: structuralEqualityPolicy()) { state.value }
        XCTAssertEqual(["a"], computed.value)
        state.value = ["a"]
        XCTAssertEqual(["a"], computed.value)
    }

    func testCustomMutationPolicyReferentialEquality() {
        final class Item: Equatable {
            let value: String
            init(_ value: String) { self.value = value }
            static func == (a: Item, b: Item) -> Bool { a.value == b.value }
        }
        let item1 = Item("test"), item2 = Item("test")
        let state = mutableStateOf(item1, policy: referentialEqualityPolicy())      // or the equal item is not even written
        let computed = computedStateOf(policy: referentialEqualityPolicy()) { state.value }
        XCTAssertTrue(computed.value === item1)
        state.value = item2
        XCTAssertTrue(computed.value === item2)
    }

    func testCustomMutationPolicyNeverEqual() {
        let state = mutableStateOf(10)
        let computed = computedStateOf(policy: neverEqualPolicy()) { state.value }
        XCTAssertEqual(10, computed.value)
        state.value = 10
        XCTAssertEqual(10, computed.value)
    }

    func testDerivedStateOfReadingComputedState() {
        let state = mutableStateOf(0)
        var computedRuns = 0, derivedRuns = 0
        let computed = computedStateOf { () -> Int in computedRuns += 1; return state.value }
        let derived = derivedStateOf { () -> Int in derivedRuns += 1; return computed.value * 2 }
        func runs(_ c: Int, _ d: Int, line: UInt = #line) { XCTAssertEqual([c, d], [computedRuns, derivedRuns], line: line) }
        runs(0, 0)
        XCTAssertEqual(0, derived.value); runs(1, 1)
        XCTAssertEqual(0, derived.value); runs(1, 1)
        state.value = 5
        XCTAssertEqual(10, derived.value); runs(2, 2)
    }

    func testComputedStateOfReadingDerivedState() {
        let state = mutableStateOf(0)
        var derivedRuns = 0, computedRuns = 0
        let derived = derivedStateOf { () -> Int in derivedRuns += 1; return state.value + 10 }
        let computed = computedStateOf { () -> Int in computedRuns += 1; return derived.value }
        func runs(_ d: Int, _ c: Int, line: UInt = #line) { XCTAssertEqual([d, c], [derivedRuns, computedRuns], line: line) }
        XCTAssertEqual(10, computed.value); runs(1, 1)
        XCTAssertEqual(10, computed.value); runs(1, 2)
        state.value = 1
        XCTAssertEqual(11, computed.value); runs(2, 3)
    }

    func testComputedStateOfReadingNestedDerivedState() {
        let a = mutableIntStateOf(1), b = mutableIntStateOf(2)
        var derivedRuns = 0, innerRuns = 0, outerRuns = 0
        let derived = derivedStateOf { () -> Int in derivedRuns += 1; return a.intValue * 10 }
        let inner = computedStateOf { () -> Int in innerRuns += 1; return b.intValue * 100 }
        let outer = computedStateOf { () -> Int in outerRuns += 1; return derived.value + inner.value }
        func runs(_ d: Int, _ i: Int, _ o: Int, line: UInt = #line) { XCTAssertEqual([d, i, o], [derivedRuns, innerRuns, outerRuns], line: line) }
        XCTAssertEqual(210, outer.value); runs(1, 1, 1)
        XCTAssertEqual(210, outer.value); runs(1, 2, 2)
        a.intValue = 2
        XCTAssertEqual(220, outer.value); runs(2, 3, 3)
    }

    func testDerivedStateOfReadingNestedComputedState() {
        let a = mutableIntStateOf(1), b = mutableIntStateOf(2), c = mutableIntStateOf(3)
        var computed1Runs = 0, derived1Runs = 0, outerRuns = 0
        let computed1 = computedStateOf { () -> Int in computed1Runs += 1; return a.intValue * 10 }
        let derived1 = derivedStateOf { () -> Int in derived1Runs += 1; return b.intValue * 100 }
        let outer = derivedStateOf { () -> Int in outerRuns += 1; return computed1.value + derived1.value + c.intValue }
        func runs(_ x: Int, _ y: Int, _ z: Int, line: UInt = #line) { XCTAssertEqual([x, y, z], [computed1Runs, derived1Runs, outerRuns], line: line) }
        XCTAssertEqual(213, outer.value); runs(1, 1, 1)
        XCTAssertEqual(213, outer.value); runs(1, 1, 1)
        a.intValue = 2
        XCTAssertEqual(223, outer.value); runs(2, 1, 2)
        b.intValue = 3
        XCTAssertEqual(323, outer.value); runs(3, 2, 3)
    }

    func testToStringDoesNotObserveReads() {
        let state = mutableStateOf(42)
        let computed = computedStateOf { state.value }
        var readStates = 0
        let snapshot = takeSnapshot { _ in readStates += 1 }
        defer { snapshot.dispose() }
        let str = snapshot.enter { String(describing: computed) }
        XCTAssertTrue(str.contains("42"))
        XCTAssertEqual(0, readStates, "toString() should not record snapshot read observations")
    }
}

// Left out, each expects an exception a Swift calculation cannot throw and catch: exceptionInCalculationIsNotStateRecordMutated (the
// calculation is not `throws`), writingStateInComputationBlockThrows, writingStateInInvalidationCheckThrows (a precondition stops the app).
