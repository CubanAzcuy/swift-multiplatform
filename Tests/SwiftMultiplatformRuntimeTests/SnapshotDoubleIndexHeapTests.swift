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
// Modified for SwiftMultiplatform: translated to Swift (XCTest); Random(1377) is a seeded generator of our own.

import XCTest
@testable import SwiftMultiplatformRuntime

final class SnapshotDoubleIndexHeapTests: XCTestCase {
    private struct Random: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

    func testCanCreateADoubleIndexHeap() {
        let heap = SnapshotDoubleIndexHeap()
        XCTAssertEqual(0, heap.size)
    }

    func testCanAddAndRemoveNumbersInSequence() {
        var heap = SnapshotDoubleIndexHeap()
        var handles = [Int](repeating: 0, count: 100)
        for i in 0..<100 { handles[i] = heap.add(SnapshotId(i)) }
        for i in 0..<100 {
            XCTAssertEqual(SnapshotId(i), heap.lowestOrDefault(-1))
            heap.remove(handles[i])
        }
        XCTAssertEqual(0, heap.size)
    }

    func testCanInsertAndRemoveRandomNumbersWithDuplicate() {
        var heap = SnapshotDoubleIndexHeap()
        var random = Random(state: 1377)
        var toAdd = (0..<5000).map { _ in SnapshotId(Int.random(in: 0..<300, using: &random)) }
        var toRemove: [(value: SnapshotId, handle: Int)] = []

        while toAdd.count > 0 || toRemove.count > 0 {
            let shouldAdd = Int.random(in: 0..<(toAdd.count + toRemove.count), using: &random) < toAdd.count
            if shouldAdd {
                let indexToAdd = Int.random(in: 0..<toAdd.count, using: &random)
                let value = toAdd[indexToAdd]
                let handle = heap.add(value)
                toRemove.append((value, handle))
                toAdd.remove(at: indexToAdd)
            } else {
                let indexToRemove = Int.random(in: 0..<toRemove.count, using: &random)
                let (value, handle) = toRemove[indexToRemove]
                XCTAssertTrue(heap.lowestOrDefault(-1) <= value)
                heap.remove(handle)
                toRemove.remove(at: indexToRemove)
            }

            heap.validate()
            for (value, handle) in toRemove { heap.validateHandle(handle, value) }
            let lowestAdded = toRemove.reduce(400) { min($0, $1.value) }
            XCTAssertEqual(lowestAdded, heap.lowestOrDefault(400))
        }
    }
}
