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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's BroadcastFrameClockTest.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

@MainActor
final class BroadcastFrameClockTest: XCTestCase {
    private func awaiter(_ clock: BroadcastFrameClock) async -> Task<Int64, Error> {
        let task = Task { @MainActor in try await clock.awaitFrame { $0 } }
        for _ in 0..<10 { await Task.yield() }
        return task
    }

    private func assertAwaiterCancelled(_ name: String, _ awaiter: Task<Int64, Error>) async {
        do {
            _ = try await awaiter.value
            XCTFail("\(name) threw CancellationError")
        } catch { XCTAssertTrue(error is CancellationError, "\(name) threw CancellationError") }
    }

    func testSendAndReceiveFrames() async throws {
        let clock = BroadcastFrameClock()

        let frameAwaiter = await awaiter(clock)

        clock.sendFrame(1)
        let time = try await frameAwaiter.value
        XCTAssertEqual(1, time, "awaiter frame time")
    }

    func testCancellingOneAwaiterLeavesTheOthersWaiting() async throws {
        let clock = BroadcastFrameClock()
        let gone = await awaiter(clock), stays = await awaiter(clock)
        gone.cancel()
        await assertAwaiterCancelled("cancelled awaiter", gone)
        clock.sendFrame(7)
        let time = try await stays.value
        XCTAssertEqual(7, time)
    }

    func testCancelClock() async {
        let clock = BroadcastFrameClock()
        let frameAwaiter = await awaiter(clock)

        clock.cancel()

        await assertAwaiterCancelled("awaiter", frameAwaiter)
        await assertAwaiterCancelled("late awaiter", await awaiter(clock))
    }

    func testFailClockWhenNewAwaitersNotified() async {
        let clock = BroadcastFrameClock()
        clock.onAwaiterAdded = { [unowned clock] in clock.cancel(CancellationError()) }

        let failingAwaiter = await awaiter(clock)
        await assertAwaiterCancelled("failingAwaiter", failingAwaiter)

        let lateAwaiter = await awaiter(clock)
        await assertAwaiterCancelled("lateAwaiter", lateAwaiter)
    }

    #if !os(WASI)   // wasm: needs a second thread and DispatchSemaphore
    /// Google's locklessCancellation: while a frame runs on another thread nothing here waits for it. The blocks of our `awaitFrame`
    /// belong to the main thread, so what runs over there is a plain `withFrameNanos`, and the one cancelled came after it.
    func testLocklessCancellation() async {
        let clock = BroadcastFrameClock(), started = DispatchSemaphore(value: 0), goOn = DispatchSemaphore(value: 0), ended = DispatchSemaphore(value: 0)
        clock.withFrameNanos { _ in started.signal(); goOn.wait() }
        DispatchQueue.global().async { clock.sendFrame(1); ended.signal() }
        waitFor(started)
        XCTAssertFalse(clock.hasAwaiters, "the frame has taken the one that waited")
        let cancelling = await awaiter(clock)
        XCTAssertTrue(clock.hasAwaiters, "a new one waits for the next frame, during this one")
        cancelling.cancel()
        await assertAwaiterCancelled("cancelled during the frame", cancelling)
        XCTAssertFalse(clock.hasAwaiters)
        clock.withFrameNanos { _ in }
        XCTAssertTrue(clock.hasAwaiters)
        clock.cancel()
        goOn.signal(); waitFor(ended)
    }
    private func waitFor(_ s: DispatchSemaphore) { XCTAssertEqual(s.wait(timeout: .now() + 10), .success) }

    /// Many threads that wait and cancel while frames are sent: every one runs at most once and none is left behind.
    func testManyThreadsAddWhileFramesAreSent() {
        final class Count: @unchecked Sendable { let lock = NSLock(); var n = 0; func add() { lock.withLock { n += 1 } } }
        let clock = BroadcastFrameClock(), ran = Count(), group = DispatchGroup()
        for _ in 0..<4 { DispatchQueue.global().async(group: group) { for _ in 0..<2000 { clock.withFrameNanos { _ in ran.add() } } } }
        for i in 0..<500 { clock.sendFrame(Int64(i)) }
        group.wait()
        clock.sendFrame(1000)
        XCTAssertEqual(ran.n, 8000); XCTAssertFalse(clock.hasAwaiters)
    }
    #endif
}
