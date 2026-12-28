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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's CollectAsStateTests.kt. A StateFlow is a
// CurrentValueSubject here, a Flow an AsyncStream (an object around it, so that it can be told from another).
import XCTest
#if canImport(Combine)
import Combine
#endif
@testable import SwiftMultiplatformRuntime

private final class Flow: AsyncSequence, Sendable {
    let stream: @Sendable () -> AsyncStream<String>
    init(_ stream: @escaping @Sendable () -> AsyncStream<String>) { self.stream = stream }
    func makeAsyncIterator() -> AsyncStream<String>.AsyncIterator { stream().makeAsyncIterator() }
}

private func flowOf(_ value: String, _ emitted: @escaping @Sendable () -> Void = {}) -> Flow {
    Flow { AsyncStream { emitted(); $0.yield(value); $0.finish() } }
}

private final class People: Equatable, CustomStringConvertible {
    let names = ["Alice", "Bob"]
    var description: String { "\(names)" }
    var id: String { "\(ObjectIdentifier(self).hashValue)" }
    static func == (a: People, b: People) -> Bool { a.names == b.names }
}

private final class Emitted: @unchecked Sendable { var value = false }

@MainActor
final class CollectAsStateTests: CompositionTestCase {
    /// Not Google's: an AsyncStream can't be told from another one, so the caller names what it depends on.
    func testAKeyRestartsAStream() async {
        let id = mutableStateOf(1)
        compose {
            let n = id.value
            Text(collectAsState(AsyncStream<String> { $0.yield("stream \(n)") }, initial: "none", key: n))
        }
        await advanceTime(by: 100)
        expectChanges()
        validate { $0.Text("stream 1") }
        id.value = 2
        expectChanges()
        await advanceTime(by: 100)
        expectChanges()
        validate { $0.Text("stream 2") }
    }
#if canImport(Combine)
    func testStateFlow_collectAsState() async {
        let stateFlow = CurrentValueSubject<String, Never>("initial")
        compose {
            let state = collectAsState(stateFlow)
            Text(state)
        }

        validate { $0.Text("initial") }

        stateFlow.value = "updated"
        await advanceTime(by: 100)
        expectChanges()

        validate { $0.Text("updated") }
    }
#endif

    func testFlow_collectAsState() async {
        let flow = flowOf("updated")
        compose {
            let state = collectAsState(flow, initial: "initial")
            Text(state)
        }

        validate { $0.Text("initial") }

        await advanceTime(by: 100)
        expectChanges()

        validate { $0.Text("updated") }
    }

    func testFlow_collectAsState_restartsOnFlowChange() async {
        let flow1Emitted = Emitted()
        let flow1 = flowOf("flow 1") { flow1Emitted.value = true }
        let flow2Emitted = Emitted()
        let flow2 = flowOf("flow 2") { flow2Emitted.value = true }

        let currentFlow = mutableStateOf(flow1, policy: referentialEqualityPolicy())

        compose {
            let state = collectAsState(currentFlow.value, initial: "initial")
            Text(state)
        }

        await advanceTime(by: 100)
        expectChanges()
        validate { $0.Text("flow 1") }
        XCTAssertTrue(flow1Emitted.value)

        currentFlow.value = flow2
        expectChanges()

        await advanceTime(by: 100)
        expectChanges()
        validate { $0.Text("flow 2") }
        XCTAssertTrue(flow2Emitted.value)
    }

    /// A plain `AsyncStream`, not wrapped in a class.
    func testAnotherAsyncStreamIsCollected() async {
        let first = AsyncStream<String> { $0.yield("one") }, second = AsyncStream<String> { $0.yield("two") }
        let current = mutableStateOf(first, policy: neverEqualPolicy())
        compose { Text(collectAsState(current.value, initial: "initial")) }
        await advanceTime(by: 100)
        expectChanges()
        validate { $0.Text("one") }
        current.value = second
        advance()
        await advanceTime(by: 100)
        advance()
        XCTExpectFailure("058-19: an AsyncStream has no identity for sourceKey, so the first one is collected on") {
            validate { $0.Text("two") }
        }
    }

#if canImport(Combine)
    func testCollectAsState_mutationPolicy_referential() async {
        let people = People()
        let people2 = People()
        let stateFlow = CurrentValueSubject<People, Never>(people)
        var recompositions = 0
        compose {
            recompositions += 1
            let state = collectAsState(stateFlow, policy: referentialEqualityPolicy())
            Text("\(state)@\(state.id)")
        }

        validate { $0.Text("\(stateFlow.value)@\(stateFlow.value.id)") }

        stateFlow.value = people2
        advance()
        revalidate()
    }
#endif
}
