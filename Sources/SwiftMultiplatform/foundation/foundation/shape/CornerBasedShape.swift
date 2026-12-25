/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Shapes are a struct here: copy() and lerp of the rounded and cut corner shapes, and the factories with a percent for each corner.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Shape {
    /// The four corners (topStart, topEnd, bottomEnd, bottomStart) of a rectangle with rounded or cut corners; nil otherwise.
    internal var corners: (sizes: [CornerSize], cut: Bool, absolute: Bool)? {
        func size(_ v: CGFloat, _ percent: Bool) -> CornerSize {
            if !percent { return CornerSize(size: v) }
            if v == v.rounded(), v >= 0, v <= 100 { return CornerSize(percent: Int(v)) }
            return CornerSize(toPx: { size, _ in min(size.width, size.height) * v / 100 })
        }
        switch kind {
        case .circle: return (Array(repeating: CornerSize(percent: 50), count: 4), false, false)
        case let .rounded(ts, te, be, bs, percent, absolute): return ([ts, te, be, bs].map { size($0, percent) }, false, absolute)
        case let .cut(ts, te, be, bs, percent, absolute): return ([ts, te, be, bs].map { size($0, percent) }, true, absolute)
        case let .sized(sizes, cut, absolute): return (sizes, cut, absolute)
        default: return nil
        }
    }

    /// Compose's `CornerBasedShape.copy`: the same kind of corners, those given replaced. Another shape stays as it is.
    func copy(topStart: CornerSize? = nil, topEnd: CornerSize? = nil, bottomEnd: CornerSize? = nil, bottomStart: CornerSize? = nil) -> Shape {
        guard let c = corners else { return self }
        return Shape(kind: .sized([topStart ?? c.sizes[0], topEnd ?? c.sizes[1], bottomEnd ?? c.sizes[2], bottomStart ?? c.sizes[3]],
                                  cut: c.cut, absolute: c.absolute))
    }
    func copy(all: CornerSize) -> Shape { copy(topStart: all, topEnd: all, bottomEnd: all, bottomStart: all) }
}

/// Compose's CornerBasedShape and RectangleShape move into each other when their corners are of one kind.
extension Shape: Interpolatable {
    public func lerp(_ other: Any?, _ t: Float) -> Any? {
        guard let a = corners else { return nil }
        let target = other == nil ? Shape.rectangle : other as? Shape
        guard let target else { return nil }
        let b: [CornerSize]
        if target == .rectangle { b = Array(repeating: CornerSize.Zero, count: 4) }
        else if let c = target.corners, c.cut == a.cut, c.absolute == a.absolute { b = c.sizes }
        else { return nil }
        let mixed = zip(a.sizes, b).map { from, to in
            CornerSize(toPx: { size, density in
                let x = from.toPx(shapeSize: size, density: density)
                return x + (to.toPx(shapeSize: size, density: density) - x) * CGFloat(t)
            })
        }
        return Shape(kind: .sized(mixed, cut: a.cut, absolute: a.absolute))
    }
}

// Each corner as a percentage of the shorter side, 0 to 100.
@_disfavoredOverload
public func RoundedCornerShape(topStartPercent: Int = 0, topEndPercent: Int = 0, bottomEndPercent: Int = 0, bottomStartPercent: Int = 0) -> Shape {
    RoundedCornerShape(topStart: CornerSize(percent: topStartPercent), topEnd: CornerSize(percent: topEndPercent),
                       bottomEnd: CornerSize(percent: bottomEndPercent), bottomStart: CornerSize(percent: bottomStartPercent))
}
@_disfavoredOverload
public func CutCornerShape(topStartPercent: Int = 0, topEndPercent: Int = 0, bottomEndPercent: Int = 0, bottomStartPercent: Int = 0) -> Shape {
    CutCornerShape(topStart: CornerSize(percent: topStartPercent), topEnd: CornerSize(percent: topEndPercent),
                   bottomEnd: CornerSize(percent: bottomEndPercent), bottomStart: CornerSize(percent: bottomStartPercent))
}
public func AbsoluteRoundedCornerShape(percent: Int) -> Shape { AbsoluteRoundedCornerShape(corner: CornerSize(percent: percent)) }
@_disfavoredOverload
public func AbsoluteRoundedCornerShape(topLeftPercent: Int = 0, topRightPercent: Int = 0, bottomRightPercent: Int = 0, bottomLeftPercent: Int = 0) -> Shape {
    AbsoluteRoundedCornerShape(topLeft: CornerSize(percent: topLeftPercent), topRight: CornerSize(percent: topRightPercent),
                               bottomRight: CornerSize(percent: bottomRightPercent), bottomLeft: CornerSize(percent: bottomLeftPercent))
}
public func AbsoluteCutCornerShape(percent: Int) -> Shape { AbsoluteCutCornerShape(corner: CornerSize(percent: percent)) }
@_disfavoredOverload
public func AbsoluteCutCornerShape(topLeftPercent: Int = 0, topRightPercent: Int = 0, bottomRightPercent: Int = 0, bottomLeftPercent: Int = 0) -> Shape {
    AbsoluteCutCornerShape(topLeft: CornerSize(percent: topLeftPercent), topRight: CornerSize(percent: topRightPercent),
                           bottomRight: CornerSize(percent: bottomRightPercent), bottomLeft: CornerSize(percent: bottomLeftPercent))
}
#endif
