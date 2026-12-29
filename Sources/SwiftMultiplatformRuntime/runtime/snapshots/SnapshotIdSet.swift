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
// Modified for SwiftMultiplatform: the ids are SnapshotId (Int where it has 64 bits); an empty array stands for no ids below the bound; the operations are named as Swift's Set's
/// A bit set of snapshot ids, made for how they come: close together and rising. The 128 from `lowerBound` on are two words, so asking,
/// setting and clearing there cost a shift; the few older ones are a sorted array. A value: copying it copies no storage.
struct SnapshotIdSet {
    private var upperSet: UInt64 = 0
    private var lowerSet: UInt64 = 0
    private var lowerBound: SnapshotId = 0
    private var belowBound: [SnapshotId] = []

    static let empty = SnapshotIdSet()
    init() {}

    var isEmpty: Bool { lowerSet == 0 && upperSet == 0 && belowBound.isEmpty }

    @inline(__always)
    func contains(_ id: SnapshotId) -> Bool {
        let offset = id &- lowerBound
        if offset >= 0 {
            if offset < 64 { return lowerSet & (1 &<< offset) != 0 }
            if offset < 128 { return upperSet & (1 &<< (offset - 64)) != 0 }
            return false
        }
        return !belowBound.isEmpty && search(id).found
    }

    private func search(_ id: SnapshotId) -> (found: Bool, index: Int) {
        var low = 0, high = belowBound.count
        while low < high {
            let mid = (low + high) / 2
            if belowBound[mid] < id { low = mid + 1 } else { high = mid }
        }
        return (low < belowBound.count && belowBound[low] == id, low)
    }

    mutating func insert(_ id: SnapshotId) {
        let offset = id - lowerBound
        if offset >= 0, offset < 64 {
            lowerSet |= 1 << offset
        } else if offset >= 64, offset < 128 {
            upperSet |= 1 << (offset - 64)
        } else if offset >= 128 {
            if lowerSet == 0, upperSet == 0, belowBound.isEmpty {
                lowerBound = id / 64 * 64
                lowerSet = 1 << (id - lowerBound)
                return
            }
            // The window moves up: what falls out of it goes into the array.
            let target = (id / 64 - 1) * 64
            while lowerBound < target {
                if lowerSet != 0 { Self.forEach(lowerSet, from: lowerBound) { belowBound.append($0) } }
                if upperSet == 0 {
                    lowerBound = id / 64 * 64
                    lowerSet = 0
                    break
                }
                lowerSet = upperSet
                upperSet = 0
                lowerBound += 64
            }
            let new = id - lowerBound
            if new < 64 { lowerSet |= 1 << new } else { upperSet |= 1 << (new - 64) }
        } else {
            let (found, index) = search(id)
            if !found { belowBound.insert(id, at: index) }
        }
    }

    /// Every id of `range`.
    mutating func formUnion(_ range: Range<SnapshotId>) { for id in range { insert(id) } }

    mutating func remove(_ id: SnapshotId) {
        let offset = id - lowerBound
        if offset >= 0, offset < 64 {
            lowerSet &= ~(1 << offset)
        } else if offset >= 64, offset < 128 {
            upperSet &= ~(1 << (offset - 64))
        } else if offset < 0 {
            let (found, index) = search(id)
            if found { belowBound.remove(at: index) }
        }
    }

    /// Compose's andNot.
    mutating func subtract(_ ids: SnapshotIdSet) {
        if ids.isEmpty || isEmpty { return }
        if ids.lowerBound == lowerBound, ids.belowBound.isEmpty, belowBound.isEmpty {
            upperSet &= ~ids.upperSet
            lowerSet &= ~ids.lowerSet
        } else {
            ids.forEach { remove($0) }
        }
    }

    /// Compose's or.
    mutating func formUnion(_ ids: SnapshotIdSet) {
        if ids.isEmpty { return }
        if isEmpty { self = ids; return }
        if ids.lowerBound == lowerBound, ids.belowBound.isEmpty {
            upperSet |= ids.upperSet
            lowerSet |= ids.lowerSet
        } else if belowBound.isEmpty {
            var out = ids
            forEach { out.insert($0) }
            self = out
        } else {
            ids.forEach { insert($0) }
        }
    }

    func union(_ ids: SnapshotIdSet) -> SnapshotIdSet {
        var out = self
        out.formUnion(ids)
        return out
    }

    /// The smallest id, or `default` in an empty set.
    func lowest(_ default: SnapshotId) -> SnapshotId {
        if let first = belowBound.first { return first }
        if lowerSet != 0 { return lowerBound + SnapshotId(lowerSet.trailingZeroBitCount) }
        if upperSet != 0 { return lowerBound &+ 64 + SnapshotId(upperSet.trailingZeroBitCount) }
        return `default`
    }

    func forEach(_ body: (SnapshotId) -> Void) {
        for id in belowBound { body(id) }
        Self.forEach(lowerSet, from: lowerBound, body)
        Self.forEach(upperSet, from: lowerBound &+ 64, body)
    }

    private static func forEach(_ word: UInt64, from: SnapshotId, _ body: (SnapshotId) -> Void) {
        var left = word
        while left != 0 {
            body(from + SnapshotId(left.trailingZeroBitCount))
            left &= left - 1
        }
    }
}
