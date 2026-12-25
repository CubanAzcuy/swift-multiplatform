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
// Modified for SwiftMultiplatform: translated to Swift, as one struct for every kind of easing.

/// Compose's Easing: how far an animation is at each fraction of its time. A cubic Bézier curve, or a function of your own:
/// `Easing { fraction in fraction * fraction }`.
public struct Easing: Hashable {
    let x1, y1, x2, y2: Float
    let isLinear: Bool
    /// Its own function; two are equal when they are the same one.
    private final class Function { let transform: (Float) -> Float; init(_ f: @escaping (Float) -> Float) { transform = f } }
    private let function: Function?
    /// The lowest and highest the curve goes: outside 0...1 for one that swings back.
    private let low, high: Float

    public init(_ x1: Float, _ y1: Float, _ x2: Float, _ y2: Float) {
        precondition(!x1.isNaN && !y1.isNaN && !x2.isNaN && !y2.isNaN, "Parameters to CubicBezierEasing cannot be NaN. Actual parameters are: \(x1), \(y1), \(x2), \(y2).")
        self.x1 = x1; self.y1 = y1; self.x2 = x2; self.y2 = y2; isLinear = false; function = nil
        (low, high) = Easing.verticalBounds(y1, y2)
    }
    public init(_ transform: @escaping (Float) -> Float) {
        x1 = 0; y1 = 0; x2 = 1; y2 = 1; isLinear = false; function = Function(transform); low = 0; high = 1
    }
    private init(linearCurve: Bool) { x1 = 0; y1 = 0; x2 = 1; y2 = 1; isLinear = linearCurve; function = nil; low = 0; high = 1 }

    public static let linear = Easing(linearCurve: true)

    public static func == (a: Easing, b: Easing) -> Bool {
        a.function === b.function && a.isLinear == b.isLinear && a.x1 == b.x1 && a.y1 == b.y1 && a.x2 == b.x2 && a.y2 == b.y2
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(function.map(ObjectIdentifier.init)); hasher.combine(isLinear)
        hasher.combine(x1); hasher.combine(y1); hasher.combine(x2); hasher.combine(y2)
    }

    private static func bezier(_ a: Float, _ b: Float, _ t: Float) -> Float {
        let u = 1 - t
        return 3 * u * u * t * a + 3 * u * t * t * b + t * t * t
    }
    private static func slope(_ a: Float, _ b: Float, _ t: Float) -> Float {
        let u = 1 - t
        return 3 * u * u * a + 6 * u * t * (b - a) + 3 * t * t * (1 - b)
    }
    /// computeCubicVerticalBounds
    private static func verticalBounds(_ a: Float, _ b: Float) -> (Float, Float) {
        // slope(t) / 3 = a + 2(b - 2a)t + (1 - 3b + 3a)t²
        let q = 1 - 3 * b + 3 * a, h = b - 2 * a
        var low: Float = 0, high: Float = 1
        func see(_ t: Float) { if t > 0, t < 1 { let y = bezier(a, b, t); low = min(low, y); high = max(high, y) } }
        if abs(q) < 1e-7 { if h != 0 { see(-a / (2 * h)) } } else {
            let d = h * h - q * a
            if d >= 0 { let r = d.squareRoot(); see((-h + r) / q); see((-h - r) / q) }
        }
        return (low, high)
    }

    /// Solves x(t) = fraction for t (Newton, then bisection), returns y(t).
    public func transform(_ fraction: Float) -> Float {
        if let function { return function.transform(fraction) }
        if isLinear || !(fraction > 0 && fraction < 1) { return fraction }
        func y(_ t: Float) -> Float { min(max(Easing.bezier(y1, y2, t), low), high) }
        var t = fraction
        for _ in 0..<8 {
            let err = Easing.bezier(x1, x2, t) - fraction
            let d = Easing.slope(x1, x2, t)
            // Close enough: one step more brings t to what a Float holds, as exact as Compose's solution of the cubic.
            if abs(err) < 1e-5 { return y(abs(d) < 1e-6 ? t : t - err / d) }
            if abs(d) < 1e-6 { break }
            t -= err / d
        }
        var lo: Float = 0, hi: Float = 1
        t = fraction
        for _ in 0..<30 {
            let x = Easing.bezier(x1, x2, t)
            if abs(x - fraction) < 1e-5 { break }
            if x < fraction { lo = t } else { hi = t }
            t = (lo + hi) / 2
        }
        return y(t)
    }
}

/// Elements exiting a screen or moving on it.
public let FastOutSlowInEasing = Easing(0.4, 0, 0.2, 1)
/// Incoming elements.
public let LinearOutSlowInEasing = Easing(0, 0, 0.2, 1)
/// Elements that leave for good.
public let FastOutLinearInEasing = Easing(0.4, 0, 1, 1)
public let LinearEasing = Easing.linear
public func CubicBezierEasing(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Easing { Easing(a, b, c, d) }
