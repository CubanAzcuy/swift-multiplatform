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
// Modified for SwiftMultiplatform: translated to Swift. CarouselState uses the offset directly; the pager takes it as a SnapPosition.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Where `itemIndex` snaps: the offset of its start from the start of the carousel, taking into account the
/// keyline list that lets it be fully visible in a focal position.
func getSnapPositionOffset(_ strategy: Strategy, _ itemIndex: Int, _ itemCount: Int) -> CGFloat {
    if !strategy.isValid { return 0 }
    let half = strategy.itemMainAxisSize / 2
    var offset = PixelGrid.round(strategy.defaultKeylines.firstFocal.unadjustedOffset - half)
    let startLast = strategy.startKeylineSteps.count - 1
    if itemIndex <= startLast {
        let step = min(max(0, startLast - itemIndex), startLast)
        offset = PixelGrid.round(strategy.startKeylineSteps[step].firstFocal.unadjustedOffset - half)
    }
    let lastItemIndex = itemCount - 1
    let endLast = strategy.endKeylineSteps.count - 1
    if itemIndex >= lastItemIndex - endLast && itemCount > strategy.defaultKeylines.lastFocalIndex - strategy.defaultKeylines.firstFocalIndex + 1 {
        let step = min(max(0, endLast - (lastItemIndex - itemIndex)), endLast)
        offset = PixelGrid.round(strategy.endKeylineSteps[step].lastFocal.unadjustedOffset - half)
    }
    return offset
}

/// The pager's own snapping, for accessibility paging, bring into view and nested scrolling.
struct KeylineSnapPosition: SnapPosition {
    let pageSize: CarouselPageSize
    func position(layoutSize: CGFloat, itemSize: CGFloat, beforeContentPadding: CGFloat, afterContentPadding: CGFloat, itemIndex: Int, itemCount: Int) -> CGFloat {
        getSnapPositionOffset(pageSize.strategy, itemIndex, itemCount)
    }
}
#endif
