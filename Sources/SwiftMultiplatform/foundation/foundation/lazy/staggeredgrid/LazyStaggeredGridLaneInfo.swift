/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; shift(by:) is ours.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The lane of each item around those on screen, and the gaps a full-line item left in the lanes: what brings the same lanes
/// back when the grid is scrolled toward its start.
final class LazyStaggeredGridLaneInfo {
    static let LaneUnset = -1
    static let LaneFullSpan = -2
    private static let MaxCapacity = 131_072

    private var anchor = 0
    private var lanes = [Int](repeating: 0, count: 16)      // lane + 1; 0 is unset
    private var spannedItems: [(index: Int, gaps: [CGFloat])] = []

    func setLane(_ itemIndex: Int, _ lane: Int) {
        guard itemIndex >= 0 else { return }
        ensureValidIndex(itemIndex)
        lanes[itemIndex - anchor] = lane + 1
    }

    func getLane(_ itemIndex: Int) -> Int {
        if itemIndex < lowerBound() || itemIndex >= upperBound() { return Self.LaneUnset }
        return lanes[itemIndex - anchor] - 1
    }

    func assignedToLane(_ itemIndex: Int, _ targetLane: Int) -> Bool {
        let lane = getLane(itemIndex)
        return lane == targetLane || lane == Self.LaneUnset || lane == Self.LaneFullSpan
    }

    func upperBound() -> Int { anchor + lanes.count }
    func lowerBound() -> Int { anchor }

    func reset() {
        for i in lanes.indices { lanes[i] = 0 }
        spannedItems.removeAll()
    }

    func findPreviousItemIndex(_ itemIndex: Int, _ targetLane: Int) -> Int {
        var i = itemIndex - 1
        while i >= 0 {
            if assignedToLane(i, targetLane) { return i }
            i -= 1
        }
        return -1
    }

    func findNextItemIndex(_ itemIndex: Int, _ targetLane: Int) -> Int {
        var i = itemIndex + 1
        while i < upperBound() {
            if assignedToLane(i, targetLane) { return i }
            i += 1
        }
        return upperBound()
    }

    func ensureValidIndex(_ requestedIndex: Int) {
        let requestedCapacity = requestedIndex - anchor
        if requestedCapacity >= 0 && requestedCapacity < Self.MaxCapacity {
            ensureCapacity(requestedCapacity + 1)
        } else {
            let oldAnchor = anchor
            anchor = max(requestedIndex - lanes.count / 2, 0)
            var delta = anchor - oldAnchor
            if delta >= 0 {
                if delta < lanes.count {
                    for i in 0..<(lanes.count - delta) { lanes[i] = lanes[i + delta] }
                }
                for i in max(0, lanes.count - delta)..<lanes.count { lanes[i] = 0 }
            } else {
                delta = -delta
                if lanes.count + delta < Self.MaxCapacity {
                    ensureCapacity(lanes.count + delta + 1, newOffset: delta)
                } else {
                    if delta < lanes.count {
                        for i in stride(from: lanes.count - delta - 1, through: 0, by: -1) { lanes[i + delta] = lanes[i] }
                    }
                    for i in 0..<min(lanes.count, delta) { lanes[i] = 0 }
                }
            }
        }
        while let first = spannedItems.first, first.index < lowerBound() { spannedItems.removeFirst() }
        while let last = spannedItems.last, last.index > upperBound() { spannedItems.removeLast() }
    }

    func setGaps(_ itemIndex: Int, _ gaps: [CGFloat]?) {
        let found = searchByIndex(itemIndex)
        if found < 0 {
            guard let gaps else { return }
            spannedItems.insert((itemIndex, gaps), at: -(found + 1))
        } else if let gaps {
            spannedItems[found].gaps = gaps
        } else {
            spannedItems.remove(at: found)
        }
    }

    func getGaps(_ itemIndex: Int) -> [CGFloat]? {
        let found = searchByIndex(itemIndex)
        return found >= 0 ? spannedItems[found].gaps : nil
    }

    /// Every item is `delta` further down the data: items were added or removed before all that is kept.
    func shift(by delta: Int) {
        var first = anchor + delta
        if first < 0 {
            let dropped = min(-first, lanes.count)
            lanes.removeFirst(dropped)
            lanes += [Int](repeating: 0, count: dropped)
            first = 0
        }
        anchor = first
        spannedItems = spannedItems.compactMap { $0.index + delta >= 0 ? ($0.index + delta, $0.gaps) : nil }
    }

    private func ensureCapacity(_ capacity: Int, newOffset: Int = 0) {
        let capacity = min(capacity, Self.MaxCapacity)
        if lanes.count < capacity {
            var newSize = lanes.count
            while newSize < capacity { newSize *= 2 }
            var grown = [Int](repeating: 0, count: newSize)
            grown.replaceSubrange(newOffset..<(newOffset + lanes.count), with: lanes)
            lanes = grown
        }
    }

    private func searchByIndex(_ index: Int) -> Int {
        var low = 0, high = spannedItems.count - 1
        while low <= high {
            let mid = (low + high) >> 1
            let cmp = spannedItems[mid].index - index
            if cmp < 0 { low = mid + 1 }
            else if cmp > 0 { high = mid - 1 }
            else { return mid }
        }
        return -(low + 1)
    }
}
#endif
