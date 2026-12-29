/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux) || os(WASI)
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
/// The elements lie in memory of its own and move as one block, whatever they are: nothing is counted or copied one by one.
final class GapArray<Element>: RandomAccessCollection, MutableCollection {
    // Nothing reaches these while they change, so Swift needn't check that at each access.
    @exclusivity(unchecked) private var storage: UnsafeMutablePointer<Element>
    @exclusivity(unchecked) private var capacity: Int
    @exclusivity(unchecked) private var gapStart = 0
    @exclusivity(unchecked) private var gapEnd = 0

    init() { storage = .allocate(capacity: 0); capacity = 0 }

    convenience init<S: Sequence>(_ elements: S) where S.Element == Element {
        self.init()
        insert(contentsOf: Array(elements), at: 0)
    }

    deinit {
        removeAll()
        storage.deallocate()
    }

    private var gapLength: Int { gapEnd - gapStart }

    var startIndex: Int { 0 }
    var endIndex: Int { capacity - gapLength }

    @inline(__always) private func physical(_ i: Int) -> Int {
        precondition(i >= 0 && i < capacity - gapLength, "GapArray index out of range")
        return i < gapStart ? i : i + gapLength
    }

    subscript(position: Int) -> Element {
        get { storage[physical(position)] }
        set { storage[physical(position)] = newValue }
        _modify { yield &storage[physical(position)] }
    }

    private func moveGap(to i: Int) {
        let g = gapLength
        if g > 0 {
            if i < gapStart {
                (storage + i + g).moveInitialize(from: storage + i, count: gapStart - i)
            } else if i > gapStart {
                (storage + gapStart).moveInitialize(from: storage + gapEnd, count: i - gapStart)
            }
        }
        gapStart = i
        gapEnd = i + g
    }

    private func ensureGap(_ n: Int) {
        guard gapLength < n else { return }
        let count = endIndex
        let larger = Swift.max(capacity * 2, count + n, 16)
        let grown = UnsafeMutablePointer<Element>.allocate(capacity: larger)
        let end = gapStart + (larger - count)
        grown.moveInitialize(from: storage, count: gapStart)
        (grown + end).moveInitialize(from: storage + gapEnd, count: capacity - gapEnd)
        storage.deallocate()
        storage = grown; capacity = larger; gapEnd = end
    }

    /// Makes room for `n` more elements at once, so a run of inserts doesn't grow the storage step by step.
    func reserveGap(_ n: Int) { ensureGap(n) }

    func insert(_ e: Element, at i: Int) {
        precondition(i >= 0 && i <= endIndex, "GapArray index out of range")
        if gapStart != i { moveGap(to: i) }
        if gapStart == gapEnd { ensureGap(1) }
        (storage + gapStart).initialize(to: e)
        gapStart += 1
    }

    func insert<C: Collection>(contentsOf elements: C, at i: Int) where C.Element == Element {
        let n = elements.count
        guard n > 0 else { return }
        precondition(i >= 0 && i <= endIndex, "GapArray index out of range")
        moveGap(to: i)
        ensureGap(n)
        for e in elements {
            (storage + gapStart).initialize(to: e)
            gapStart += 1
        }
    }

    func removeSubrange(_ r: Range<Int>) {
        guard !r.isEmpty else { return }
        precondition(r.lowerBound >= 0 && r.upperBound <= endIndex, "GapArray range out of range")
        // The gap grows from the side that it is nearer to.
        if gapStart >= r.upperBound {
            moveGap(to: r.upperBound)
            gapStart -= r.count
            (storage + gapStart).deinitialize(count: r.count)
        } else {
            moveGap(to: r.lowerBound)
            (storage + gapEnd).deinitialize(count: r.count)
            gapEnd += r.count
        }
    }

    /// Moves the `count` elements at `from` in front of the one at `to`, which is before them.
    func moveRange(from: Int, count n: Int, to: Int) {
        guard n > 0, to < from else { return }
        precondition(to >= 0 && from + n <= endIndex, "GapArray range out of range")
        if gapStart > to && gapStart < from + n { moveGap(to: to) }
        let base = storage + (gapStart <= to ? gapLength : 0)
        withUnsafeTemporaryAllocation(of: Element.self, capacity: n) { chunk in
            let c = chunk.baseAddress!
            c.moveInitialize(from: base + from, count: n)
            (base + to + n).moveInitialize(from: base + to, count: from - to)
            (base + to).moveInitialize(from: c, count: n)
        }
    }

    func removeAll() {
        storage.deinitialize(count: gapStart)
        (storage + gapEnd).deinitialize(count: capacity - gapEnd)
        gapStart = 0
        gapEnd = capacity
    }
}
