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

/// Compose's LazyLayoutKeyIndexMap: which item has a key, and which key an item has.
public protocol LazyLayoutKeyIndexMap {
    /// -1 when no item it knows has the key.
    func getIndex(_ key: AnyHashable) -> Int
    /// nil when it doesn't know the item.
    func getKey(_ index: Int) -> AnyHashable?
}

/// Compose's `LazyLayoutKeyIndexMap(itemIndexRange, intervalContent)`: knows the items of the range only, for a list may be long.
public func lazyLayoutKeyIndexMap<I: LazyLayoutInterval>(_ itemIndexRange: Range<Int>, _ intervalContent: LazyLayoutIntervalContent<I>) -> LazyLayoutKeyIndexMap {
    NearestRangeKeyIndexMap(itemIndexRange, intervalContent.intervals)
}

final class NearestRangeKeyIndexMap: LazyLayoutKeyIndexMap {
    private var map: [AnyHashable: Int] = [:]
    private var keys: [AnyHashable] = []
    private let keysStartIndex: Int
    init<I: LazyLayoutInterval>(_ nearestRange: Range<Int>, _ list: IntervalList<I>) {
        let first = nearestRange.lowerBound, last = min(nearestRange.upperBound, list.size) - 1
        precondition(first >= 0, "negative nearestRange.first")
        keysStartIndex = first
        guard last >= first else { return }
        map.reserveCapacity(last - first + 1); keys.reserveCapacity(last - first + 1)
        list.forEach(fromIndex: first, toIndex: last) { run in
            let factory = run.value.key
            for i in max(first, run.startIndex)...min(last, run.startIndex + run.size - 1) {
                let key = factory?(i - run.startIndex) ?? getDefaultLazyLayoutKey(i)
                map[key] = i; keys.append(key)
            }
        }
    }
    func getIndex(_ key: AnyHashable) -> Int { map[key] ?? -1 }
    func getKey(_ index: Int) -> AnyHashable? { keys.indices.contains(index - keysStartIndex) ? keys[index - keysStartIndex] : nil }
}
#endif
