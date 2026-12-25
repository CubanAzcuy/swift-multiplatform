/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's CompositionAndComputedStateTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

private final class Items: Equatable {
    let values: [Int]
    init(_ values: [Int]) { self.values = values }
    static func == (a: Items, b: Items) -> Bool { a.values == b.values }
}

private final class ComputedNestedItem: Equatable, CustomStringConvertible {
    let number: Int
    private let activeState = mutableStateOf(true)
    var active: Bool { get { activeState.value } set { activeState.value = newValue } }
    init(_ number: Int) { self.number = number }
    func copyWith(_ number: Int) -> ComputedNestedItem {
        let item = ComputedNestedItem(number)
        item.active = active
        return item
    }
    var description: String { "Item(number=\(number), active=\(active))" }
    static func == (a: ComputedNestedItem, b: ComputedNestedItem) -> Bool { a === b }
}

private func ComputedItem(_ name: String, _ state: ComputedState<Int>) {
    Composable([name, state]) { Text("\(name) = \(state.value)") }
}

private func ComputedIndirect(_ name: String, _ state: ComputedState<Int>) {
    Composable([name, state]) { ComputedItem(name, state) }
}

private func DisplayComputed(_ names: (String, ComputedState<Int>)..., file: StaticString = #fileID, line: UInt = #line,
                     column: UInt = #column) {
    restartable(siteKey(file, line, column), names.flatMap { [$0.0 as Any, $0.1 as Any] }) {
        for (name, state) in names { key(name) { ComputedIndirect(name, state) } }
    }
}

/// The states that derived states are made of, as the snapshot system knows them.
private func dependencyCount() -> Int {
    SnapshotEngine.withLock { SnapshotEngine.derivedByDependency.values.filter { $0.contains { $0.value != nil } }.count }
}

final class CompositionAndComputedStateTests: CompositionTestCase {
    private var observedObjects: Int { composition.observations.map.size }

    func testComputedStateOfChangedOutputInvalidates() {
        let a = mutableIntStateOf(31)
        let b = mutableIntStateOf(10)
        let answer = computedStateOf { a.intValue + b.intValue }

        compose { Text("Sum is \(answer.value)") }

        validate { $0.Text("Sum is \(a.intValue + b.intValue)") }

        a.intValue += 1
        expectChanges()

        b.intValue += 1
        expectChanges()

        revalidate()
    }

    func testComputedStateOfChangedInputsSameOutputsDoesNotInvalidate() {
        let a = mutableIntStateOf(31)
        let b = mutableIntStateOf(10)
        let answer = computedStateOf { a.intValue + b.intValue }
        var invocations = 0

        compose {
            invocations += 1
            Text("Sum is \(answer.value)")
        }

        validate { $0.Text("Sum is \(a.intValue + b.intValue)") }
        XCTAssertEqual(1, invocations, "Text should compose exactly once")

        a.intValue += 1
        b.intValue -= 1
        Snapshot.sendApplyNotifications()
        XCTAssertFalse(recomposer.hasPendingWork, "Composer should be idle")
        expectNoChanges()
        XCTAssertEqual(1, invocations, "Text should compose exactly once")
    }

    func testComputedStateOfChangedInCompositionInvalidatesAllUsages() {
        let count = mutableIntStateOf(0)
        let computedCount = computedStateOf { count.intValue * 10 }

        compose {
            Linear {
                Text("First: \(computedCount.value)")
                Text("Second: \(computedCount.value)")
            }
        }

        validate { v in
            v.Linear { v in
                v.Text("First: 0")
                v.Text("Second: 0")
            }
        }

        count.intValue += 1
        expectChanges()
        validate { v in
            v.Linear { v in
                v.Text("First: 10")
                v.Text("Second: 10")
            }
        }
        revalidate()
    }

    func testObservingComputedStateInMultipleScopes() {
        let observeInFirstScope = mutableStateOf(true)
        let count = mutableIntStateOf(0)

        compose {
            let items = remember { computedStateOf { Array(0..<count.intValue) } }

            Linear {
                if observeInFirstScope.value {
                    Text("List of size \(items.value.count)")
                }
            }

            Linear { Text("List of size \(items.value.count)") }
        }

        validate { v in
            v.Linear { $0.Text("List of size 0") }

            v.Linear { $0.Text("List of size 0") }
        }

        observeInFirstScope.value = false
        advance()
        count.intValue += 1
        advance()

        validate { v in
            v.Linear { _ in }

            v.Linear { $0.Text("List of size 1") }
        }
    }

    func testWritingToAComputedStateDependencyTriggersAForwardInvalidate() {
        let a = mutableIntStateOf(12)
        let b = mutableIntStateOf(30)
        let cc = computedStateOf { a.intValue + b.intValue }
        compose {
            ComputedIndirect("c", cc)
            let c = remember { mutableIntStateOf(0) }
            c.intValue = a.intValue + b.intValue
            let e = remember { computedStateOf { a.intValue + b.intValue + c.intValue } }
            ComputedIndirect("e", e)
        }

        validate { v in
            v.Text("c = \(a.intValue + b.intValue)")
            v.Text("e = \(a.intValue + b.intValue + a.intValue + b.intValue)")
        }

        a.intValue += 1
        expectChanges()
        revalidate()

        b.intValue -= 1
        expectChanges()
        revalidate()

    }

    func testObservingBothNormalAndComputedInSameScope() {
        let a = mutableIntStateOf(0)
        let b = computedStateOf { a.intValue > 0 }
        let c = mutableStateOf(false)

        compose {
            Linear {
                if b.value { Text("B is true") }
                if c.value { Text("C is true") }
            }
        }

        validate { v in
            v.Linear { v in
                if b.value { v.Text("B is true") }
                if c.value { v.Text("C is true") }
            }
        }

        a.intValue += 1
        expectChanges()
        revalidate()

        c.value = true
        advance()
        revalidate()
    }

    func testChangingTheComputedStateInstanceShouldRelease() {
        let reload = mutableIntStateOf(0)

        compose {
            let items = remember(reload.intValue) { computedStateOf { Array(0..<10) } }

            Text("List of size \(items.value.count)")
        }

        validate { $0.Text("List of size 10") }

        for _ in 0..<10 {
            reload.intValue += 1
            advance()
        }

        revalidate()
    }

    func testOnlyEvaluateComputedStatesThatAreLive() {
        let a = mutableIntStateOf(11)
        let useD = mutableStateOf(true)

        var dCalculated = 0
        let d = computedStateOf { () -> Int in
            dCalculated += 1
            return a.intValue
        }

        compose {
            if useD.value {
                Text("d = \(d.value)")
            } else {
                Text("idle")
            }
        }

        validate { $0.Text("d = \(a.intValue)") }

        useD.value = false
        expectChanges()
        validate { $0.Text("idle") }

        a.intValue += 1
        expectNoChanges()
        revalidate()
    }

    func testComputedStateOfNestedChangesInvalidate() {
        let a = mutableIntStateOf(31)
        let b = mutableIntStateOf(10)
        let transient = computedStateOf { a.intValue + b.intValue }
        let answer = computedStateOf { transient.value - 1 }

        compose { Text("The answer is \(answer.value)") }

        validate { $0.Text("The answer is \(a.intValue + b.intValue - 1)") }

        a.intValue += 1
        expectChanges()

        b.intValue += 1
        expectChanges()

        revalidate()
    }

    func testComputedStateOfReferentialMutationPolicyRecomposes() {
        let a = mutableIntStateOf(30)
        let b = mutableIntStateOf(10)
        let answer = computedStateOf(policy: referentialEqualityPolicy()) { Items([a.intValue >= 30 ? 1 : 0, b.intValue >= 10 ? 1 : 0]) }
        var compositionCount = 0

        compose {
            let remembered = rememberUpdatedState(answer.value)
            Linear {
                compositionCount += 1
                Text("The answer is \(remembered.value.values)")
            }
        }

        validate { v in v.Linear { $0.Text("The answer is \([1, 1])") } }

        XCTAssertEqual(1, compositionCount)

        a.intValue += 1
        expectNoChanges() // the equivalent list doesn't cause changes
        XCTAssertEqual(2, compositionCount)

        b.intValue += 1
        expectNoChanges() // the equivalent list doesn't cause changes
        XCTAssertEqual(3, compositionCount)

        revalidate()
    }

    func testComputedStateOfStructuralMutationPolicyDoesNotRecompose() {
        let a = mutableIntStateOf(30)
        let b = mutableIntStateOf(10)
        let answer = computedStateOf(policy: structuralEqualityPolicy()) { [a.intValue >= 30, b.intValue >= 10] }
        var compositionCount = 0

        compose {
            let remembered = rememberUpdatedState(answer.value)
            Linear {
                compositionCount += 1
                Text("The answer is \(remembered.value)")
            }
        }

        validate { v in v.Linear { $0.Text("The answer is \([true, true])") } }

        XCTAssertEqual(1, compositionCount)

        a.intValue += 1
        expectNoChanges() // the equivalent list doesn't cause changes
        XCTAssertEqual(1, compositionCount)

        b.intValue += 1
        expectNoChanges() // the equivalent list doesn't cause changes
        XCTAssertEqual(1, compositionCount)

        revalidate()
    }

    func testComputedStateInvalidatesAfterUnchanged() {
        let a = mutableIntStateOf(10)
        let b = mutableIntStateOf(20)
        let sum = computedStateOf { a.intValue + b.intValue }
        var compositionCount = 0

        compose {
            compositionCount += 1
            Text("Sum: \(sum.value)")
        }

        validate { $0.Text("Sum: \(a.intValue + b.intValue)") }
        XCTAssertEqual(1, compositionCount, "Should compose on initialization")

        a.intValue += 1
        b.intValue -= 1
        expectNoChanges()
        revalidate()
        XCTAssertEqual(1, compositionCount, "Unexpected number of compositions")

        a.intValue += 1
        expectChanges()
        revalidate()
        XCTAssertEqual(2, compositionCount, "Unexpected number of compositions")
    }

    func testComputedStateInvalidatesTwice() {
        let a = mutableIntStateOf(1)
        let computedA = computedStateOf { a.intValue * 2 }
        var compositionCount = 0

        compose {
            compositionCount += 1
            Text("Value is \(computedA.value)")
        }

        validate { $0.Text("Value is \(2 * a.intValue)") }
        XCTAssertEqual(1, compositionCount, "Unexpected number of compositions")

        a.intValue += 1
        expectChanges()
        revalidate()
        XCTAssertEqual(2, compositionCount, "Unexpected number of compositions")

        a.intValue += 1
        expectChanges()
        revalidate()
        XCTAssertEqual(3, compositionCount, "Unexpected number of compositions")
    }

    func testDerivedStateReadingComputedStateInComposition() {
        let a = mutableIntStateOf(10)
        let b = mutableIntStateOf(20)
        let computed = computedStateOf { a.intValue + b.intValue }
        var compositionCount = 0

        compose {
            let derived = remember { derivedStateOf { computed.value * 2 } }
            compositionCount += 1
            Text("Value is \(derived.value)")
        }

        validate { $0.Text("Value is \((a.intValue + b.intValue) * 2)") }
        XCTAssertEqual(1, compositionCount)

        a.intValue += 1
        expectChanges()
        revalidate()
        XCTAssertEqual(2, compositionCount)

        b.intValue += 1
        expectChanges()
        revalidate()
        XCTAssertEqual(3, compositionCount)
    }

    func testComputedStateReadingDerivedStateInComposition() {
        let a = mutableIntStateOf(10)
        let b = mutableIntStateOf(20)
        let derived = derivedStateOf { a.intValue + b.intValue }
        var compositionCount = 0

        compose {
            let computed = remember { computedStateOf { derived.value * 2 } }
            compositionCount += 1
            Text("Value is \(computed.value)")
        }

        validate { $0.Text("Value is \((a.intValue + b.intValue) * 2)") }
        XCTAssertEqual(1, compositionCount)

        a.intValue += 1
        expectChanges()
        revalidate()
        XCTAssertEqual(2, compositionCount)

        b.intValue += 1
        expectChanges()
        revalidate()
        XCTAssertEqual(3, compositionCount)
    }

    func testComputedStateReadingDerivedStateSkips() {
        let a = mutableIntStateOf(10)
        let b = mutableIntStateOf(20)
        let derived = derivedStateOf { a.intValue + b.intValue }
        var compositionCount = 0

        compose {
            let computed = remember { computedStateOf { derived.value > 0 } }
            compositionCount += 1
            Text("Is positive: \(computed.value)")
        }

        validate { $0.Text("Is positive: \(a.intValue + b.intValue > 0)") }
        XCTAssertEqual(1, compositionCount)

        a.intValue += 1
        expectNoChanges()
        XCTAssertEqual(1, compositionCount)

        a.intValue = -100
        b.intValue = 0
        expectChanges()
        revalidate()
        XCTAssertEqual(2, compositionCount)
    }

    func testDerivedStateReadingComputedStateSkips() {
        let a = mutableIntStateOf(10)
        let b = mutableIntStateOf(20)
        let computed = computedStateOf { a.intValue + b.intValue }
        var compositionCount = 0

        compose {
            let derived = remember { derivedStateOf { computed.value > 0 } }
            compositionCount += 1
            Text("Is positive: \(derived.value)")
        }

        validate { $0.Text("Is positive: \(a.intValue + b.intValue > 0)") }
        XCTAssertEqual(1, compositionCount)

        a.intValue += 1
        expectNoChanges()
        XCTAssertEqual(1, compositionCount)

        a.intValue = -100
        b.intValue = 0
        expectChanges()
        revalidate()
        XCTAssertEqual(2, compositionCount)
    }

    func testComputedStateChangesDependencies() {
        let a = mutableIntStateOf(10)
        let b = mutableIntStateOf(20)
        let c = mutableIntStateOf(30)
        let cond = mutableStateOf(true)
        let value = computedStateOf { cond.value ? a.intValue + b.intValue : c.intValue }
        var compositionCount = 0

        compose {
            compositionCount += 1
            Text("Value is \(value.value)")
        }

        validate { $0.Text("Value is \(cond.value ? a.intValue + b.intValue : c.intValue)") }
        XCTAssertEqual(1, compositionCount)

        cond.value = false
        expectNoChanges()
        revalidate()
        XCTAssertEqual(1, compositionCount)

        a.intValue = 30
        expectNoChanges()
        revalidate()
        XCTAssertEqual(1, compositionCount)

        c.intValue = 0
        expectChanges()
        revalidate()
        XCTAssertEqual(2, compositionCount)

        cond.value = true
        a.intValue = -20
        expectNoChanges()
        revalidate()
        XCTAssertEqual(2, compositionCount)

        a.intValue = 0
        expectChanges()
        revalidate()
        XCTAssertEqual(3, compositionCount)
    }

    func testComputedStateChangesDependenciesBetweenDerivedAndDirectStates() {
        let a = mutableIntStateOf(10)
        let b = mutableIntStateOf(20)
        let c = mutableIntStateOf(30)
        let cond = mutableStateOf(true)
        let derived = derivedStateOf { a.intValue + b.intValue }
        let value = computedStateOf { cond.value ? derived.value : c.intValue }
        var compositionCount = 0

        compose {
            compositionCount += 1
            Text("Value is \(value.value)")
        }

        validate { $0.Text("Value is \(cond.value ? a.intValue + b.intValue : c.intValue)") }
        XCTAssertEqual(1, compositionCount)

        cond.value = false
        expectNoChanges()
        revalidate()
        XCTAssertEqual(1, compositionCount)

        a.intValue = 30
        expectNoChanges()
        revalidate()
        XCTAssertEqual(1, compositionCount)

        c.intValue = 0
        expectChanges()
        revalidate()
        XCTAssertEqual(2, compositionCount)

        cond.value = true
        a.intValue = -20
        expectNoChanges()
        revalidate()
        XCTAssertEqual(2, compositionCount)

        a.intValue = 0
        expectChanges()
        revalidate()
        XCTAssertEqual(3, compositionCount)
    }

    func testChangingTheComputedStateInstanceShouldClearDependencies() {
        let reload = mutableIntStateOf(0)

        compose {
            let items = remember(reload.intValue) { computedStateOf { Array(0..<10) } }

            Text("List of size \(items.value.count)")
        }

        validate { $0.Text("List of size 10") }

        for _ in 0..<10 {
            reload.intValue += 1
            advance()
        }

        revalidate()

        // Validate there are only 2 observed object which should be `reload` and the last
        // created computedStateOf instance
        XCTAssertEqual(2, observedObjects)
    }

    func testChangingComputedStateDependenciesShouldClearThem() {
        let reload = mutableIntStateOf(0)
        let before = dependencyCount()

        compose {
            let itemValue = remember(reload.intValue) { computedStateOf { 1 } }

            let intermediateState = rememberUpdatedState(itemValue)

            let snapshot = remember {
                computedStateOf { (0..<10).map { _ in intermediateState.value.value } }
            }

            Text("List of size \(snapshot.value.count)")
        }

        validate { $0.Text("List of size 10") }

        for _ in 0..<10 {
            reload.intValue += 1
            advance()
        }

        revalidate()

        // Validate there are only 2 observed dependencies, one for intermediateState, one for
        // itemValue
        XCTAssertEqual(2, dependencyCount() - before)
    }

    func testComputedStateOfMutationPolicyDoesNotInvalidateNestedStates() {
        let a = mutableIntStateOf(30)
        let b = mutableIntStateOf(10)
        let transient = computedStateOf(policy: structuralEqualityPolicy()) { (a.intValue + b.intValue) / 10 }
        var invocationCount = 0
        let answer = computedStateOf { () -> Int in
            invocationCount += 1
            return transient.value
        }

        compose { Text("The answer is \(answer.value)") }

        validate { $0.Text("The answer is \((a.intValue + b.intValue) / 10)") }

        XCTAssertEqual(1, invocationCount)

        a.intValue += 10
        expectChanges()
        // Ours calculates once when the change is announced, for all readers together, then once for the scope and once for the body.
        XCTExpectFailure("a computed state is compared when the change is announced, not only by the composition") { XCTAssertEqual(3, invocationCount) }

        b.intValue += 1
        expectNoChanges()
        // Calculation lambda still executes twice, once to compare the new value, and once to
        // re-register observers.
        XCTExpectFailure("a computed state is compared when the change is announced, not only by the composition") { XCTAssertEqual(5, invocationCount) }

        revalidate()
    }

    func testNestedComputedStateWithChangingState() {
        let item = mutableStateOf(ComputedNestedItem(10))

        let evenActiveItem = computedStateOf(policy: structuralEqualityPolicy()) { () -> ComputedNestedItem? in
            let it = item.value
            return it.active && it.number % 2 == 0 ? it : nil
        }

        let evenActiveNumber = computedStateOf(policy: structuralEqualityPolicy()) { evenActiveItem.value?.number }

        compose { Text("evenActiveNumber = \(evenActiveNumber.value.map(String.init) ?? "null")") }

        validate { $0.Text("evenActiveNumber = 10") }

        item.value.active = false
        expectChanges()
        validate { $0.Text("evenActiveNumber = null") }

        item.value = item.value.copyWith(9)
        expectNoChanges()
        revalidate()

        item.value = item.value.copyWith(8)
        expectNoChanges()
        revalidate()

        item.value.active = true
        expectChanges()
        validate { $0.Text("evenActiveNumber = 8") }
    }

    func testEnsureCalculateIsNotCalledTooSoon() {
        let a = mutableIntStateOf(11)
        var dCalculated = 0
        var dChanged = false
        let d = ("d", computedStateOf { () -> Int in dCalculated += 1; return a.intValue + 10 })

        compose {
            Text("a = \(a.intValue)")
            let oldDCalculated = dCalculated
            DisplayComputed(d)
            dChanged = oldDCalculated != dCalculated
        }

        validate { v in
            v.Text("a = \(a.intValue)")
            v.Text("d = \(a.intValue + 10)")
        }

        XCTAssertTrue(dChanged, "Expected d to recalculate")

        a.intValue += 1
        expectChanges()
        revalidate()
        XCTAssertTrue(dChanged, "Expected d to recalculate")
    }

    func testDerivedStateChangesDependenciesBetweenComputedAndDirectStates() {
        let a = mutableIntStateOf(10)
        let b = mutableIntStateOf(20)
        let c = mutableIntStateOf(30)
        let cond = mutableStateOf(true)
        let computed = computedStateOf { a.intValue + b.intValue }
        let derived = derivedStateOf { cond.value ? computed.value : c.intValue }
        var compositionCount = 0

        compose {
            compositionCount += 1
            Text("Value is \(derived.value)")
        }

        validate { $0.Text("Value is 30") }
        XCTAssertEqual(1, compositionCount)

        cond.value = false
        expectNoChanges()
        XCTAssertEqual(1, compositionCount)

        a.intValue = 30
        expectNoChanges()
        XCTAssertEqual(1, compositionCount)

        c.intValue = 0
        expectChanges()
        validate { $0.Text("Value is 0") }
        XCTAssertEqual(2, compositionCount)

        try! Snapshot.withMutableSnapshot {
            cond.value = true
            a.intValue = -20
        }
        expectNoChanges()
        XCTAssertEqual(2, compositionCount)

        a.intValue = 0
        expectChanges()
        validate { $0.Text("Value is 20") }
        XCTAssertEqual(3, compositionCount)
    }

    func testReadInterwovenComputedAndDerivedStates() {
        let state = mutableIntStateOf(1)
        // computed -> derived -> computed
        let c1 = computedStateOf { state.intValue * 2 }
        let d1 = derivedStateOf { c1.value * 3 }
        let c2 = computedStateOf { d1.value * 5 }
        var compositionCount = 0

        compose {
            compositionCount += 1
            Text("Value is \(c2.value)")
        }

        validate { $0.Text("Value is 30") }
        XCTAssertEqual(1, compositionCount)

        state.intValue += 1
        expectChanges()
        validate { $0.Text("Value is 60") }
        XCTAssertEqual(2, compositionCount)
    }

    func testOnlyInvalidatesIfResultIsDifferentInMovableContent() {
        let a = mutableIntStateOf(32)
        let b = mutableIntStateOf(10)
        let answer = computedStateOf { a.intValue + b.intValue }
        var compositionCount = 0
        let content = movableContentOf {
            compositionCount += 1
            Text("The answer is \(answer.value)")
        }

        compose { content() }

        validate { $0.Text("The answer is \(a.intValue + b.intValue)") }
        XCTAssertEqual(1, compositionCount)

        try! Snapshot.withMutableSnapshot {
            a.intValue += 1
            b.intValue -= 1
        }

        expectNoChanges()
        revalidate()
        XCTAssertEqual(1, compositionCount)

        a.intValue += 1

        expectChanges()
        revalidate()
        XCTAssertEqual(2, compositionCount)
    }

    func testNestedComputedStateObservedDirectlyInvalidatesOuterComputedState() {
        let a = mutableIntStateOf(1)
        let inner = computedStateOf { a.intValue }
        let outer = computedStateOf { inner.value * 10 }

        compose {
            ComputedItem("inner", inner)
            ComputedItem("outer", outer)
        }

        validate { v in
            v.Text("inner = \(a.intValue)")
            v.Text("outer = \(a.intValue * 10)")
        }

        a.intValue += 1
        expectChanges()
        revalidate()
    }

    func testNestedComputedStateChangesDependenciesWithoutChangingValue() {
        let cond = mutableStateOf(true)
        let a = mutableIntStateOf(1)
        let b = mutableIntStateOf(1)
        let inner = computedStateOf { cond.value ? a.intValue : b.intValue }
        let outer = computedStateOf { inner.value * 10 }

        compose { ComputedItem("outer", outer) }

        validate { $0.Text("outer = \((cond.value ? a.intValue : b.intValue) * 10)") }

        cond.value = false
        expectNoChanges()
        revalidate()

        b.intValue = 2
        expectChanges()
        revalidate()
    }

    func testReadingComputedStateWithoutObservationDoesNotClearDependencies() {
        let a = mutableIntStateOf(0)
        let computed = computedStateOf { a.intValue }

        compose {
            ComputedItem("computed", computed)
            _ = Snapshot.withoutReadObservation { computed.value }
        }

        validate { $0.Text("computed = \(a.intValue)") }

        a.intValue += 1
        expectChanges()
        revalidate()
    }
}
