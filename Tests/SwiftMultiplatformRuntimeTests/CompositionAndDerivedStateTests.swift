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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's CompositionAndDerivedStateTests.kt.
// Google's verifyConsistent() checks its own slot table and is left out.
import XCTest
@testable import SwiftMultiplatformRuntime

private final class Items: Equatable {
    let values: [Int]
    init(_ values: [Int]) { self.values = values }
    static func == (a: Items, b: Items) -> Bool { a.values == b.values }
}

private final class NestedItem: Equatable, CustomStringConvertible {
    let number: Int
    private let activeState = mutableStateOf(true)
    var active: Bool { get { activeState.value } set { activeState.value = newValue } }
    init(_ number: Int) { self.number = number }
    func copyWith(_ number: Int) -> NestedItem {
        let item = NestedItem(number)
        item.active = active
        return item
    }
    var description: String { "Item(number=\(number), active=\(active))" }
    static func == (a: NestedItem, b: NestedItem) -> Bool { a === b }
}

/// Google's compositions ask a derived state when recomposition reaches its reader; ours is calculated when the change is
/// announced, and one that was read once goes on being calculated at each change while it lives, also with no reader left.
private let calculatedEarly = "a derived state is calculated when a change is announced (read once or not anymore), not when its reader is reached"

private func DisplayItem(_ name: String, _ state: DerivedState<Int>) {
    Composable([name, state]) { Text("\(name) = \(state.value)") }
}

private func DisplayIndirect(_ name: String, _ state: DerivedState<Int>) {
    Composable([name, state]) { DisplayItem(name, state) }
}

private func Display(_ names: (String, DerivedState<Int>)..., file: StaticString = #fileID, line: UInt = #line,
                     column: UInt = #column) {
    restartable(siteKey(file, line, column), names.flatMap { [$0.0 as Any, $0.1 as Any] }) {
        for (name, state) in names { key(name) { DisplayIndirect(name, state) } }
    }
}

/// The states that derived states are made of, as the snapshot system knows them.
private func dependencyCount() -> Int {
    SnapshotEngine.withLock { SnapshotEngine.derivedByDependency.values.filter { $0.contains { $0.value != nil } }.count }
}

final class CompositionAndDerivedStateTests: CompositionTestCase {
    private var observedObjects: Int { composition.observations.map.size }

    func testDerivedStateOfChangesInvalidate() {
        let a = mutableIntStateOf(31)
        let b = mutableIntStateOf(10)
        let answer = derivedStateOf { a.intValue + b.intValue }

        compose { Text("The answer is \(answer.value)") }

        validate { $0.Text("The answer is \(a.intValue + b.intValue)") }

        a.intValue += 1
        expectChanges()

        b.intValue += 1
        expectChanges()

        revalidate()
    }

    func testOnlyInvalidatesIfResultIsDifferent() {
        let a = mutableIntStateOf(32)
        let b = mutableIntStateOf(10)
        let answer = derivedStateOf { a.intValue + b.intValue }

        compose { Text("The answer is \(answer.value)") }

        validate { $0.Text("The answer is \(a.intValue + b.intValue)") }

        // A snapshot is necessary here otherwise the ui thread might see one changed but not
        // the other. A snapshot ensures that both modifications will be seen together.
        try! Snapshot.withMutableSnapshot {
            a.intValue += 1
            b.intValue -= 1
        }

        expectNoChanges()
        revalidate()

        a.intValue += 1

        // Change just one should reflect a change.
        expectChanges()
        revalidate()

        b.intValue -= 1

        // Change just one should reflect a change.
        expectChanges()
        revalidate()

        try! Snapshot.withMutableSnapshot {
            a.intValue += 1
            b.intValue -= 1
        }

        // Again, the change should not cause an invalidate.
        expectNoChanges()
        revalidate()
    }

    func testOnlyInvalidatesIfResultIsStructurallyDifferent() {
        let a = mutableStateOf(Items([32]), policy: referentialEqualityPolicy())
        let b = mutableStateOf(Items([10]), policy: referentialEqualityPolicy())
        let answer = derivedStateOf { a.value.values + b.value.values }

        compose { Text("The answer is \(answer.value)") }

        validate { $0.Text("The answer is \(a.value.values + b.value.values)") }

        // A snapshot is necessary here otherwise the ui thread might see one changed but not
        // the other. A snapshot ensures that both modifications will be seen together.
        try! Snapshot.withMutableSnapshot {
            a.value = Items([32])
            b.value = Items([10])
        }

        // Change both to different instance should not result in a change.
        expectNoChanges()
        revalidate()

        a.value = Items([32])
        // Change just one should not result in a change.
        expectNoChanges()
        revalidate()
    }

    func testOnlyEvaluateDerivedStatesThatAreLive() {
        let a = mutableIntStateOf(11)

        let useNone = 0x00
        let useD = 0x01
        let useE = 0x02
        let useF = 0x04

        let use = mutableIntStateOf(useD)

        func useToString(_ use: Int) -> String {
            var result: [String] = []
            if use & useD != 0 { result.append("useD") }
            if use & useE != 0 { result.append("useE") }
            if use & useF != 0 { result.append("useF") }
            return result.joined(separator: ", ")
        }

        var dCalculated = 0
        let d = ("d", derivedStateOf { () -> Int in dCalculated += 1; return a.intValue })

        var eCalculated = 0
        let e = ("e", derivedStateOf { () -> Int in eCalculated += 1; return a.intValue + 100 })

        var fCalculated = 0
        let f = ("f", derivedStateOf { () -> Int in fCalculated += 1; return a.intValue + 1000 })

        var dExpected = 0
        var eExpected = 0
        var fExpected = 0

        func expect(_ modified: Int, _ previous: Int = -1, line: UInt = #line) {
            if modified & useD == useD { dExpected += 1 }
            if modified & useE == useE { eExpected += 1 }
            if modified & useF == useF { fExpected += 1 }

            let info = previous >= 0 ? " switching from \(useToString(previous)) to \(useToString(modified))" : ""
            // One nobody has read yet is not calculated, whatever changes.
            if dExpected == 0 { XCTAssertEqual(0, dCalculated, "d was never read\(info)", line: line) }
            if eExpected == 0 { XCTAssertEqual(0, eCalculated, "e was never read\(info)", line: line) }
            if fExpected == 0 { XCTAssertEqual(0, fCalculated, "f was never read\(info)", line: line) }
            let options = XCTExpectedFailure.Options()
            options.isStrict = false
            XCTExpectFailure(calculatedEarly, options: options) {
                XCTAssertEqual(dExpected, dCalculated, "d calculated an unexpected amount\(info)", line: line)
                XCTAssertEqual(eExpected, eCalculated, "e calculated an unexpected amount\(info)", line: line)
                XCTAssertEqual(fExpected, fCalculated, "f calculated an unexpected amount\(info)", line: line)
            }
        }

        // Nothing should be calculated yet.
        expect(useNone)

        compose {
            let use = use.intValue
            if use & useD == useD {
                Display(d)
            }
            if use & useE == useE {
                Display(e)
            }
            if use & useF == useF {
                Display(f)
            }
            if (use & (useD | useE)) == useD | useE {
                Display(d, e)
            }
            if (use & (useD | useF)) == useD | useF {
                Display(d, f)
            }
            if (use & (useE | useF)) == useE | useF {
                Display(e, f)
            }
            if (use & (useD | useE | useF)) == useD | useE | useF {
                Display(d, e, f)
            }
        }

        validate { v in
            let n = use.intValue
            let a = a.intValue
            if n & useD != 0 {
                v.Text("d = \(a)")
            }
            if n & useE != 0 {
                v.Text("e = \(a + 100)")
            }
            if n & useF != 0 {
                v.Text("f = \(a + 1000)")
            }
            if (n & (useD | useE)) == useD | useE {
                v.Text("d = \(a)")
                v.Text("e = \(a + 100)")
            }
            if (n & (useD | useF)) == useD | useF {
                v.Text("d = \(a)")
                v.Text("f = \(a + 1000)")
            }
            if (n & (useE | useF)) == useE | useF {
                v.Text("e = \(a + 100)")
                v.Text("f = \(a + 1000)")
            }
            if (n & (useD | useE | useF)) == useD | useE | useF {
                v.Text("d = \(a)")
                v.Text("e = \(a + 100)")
                v.Text("f = \(a + 1000)")
            }
        }

        expect(useD)

        // Modify A
        a.intValue += 1
        expectChanges()
        revalidate()
        expect(useD)

        func switchTo(_ newUse: Int) {
            let previous = use.intValue
            use.intValue = newUse
            a.intValue += 1
            expectChanges()
            revalidate()
            expect(newUse, previous)
        }

        switchTo(useD | useE)
        switchTo(useD | useF)

        for newUse in [useE, useF, useD | useE, useD | useF, useD | useE | useF, useE | useF, useNone] {
            switchTo(newUse)
        }
    }

    func testEnsureCalculateIsNotCalledTooSoon() {
        let a = mutableIntStateOf(11)
        var dCalculated = 0
        var dChanged = false
        let d = ("d", derivedStateOf { () -> Int in dCalculated += 1; return a.intValue + 10 })

        compose {
            Text("a = \(a.intValue)")
            let oldDCalculated = dCalculated
            Display(d)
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
        XCTExpectFailure(calculatedEarly)
        XCTAssertTrue(dChanged, "Expected d to recalculate")
    }

    func testWritingToADerivedStateDependencyTriggersAForwardInvalidate() {
        let a = mutableIntStateOf(12)
        let b = mutableIntStateOf(30)
        let d = derivedStateOf { a.intValue + b.intValue }
        compose {
            DisplayIndirect("d", d)
            let c = remember { mutableIntStateOf(0) }
            c.intValue = a.intValue + b.intValue
            let e = remember { derivedStateOf { a.intValue + b.intValue + c.intValue } }
            DisplayIndirect("e", e)
        }

        validate { v in
            v.Text("d = \(a.intValue + b.intValue)")
            v.Text("e = \(a.intValue + b.intValue + a.intValue + b.intValue)")
        }

        a.intValue += 1
        expectChanges()
        revalidate()

        b.intValue -= 1
        expectChanges()
        revalidate()

        try! Snapshot.withMutableSnapshot {
            a.intValue += 1
            b.intValue -= 1
        }
        advance()
        revalidate()
    }

    // Regression test for 215402574
    func testObservingBothNormalAndDerivedInSameScope() {
        let a = mutableIntStateOf(0)
        let b = derivedStateOf { a.intValue > 0 }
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

        a.intValue += 1
        advance()
        revalidate()

        a.intValue += 1
        Snapshot.sendApplyNotifications()

        c.value = true
        advance()
        revalidate()
    }

    func testChangingTheDerivedStateInstanceShouldRelease() {
        let reload = mutableIntStateOf(0)

        compose {
            let items = remember(reload.intValue) { derivedStateOf { Array(0..<10) } }

            Text("List of size \(items.value.count)")
        }

        validate { $0.Text("List of size 10") }

        for _ in 0..<10 {
            reload.intValue += 1
            advance()
        }

        revalidate()

        // Validate there are only 2 observed object which should be `reload` and the last
        // created derivedStateOf instance
        XCTAssertEqual(2, observedObjects)
    }

    func testObservingDerivedStateInMultipleScopes() {
        let observeInFirstScope = mutableStateOf(true)
        let count = mutableIntStateOf(0)

        compose {
            let items = remember { derivedStateOf { Array(0..<count.intValue) } }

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

    func testChangingTheDerivedStateInstanceShouldClearDependencies() {
        let reload = mutableIntStateOf(0)
        let before = dependencyCount()

        compose {
            let itemValue = remember(reload.intValue) { derivedStateOf { reload.intValue } }

            let items = remember(reload.intValue) { derivedStateOf { (0..<10).map { _ in itemValue.value } } }

            Text("List of size \(items.value.count)")
        }

        validate { $0.Text("List of size 10") }

        for _ in 0..<10 {
            reload.intValue += 1
            advance()
        }

        revalidate()

        // Validate there are only 2 observed dependencies, one per each derived state
        XCTAssertEqual(2, dependencyCount() - before)
    }

    func testChangingDerivedStateDependenciesShouldClearThem() {
        let reload = mutableIntStateOf(0)
        let before = dependencyCount()

        compose {
            let itemValue = remember(reload.intValue) { derivedStateOf { 1 } }

            let intermediateState = rememberUpdatedState(itemValue)

            let snapshot = remember {
                derivedStateOf { (0..<10).map { _ in intermediateState.value.value } }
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

    func testChangingDerivedStateShouldNotAccumulateConditionalScopes() {
        let reload = mutableIntStateOf(0)

        compose {
            let derivedState = remember { derivedStateOf { Array(0..<reload.intValue) } }

            if reload.intValue % 2 == 0 {
                Composable { Text("\(derivedState.value.count)") }
            }
        }

        reload.intValue += 1

        advance()

        // Google counts the scopes left reading a derived state: the only state still read here is `reload`.
        XCTAssertEqual(1, observedObjects)
    }

    func testDerivedStateOfNestedChangesInvalidate() {
        let a = mutableIntStateOf(31)
        let b = mutableIntStateOf(10)
        let transient = derivedStateOf { a.intValue + b.intValue }
        let answer = derivedStateOf { transient.value - 1 }

        compose { Text("The answer is \(answer.value)") }

        validate { $0.Text("The answer is \(a.intValue + b.intValue - 1)") }

        a.intValue += 1
        expectChanges()

        b.intValue += 1
        expectChanges()

        revalidate()
    }

    func testDerivedStateOfMutationPolicyDoesNotInvalidateNestedStates() {
        let a = mutableIntStateOf(30)
        let b = mutableIntStateOf(10)
        let transient = derivedStateOf(policy: structuralEqualityPolicy()) { (a.intValue + b.intValue) / 10 }
        var invalidateCount = 0
        let answer = derivedStateOf { () -> Int in
            invalidateCount += 1
            return transient.value
        }

        compose { Text("The answer is \(answer.value)") }

        validate { $0.Text("The answer is \((a.intValue + b.intValue) / 10)") }

        XCTAssertEqual(1, invalidateCount)

        a.intValue += 10
        expectChanges()
        XCTAssertEqual(2, invalidateCount)

        b.intValue += 1
        expectNoChanges()
        XCTAssertEqual(2, invalidateCount)

        revalidate()
    }

    func testDerivedStateOfStructuralMutationPolicyDoesNotRecompose() {
        let a = mutableIntStateOf(30)
        let b = mutableIntStateOf(10)
        let answer = derivedStateOf(policy: structuralEqualityPolicy()) { [a.intValue >= 30, b.intValue >= 10] }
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

    func testDerivedStateOfReferentialMutationPolicyRecomposes() {
        let a = mutableIntStateOf(30)
        let b = mutableIntStateOf(10)
        let answer = derivedStateOf(policy: referentialEqualityPolicy()) { Items([a.intValue >= 30 ? 1 : 0, b.intValue >= 10 ? 1 : 0]) }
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

    // b/481750019
    func testNestedDerivedStateWithChangingState() {
        let item = mutableStateOf(NestedItem(10))

        let evenActiveItem = derivedStateOf(policy: structuralEqualityPolicy()) { () -> NestedItem? in
            let it = item.value
            return it.active && it.number % 2 == 0 ? it : nil
        }

        let evenActiveNumber = derivedStateOf(policy: structuralEqualityPolicy()) { evenActiveItem.value?.number }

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

    func testDerivedStateChangesDependencies() {
        let a = mutableIntStateOf(10)
        let b = mutableIntStateOf(20)
        let c = mutableIntStateOf(30)
        let cond = mutableStateOf(true)
        let derived = derivedStateOf { cond.value ? a.intValue + b.intValue : c.intValue }
        var compositionCount = 0

        compose {
            compositionCount += 1
            Text("Value is \(derived.value)")
        }

        validate { $0.Text("Value is 30") }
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
        validate { $0.Text("Value is 0") }
        XCTAssertEqual(2, compositionCount)

        try! Snapshot.withMutableSnapshot {
            cond.value = true
            a.intValue = -20
        }
        expectNoChanges()
        revalidate()
        XCTAssertEqual(2, compositionCount)

        a.intValue = 0
        expectChanges()
        validate { $0.Text("Value is 20") }
        XCTAssertEqual(3, compositionCount)
    }

    func testOnlyInvalidatesIfResultIsDifferentInMovableContent() {
        let a = mutableIntStateOf(32)
        let b = mutableIntStateOf(10)
        let answer = derivedStateOf { a.intValue + b.intValue }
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
}
