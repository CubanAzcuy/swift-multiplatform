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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's LatchTest.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

// On the main actor, where the awaiting tasks run: yielding it is then enough for the count to be up to date.
@MainActor private final class Finished { private(set) var count = 0; func add() { count += 1 } }

@MainActor
final class LatchTest: XCTestCase {
    private func awaiter(_ latch: Latch, _ finished: Finished) async -> Task<Void, Error> {
        let task = Task { @MainActor in
            try await latch.await()
            finished.add()
        }
        for _ in 0..<20 { await Task.yield() }
        return task
    }

    func testOpenDoesntSuspend() async {
        let latch = Latch()
        XCTAssertTrue(latch.isOpen, "latch open after construction")

        let finished = Finished()
        _ = await awaiter(latch, finished)
        let count = finished.count
        XCTAssertEqual(1, count, "await did not suspend")
    }

    func testACancelledAwaiterIsLetGoAndTheOthersWaitOn() async throws {
        let latch = Latch()
        latch.closeLatch()
        let finished = Finished()
        let gone = await awaiter(latch, finished), stays = await awaiter(latch, finished)
        gone.cancel()
        do { try await gone.value; XCTFail("cancelled, yet it went on") } catch { XCTAssertTrue(error is CancellationError) }
        XCTAssertEqual(0, finished.count)
        latch.openLatch()
        try await stays.value
        XCTAssertEqual(1, finished.count)
    }

    func testClosedSuspendsReleasesAll() async throws {
        let latch = Latch()
        latch.closeLatch()
        XCTAssertFalse(latch.isOpen, "latch.isOpen after close")

        let finished = Finished()
        var awaiters: [Task<Void, Error>] = []
        for _ in 1...5 { awaiters.append(await awaiter(latch, finished)) }
        var count = finished.count
        XCTAssertEqual(0, count, "all awaiters still active")

        latch.openLatch()
        for a in awaiters { try await a.value }
        count = finished.count
        XCTAssertEqual(5, count)
    }
}
