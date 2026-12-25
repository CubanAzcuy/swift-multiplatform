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
// Modified for SwiftMultiplatform: translated to Swift. The lazy list's layout node is the provider, not a modifier node on it.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

private let BeyondBoundsViewportFactor = 2

extension LazyListHost: BeyondBoundsLayout {
    func layout<T>(_ direction: BeyondBoundsLayoutDirection, _ block: (BeyondBoundsScope) -> T?) -> T? {
        guard itemCount > 0, hasVisibleItems, state?.node != nil else { return block(BeyondBoundsScope { false }) }
        let rtl = state?.node?.layoutDirection == .rtl
        let forward: Bool
        switch direction {
        case .before: forward = false
        case .after: forward = true
        case .above: forward = isReversed
        case .below: forward = !isReversed
        case .left: forward = isReversed != rtl
        case .right: forward = isReversed == rtl
        }
        let across = vertical ? direction == .left || direction == .right : direction == .above || direction == .below
        let startIndex = forward ? lastPlacedIndex : firstPlacedIndex
        var interval = beyondBoundsInfo.addInterval(startIndex, startIndex)
        var found: T?
        let maxItemsToLayout = min(BeyondBoundsViewportFactor * itemsPerViewport(), itemCount)
        var itemsCreatedSoFar = 0
        func hasMoreContent() -> Bool { !across && (forward ? interval.end < itemCount - 1 : interval.start > 0) }
        while found == nil, hasMoreContent(), itemsCreatedSoFar < maxItemsToLayout {
            let next = beyondBoundsInfo.addInterval(forward ? interval.start : interval.start - 1, forward ? interval.end + 1 : interval.end)
            beyondBoundsInfo.removeInterval(interval)
            interval = next
            itemsCreatedSoFar += 1
            remeasureSync()
            found = block(BeyondBoundsScope { hasMoreContent() })
        }
        beyondBoundsInfo.removeInterval(interval)
        remeasureSync()
        return found
    }

    private func remeasureSync() {
        guard let node = state?.node else { return }
        node.requestLayout()
        if let ctx = node.lastMeasureContext { _ = node.remeasureAsBoundary(ctx) }
    }
}
#endif
