/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: the Interpolatable parts of SolidColor, LinearGradient, RadialGradient and SweepGradient.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

extension Brush: Interpolatable {
    public func lerp(_ other: Any?, _ t: Float) -> Any? {
        guard let target = other == nil ? Brush.solid(.clear) : other as? Brush else { return nil }
        if kind == .solid {
            return target.kind == .solid ? Brush.solid(SwiftMultiplatform.lerp(start, target.start, t)) : nil
        }
        guard kind == .linear || kind == .radial || kind == .sweep, extra == nil, (other as? Brush)?.extra == nil else { return nil }
        var other = target
        if target.kind == .solid {       // the same gradient, all of the one colour
            other = self
            other.colorsOnly(listed.map { ColorStop($0.offset, target.start) })
        }
        guard other.kind == kind else { return nil }
        let a = listed, b = other.listed
        let count = max(a.count, b.count)
        func even(_ s: [ColorStop]) -> Bool { s.enumerated().allSatisfy { abs($0.element.offset - Float($0.offset) / Float(s.count - 1)) < 1e-5 } }
        let spread = even(a) || even(b)      // as Compose: a side with even stops has none to move from
        let stops = (0..<count).map { i -> ColorStop in
            let l = a[min(i, a.count - 1)], r = b[min(i, b.count - 1)]
            let offset = spread ? Float(i) / Float(count - 1) : l.offset + (r.offset - l.offset) * t
            return ColorStop(offset, SwiftMultiplatform.lerp(l.color, r.color, t))
        }
        func mix(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> SIMD2<Float> {
            x.x.isFinite && x.y.isFinite && y.x.isFinite && y.y.isFinite ? x + (y - x) * t : (t < 0.5 ? x : y)
        }
        var made = Brush(kind: kind, start: stops.first!.color, end: stops.last!.color, from: mix(from, other.from), to: mix(to, other.to),
                         stops: stops, tileMode: t < 0.5 ? tileMode : other.tileMode)
        made.absolute = absolute; made.open = open
        return made
    }
    private var listed: [ColorStop] { stops ?? [ColorStop(0, start), ColorStop(1, end)] }
    private mutating func colorsOnly(_ stops: [ColorStop]) {
        var made = Brush(kind: kind, start: stops.first!.color, end: stops.last!.color, from: from, to: to, stops: stops, tileMode: tileMode)
        made.absolute = absolute; made.open = open
        self = made
    }
}
#endif
