/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Sizes are in points.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

/// What a cache window has to know about the layout it is for. For a grid an "item" is a line.
protocol CacheWindowScope: AnyObject {
    var totalItemsCount: Int { get }
    var visibleItemsCount: Int { get }
    var hasVisibleItems: Bool { get }
    var firstVisibleItemIndex: Int { get }
    var lastVisibleItemIndex: Int { get }
    var mainAxisViewportSize: CGFloat { get }
    /// How much of each lane's first item is scrolled away, and how far its last one reaches past the end.
    func updatePerLaneMainAxisExtraStartSpace(_ out: inout [CGFloat])
    func updatePerLaneMainAxisExtraEndSpace(_ out: inout [CGFloat])
    func updatePerLaneFirstVisibleItemIndex(_ out: inout [Int])
    func updatePerLaneLastVisibleItemIndexes(_ out: inout [Int])
    func schedulePrefetch(_ lane: Int, _ itemIndex: Int, _ onItemPrefetched: @escaping (CGFloat) -> Void) -> [PrefetchHandle]
    func getVisibleItemSize(_ i: Int) -> CGFloat
    func getVisibleItemIndex(_ i: Int) -> Int
    func getVisibleItemKey(_ i: Int) -> AnyHashable?
    func getVisibleItemLane(_ i: Int) -> Int
    func lastItemIndexInLine(_ currentItemIndex: Int) -> Int
    func getLastItemIndex() -> Int
    func getNextEndItemIndexInLane(_ lane: Int, _ currentItemIndex: Int) -> Int
    func getNextStartItemIndexInLane(_ lane: Int, _ currentItemIndex: Int) -> Int
    func isSpanItem(_ itemIndex: Int) -> Bool
}

extension CacheWindowScope {
    func getNextEndItemIndexInLane(_ lane: Int, _ currentItemIndex: Int) -> Int { currentItemIndex + 1 }
    func getNextStartItemIndexInLane(_ lane: Int, _ currentItemIndex: Int) -> Int { currentItemIndex - 1 }
    func isSpanItem(_ itemIndex: Int) -> Bool { false }
    func getVisibleItemLane(_ i: Int) -> Int { 0 }
}
#endif
