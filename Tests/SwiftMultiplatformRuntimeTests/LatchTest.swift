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

private actor Finished { private(set) var count = 0; func add() { count += 1 } }

@MainActor
final class LatchTest: XCTestCase {
    private func awaiter(_ latch: Latch, _ finished: Finished) async -> Task<Void, Error> {
        let task = Task { @MainActor in
            try await latch.await()
            await finished.add()
        }
        for _ in 0..<20 { await Task.yield() }
        return task
    }

    func testOpenDoesntSuspend() async {
        let latch = Latch()
        XCTAssertTrue(latch.isOpen, "latch open after construction")

        let finished = Finished()
        _ = await awaiter(latch, finished)
        let count = await finished.count
        XCTAssertEqual(1, count, "await did not suspend")
    }

    func testClosedSuspendsReleasesAll() async throws {
        let latch = Latch()
        latch.closeLatch()
        XCTAssertFalse(latch.isOpen, "latch.isOpen after close")

        let finished = Finished()
        var awaiters: [Task<Void, Error>] = []
        for _ in 1...5 { awaiters.append(await awaiter(latch, finished)) }
        var count = await finished.count
        XCTAssertEqual(0, count, "all awaiters still active")

        latch.openLatch()
        for a in awaiters { try await a.value }
        count = await finished.count
        XCTAssertEqual(5, count)
    }
}
