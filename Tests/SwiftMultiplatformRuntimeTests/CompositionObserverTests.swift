/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's CompositionObserverTests.kt.
// There is one composer here, so Google's _Link tests would repeat the _Gap ones. A state that invalidated a scope is its ObjectIdentifier.
import XCTest
@testable import SwiftMultiplatformRuntime

/// A CompositionObserver that does what its closures say.
private class Observer: CompositionObserver {
    var begin: (any ObservableComposition) -> Void = { _ in }
    var end: (any ObservableComposition) -> Void = { _ in }
    var enter: (RecomposeScope) -> Void = { _ in }
    var exit: (RecomposeScope) -> Void = { _ in }
    var read: (RecomposeScope, AnyObject) -> Void = { _, _ in }
    var invalidated: (RecomposeScope, Any?) -> Void = { _, _ in }
    var disposed: (RecomposeScope) -> Void = { _ in }

    func onBeginComposition(_ composition: any ObservableComposition) { begin(composition) }
    func onScopeEnter(_ scope: RecomposeScope) { enter(scope) }
    func onReadInScope(_ scope: RecomposeScope, _ value: AnyObject) { read(scope, value) }
    func onScopeExit(_ scope: RecomposeScope) { exit(scope) }
    func onEndComposition(_ composition: any ObservableComposition) { end(composition) }
    func onScopeInvalidated(_ scope: RecomposeScope, _ value: Any?) { invalidated(scope, value) }
    func onScopeDisposed(_ scope: RecomposeScope) { disposed(scope) }
}

private final class SingleScopeObserver: Observer {
    weak var target: RecomposeScope?
    var startCount = 0, endCount = 0, disposedCount = 0
    override init() {
        super.init()
        enter = { [unowned self] in if $0 === target { startCount += 1 } }
        exit = { [unowned self] in if $0 === target { endCount += 1 } }
        disposed = { [unowned self] in if $0 === target { disposedCount += 1 } }
    }
}

private final class ReadObserver: Observer {
    var reads: [ObjectIdentifier] = []
    var scopeEvents = 0
    override init() {
        super.init()
        enter = { [unowned self] _ in scopeEvents += 1 }
        exit = { [unowned self] _ in scopeEvents += 1 }
        read = { [unowned self] _, value in reads.append(ObjectIdentifier(value)) }
    }
}

private func ViewSubcomposition(_ content: @escaping () -> Void) {
    let host = remember { View("SubcomposeHost") }
    ComposeNode(factory: { host }, update: { _ in })
    let parent = rememberCompositionContext()
    let composition = Composition(rootNode: host, applier: ViewApplier(host), parent: parent)
    composition.setContent(content)
    DisposableEffect(ObjectIdentifier(composition)) { { composition.dispose() } }
}

/// Google's composable with a content lambda. The scopes around it are setContent's and `compose`'s.
private func Wrapper(_ content: @escaping () -> Void) { Composable([], content) }

final class CompositionObserverTests: CompositionTestCase {
    private var data = mutableStateOf(0)

    private func composeScoped(_ observer: SingleScopeObserver) {
        compose {
            observer.target = observer.target ?? currentRecomposeScope
            Text("\(self.data.value)")
        }
    }

    private func change() {
        data.value += 1
        expectChanges()
        revalidate()
    }

    func testObserveScope_Gap() {
        let observer = SingleScopeObserver()
        composeScoped(observer)
        validate { $0.Text("\(self.data.value)") }
        composition.setObserver(observer)
        change()
        composition.dispose()

        XCTAssertEqual(1, observer.startCount)
        XCTAssertEqual(1, observer.endCount)
        XCTAssertEqual(1, observer.disposedCount)
    }

    func testObserveScope_dispose_Gap() {
        let observer = SingleScopeObserver()
        composeScoped(observer)
        validate { $0.Text("\(self.data.value)") }
        let handle = composition.setObserver(observer)
        change()
        handle.dispose()
        change()
        composition.dispose()

        XCTAssertEqual(1, observer.startCount)
        XCTAssertEqual(1, observer.endCount)
        // 0 because the observer was disposed before the scope was disposed.
        XCTAssertEqual(0, observer.disposedCount)
    }

    func testObserveScope_scopeRemoved_gapComposer() {
        let observer = SingleScopeObserver()
        let visible = mutableStateOf(true)
        compose {
            if visible.value {
                Composable {
                    observer.target = observer.target ?? currentRecomposeScope
                    Text("\(self.data.value)")
                }
            }
        }
        validate { if visible.value { $0.Text("\(self.data.value)") } }
        composition.setObserver(observer)
        change()

        XCTAssertEqual(0, observer.disposedCount)
        visible.value = false
        expectChanges()
        revalidate()

        XCTAssertEqual(1, observer.disposedCount)
        composition.dispose()
        XCTAssertEqual(1, observer.startCount)
        XCTAssertEqual(1, observer.endCount)
        XCTAssertEqual(1, observer.disposedCount)
    }

    func testObserveInvalidateByHandAndDeactivate() {
        let observer = SingleScopeObserver()
        var values: [Any?] = []
        observer.invalidated = { [unowned observer] in if $0 === observer.target { values.append($1) } }
        composeScoped(observer)
        composition.setObserver(observer)
        observer.target?.invalidate()
        advance()
        XCTAssertEqual(1, values.count)
        XCTAssertNil(values.first ?? 0, "no state asked for it")
        XCTAssertEqual(1, observer.startCount)
        composition.deactivate()
        XCTAssertEqual(1, observer.disposedCount)
    }

    private func counting() -> (Observer, () -> (Int, Int, Int)) {
        let observer = Observer()
        var begins = 0, ends = 0
        var seen = Set<ObjectIdentifier>()
        observer.begin = { begins += 1; seen.insert(ObjectIdentifier($0)) }
        observer.end = { _ in ends += 1 }
        return (observer, { (begins, ends, seen.count) })
    }

    func testObserveComposition() {
        let (observer, counts) = counting()
        let handle = composition.setObserver(observer)
        compose { Text("Some composition: \(self.data.value)") }

        validate { $0.Text("Some composition: \(self.data.value)") }

        XCTAssertEqual(1, counts().0)
        XCTAssertEqual(1, counts().1)

        change()

        XCTAssertEqual(2, counts().0)
        XCTAssertEqual(2, counts().1)

        handle.dispose()

        change()

        XCTAssertEqual(2, counts().0)
        XCTAssertEqual(2, counts().1)
    }

    func testObserveComposition_delayedStart() {
        let (observer, counts) = counting()
        compose { Text("Some composition: \(self.data.value)") }

        validate { $0.Text("Some composition: \(self.data.value)") }
        let handle = composition.setObserver(observer)

        XCTAssertEqual(0, counts().0)
        XCTAssertEqual(0, counts().1)

        change()

        XCTAssertEqual(1, counts().0)
        XCTAssertEqual(1, counts().1)

        handle.dispose()

        change()

        XCTAssertEqual(1, counts().0)
        XCTAssertEqual(1, counts().1)
    }

    func testObserveComposition_observeSubcompose() {
        let (observer, counts) = counting()
        var seen = data.value
        let handle = composition.setObserver(observer)
        compose {
            Text("Root: \(self.data.value)")

            TestSubcomposition { seen = self.data.value }
        }

        XCTAssertEqual(data.value, seen)
        XCTAssertEqual(2, counts().0)
        XCTAssertEqual(2, counts().1)
        XCTAssertEqual(2, counts().2)

        data.value += 1
        expectChanges()

        // It is valid for these to be any mutable of 2 > 2
        XCTAssertGreaterThan(counts().0, 2)
        XCTAssertEqual(counts().0, counts().1)
        let last = counts()
        handle.dispose()

        data.value += 1
        expectChanges()
        XCTAssertEqual(last.0, counts().0)
        XCTAssertEqual(last.1, counts().1)
    }

    func testObserveComposition_observeSubcompose_deferred() {
        let (observer, counts) = counting()
        var seen = data.value
        compose {
            Text("Root: \(self.data.value)")

            TestSubcomposition { seen = self.data.value }
        }

        XCTAssertEqual(data.value, seen)
        XCTAssertEqual(0, counts().0)
        XCTAssertEqual(0, counts().1)
        XCTAssertEqual(0, counts().2)

        let handle = composition.setObserver(observer)
        data.value += 1
        expectChanges()

        // It is valid for these to be any mutable of 2 > 0
        XCTAssertGreaterThan(counts().0, 0)
        XCTAssertEqual(counts().0, counts().1)
        XCTAssertEqual(2, counts().2)
        let last = counts()

        handle.dispose()
        data.value += 1
        expectChanges()
        XCTAssertEqual(last.0, counts().0)
        XCTAssertEqual(last.1, counts().1)
    }

    func testObserveComposition_observeSubcompose_shadowing() {
        var subcompositions: [any ObservableComposition] = []
        let (observer1, one) = counting()
        let (observer2, two) = counting()
        let begin = observer1.begin
        observer1.begin = { begin($0); subcompositions.append($0) }

        var seen = data.value
        compose {
            Text("Root: \(self.data.value)")

            TestSubcomposition {
                seen = self.data.value

                TestSubcomposition { seen = self.data.value }
            }
        }

        XCTAssertEqual(data.value, seen)
        XCTAssertEqual(0, one().0)
        XCTAssertEqual(0, one().1)
        XCTAssertEqual(0, one().2)

        let handle = composition.setObserver(observer1)
        data.value += 1
        expectChanges()

        // It is valid for these to be any mutable of ;3 > 0
        XCTAssertGreaterThan(one().0, 0)
        XCTAssertEqual(one().0, one().1)
        XCTAssertEqual(3, one().2)

        guard let subComposition = subcompositions.first(where: { $0 !== composition }) else { return XCTFail() }
        let subcomposeHandle = subComposition.setObserver(observer2)

        data.value += 1
        expectChanges()

        // It is valid for these to be any mutable of 2 > 0
        XCTAssertGreaterThan(two().0, 0)
        XCTAssertEqual(two().0, two().1)
        let firstBeginCountTwo = two().0

        let middleCountOne = one().0
        handle.dispose()
        data.value += 1
        expectChanges()

        // Changes for the parent have stopped
        XCTAssertEqual(middleCountOne, one().0)
        XCTAssertEqual(middleCountOne, one().1)

        // but changes for the sub-compositions have not
        XCTAssertGreaterThan(two().0, firstBeginCountTwo)
        XCTAssertEqual(two().0, two().1)
        let middleCountTwo = two().0

        // Restart the main observer
        let handle2 = composition.setObserver(observer1)
        data.value += 1
        expectChanges()

        XCTAssertGreaterThan(one().0, middleCountOne)
        XCTAssertGreaterThan(two().0, middleCountTwo)

        let penultimateCountOne = one().0
        let lastCountTwo = two().0

        // Dispose the subcompose observer
        subcomposeHandle.dispose()
        data.value += 1
        expectChanges()

        // Assert that we are no longer receiving changes sent to observer2
        XCTAssertEqual(lastCountTwo, two().0)

        // But we are for observer1 and it receives the sub-composition changes.
        XCTAssertGreaterThanOrEqual(one().0, penultimateCountOne + 3)
        let lastCountOne = one().0

        handle2.dispose()
        data.value += 1
        expectChanges()

        // Assert no are sent.
        XCTAssertEqual(lastCountOne, one().0)
        XCTAssertEqual(lastCountTwo, two().0)
    }

    func testObserveComposition_observeSubcompose_replaced() {
        var seen = data.value
        compose {
            Text("Root: \(self.data.value)")

            TestSubcomposition { seen = self.data.value }
        }

        let (observer1, one) = counting()
        composition.setObserver(observer1)
        data.value += 1
        expectChanges()

        XCTAssertEqual(data.value, seen)
        XCTAssertEqual(2, one().2)
        let lastBeginCountOne = one().0

        // Replace the root observer without disposing the first one.
        let (observer2, two) = counting()
        composition.setObserver(observer2)
        data.value += 1
        expectChanges()

        XCTAssertEqual(data.value, seen)
        XCTAssertEqual(lastBeginCountOne, one().0)
        XCTAssertEqual(2, two().2)
    }

    func testObserveComposition_insertMovableContent() {
        var depth = 0
        var scopeEventsOutsideComposition = 0, begins = 0
        let observer = Observer()
        observer.begin = { _ in depth += 1; begins += 1 }
        observer.end = { _ in depth -= 1 }
        observer.enter = { _ in if depth == 0 { scopeEventsOutsideComposition += 1 } }
        observer.exit = { _ in if depth == 0 { scopeEventsOutsideComposition += 1 } }

        let content = movableContentOf { Text("Movable") }
        let inSubcomposition = mutableStateOf(false)

        composition.setObserver(observer)
        compose {
            if !inSubcomposition.value { content() }
            ViewSubcomposition { if inSubcomposition.value { content() } }
        }

        // Moving the content into the subcomposition inserts it with insertMovableContent, which
        // must report its scopes between onBeginComposition and onEndComposition.
        inSubcomposition.value = true
        let before = begins
        expectChanges()

        XCTAssertGreaterThan(begins, before, "the observer heard of the move")
        XCTAssertEqual(0, depth)
        XCTAssertEqual(0, scopeEventsOutsideComposition)
    }

    func testObserveDataChanges() {
        let data = (0..<4).map { _ in mutableStateOf(0) }
        var expectedScopes = [RecomposeScope?](repeating: nil, count: 4)

        compose {
            for i in data.indices {
                key(i) {
                    Composable {
                        Text("Data \(data[i].value)")
                        expectedScopes[i] = currentRecomposeScope
                    }
                }
            }
        }

        validate { v in for state in data { v.Text("Data \(state.value)") } }

        // Validate that the scopes are unique
        XCTAssertEqual(4, Set(expectedScopes.compactMap { $0.map(ObjectIdentifier.init) }).count)

        func index(_ scope: RecomposeScope) -> Int { expectedScopes.firstIndex { $0 === scope } ?? -1 }
        func changes(_ indexes: Int...) {
            var validated: [Int] = []
            var invalidations: [Int: ObjectIdentifier] = [:]
            var reads: [Int: ObjectIdentifier] = [:]
            let observer = Observer()
            observer.enter = { validated.append(index($0)) }
            observer.read = { reads[index($0)] = ObjectIdentifier($1) }
            observer.invalidated = { invalidations[index($0)] = $1 as? ObjectIdentifier }
            let handle = composition.setObserver(observer)
            for i in indexes { data[i].value += 1 }
            expectChanges()
            XCTAssertEqual(indexes, validated)
            XCTAssertEqual(Set(indexes), Set(reads.keys), "every read was reported")
            XCTAssertEqual(Set(indexes), Set(invalidations.keys), "every invalidation was reported")

            for (i, v) in reads {
                XCTAssertTrue(indexes.contains(i))
                if indexes.contains(i) { XCTAssertEqual(ObjectIdentifier(data[i]), v) }
            }

            for (i, v) in invalidations {
                XCTAssertTrue(indexes.contains(i))
                if indexes.contains(i) { XCTAssertEqual(ObjectIdentifier(data[i]), v) }
            }

            handle.dispose()
        }

        changes(0)
        changes(1)
        changes(2)
        changes(3)
        changes(0, 1)
        changes(0, 2)
        changes(0, 3)
        changes(1, 2)
        changes(1, 3)
        changes(2, 3)
        changes(0, 1, 2)
        changes(0, 1, 3)
        changes(0, 2, 3)
        changes(1, 2, 3)
        changes(0, 1, 2, 3)
    }

    func testNestedScopeObservations() {
        var result: [String] = []
        var invalidations: [ObjectIdentifier: Int] = [:]
        let state = mutableStateOf("text")
        let observer = Observer()
        observer.begin = { _ in result.append("begin") }
        observer.end = { _ in result.append("end") }
        observer.enter = { scope in
            result.append("enter" + (invalidations[ObjectIdentifier(scope)].map { " \($0)" } ?? ""))
        }
        observer.exit = { _ in result.append("exit") }
        observer.read = { _, _ in result.append("read") }
        observer.disposed = { _ in result.append("dispose") }
        observer.invalidated = { scope, value in
            invalidations[ObjectIdentifier(scope), default: 0] += 1
            result.append("invalidate " + (value as? ObjectIdentifier == ObjectIdentifier(state) ? "state" : "?"))
        }

        composition.setObserver(observer)
        compose { Wrapper { Text(state.value) } }

        validate { $0.Text(state.value) }

        XCTAssertEqual(["begin", "enter", "enter", "enter", "read", "exit", "exit", "exit", "end"], result)

        result = []

        state.value = "text2"
        advance()

        XCTAssertEqual(["invalidate state", "begin", "enter 1", "read", "exit", "end"], result)

        revalidate()
    }

    func testReplaceObserverDuringComposition() {
        let first = mutableStateOf(0)
        let second = mutableStateOf(0)
        let firstObserver = ReadObserver()
        let secondObserver = ReadObserver()
        var replaceObserver = false

        compose {
            Text("\(first.value)")
            if replaceObserver {
                self.composition.setObserver(secondObserver)
            }
            Text("\(second.value)")
        }

        composition.setObserver(firstObserver)

        let expectedReads = [ObjectIdentifier(first), ObjectIdentifier(second)]

        // Replace the observer in the middle of the pass. The observer is resolved once per pass,
        // so reads after the replacement are still reported to the first observer.
        replaceObserver = true
        first.value += 1
        second.value += 1
        expectChanges()

        XCTAssertEqual(expectedReads, firstObserver.reads)
        XCTAssertEqual([], secondObserver.reads)
        XCTAssertEqual(0, secondObserver.scopeEvents)

        // The replacement takes effect on the next pass.
        replaceObserver = false
        first.value += 1
        second.value += 1
        expectChanges()

        XCTAssertEqual(expectedReads, firstObserver.reads)
        XCTAssertEqual(expectedReads, secondObserver.reads)
    }

    func testSetObserverDuringComposition() {
        let first = mutableStateOf(0)
        let second = mutableStateOf(0)
        let observer = ReadObserver()
        var setObserver = false

        compose {
            Text("\(first.value)")
            if setObserver {
                self.composition.setObserver(observer)
            }
            Text("\(second.value)")
        }

        // Set the observer in the middle of a pass that started without one. It takes effect on
        // the next pass.
        setObserver = true
        first.value += 1
        second.value += 1
        expectChanges()

        XCTAssertEqual([], observer.reads)
        XCTAssertEqual(0, observer.scopeEvents)

        setObserver = false
        first.value += 1
        second.value += 1
        expectChanges()

        XCTAssertEqual([ObjectIdentifier(first), ObjectIdentifier(second)], observer.reads)
    }
}
