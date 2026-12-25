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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's IntervalList: runs of items, each with one value (what a DSL's `items(count)` was given). Made with MutableIntervalList.
public class IntervalList<T> {
    /// One run: `size` items from `startIndex` on.
    public struct Interval {
        public let startIndex: Int, size: Int, value: T
        init(startIndex: Int, size: Int, value: T) {
            precondition(startIndex >= 0, "startIndex should be >= 0"); precondition(size > 0, "size should be > 0")
            self.startIndex = startIndex; self.size = size; self.value = value
        }
        func contains(_ index: Int) -> Bool { index >= startIndex && index < startIndex + size }
    }
    final fileprivate(set) var intervals: [Interval] = []
    /// How many items there are in all.
    public final fileprivate(set) var size = 0
    private var lastInterval: Interval?
    fileprivate init() {}

    /// The run that item `index` is in.
    public final subscript(index: Int) -> Interval {
        checkIndexBounds(index)
        if let l = lastInterval, l.contains(index) { return l }
        let i = intervals[find(index)]
        lastInterval = i
        return i
    }
    /// Every run with items from `fromIndex` to `toIndex`, both included.
    public final func forEach(fromIndex: Int = 0, toIndex: Int? = nil, _ block: (Interval) -> Void) {
        let toIndex = toIndex ?? size - 1
        checkIndexBounds(fromIndex); checkIndexBounds(toIndex)
        precondition(toIndex >= fromIndex, "toIndex (\(toIndex)) should be not smaller than fromIndex (\(fromIndex))")
        var i = find(fromIndex), item = intervals[i].startIndex
        while item <= toIndex { block(intervals[i]); item += intervals[i].size; i += 1 }
    }
    private func find(_ index: Int) -> Int {
        var lo = 0, hi = intervals.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if intervals[mid].startIndex <= index { lo = mid } else { hi = mid - 1 }
        }
        return lo
    }
    private func checkIndexBounds(_ index: Int) { precondition(index >= 0 && index < size, "Index \(index), size \(size)") }
}

/// Compose's MutableIntervalList.
public final class MutableIntervalList<T>: IntervalList<T> {
    public override init() { super.init() }
    /// `size` more items with this value. None for 0.
    public func addInterval(size: Int, value: T) {
        precondition(size >= 0, "size should be >=0")
        if size == 0 { return }
        intervals.append(Interval(startIndex: self.size, size: size, value: value))
        self.size += size
    }
}
#endif
