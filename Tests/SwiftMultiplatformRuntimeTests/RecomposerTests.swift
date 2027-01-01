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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's RecomposerTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class RecomposerTests: CompositionTestCase {
    /// Google's `runner`: the recomposer's own loop, in a task.
    @MainActor
    private func run(_ recomposer: Recomposer) -> (task: Task<Void, Never>, done: () -> Bool) {
        let done = Flag()
        let task = Task { @MainActor in
            await recomposer.runRecomposeAndApplyChanges()
            done.value = true
        }
        return (task, { done.value })
    }

    private final class Flag { var value = false }

    @MainActor
    private func wait(_ what: String, file: StaticString = #filePath, line: UInt = #line, until condition: () -> Bool) async {
        for _ in 0..<600 {
            if condition() { return }
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTFail("timed out waiting for \(what)", file: file, line: line)
    }

    private func composition(_ recomposer: Recomposer) -> Composition {
        Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: recomposer)
    }

    @MainActor
    func testRecomposerRecomposesWhileOpen() async {
        let own = Recomposer()
        let runner = run(own)
        let composition = composition(own)
        let state = mutableStateOf(0)
        var last = -1
        composition.setContent { last = state.value }
        XCTAssertEqual(0, last, "initial composition")
        try! Snapshot.withMutableSnapshot { state.value = 1 }
        await own.awaitIdle()
        await wait("recomposition") { last == 1 }
        own.close()
        await own.join()
        await wait("the runner") { runner.done() }
        try! Snapshot.withMutableSnapshot { state.value = 2 }
        XCTAssertEqual(.shutDown, own.currentState)
        XCTAssertEqual(1, last, "expected no recomposition by closed recomposer")
        composition.dispose()
    }

    @MainActor
    func testRecomposerRemainsOpenUntilEffectsJoin() async {
        let own = Recomposer()
        let runner = run(own)
        let composition = composition(own)
        let completer = Task<Void, Never> { try? await Task.sleep(nanoseconds: 100_000_000) }
        var ended = false
        composition.setContent {
            LaunchedEffect(0) { _ in
                await completer.value
                ended = true
            }
        }
        await own.awaitIdle()
        own.close()
        await own.awaitIdle()
        XCTAssertFalse(runner.done(), "runner is still active")
        await own.join()
        XCTAssertTrue(ended)
        XCTAssertEqual(.shutDown, own.currentState, "recomposer state")
        await wait("the runner") { runner.done() }
        composition.dispose()
    }

    // MARK: recomposition

    private final class Counter {
        private var counts: [String: Int] = [:]
        func inc(_ key: String) { counts[key, default: 0] += 1 }
        subscript(_ key: String) -> Int { counts[key] ?? 0 }
    }

    /// Google's `Trigger`.
    private final class Trigger {
        private let count = mutableStateOf(0)
        func subscribe() { _ = count.value }
        func recompose() { count.value += 1 }
    }

    func testRecomposition() {
        let counter = Counter()
        let triggers = [99: Trigger(), 100: Trigger(), 102: Trigger()]
        func B(_ id: Int) {
            // NonSkippableComposable
            Composable([NeverEqual()]) {
                counter.inc("\(id)")
                triggers[id]?.subscribe()
                Text("\(id)")
            }
        }
        func A() {
            Composable([NeverEqual()]) {
                counter.inc("A")
                triggers[99]?.subscribe()
                Linear { for id in 100...102 { key(id) { B(id) } } }
            }
        }
        func counts() -> [Int] { ["A", "100", "101", "102"].map { counter[$0] } }
        compose { A() }
        XCTAssertEqual([1, 1, 1, 1], counts())
        triggers[100]?.recompose()
        triggers[102]?.recompose()
        XCTAssertEqual([1, 1, 1, 1], counts())
        expectNoChanges()
        XCTAssertEqual([1, 2, 1, 2], counts())
        triggers[99]?.recompose()
        triggers[102]?.recompose()
        expectNoChanges()
        XCTAssertEqual([2, 3, 2, 3], counts())
    }

    func testInsertDuringRecomposition() {
        let includeA = mutableStateOf(false)
        let someState = mutableStateOf(0)
        let someOtherState = mutableStateOf(1)
        func B(_ value: Int) { Composable([value]) {} }
        func A() {
            Composable {
                B(someState.value)
                someState.value += 1
            }
        }
        func T() {
            Composable {
                TestSubcomposition {
                    _ = remember(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15) { 1 }
                    if includeA.value {
                        Wrap {
                            B(0)
                            B(someOtherState.value)
                            B(2)
                            B(3)
                            B(4)
                            A()
                        }
                    }
                }
            }
        }
        compose { T() }
        includeA.value = true
        advance(ignorePendingWork: true)
        someOtherState.value = 10
        advance(ignorePendingWork: true)
        advance(ignorePendingWork: true)
    }

    func testMultipleRecompose() {
        final class A {}
        let state1 = mutableStateOf(1), state2 = mutableStateOf(1)
        func use(_ i: Int) { Composable([i]) {} }
        func useA(_ a: A = A()) {
            Composable([a]) {
                XCTAssertNotNil(a as A?)
                use(state2.value)
            }
        }
        compose {
            Composable {
                use(state1.value)
                useA()
            }
        }
        state1.value = 2
        advance()
        state2.value = 2
        advance()
        advance()
    }

    func testSubcompositionDisposedInParent() {
        let state = mutableStateOf(true)
        compose {
            if state.value {
                TestSubcomposition { XCTAssertTrue(state.value, "Subcomposition should be disposed if state is false") }
            }
        }
        state.value = false
        advance()
    }

    func testReadDuringWithoutReadObservationDoesntCauseRecomposition() {
        let state = mutableStateOf(0)
        var recompositions = 0
        func use(_ i: Int) { Composable([i]) {} }
        compose {
            recompositions += 1
            use(Snapshot.withoutReadObservation { state.value })
        }
        XCTAssertEqual(1, recompositions)
        state.value += 1
        advance()
        XCTAssertEqual(1, recompositions)
    }

    /// Kotlin constructs one with a cancelled job; ours takes none, and a cancelled one must be usable so far as to exist.
    func testConstructRecomposerWithCancelledJob() {
        let own = Recomposer()
        own.cancel()
        XCTAssertEqual(.shutDown, own.currentState)
    }

    @MainActor
    func testCancelWithPendingInvalidations() async {
        let own = Recomposer()
        let runner = run(own)
        let one = composition(own), two = composition(own)
        let state = mutableStateOf(0)
        var lastOne = -1, lastTwo = -1
        one.setContent {
            lastOne = state.value
            LaunchedEffect(0) { _ in try? await Task.sleep(nanoseconds: 1_000_000_000) }
        }
        two.setContent {
            lastTwo = state.value
            LaunchedEffect(0) { _ in try? await Task.sleep(nanoseconds: 1_000_000_000) }
        }
        XCTAssertEqual(0, lastOne, "initial composition")
        XCTAssertEqual(0, lastTwo, "initial composition")
        await own.awaitIdle()
        try! Snapshot.withMutableSnapshot { state.value = 1 }
        own.cancel()
        await own.awaitIdle()
        await wait("the runner") { runner.done() }
        one.dispose()
        two.dispose()
    }

    func testStateChangesDuringApplyChangesAreNotifiedBeforeFrameFinished() {
        let count = mutableStateOf(0), countFromEffect = mutableStateOf(0)
        var applications: [Set<ObjectIdentifier>] = []
        var recompositions = 0
        func CountRecorder(_ n: Int) { Composable([n]) { SideEffect { countFromEffect.value = n } } }
        compose {
            recompositions += 1
            CountRecorder(count.value)
        }
        XCTAssertEqual(0, countFromEffect.value)
        XCTAssertEqual(1, recompositions)
        count.value = 1
        Snapshot.sendApplyNotifications()
        let handle = Snapshot.registerApplyObserver { applications.append($0) }
        defer { handle.dispose() }
        XCTAssertTrue(applications.isEmpty)
        // One frame: the write the effect made is told before the frame is over.
        XCTAssertTrue(recomposer.performRecompose())
        XCTAssertEqual(2, recompositions)
        XCTAssertEqual([[ObjectIdentifier(countFromEffect)]], applications)
    }

    /// The one helper that counts frames forces a single pass: here the default is used. Apple runs up to 8 passes in a frame,
    /// so what an effect writes is composed in the same frame; Android and Linux wait for the next one, as Compose does.
    func testPassesOfOneDefaultFrame() {
        let state = mutableStateOf(0)
        var composed = 0
        compose {
            composed += 1
            let v = state.value
            if v > 0 && v < 5 { SideEffect { state.value = v + 1 } }
        }
        state.value = 1
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        #if os(Android) || os(Linux) || os(WASI)
        XCTAssertEqual(2, composed)
        #else
        XCTAssertEqual(6, composed)
        #endif
    }

    @MainActor
    func testValidatePotentialDeadlock() async {
        let state = mutableIntStateOf(0)
        var writes = 0
        compose {
            for _ in 0..<200 { Text("This is some text: \(state.value)") }
            LaunchedEffect(0) { _ in
                while !Task.isCancelled {
                    await Task.detached {
                        state.value += 1
                        Snapshot.registerGlobalWriteObserver { _ in }.dispose()
                    }.value
                    writes += 1
                }
            }
            LaunchedEffect(1) { _ in
                while !Task.isCancelled {
                    _ = await withFrameNanos()
                    state.value += 1
                    Snapshot.sendApplyNotifications()
                }
            }
        }
        for frame in 0..<10 {
            state.value += 1
            await Task.yield()
            recomposer.frameClock.sendFrame(Int64(frame + 1) * 16_000_000)
            advance(ignorePendingWork: true)
        }
        XCTAssertGreaterThan(writes, 0, "the concurrent writer never ran")
    }

    @MainActor
    func testPausingTheFrameClockStopShouldBlockWithFrameNanos() async {
        let own = Recomposer()
        let runner = run(own)
        let composition = composition(own)
        let state = mutableStateOf(0)
        var lastNanos: Int64 = -1
        var lastState = -1
        composition.setContent {
            lastState = state.value
            LaunchedEffect(0) { _ in
                while !Task.isCancelled { lastNanos = await withFrameNanos() }
            }
        }
        XCTAssertEqual(state.value, lastState, "assume composition would have happened")
        await wait("first withFrameNanos") { lastNanos > 0 }
        let initial = lastNanos
        try! Snapshot.withMutableSnapshot { state.value += 1 }
        await wait("composition") { lastState == state.value && lastNanos > initial }
        own.pauseCompositionFrameClock()
        try? await Task.sleep(nanoseconds: 40_000_000)
        let atPause = lastNanos
        for _ in 0..<2 {
            // Only the clock is paused: a change is still composed.
            try! Snapshot.withMutableSnapshot { state.value += 1 }
            // Waits for the composition rather than a fixed time: a slow machine can take longer than 60 ms.
            await wait("composition while paused") { lastState == state.value }
            try? await Task.sleep(nanoseconds: 20_000_000)
            XCTAssertEqual(state.value, lastState, "expected composition didn't occur")
            XCTAssertEqual(atPause, lastNanos, "unexpected call to withFrameNanos")
        }
        own.resumeCompositionFrameClock()
        await wait("withFrameNanos after resume") { lastNanos > atPause && lastState == state.value }
        let afterResume = lastNanos
        try! Snapshot.withMutableSnapshot { state.value += 1 }
        await wait("composition after resume") { lastState == state.value && lastNanos > afterResume }
        composition.dispose()
        own.cancel()
        await own.awaitIdle()
        await wait("the runner") { runner.done() }
    }
}

/// A parameter that never equals the last one: the composable is not skipped.
private final class NeverEqualBox {}
private func NeverEqual() -> AnyObject { NeverEqualBox() }
