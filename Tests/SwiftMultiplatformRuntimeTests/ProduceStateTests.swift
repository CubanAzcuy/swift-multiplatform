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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's ProduceStateTests.kt. A Swift task hears of its
// cancellation when it next runs, so the disposal tests let the tasks run first.
import XCTest
@testable import SwiftMultiplatformRuntime

private final class People: Equatable, CustomStringConvertible {
    let names = ["Alice", "Bob"]
    var description: String { "\(names)" }
    var id: String { "\(ObjectIdentifier(self).hashValue)" }
    static func == (a: People, b: People) -> Bool { a.names == b.names }
}

@MainActor
final class ProduceStateTests: CompositionTestCase {
    func testProduceState_initialValue() async {
        compose {
            let state = produceState(initial: "initial") { _ in }
            Text(state)
        }

        validate { $0.Text("initial") }
    }

    func testProduceState_updates() async {
        recomposer.frameClock.isVirtual = true
        compose {
            let state = produceState(initial: "initial") { scope in
                try? await delay(99)
                scope.value = "updated"
            }
            Text(state)
        }

        validate { $0.Text("initial") }

        await advanceTime(by: 100)
        expectChanges()

        validate { $0.Text("updated") }
    }

    func testProduceState_restartsOnKeyChange() async {
        let key = mutableIntStateOf(0)
        var producerStarts = 0
        compose {
            let k = key.intValue
            let state = produceState(initial: "initial", k) { scope in
                producerStarts += 1
                scope.value = "key \(key.intValue)"
            }
            Text(state)
        }

        await advanceTime(by: 100)
        expectChanges()
        validate { $0.Text("key 0") }
        XCTAssertEqual(1, producerStarts)

        key.intValue += 1
        expectChanges()

        await advanceTime(by: 100)
        expectChanges()
        validate { $0.Text("key 1") }
        XCTAssertEqual(2, producerStarts)
    }

    #if !os(WASI)   // wasm: under WasmKit the executor sits out a long sleep before it runs what would cancel it
    func testProduceState_keyChangeCancelsTheOldProducer() async {
        let key = mutableIntStateOf(0)
        var ended: [Int] = []
        compose {
            let k = key.intValue
            _ = produceState(initial: "initial", k) { scope in await scope.awaitDispose { ended.append(k) } }
        }
        await runTasks()
        key.intValue = 1
        expectChanges()
        await runTasks()
        XCTAssertEqual(ended, [0])
    }
    #endif

    #if !os(WASI)   // wasm: under WasmKit the executor sits out a long sleep before it runs what would cancel it
    func testProduceState_cancelledOnDisposal() async {
        let show = mutableStateOf(true)
        var cancelled = false
        compose {
            if show.value {
                _ = produceState(initial: "initial") { scope in
                    await scope.awaitDispose {}
                    cancelled = true
                }
            }
        }
        await runTasks()
        XCTAssertFalse(cancelled)

        show.value = false
        expectChanges()
        await runTasks()

        XCTAssertTrue(cancelled)
    }
    #endif

    #if !os(WASI)   // wasm: under WasmKit the executor sits out a long sleep before it runs what would cancel it
    func testProduceState_awaitDispose() async {
        let show = mutableStateOf(true)
        var disposed = false
        compose {
            if show.value {
                _ = produceState(initial: "initial") { scope in await scope.awaitDispose { disposed = true } }
            }
        }
        await runTasks()

        show.value = false
        expectChanges()
        await runTasks()

        XCTAssertTrue(disposed)
    }
    #endif

    func testProduceState_mutationPolicy_referential() async {
        let people = People()
        let people2 = People()
        recomposer.frameClock.isVirtual = true
        compose {
            let state = produceState(initial: people, policy: referentialEqualityPolicy()) { scope in
                try? await delay(100)
                scope.value = people2
            }
            Text("\(state)@\(state.id)")
        }

        var expected = people
        validate { $0.Text("\(expected)@\(expected.id)") }

        await advanceTime(by: 100)
        advance()
        expected = people2
        revalidate()
    }
}
