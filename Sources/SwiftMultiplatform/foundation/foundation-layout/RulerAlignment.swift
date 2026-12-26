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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Compose's `fitInside(rulers)`: the content fills what is inside the rulers, or without a size to fill is centred there.
    /// `Modifier.fillMaxSize().fitInside(WindowInsetsRulers.SafeDrawing.current)`
    __consuming func fitInside(_ rulers: RectRulers) -> Modifier { then(RulerFitElement(rulers: rulers, inside: true)) }
    /// Compose's `fitOutside(rulers)`: the content fills what is between the edge and the rulers, on the first side where there is
    /// something (left, top, right, bottom): the background of a status bar, for one.
    __consuming func fitOutside(_ rulers: RectRulers) -> Modifier { then(RulerFitElement(rulers: rulers, inside: false)) }
}

private struct RulerFitElement: ModifierNodeElement {
    let rulers: RectRulers, inside: Bool
    static func == (a: Self, b: Self) -> Bool { a.rulers === b.rulers && a.inside == b.inside }
    func create() -> RulerFitNode { RulerFitNode(self) }
    func update(_ n: RulerFitNode) { n.spec = self; n.invalidateMeasurement() }
    func inspectableProperties(_ info: inout InspectorInfo) { info.name = inside ? "fitInside" : "fitOutside"; info.properties.append(("rulers", rulers)) }
}

private final class RulerFitNode: ModifierNode, LayoutModifierNode {
    var spec: RulerFitElement
    init(_ s: RulerFitElement) { spec = s }

    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        let rulers = spec.rulers, bounded = constraints.maxW.isFinite && constraints.maxH.isFinite
        if spec.inside {
            let placeable = bounded ? nil : measurable.measure(constraints), width = placeable?.width ?? constraints.maxW, height = placeable?.height ?? constraints.maxH
            return layout(width, height) { scope in
                func at(_ r: Ruler, _ other: CGFloat, _ most: CGFloat) -> CGFloat { min(max(PixelGrid.round(scope.current(r, other)), 0), most) }
                let left = at(rulers.left, 0, width), top = at(rulers.top, 0, height), right = at(rulers.right, width, width), bottom = at(rulers.bottom, height, height)
                func half(_ v: CGFloat) -> CGFloat { ((v * PixelGrid.scale).rounded() / 2).rounded(.towardZero) / PixelGrid.scale }      // whole pixels, as Int division
                if let placeable { placeable.place(x: half(left + right - width), y: half(top + bottom - height)) }
                else { measurable.measure(.fixed(width: max(right - left, 0), height: max(bottom - top, 0))).place(x: left, y: top) }
            }
        }
        guard bounded else { return layout(0, 0) { _ in measurable.measure(.fixed(width: 0, height: 0)).place(x: 0, y: 0) } }
        let width = constraints.maxW, height = constraints.maxH
        return layout(width, height) { scope in
            func at(_ r: Ruler, _ other: CGFloat) -> CGFloat { PixelGrid.round(scope.current(r, other)) }
            let left = at(rulers.left, 0), top = at(rulers.top, 0), right = at(rulers.right, width), bottom = at(rulers.bottom, height)
            var r = CGRect(x: 0, y: 0, width: width, height: height)
            if left > 0 { r.size.width = left } else if top > 0 { r.size.height = top }
            else if right < width { r.origin.x = right; r.size.width = width - right }
            else if bottom < height { r.origin.y = bottom; r.size.height = height - bottom }
            else { r = .zero }
            measurable.measure(.fixed(width: r.width, height: r.height)).place(x: r.minX, y: r.minY)
        }
    }
}
#endif
