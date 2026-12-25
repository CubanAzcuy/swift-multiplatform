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
// Modified for SwiftMultiplatform: translated to Swift. The intrinsic sizes of the approach pass are those of the lookahead.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's ApproachLayoutModifierNode: a modifier in a `LookaheadScope` that goes to the size and place of the lookahead pass over
/// several frames. The lookahead pass measures it with `measure`, by default as if it weren't there.
public protocol ApproachLayoutModifierNode: LayoutModifierNode {
    /// Its size isn't there yet. While false (and the constraints are those of the lookahead), what is inside is measured as the
    /// lookahead measured it.
    func isMeasurementApproachInProgress(_ lookaheadSize: CGSize) -> Bool
    /// Its place isn't there yet; asked each time it is placed. By default false.
    func isPlacementApproachInProgress(_ scope: PlacementScope, _ lookaheadCoordinates: LayoutCoordinates) -> Bool
    func approachMeasure(_ scope: ApproachMeasureScope, _ measurable: Measurable, _ constraints: Constraints) -> MeasureResult
}
public extension ApproachLayoutModifierNode {
    func isPlacementApproachInProgress(_ scope: PlacementScope, _ lookaheadCoordinates: LayoutCoordinates) -> Bool { false }
    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        let p = measurable.measure(constraints)
        return layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
    }
}
#endif
