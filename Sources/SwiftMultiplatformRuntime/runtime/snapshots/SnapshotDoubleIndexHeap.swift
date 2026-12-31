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
// Modified for SwiftMultiplatform: translated to Swift; snapshot ids are Int.

private let INITIAL_CAPACITY = 16

/// This is a tailored implementation of a double-index priority queue. The heap is a standard min-heap; `handles` maps a handle to the
/// position of its value in the heap, so a value is removed in O(log n) without searching for it.
struct SnapshotDoubleIndexHeap {
    private(set) var size = 0

    /// Heap ordered values.
    private var values = [SnapshotId](repeating: 0, count: INITIAL_CAPACITY)
    /// The handle of the value at the same position in `values`.
    private var index = [Int](repeating: 0, count: INITIAL_CAPACITY)
    /// The position of a handle's value; for a free handle, the next free one.
    private var handles = Array(1...INITIAL_CAPACITY)
    private var firstFreeHandle = 0

    /// The lowest value in the heap, or `defaultValue` when it is empty.
    func lowestOrDefault(_ defaultValue: SnapshotId = 0) -> SnapshotId { size > 0 ? values[0] : defaultValue }

    /// Adds `value` and returns the handle that removes it.
    mutating func add(_ value: SnapshotId) -> Int {
        ensure(size + 1)
        let i = size
        size += 1
        let handle = allocateHandle()
        values[i] = value
        index[i] = handle
        handles[handle] = i
        shiftUp(i)
        return handle
    }

    mutating func remove(_ handle: Int) {
        let i = handles[handle]
        swap(i, size - 1)
        size -= 1
        shiftUp(i)
        shiftDown(i)
        freeHandle(handle)
    }

    /// For tests.
    func validate() {
        for index in 1..<max(size, 1) {
            let parent = ((index + 1) >> 1) - 1
            precondition(values[parent] <= values[index], "Index \(index) is out of place")
        }
    }

    /// For tests.
    func validateHandle(_ handle: Int, _ value: SnapshotId) {
        let i = handles[handle]
        precondition(index[i] == handle, "Index for handle \(handle) is corrupted")
        precondition(values[i] == value, "Value for handle \(handle) was \(values[i]) but was supposed to be \(value)")
    }

    private mutating func shiftUp(_ index: Int) {
        let value = values[index]
        var current = index
        while current > 0 {
            let parent = ((current + 1) >> 1) - 1
            if values[parent] > value {
                swap(parent, current)
                current = parent
                continue
            }
            break
        }
    }

    private mutating func shiftDown(_ index: Int) {
        let half = size >> 1
        var current = index
        while current < half {
            let right = (current + 1) << 1
            let left = right - 1
            if right < size && values[right] < values[left] {
                if values[right] < values[current] {
                    swap(right, current)
                    current = right
                } else { return }
            } else if values[left] < values[current] {
                swap(left, current)
                current = left
            } else { return }
        }
    }

    private mutating func swap(_ a: Int, _ b: Int) {
        values.swapAt(a, b)
        let ia = index[a], ib = index[b]
        index[a] = ib
        index[b] = ia
        handles[ib] = a
        handles[ia] = b
    }

    private mutating func ensure(_ atLeast: Int) {
        let capacity = values.count
        if atLeast <= capacity { return }
        values += repeatElement(0, count: capacity)
        index += repeatElement(0, count: capacity)
    }

    private mutating func allocateHandle() -> Int {
        let capacity = handles.count
        if firstFreeHandle >= capacity { handles += (capacity + 1)...(capacity * 2) }
        let handle = firstFreeHandle
        firstFreeHandle = handles[firstFreeHandle]
        return handle
    }

    private mutating func freeHandle(_ handle: Int) {
        handles[handle] = firstFreeHandle
        firstFreeHandle = handle
    }
}
