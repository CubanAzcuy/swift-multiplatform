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
// Modified for SwiftMultiplatform: translated to Swift; sizes come from the host, offsets are fractional points.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// An item as the staggered grid measured it.
final class LazyStaggeredGridMeasuredItem {
    let index: Int
    let lane: Int
    let span: Int
    let mainAxisSize: CGFloat
    let mainAxisSizeWithSpacings: CGFloat
    var isVisible = true
    init(index: Int, lane: Int, span: Int, mainAxisSize: CGFloat, spacing: CGFloat) {
        self.index = index; self.lane = lane; self.span = span; self.mainAxisSize = mainAxisSize
        mainAxisSizeWithSpacings = max(0, mainAxisSize + spacing)
    }
}

struct LazyStaggeredGridMeasureResult {
    var firstVisibleItemIndices: [Int]
    var firstVisibleItemScrollOffsets: [CGFloat]
    /// The items in the viewport, by index, and where they start after the padding before the content.
    var visibleItems: [(item: LazyStaggeredGridMeasuredItem, offset: CGFloat)]
    /// Where each lane ends, and its last measured item.
    var currentItemOffsets: [CGFloat]
    var currentItemIndices: [Int]
    /// How far it moved toward higher indices.
    var movement: CGFloat
    /// How far the end of the content held it back.
    var scrolledBack: CGFloat
    var canScrollForward: Bool
}

/// Compose's measureStaggeredGrid: each lane keeps its own first item and offset, lanes are filled toward the start and then
/// toward the end, and a full-line item leaves gaps in the shorter lanes that are remembered for the way back.
struct LazyStaggeredGridMeasureContext {
    let laneInfo: LazyStaggeredGridLaneInfo
    let laneCount: Int
    let itemCount: Int
    let mainAxisAvailableSize: CGFloat
    let beforeContentPadding: CGFloat
    let afterContentPadding: CGFloat
    let mainAxisSpacing: CGFloat
    let isFullSpan: (Int) -> Bool
    /// The main size of an item in a lane, or across all of them.
    let measureSize: (_ index: Int, _ lane: Int, _ isFullSpan: Bool) -> CGFloat

    private typealias Item = LazyStaggeredGridMeasuredItem
    /// Below this two offsets are the same: they are sums of fractional sizes.
    private var slop: CGFloat { 0.01 }

    /// The items each lane starts with when the saved ones are of another number of lanes (the offsets likewise).
    func initialPosition(_ savedIndices: [Int], _ savedOffsets: [CGFloat]) -> (indices: [Int], offsets: [CGFloat]) {
        var indices = savedIndices, offsets = savedOffsets
        if savedIndices.count != laneCount {
            laneInfo.reset()
            indices = Array(repeating: 0, count: laneCount)
            for lane in 0..<laneCount {
                if lane < savedIndices.count && savedIndices[lane] != LazyStaggeredGridLaneInfo.LaneUnset {
                    indices[lane] = savedIndices[lane]
                } else {
                    indices[lane] = lane == 0 ? 0 : indices[0..<lane].max()! + 1
                }
                laneInfo.setLane(indices[lane], lane)
            }
        }
        if savedOffsets.count != laneCount {
            offsets = Array(repeating: 0, count: laneCount)
            for lane in 0..<laneCount {
                offsets[lane] = lane < savedOffsets.count ? savedOffsets[lane] : (lane == 0 ? 0 : offsets[lane - 1])
            }
        }
        return (indices, offsets)
    }

    /// Compose's fillNearestIndices: the items the lanes start with when `itemIndex` is scrolled to.
    func fillNearestIndices(_ itemIndex: Int) -> [Int] {
        if isFullSpan(itemIndex) { return Array(repeating: itemIndex, count: laneCount) }
        var indices = Array(repeating: 0, count: laneCount)
        laneInfo.ensureValidIndex(itemIndex + laneCount)
        let previousLane = laneInfo.getLane(itemIndex)
        let targetLaneIndex = previousLane < 0 ? 0 : min(previousLane, laneCount - 1)
        var currentItemIndex = itemIndex
        var lane = targetLaneIndex - 1
        while lane >= 0 {
            indices[lane] = laneInfo.findPreviousItemIndex(currentItemIndex, lane)
            if indices[lane] == LazyStaggeredGridLaneInfo.LaneUnset {
                for l in 0..<lane { indices[l] = -1 }
                break
            }
            currentItemIndex = indices[lane]
            lane -= 1
        }
        indices[targetLaneIndex] = itemIndex
        currentItemIndex = itemIndex
        for lane in (targetLaneIndex + 1)..<max(targetLaneIndex + 1, laneCount) {
            indices[lane] = laneInfo.findNextItemIndex(currentItemIndex, lane)
            currentItemIndex = indices[lane]
        }
        return indices
    }

    private func getSpanRange(_ itemIndex: Int, _ lane: Int) -> Range<Int> {
        isFullSpan(itemIndex) ? 0..<laneCount : lane..<(lane + 1)
    }
    private func laneInfoValue(_ range: Range<Int>) -> Int {
        range.count != 1 ? LazyStaggeredGridLaneInfo.LaneFullSpan : range.lowerBound
    }
    private func getAndMeasure(_ index: Int, _ range: Range<Int>) -> Item {
        let size = measureSize(index, range.lowerBound, range.count != 1)
        return Item(index: index, lane: range.lowerBound, span: range.count, mainAxisSize: size, spacing: mainAxisSpacing)
    }

    /// `scrollDelta`: Compose's sign, positive toward the start.
    func measure(scrollDelta initialScrollDelta: CGFloat, initialItemIndices: [Int], initialItemOffsets: [CGFloat],
                 scrollToBeConsumed: CGFloat, canRestartMeasure: Bool) -> LazyStaggeredGridMeasureResult {
        var scrollDelta = initialScrollDelta
        var firstItemIndices = initialItemIndices
        var firstItemOffsets = initialItemOffsets

        ensureIndicesInRange(&firstItemIndices)
        offsetBy(&firstItemOffsets, -scrollDelta)

        var measuredItems = [[Item]](repeating: [], count: laneCount)
        offsetBy(&firstItemOffsets, -beforeContentPadding)

        func hasSpaceBeforeFirst() -> Bool {
            for lane in firstItemIndices.indices
            where firstItemOffsets[lane] < max(-mainAxisSpacing, 0) - slop && firstItemIndices[lane] > 0 { return true }
            return false
        }

        // Up: items before the first ones, while a lane has room there.
        var laneToCheckForGaps = -1
        while hasSpaceBeforeFirst() {
            let laneIndex = indexOfMaxValue(firstItemIndices)
            let itemIndex = firstItemIndices[laneIndex]
            for i in firstItemOffsets.indices
            where firstItemIndices[i] != firstItemIndices[laneIndex] && firstItemOffsets[i] < firstItemOffsets[laneIndex] {
                firstItemOffsets[i] = firstItemOffsets[laneIndex]
            }
            let previousItemIndex = laneInfo.findPreviousItemIndex(itemIndex, laneIndex)
            if previousItemIndex < 0 {
                laneToCheckForGaps = laneIndex
                break
            }
            let spanRange = getSpanRange(previousItemIndex, laneIndex)
            laneInfo.setLane(previousItemIndex, laneInfoValue(spanRange))
            let measuredItem = getAndMeasure(previousItemIndex, spanRange)
            let offset = maxInRange(firstItemOffsets, spanRange)
            let gaps = spanRange.count != 1 ? laneInfo.getGaps(previousItemIndex) : nil
            for lane in spanRange {
                firstItemIndices[lane] = previousItemIndex
                let gap = gaps.map { lane < $0.count ? $0[lane] : 0 } ?? 0
                firstItemOffsets[lane] = offset + measuredItem.mainAxisSizeWithSpacings + gap
            }
        }

        // At the start the lanes line up; were they not, the grid is measured again from there.
        func misalignedStart(_ referenceLane: Int) -> Bool {
            for lane in firstItemIndices.indices
            where laneInfo.findPreviousItemIndex(firstItemIndices[lane], lane) == LazyStaggeredGridLaneInfo.LaneUnset
                && abs(firstItemOffsets[lane] - firstItemOffsets[referenceLane]) > slop { return true }
            for lane in firstItemIndices.indices
            where laneInfo.findPreviousItemIndex(firstItemIndices[lane], lane) != LazyStaggeredGridLaneInfo.LaneUnset
                && firstItemOffsets[lane] >= firstItemOffsets[referenceLane] - slop { return true }
            let firstItemLane = laneInfo.getLane(0)
            return firstItemLane > 0
        }

        let minOffset = -beforeContentPadding
        if firstItemOffsets[0] < minOffset {
            let notConsumedScrollDelta = minOffset - firstItemOffsets[0]
            offsetBy(&firstItemOffsets, notConsumedScrollDelta)
            scrollDelta -= notConsumedScrollDelta
        }
        offsetBy(&firstItemOffsets, beforeContentPadding)
        laneToCheckForGaps = laneToCheckForGaps == -1 ? firstItemIndices.firstIndex(of: 0) ?? -1 : laneToCheckForGaps
        if laneToCheckForGaps != -1 {
            let lane = laneToCheckForGaps
            if canRestartMeasure && misalignedStart(lane) {
                laneInfo.reset()
                return measure(scrollDelta: scrollDelta,
                               initialItemIndices: Array(repeating: -1, count: firstItemIndices.count),
                               initialItemOffsets: Array(repeating: firstItemOffsets[lane], count: firstItemOffsets.count),
                               scrollToBeConsumed: scrollToBeConsumed, canRestartMeasure: false)
            }
        }

        // Down: the first items, then more while a lane has room.
        var currentItemIndices = firstItemIndices
        var currentItemOffsets = firstItemOffsets.map { -$0 }
        let minVisibleOffset = minOffset + mainAxisSpacing
        let maxOffset = max(mainAxisAvailableSize + afterContentPadding, 0)

        var initialItemsMeasured = 0
        var initialLaneToMeasure = indexOfMinIndex(currentItemIndices, above: Int.min)
        while initialLaneToMeasure != -1 && initialItemsMeasured < laneCount {
            let itemIndex = currentItemIndices[initialLaneToMeasure]
            let laneIndex = initialLaneToMeasure
            initialLaneToMeasure = indexOfMinIndex(currentItemIndices, above: itemIndex)
            initialItemsMeasured += 1
            if itemIndex < 0 { continue }
            let spanRange = getSpanRange(itemIndex, laneIndex)
            let measuredItem = getAndMeasure(itemIndex, spanRange)
            laneInfo.setLane(itemIndex, laneInfoValue(spanRange))
            let offset = maxInRange(currentItemOffsets, spanRange)
            var gaps = spanRange.count != 1 ? laneInfo.getGaps(itemIndex) ?? Array(repeating: 0, count: laneCount) : nil
            if let g = gaps, g.count != laneCount { gaps = Array(repeating: 0, count: laneCount) }
            for lane in spanRange {
                gaps?[lane] = offset - currentItemOffsets[lane]
                currentItemOffsets[lane] = offset + measuredItem.mainAxisSizeWithSpacings
                currentItemIndices[lane] = itemIndex
                measuredItems[lane].append(measuredItem)
            }
            if offset < minVisibleOffset - slop && currentItemOffsets[spanRange.lowerBound] <= minVisibleOffset + slop {
                measuredItem.isVisible = false
            }
            if spanRange.count != 1 {
                laneInfo.setGaps(itemIndex, gaps)
                initialItemsMeasured = laneCount
            }
        }

        while currentItemOffsets.contains(where: { $0 < maxOffset - slop || $0 <= slop }) || measuredItems.allSatisfy(\.isEmpty) {
            let currentLaneIndex = indexOfMinValue(currentItemOffsets)
            let itemIndex = currentItemIndices.max()! + 1
            if itemIndex >= itemCount { break }
            let spanRange = getSpanRange(itemIndex, currentLaneIndex)
            laneInfo.setLane(itemIndex, laneInfoValue(spanRange))
            let measuredItem = getAndMeasure(itemIndex, spanRange)
            let offset = maxInRange(currentItemOffsets, spanRange)
            var gaps = spanRange.count != 1 ? Array<CGFloat>(repeating: 0, count: laneCount) : nil
            for lane in spanRange {
                gaps?[lane] = offset - currentItemOffsets[lane]
                currentItemIndices[lane] = itemIndex
                currentItemOffsets[lane] = offset + measuredItem.mainAxisSizeWithSpacings
                measuredItems[lane].append(measuredItem)
            }
            laneInfo.setGaps(itemIndex, gaps)
            if offset < minVisibleOffset - slop && currentItemOffsets[spanRange.lowerBound] <= minVisibleOffset + slop {
                measuredItem.isVisible = false
            }
        }

        for laneIndex in measuredItems.indices {
            var gone = 0
            while measuredItems[laneIndex].count - gone > 1 && !measuredItems[laneIndex][gone].isVisible {
                let item = measuredItems[laneIndex][gone]
                gone += 1
                let gaps = item.span != 1 ? laneInfo.getGaps(item.index) : nil
                firstItemOffsets[laneIndex] -= item.mainAxisSizeWithSpacings + (gaps.map { $0[laneIndex] } ?? 0)
            }
            measuredItems[laneIndex].removeFirst(gone)
            firstItemIndices[laneIndex] = measuredItems[laneIndex].first?.index ?? LazyStaggeredGridLaneInfo.LaneUnset
        }
        if currentItemIndices.contains(itemCount - 1) { offsetBy(&currentItemOffsets, -mainAxisSpacing) }

        // Back up: past the end, the content is held at the end.
        let preScrollBackScrollDelta = scrollDelta
        if currentItemOffsets.allSatisfy({ $0 < mainAxisAvailableSize - slop }) {
            let maxOffsetLane = indexOfMaxValue(currentItemOffsets)
            let toScrollBack = mainAxisAvailableSize - currentItemOffsets[maxOffsetLane]
            offsetBy(&firstItemOffsets, -toScrollBack)
            offsetBy(&currentItemOffsets, toScrollBack)
            var gapDetected = false
            while firstItemOffsets.contains(where: { $0 < beforeContentPadding - slop }) {
                var laneIndex = indexOfMinValue(firstItemOffsets)
                let nextLaneIndex = indexOfMaxValue(firstItemIndices)
                if laneIndex != nextLaneIndex {
                    if abs(firstItemOffsets[laneIndex] - firstItemOffsets[nextLaneIndex]) <= slop {
                        laneIndex = nextLaneIndex
                    } else {
                        gapDetected = true
                    }
                }
                let currentIndex = firstItemIndices[laneIndex] == -1 ? itemCount : firstItemIndices[laneIndex]
                let previousIndex = laneInfo.findPreviousItemIndex(currentIndex, laneIndex)
                if previousIndex < 0 {
                    if canRestartMeasure && (gapDetected || misalignedStart(laneIndex)) {
                        laneInfo.reset()
                        return measure(scrollDelta: scrollDelta,
                                       initialItemIndices: Array(repeating: -1, count: firstItemIndices.count),
                                       initialItemOffsets: Array(repeating: firstItemOffsets[laneIndex], count: firstItemOffsets.count),
                                       scrollToBeConsumed: scrollToBeConsumed, canRestartMeasure: false)
                    }
                    break
                }
                let spanRange = getSpanRange(previousIndex, laneIndex)
                laneInfo.setLane(previousIndex, laneInfoValue(spanRange))
                let measuredItem = getAndMeasure(previousIndex, spanRange)
                let offset = maxInRange(firstItemOffsets, spanRange)
                let gaps = spanRange.count != 1 ? laneInfo.getGaps(previousIndex) : nil
                for lane in spanRange {
                    if abs(firstItemOffsets[lane] - offset) > slop { gapDetected = true }
                    measuredItems[lane].insert(measuredItem, at: 0)
                    firstItemIndices[lane] = previousIndex
                    let gap = gaps.map { lane < $0.count ? $0[lane] : 0 } ?? 0
                    firstItemOffsets[lane] = offset + measuredItem.mainAxisSizeWithSpacings + gap
                }
            }
            if gapDetected && canRestartMeasure {
                laneInfo.reset()
                return measure(scrollDelta: scrollDelta, initialItemIndices: firstItemIndices, initialItemOffsets: firstItemOffsets,
                               scrollToBeConsumed: scrollToBeConsumed, canRestartMeasure: false)
            }
            scrollDelta += toScrollBack
            let minOffsetLane = indexOfMinValue(firstItemOffsets)
            if firstItemOffsets[minOffsetLane] < 0 {
                let offsetValue = firstItemOffsets[minOffsetLane]
                scrollDelta += offsetValue
                offsetBy(&currentItemOffsets, offsetValue)
                offsetBy(&firstItemOffsets, -offsetValue)
            }
        }

        let consumed = scrollToBeConsumed.sign == scrollDelta.sign && abs(scrollToBeConsumed) >= abs(scrollDelta) ? scrollDelta : scrollToBeConsumed
        let unconsumed = scrollToBeConsumed - consumed
        let scrolledBack = scrollDelta > preScrollBackScrollDelta && unconsumed <= 0 ? scrollDelta - preScrollBackScrollDelta + unconsumed : 0
        let itemScrollOffsets = firstItemOffsets.map { -$0 }

        // Items wholly in the padding before the content are not the first ones.
        if beforeContentPadding > mainAxisSpacing {
            for laneIndex in measuredItems.indices {
                let laneItems = measuredItems[laneIndex]
                for i in laneItems.indices {
                    let item = laneItems[i]
                    let gaps = laneInfo.getGaps(item.index)
                    let size = item.mainAxisSizeWithSpacings + (gaps.map { $0[laneIndex] } ?? 0)
                    if i != laneItems.count - 1 && abs(firstItemOffsets[laneIndex]) > slop && firstItemOffsets[laneIndex] >= size - slop {
                        firstItemOffsets[laneIndex] -= size
                        firstItemIndices[laneIndex] = laneItems[i + 1].index
                    } else {
                        break
                    }
                }
            }
        }

        let visible = calculateVisibleItems(measuredItems, itemScrollOffsets, minOffset, maxOffset)
        let canScrollForward = currentItemOffsets.contains { $0 > mainAxisAvailableSize + slop }
            || currentItemIndices.allSatisfy { $0 < itemCount - 1 }
        return LazyStaggeredGridMeasureResult(
            firstVisibleItemIndices: firstItemIndices, firstVisibleItemScrollOffsets: firstItemOffsets, visibleItems: visible,
            currentItemOffsets: currentItemOffsets, currentItemIndices: currentItemIndices, movement: -scrollDelta,
            scrolledBack: scrolledBack, canScrollForward: canScrollForward)
    }

    private func calculateVisibleItems(_ measuredItems: [[Item]], _ scrollOffsets: [CGFloat], _ minOffset: CGFloat,
                                       _ maxOffset: CGFloat) -> [(item: LazyStaggeredGridMeasuredItem, offset: CGFloat)] {
        var itemScrollOffsets = scrollOffsets
        var next = [Int](repeating: 0, count: measuredItems.count)
        var positionedItems: [(item: Item, offset: CGFloat)] = []
        positionedItems.reserveCapacity(measuredItems.reduce(0) { $0 + $1.count })
        while true {
            var laneIndex = -1, lowest = Int.max
            for l in measuredItems.indices where next[l] < measuredItems[l].count && measuredItems[l][next[l]].index < lowest {
                lowest = measuredItems[l][next[l]].index; laneIndex = l
            }
            if laneIndex < 0 { break }
            let item = measuredItems[laneIndex][next[laneIndex]]
            next[laneIndex] += 1
            if item.lane != laneIndex { continue }
            let spanRange = item.lane..<(item.lane + item.span)
            let mainAxisOffset = maxInRange(itemScrollOffsets, spanRange)
            if mainAxisOffset + item.mainAxisSize >= minOffset - slop && mainAxisOffset <= maxOffset + slop {     // touching an edge counts, as Compose
                positionedItems.append((item, mainAxisOffset))
            }
            for lane in spanRange { itemScrollOffsets[lane] = mainAxisOffset + item.mainAxisSizeWithSpacings }
        }
        return positionedItems
    }

    private func ensureIndicesInRange(_ indices: inout [Int]) {
        for i in indices.indices.reversed() {
            while indices[i] >= itemCount || !laneInfo.assignedToLane(indices[i], i) {
                indices[i] = laneInfo.findPreviousItemIndex(indices[i], i)
            }
            if indices[i] >= 0 {
                let itemIndex = indices[i]
                if !isFullSpan(itemIndex) {
                    var lane = i
                    if laneInfo.getLane(itemIndex) == LazyStaggeredGridLaneInfo.LaneFullSpan {
                        lane = indices.firstIndex(of: itemIndex)!
                        for other in (lane + 1)..<max(lane + 1, i + 1) where indices[other] == itemIndex {
                            indices[other] = laneInfo.findPreviousItemIndex(itemIndex, other)
                        }
                    }
                    laneInfo.setLane(itemIndex, lane)
                }
            }
        }
    }

    private func offsetBy(_ values: inout [CGFloat], _ delta: CGFloat) {
        for i in values.indices { values[i] += delta }
    }
    private func maxInRange(_ values: [CGFloat], _ range: Range<Int>) -> CGFloat {
        var most = -CGFloat.infinity
        for i in range { most = max(most, values[i]) }
        return most
    }
    /// The first of the smallest.
    private func indexOfMinValue(_ values: [CGFloat]) -> Int {
        var result = 0
        for i in values.indices where values[i] < values[result] - slop { result = i }
        return result
    }
    private func indexOfMinIndex(_ values: [Int], above bound: Int) -> Int {
        var result = -1, least = Int.max
        for i in values.indices where values[i] > bound && values[i] < least { least = values[i]; result = i }
        return result
    }
    private func indexOfMaxValue(_ values: [Int]) -> Int {
        var result = 0
        for i in values.indices where values[result] < values[i] { result = i }
        return result
    }
    private func indexOfMaxValue(_ values: [CGFloat]) -> Int {
        var result = 0
        for i in values.indices where values[result] < values[i] - slop { result = i }
        return result
    }
}
#endif
