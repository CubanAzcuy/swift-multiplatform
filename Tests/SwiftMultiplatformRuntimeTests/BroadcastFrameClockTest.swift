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
// Left out: locklessCancellation. It sends a frame on another thread while cancelling; our FrameClock is for the main thread only.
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
}
