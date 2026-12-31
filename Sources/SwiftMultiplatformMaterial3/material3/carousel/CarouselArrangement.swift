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
// Modified for SwiftMultiplatform: translated to Swift. Kotlin's `Arrangement` is `CarouselArrangement` here (foundation has an Arrangement).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// How many large, medium and small items fill the carousel, and their sizes (Kotlin's `Arrangement`,
/// renamed because foundation has one).
struct CarouselArrangement {
    private static let mediumItemFlexPercentage: CGFloat = 0.1

    let priority: Int
    let smallSize: CGFloat
    let smallCount: Int
    let mediumSize: CGFloat
    let mediumCount: Int
    let largeSize: CGFloat
    let largeCount: Int

    var itemCount: Int { largeCount + mediumCount + smallCount }

    private func isValid() -> Bool {
        if largeCount > 0 && smallCount > 0 && mediumCount > 0 { return largeSize > mediumSize && mediumSize > smallSize }
        if largeCount > 0 && smallCount > 0 { return largeSize > smallSize }
        return true
    }

    private func cost(_ targetLargeSize: CGFloat) -> CGFloat {
        if !isValid() { return .greatestFiniteMagnitude }
        return abs(targetLargeSize - largeSize) * CGFloat(priority)
    }

    static func findLowestCostArrangement(availableSpace: CGFloat, itemSpacing: CGFloat, targetSmallSize: CGFloat, minSmallSize: CGFloat,
                                          maxSmallSize: CGFloat, smallCounts: [Int], targetMediumSize: CGFloat, mediumCounts: [Int],
                                          targetLargeSize: CGFloat, largeCounts: [Int]) -> CarouselArrangement? {
        var lowest: CarouselArrangement?
        var priority = 1
        for largeCount in largeCounts {
            for mediumCount in mediumCounts {
                for smallCount in smallCounts {
                    let arrangement = fit(priority: priority, availableSpace: availableSpace, itemSpacing: itemSpacing, smallCount: smallCount,
                                          smallSize: targetSmallSize, minSmallSize: minSmallSize, maxSmallSize: maxSmallSize,
                                          mediumCount: mediumCount, mediumSize: targetMediumSize, largeCount: largeCount, largeSize: targetLargeSize)
                    if lowest == nil || arrangement.cost(targetLargeSize) < lowest!.cost(targetLargeSize) {
                        lowest = arrangement
                        if arrangement.cost(targetLargeSize) == 0 { return arrangement }
                    }
                    priority += 1
                }
            }
        }
        return lowest
    }

    private static func fit(priority: Int, availableSpace: CGFloat, itemSpacing: CGFloat, smallCount: Int, smallSize: CGFloat,
                            minSmallSize: CGFloat, maxSmallSize: CGFloat, mediumCount: Int, mediumSize: CGFloat,
                            largeCount: Int, largeSize: CGFloat) -> CarouselArrangement {
        let totalItemCount = largeCount + mediumCount + smallCount
        let space = availableSpace - CGFloat(totalItemCount - 1) * itemSpacing
        var small = min(max(smallSize, minSmallSize), maxSmallSize)
        var medium = mediumSize
        var large = largeSize
        let taken = large * CGFloat(largeCount) + medium * CGFloat(mediumCount) + small * CGFloat(smallCount)
        let delta = space - taken
        if smallCount > 0 && delta > 0 {
            small += min(delta / CGFloat(smallCount), maxSmallSize - small)
        } else if smallCount > 0 && delta < 0 {
            small += max(delta / CGFloat(smallCount), minSmallSize - small)
        }
        small = smallCount > 0 ? small : 0
        large = (space - (CGFloat(smallCount) + CGFloat(mediumCount) / 2) * small) / (CGFloat(largeCount) + CGFloat(mediumCount) / 2)
        medium = (large + small) / 2
        if mediumCount > 0 && large != largeSize {
            let targetAdjustment = (largeSize - large) * CGFloat(largeCount)
            let availableMediumFlex = medium * mediumItemFlexPercentage * CGFloat(mediumCount)
            let distribute = min(abs(targetAdjustment), availableMediumFlex)
            if targetAdjustment > 0 {
                medium -= distribute / CGFloat(mediumCount)
                large += distribute / CGFloat(largeCount)
            } else {
                medium += distribute / CGFloat(mediumCount)
                large -= distribute / CGFloat(largeCount)
            }
        }
        return CarouselArrangement(priority: priority, smallSize: small, smallCount: smallCount, mediumSize: medium,
                                   mediumCount: mediumCount, largeSize: large, largeCount: largeCount)
    }
}
#endif
