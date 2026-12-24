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
// Modified for SwiftMultiplatform: translated to Swift.

#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's PathEasing: how far an animation is at each fraction of its time is the height of `path` there. The path starts at
/// (0, 0) and ends at (1, 1), without a gap, a `close()` or two heights at one time.
public func PathEasing(_ path: Path) -> Easing {
    let segments = PathEasingSegments(path)
    return Easing { segments.transform($0) }
}

private struct PathEasingSegments {
    /// A piece as a polynomial of t: x and y are ((a·t + b)·t + c)·t + d.
    private struct Segment { let x, y: (a: Double, b: Double, c: Double, d: Double); let low, high: Double }
    private var segments: [Segment] = []

    init(_ path: Path) {
        var at = CGPoint.zero, all: [Segment] = []
        func add(_ p: [CGPoint]) {
            func poly(_ v: [Double]) -> (a: Double, b: Double, c: Double, d: Double) {
                switch v.count {
                case 2: return (0, 0, v[1] - v[0], v[0])
                case 3: return (0, v[2] - 2 * v[1] + v[0], 2 * (v[1] - v[0]), v[0])
                default: return (v[3] + 3 * (v[1] - v[2]) - v[0], 3 * (v[2] - 2 * v[1] + v[0]), 3 * (v[1] - v[0]), v[0])
                }
            }
            let xs = p.map { Double($0.x) }
            let x = poly(xs), y = poly(p.map { Double($0.y) })
            // Where the curve turns back on the way, it reaches farther than its ends.
            var low = min(xs[0], xs[xs.count - 1]), high = max(xs[0], xs[xs.count - 1])
            for t in PathEasingSegments.roots(0, 3 * x.a, 2 * x.b, x.c) {
                let v = PathEasingSegments.value(x, t)
                low = min(low, v); high = max(high, v)
            }
            all.append(Segment(x: x, y: y, low: low, high: high))
            at = p[p.count - 1]
        }
        path.cgPath.applyWithBlock { e in
            let q = e.pointee.points
            switch e.pointee.type {
            case .moveToPoint: at = q[0]
            case .addLineToPoint: add([at, q[0]])
            case .addQuadCurveToPoint: add([at, q[0], q[1]])
            case .addCurveToPoint: add([at, q[0], q[1], q[2]])
            case .closeSubpath: preconditionFailure("The path cannot contain a close() command.")
            @unknown default: break
            }
        }
        segments = all
        precondition(segments.contains { $0.low <= 0 && $0.high >= 0 } && segments.contains { $0.low <= 1 && $0.high >= 1 },
                     "The easing path must start at 0.0f and end at 1.0f.")
    }

    func transform(_ fraction: Float) -> Float {
        if fraction <= 0 { return 0 }
        if fraction >= 1 { return 1 }
        let f = Double(fraction)
        guard let s = segments.first(where: { $0.low <= f && f <= $0.high }),
              let t = PathEasingSegments.roots(s.x.a, s.x.b, s.x.c, s.x.d - f).first else {
            preconditionFailure("The easing path is invalid. Make sure it is continuous on the x axis.")
        }
        return Float(PathEasingSegments.value(s.y, t))
    }

    private static func value(_ p: (a: Double, b: Double, c: Double, d: Double), _ t: Double) -> Double { ((p.a * t + p.b) * t + p.c) * t + p.d }

    /// Where a·t³ + b·t² + c·t + d is 0, for t from 0 to 1.
    private static func roots(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> [Double] {
        var out: [Double] = []
        let e = 1e-7
        if abs(a) < e {
            if abs(b) < e { if abs(c) >= e { out = [-d / c] } } else {
                let q = c * c - 4 * b * d
                if q >= 0 { out = [(-c + q.squareRoot()) / (2 * b), (-c - q.squareRoot()) / (2 * b)] }
            }
        } else {
            let A = b / a, B = c / a, C = d / a
            let o = (3 * B - A * A) / 9
            let q = (2 * A * A * A - 9 * A * B + 27 * C) / 54
            let disc = q * q + o * o * o, third = A / 3
            func cbrt(_ v: Double) -> Double { v < 0 ? -pow(-v, 1 / 3) : pow(v, 1 / 3) }
            if disc < 0 {
                let r = (-(o * o * o)).squareRoot()
                let phi = acos(min(max(-q / r, -1), 1)), m = 2 * cbrt(r)
                out = (0..<3).map { m * cos((phi + Double($0) * 2 * .pi) / 3) - third }
            } else {
                let s = disc.squareRoot()
                out = [cbrt(-q + s) - cbrt(q + s) - third]
                if disc == 0 { out.append(cbrt(q) - third) }
            }
        }
        return out.compactMap { t in let k = min(max(t, 0), 1); return abs(k - t) > 1e-5 ? nil : k }
    }
}
#endif
