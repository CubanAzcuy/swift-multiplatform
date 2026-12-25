/*
 * Copyright 2023 The Android Open Source Project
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

/// Compose's LazyLayoutIntervalContent.Interval: how the items of one run get their keys and kinds, by their place in it.
public protocol LazyLayoutInterval {
    var key: ((Int) -> AnyHashable)? { get }
    var type: (Int) -> AnyHashable? { get }
}
public extension LazyLayoutInterval {
    var key: ((Int) -> AnyHashable)? { nil }
    var type: (Int) -> AnyHashable? { { _ in nil } }
}

/// Compose's LazyLayoutIntervalContent: the content of a lazy layout of your own that has a DSL with runs of items.
open class LazyLayoutIntervalContent<Interval: LazyLayoutInterval> {
    public init() {}
    open var intervals: IntervalList<Interval> { preconditionFailure("intervals has to be overridden") }
    public final var itemCount: Int { intervals.size }
    public final func getKey(_ index: Int) -> AnyHashable { withInterval(index) { i, c in c.key?(i) ?? getDefaultLazyLayoutKey(index) } }
    public final func getContentType(_ index: Int) -> AnyHashable? { withInterval(index) { i, c in c.type(i) } }
    /// Calls `block` with the run the item is in, and its place in that.
    public final func withInterval<R>(_ globalIndex: Int, _ block: (_ localIntervalIndex: Int, _ content: Interval) -> R) -> R {
        let i = intervals[globalIndex]
        return block(globalIndex - i.startIndex, i.value)
    }
}

/// Compose's `getDefaultLazyLayoutKey(index)`: the key of an item without one of its own.
public func getDefaultLazyLayoutKey(_ index: Int) -> AnyHashable { AnyHashable(DefaultLazyKey(index: index)) }
#endif
