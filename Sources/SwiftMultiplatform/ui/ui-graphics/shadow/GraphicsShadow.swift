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
// Modified for SwiftMultiplatform: translated to Swift. Named GraphicsShadow.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's `androidx.compose.ui.graphics.shadow.Shadow`: a drop or inner shadow. `Shadow` is the text one, and both are in this one module.
public struct GraphicsShadow: Equatable, Interpolatable {
    public func lerp(_ other: Any?, _ t: Float) -> Any? {
        guard other == nil || other is GraphicsShadow else { return nil }
        return SwiftMultiplatform.lerp(self, other as? GraphicsShadow, t)
    }
    public var radius: Dp
    public var color: Color
    public var spread: Dp
    public var offset: DpOffset
    public var alpha: Float
    /// In place of the colour.
    public var brush: Brush?
    public var blendMode: BlendMode
    public init(radius: Dp, color: Color = .black, spread: Dp = 0, offset: DpOffset = .zero, alpha: Float = 1, brush: Brush? = nil, blendMode: BlendMode = .srcOver) {
        self.radius = radius; self.color = color.isSpecified ? color : .black; self.spread = spread; self.offset = offset; self.alpha = max(0, min(1, alpha)); self.brush = brush; self.blendMode = blendMode
        if let brush, brush.kind == .solid { self.color = brush.start; self.brush = nil }     // SolidColor is a colour
    }
}

public func lerp(_ a: GraphicsShadow?, _ b: GraphicsShadow?, _ t: Float) -> GraphicsShadow? {
    guard let one = a ?? b else { return nil }
    // Kotlin's transparentCopy: a shadow comes and goes at its full size, only its colour fades.
    let none = GraphicsShadow(radius: one.radius, color: .clear, spread: one.spread, offset: one.offset, alpha: one.alpha, blendMode: one.blendMode)
    let from = a ?? none, to = b ?? none, f = CGFloat(t)
    func mix(_ x: CGFloat, _ y: CGFloat) -> CGFloat { x + (y - x) * f }
    // Brushes that interpolate do; a plain colour goes with a gradient as a gradient of that colour.
    let brush = (from.brush.flatMap { $0.lerp(to.brush, t) } ?? to.brush.flatMap { $0.lerp(from.brush, 1 - t) }) as? Brush
    return GraphicsShadow(radius: max(0, mix(from.radius, to.radius)), color: styleLerp(from.color, to.color, t),
                          spread: mix(from.spread, to.spread),
                          offset: DpOffset(x: mix(from.offset.x, to.offset.x), y: mix(from.offset.y, to.offset.y)),
                          alpha: from.alpha + (to.alpha - from.alpha) * t,
                          brush: brush ?? (t < 0.5 ? from.brush : to.brush), blendMode: t < 0.5 ? from.blendMode : to.blendMode)
}
#endif
