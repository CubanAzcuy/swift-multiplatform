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
// Modified for SwiftMultiplatform: translated to Swift: a colour or a brush with its alpha, held in two fields of the styles instead of a type of its own.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's TextForegroundStyle: what the letters are filled with. A SolidColor brush is a colour; any other brush is kept
/// with its alpha (nil: not given) and no colour.
struct TextForegroundStyle {
    var color: Color?
    var brush: Brush?
    var alpha: CGFloat?

    init(color: Color?, brush: Brush? = nil, alpha: CGFloat? = nil) { self.color = color; self.brush = brush; self.alpha = alpha }

    static func from(_ brush: Brush?, _ alpha: CGFloat?) -> TextForegroundStyle {
        guard let brush else { return TextForegroundStyle(color: nil) }
        if brush.kind == .solid {
            let c = brush.start
            return TextForegroundStyle(color: alpha.map { c.copy(alpha: c.a * Float($0)) } ?? c)
        }
        return TextForegroundStyle(color: nil, brush: brush, alpha: alpha)
    }

    /// A brush stays over a colour; of two brushes the other one wins and takes this one's alpha if it has none.
    func merge(_ other: TextForegroundStyle) -> TextForegroundStyle {
        if other.brush != nil { return TextForegroundStyle(color: nil, brush: other.brush, alpha: other.alpha ?? (brush != nil ? alpha : nil)) }
        if brush != nil { return self }
        return other.color != nil ? other : self
    }
}

func lerp(_ start: TextForegroundStyle, _ stop: TextForegroundStyle, _ fraction: Float) -> TextForegroundStyle {
    let early = fraction < 0.5
    if start.brush == nil && stop.brush == nil {
        return TextForegroundStyle(color: start.color == nil && stop.color == nil ? nil : lerp(start.color ?? .clear, stop.color ?? .clear, fraction))
    }
    if let a = start.brush, let b = stop.brush {
        let x = start.alpha ?? 1, y = stop.alpha ?? 1
        return TextForegroundStyle(color: nil, brush: early ? a : b,
                                   alpha: start.alpha == nil && stop.alpha == nil ? nil : x + (y - x) * CGFloat(fraction))
    }
    return early ? start : stop
}

extension Brush: Hashable {
    public func hash(into h: inout Hasher) { h.combine(start.toArgb()); h.combine(end.toArgb()); h.combine(from.x); h.combine(to.x) }
}

extension DrawStyle: Hashable {
    public func hash(into h: inout Hasher) { h.combine(strokeStyle?.width ?? -1) }
}
#endif
