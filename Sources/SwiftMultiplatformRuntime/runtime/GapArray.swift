/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// Gap buffer with Array semantics (Compose's SlotTable keeps groups and slots in gap buffers).
///
/// The SlotWriter replays a pass's edits front to back, so consecutive inserts and removes happen at or
/// near the gap: each costs O(1) amortized plus the distance the gap moves, instead of a memmove of the
/// whole tail. Reads map a logical index past the gap with one compare.
/// Model + randomized test: Tools/AlgorithmCheck/gap_array.py.
struct GapArray<Element>: RandomAccessCollection, MutableCollection {
    private var storage: [Element?] = []
    private var gapStart = 0
    private var gapEnd = 0

    init() {}

    init<S: Sequence>(_ elements: S) where S.Element == Element {
        storage = elements.map { Optional($0) }
    }

    private var gapLength: Int { gapEnd - gapStart }

    var startIndex: Int { 0 }
    var endIndex: Int { storage.count - gapLength }

    @inline(__always) private func physical(_ i: Int) -> Int { i < gapStart ? i : i + gapLength }

    subscript(position: Int) -> Element {
        get { storage[physical(position)]! }
        set { storage[physical(position)] = newValue }
    }

    private mutating func moveGap(to i: Int) {
        let g = gapLength
        if g == 0 {                     // nothing to shift; copy-then-clear would erase elements
            gapStart = i
            gapEnd = i
            return
        }
        if i < gapStart {
            var k = gapStart - 1
            while k >= i {
                storage[k + g] = storage[k]
                storage[k] = nil
                k -= 1
            }
        } else if i > gapStart {
            for k in gapEnd..<(i + g) {
                storage[k - g] = storage[k]
                storage[k] = nil
            }
        }
        gapStart = i
        gapEnd = i + g
    }

    private mutating func ensureGap(_ n: Int) {
        guard gapLength < n else { return }
        let count = endIndex
        let capacity = Swift.max(storage.count * 2, count + n, 16)
        var grown: [Element?] = []
        grown.reserveCapacity(capacity)
        grown.append(contentsOf: storage[0..<gapStart])
        grown.append(contentsOf: repeatElement(nil, count: capacity - count))
        grown.append(contentsOf: storage[gapEnd...])
        gapEnd = gapStart + (capacity - count)
        storage = grown
    }

    /// Makes room for `n` more elements at once, so a run of inserts doesn't grow the storage step by step.
    mutating func reserveGap(_ n: Int) { ensureGap(n) }

    mutating func insert(_ e: Element, at i: Int) {
        if gapStart != i { moveGap(to: i) }
        if gapStart == gapEnd { ensureGap(1) }
        storage[gapStart] = e
        gapStart += 1
    }

    mutating func insert<C: Collection>(contentsOf elements: C, at i: Int) where C.Element == Element {
        let n = elements.count
        guard n > 0 else { return }
        moveGap(to: i)
        ensureGap(n)
        var k = gapStart
        for e in elements {
            storage[k] = e
            k += 1
        }
        gapStart += n
    }

    mutating func removeSubrange(_ r: Range<Int>) {
        guard !r.isEmpty else { return }
        moveGap(to: r.lowerBound)
        for k in gapEnd..<(gapEnd + r.count) { storage[k] = nil }
        gapEnd += r.count
    }

    mutating func removeAll() {
        storage.removeAll()
        gapStart = 0
        gapEnd = 0
    }

    /// Releases unused capacity (after a large removal), keeping the gap at the end.
    mutating func trim() {
        let compact = Array(self)
        storage = compact.map { Optional($0) }
        gapStart = storage.count
        gapEnd = storage.count
    }
}
