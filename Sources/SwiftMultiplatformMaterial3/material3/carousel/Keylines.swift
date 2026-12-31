/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Sizes are in dp, so no Density.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

// Sizes here are in dp, so CarouselDefaults' sizes are used as they are.

func multiBrowseKeylineList(carouselMainAxisSize: CGFloat, preferredItemSize: CGFloat, itemSpacing: CGFloat, itemCount: Int,
                            minSmallItemSize: CGFloat = CarouselDefaults.MinSmallItemSize,
                            maxSmallItemSize: CGFloat = CarouselDefaults.MaxSmallItemSize) -> KeylineList {
    if carouselMainAxisSize == 0 || preferredItemSize == 0 { return .empty }
    var smallCounts = [1]
    let mediumCounts = [1, 0]
    let targetLargeSize = min(preferredItemSize, carouselMainAxisSize)
    let targetSmallSize = min(max(targetLargeSize / 3, minSmallItemSize), maxSmallItemSize)
    let targetMediumSize = (targetLargeSize + targetSmallSize) / 2
    if carouselMainAxisSize < minSmallItemSize * 2 { smallCounts = [0] }
    let minAvailableLargeSpace = carouselMainAxisSize - targetMediumSize * CGFloat(mediumCounts.max()!)
        - maxSmallItemSize * CGFloat(smallCounts.max()!)
    let minLargeCount = max(1, Int((minAvailableLargeSpace / targetLargeSize).rounded(.down)))
    let maxLargeCount = Int((carouselMainAxisSize / targetLargeSize).rounded(.up))
    let largeCounts = (0..<(maxLargeCount - minLargeCount + 1)).map { maxLargeCount - $0 }
    let anchorSize = CarouselDefaults.AnchorSize
    func find(_ smalls: [Int], _ mediums: [Int]) -> CarouselArrangement? {
        CarouselArrangement.findLowestCostArrangement(availableSpace: carouselMainAxisSize, itemSpacing: itemSpacing,
            targetSmallSize: targetSmallSize, minSmallSize: minSmallItemSize, maxSmallSize: maxSmallItemSize, smallCounts: smalls,
            targetMediumSize: targetMediumSize, mediumCounts: mediums, targetLargeSize: targetLargeSize, largeCounts: largeCounts)
    }
    var arrangement = find(smallCounts, mediumCounts)
    if let a = arrangement, a.itemCount > itemCount {
        var surplus = a.itemCount - itemCount
        var smallCount = a.smallCount, mediumCount = a.mediumCount
        while surplus > 0 {
            if smallCount > 0 { smallCount -= 1 } else if mediumCount > 1 { mediumCount -= 1 }
            surplus -= 1
        }
        arrangement = find([smallCount], [mediumCount])
    }
    guard let arrangement else { return .empty }
    return createLeftAlignedKeylineList(carouselMainAxisSize, itemSpacing, leftAnchorSize: anchorSize, rightAnchorSize: anchorSize, arrangement)
}

func uncontainedKeylineList(carouselMainAxisSize: CGFloat, itemSize: CGFloat, itemSpacing: CGFloat) -> KeylineList {
    if carouselMainAxisSize == 0 || itemSize == 0 { return .empty }
    let largeItemSize = min(itemSize + itemSpacing, carouselMainAxisSize)
    let largeCount = max(1, Int((carouselMainAxisSize / largeItemSize).rounded(.down)))
    let remainingSpace = carouselMainAxisSize - CGFloat(largeCount) * largeItemSize
    let mediumCount = remainingSpace > 0 ? 1 : 0
    let defaultAnchorSize = CarouselDefaults.AnchorSize
    let mediumItemSize = calculateMediumChildSize(defaultAnchorSize, largeItemSize, remainingSpace)
    let arrangement = CarouselArrangement(priority: 0, smallSize: 0, smallCount: 0, mediumSize: mediumItemSize,
                                          mediumCount: mediumCount, largeSize: largeItemSize, largeCount: largeCount)
    let xSmallSize = min(defaultAnchorSize, itemSize)
    let leftAnchorSize = max(xSmallSize, mediumItemSize * 0.5)
    return createLeftAlignedKeylineList(carouselMainAxisSize, itemSpacing, leftAnchorSize: leftAnchorSize, rightAnchorSize: defaultAnchorSize, arrangement)
}

func heroKeylineList(carouselMainAxisSize: CGFloat, preferredItemSize: CGFloat?, itemSpacing: CGFloat, itemCount: Int,
                     isCentered: Bool = false, minSmallItemSize: CGFloat = CarouselDefaults.MinSmallItemSize,
                     maxSmallItemSize: CGFloat = CarouselDefaults.MaxSmallItemSize) -> KeylineList {
    if carouselMainAxisSize == 0 { return .empty }
    let shouldCenter = isCentered && itemCount >= 3
    var smallCounts = itemCount <= 1 ? [0] : shouldCenter ? [2] : [1]
    let targetLargeSize = min(preferredItemSize ?? carouselMainAxisSize, carouselMainAxisSize)
    let targetSmallSize = min(max(targetLargeSize / 3, minSmallItemSize), maxSmallItemSize)
    let fullscreenThreshold = minSmallItemSize * CGFloat(smallCounts.max()!) + minSmallItemSize * 1.25
    if carouselMainAxisSize < fullscreenThreshold { smallCounts = [0] }
    let minAvailableLargeSpace = carouselMainAxisSize - minSmallItemSize * CGFloat(smallCounts.max()!)
    let minLargeCount = max(1, Int((minAvailableLargeSpace / targetLargeSize).rounded(.down)))
    let maxLargeCount = Int((carouselMainAxisSize / targetLargeSize).rounded(.up))
    let largeCounts = (0..<(maxLargeCount - minLargeCount + 1)).map { maxLargeCount - $0 }
    let anchorSize = CarouselDefaults.AnchorSize
    guard let arrangement = CarouselArrangement.findLowestCostArrangement(availableSpace: carouselMainAxisSize, itemSpacing: itemSpacing,
        targetSmallSize: targetSmallSize, minSmallSize: minSmallItemSize, maxSmallSize: maxSmallItemSize, smallCounts: smallCounts,
        targetMediumSize: 0, mediumCounts: [0], targetLargeSize: targetLargeSize, largeCounts: largeCounts) else { return .empty }
    if shouldCenter && itemCount >= arrangement.itemCount {
        return createCenterAlignedKeylineList(carouselMainAxisSize, itemSpacing, leftAnchorSize: anchorSize, rightAnchorSize: anchorSize, arrangement)
    }
    return createLeftAlignedKeylineList(carouselMainAxisSize, itemSpacing, leftAnchorSize: anchorSize, rightAnchorSize: anchorSize, arrangement)
}

func createLeftAlignedKeylineList(_ carouselMainAxisSize: CGFloat, _ itemSpacing: CGFloat, leftAnchorSize: CGFloat,
                                  rightAnchorSize: CGFloat, _ a: CarouselArrangement) -> KeylineList {
    keylineListOf(carouselMainAxisSize, itemSpacing, alignment: .start) { k in
        k.add(leftAnchorSize, isAnchor: true)
        for _ in 0..<a.largeCount { k.add(a.largeSize) }
        for _ in 0..<a.mediumCount { k.add(a.mediumSize) }
        for _ in 0..<a.smallCount { k.add(a.smallSize) }
        k.add(rightAnchorSize, isAnchor: true)
    }
}

func createCenterAlignedKeylineList(_ carouselMainAxisSize: CGFloat, _ itemSpacing: CGFloat, leftAnchorSize: CGFloat,
                                    rightAnchorSize: CGFloat, _ a: CarouselArrangement) -> KeylineList {
    keylineListOf(carouselMainAxisSize, itemSpacing, alignment: .center) { k in
        k.add(leftAnchorSize, isAnchor: true)
        for _ in 0..<a.smallCount / 2 { k.add(a.smallSize) }
        for _ in 0..<a.mediumCount / 2 { k.add(a.mediumSize) }
        for _ in 0..<a.largeCount { k.add(a.largeSize) }
        for _ in 0..<a.mediumCount / 2 { k.add(a.mediumSize) }
        for _ in 0..<a.smallCount / 2 { k.add(a.smallSize) }
        k.add(rightAnchorSize, isAnchor: true)
    }
}

private func calculateMediumChildSize(_ minimumMediumSize: CGFloat, _ largeItemSize: CGFloat, _ remainingSpace: CGFloat) -> CGFloat {
    var mediumItemSize = max(remainingSpace * 1.5, minimumMediumSize)          // a third cut off
    let largeItemThreshold = largeItemSize * CarouselDefaults.MediumLargeItemDiffThreshold
    if mediumItemSize > largeItemThreshold {
        mediumItemSize = min(max(largeItemThreshold, remainingSpace * 1.2), largeItemSize)          // a fifth
    }
    return mediumItemSize
}
#endif
