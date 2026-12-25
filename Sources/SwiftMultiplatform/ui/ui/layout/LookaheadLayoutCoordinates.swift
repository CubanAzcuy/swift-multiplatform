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
// Modified for SwiftMultiplatform: our LayoutCoordinates is one type: these are the same with isLookahead set, which read what the lookahead pass recorded. Layers between the scope and the element don't count, as in Compose.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

extension LayoutNode {
    /// Bounds of the chain at `k` (nil: the whole node) where the lookahead pass put it, in root coordinates. Outside a scope, and when
    /// nothing in the scope approaches, that is where it is.
    func lookaheadRect(_ k: Int?) -> CGRect {
        let current = k.map(elementRect) ?? frame
        guard let root = lookaheadScopeNode, !root.isLookingAhead else { return current }
        guard let size = lookaheadSize, let at = lookaheadPosition else {
            // Only the approach pass places it: its place in its parent is that one, wherever the parent arrives.
            guard self !== root, let parent else { return current }
            let arrives = parent.lookaheadRect(nil).origin
            return current.offsetBy(dx: arrives.x - parent.frame.minX, dy: arrives.y - parent.frame.minY)
        }
        let o = CGPoint(x: root.frame.minX + at.x, y: root.frame.minY + at.y)
        guard let k else { return CGRect(origin: o, size: size) }
        guard lookaheadOffsets.indices.contains(k), lookaheadSizes.indices.contains(k) else { return elementRect(k) }
        return CGRect(x: o.x + lookaheadOffsets[k].x, y: o.y + lookaheadOffsets[k].y, width: lookaheadSizes[k].width, height: lookaheadSizes[k].height)
    }
}

public extension LookaheadScopeRef {
    /// Compose's `LayoutCoordinates.toLookaheadCoordinates()`: where the element is when everything has arrived.
    func toLookaheadCoordinates(_ coordinates: LayoutCoordinates) -> LayoutCoordinates { coordinates.lookahead }
    /// Compose's `PlacementScope.lookaheadScopeCoordinates`: of the scope itself. Positions in them stay the same when the scope moves.
    func lookaheadScopeCoordinates(_ scope: PlacementScope) -> LayoutCoordinates {
        scope.usesPosition()
        guard let root = root ?? scope.parent?.lookaheadScopeNode else { preconditionFailure("Requesting lookaheadScopeCoordinates is not permitted from outside of a LookaheadScope.") }
        return root.levelCoordinates(root.modifier.elements.count)
    }
    /// Compose's `coordinates.localLookaheadPositionOf(source, relativeToSource)`: a point of `source` in `coordinates`, both where they
    /// will be.
    func localLookaheadPositionOf(_ coordinates: LayoutCoordinates, _ source: LayoutCoordinates, relativeToSource: CGPoint = .zero) -> CGPoint {
        toLookaheadCoordinates(coordinates).localPositionOf(toLookaheadCoordinates(source), relativeToSource)
    }
}
#endif
