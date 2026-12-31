// Copyright 2024, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: translated to Swift. Lengths are in points.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// An effect that is stronger in one place than in another. Intensities are 0...1.
public enum HazeProgressive: Equatable {
    /// `.infinity` in `end` is the far edge.
    case linearGradient(easing: Easing = EaseIn, start: CGPoint = .zero, startIntensity: CGFloat = 0,
                        end: CGPoint = CGPoint(x: CGFloat.infinity, y: CGFloat.infinity), endIntensity: CGFloat = 1)
    /// `center` nil is the middle; an infinite `radius` is half the shorter side.
    case radialGradient(easing: Easing = EaseIn, center: CGPoint? = nil, centerIntensity: CGFloat = 1,
                        radius: CGFloat = .infinity, radiusIntensity: CGFloat = 0)
    /// The brush's alpha is the intensity.
    case brush(Brush)

    public static func verticalGradient(easing: Easing = EaseIn, startY: CGFloat = 0, startIntensity: CGFloat = 0, endY: CGFloat = .infinity, endIntensity: CGFloat = 1) -> HazeProgressive {
        .linearGradient(easing: easing, start: CGPoint(x: 0, y: startY), startIntensity: startIntensity, end: CGPoint(x: 0, y: endY), endIntensity: endIntensity)
    }
    public static func horizontalGradient(easing: Easing = EaseIn, startX: CGFloat = 0, startIntensity: CGFloat = 0, endX: CGFloat = .infinity, endIntensity: CGFloat = 1) -> HazeProgressive {
        .linearGradient(easing: easing, start: CGPoint(x: startX, y: 0), startIntensity: startIntensity, end: CGPoint(x: endX, y: 0), endIntensity: endIntensity)
    }

    /// The intensity as the alpha of a brush for an area of `size`, with `numStops` samples.
    func asBrush(_ size: CGSize, numStops: Int = 20) -> Brush {
        func stops(_ easing: Easing, _ a: CGFloat, _ b: CGFloat) -> [ColorStop] {
            (0..<numStops).map { i in
                let x = Float(i) / Float(numStops - 1)
                return ColorStop(x, Color(1, 0, 1, Float(a) + (Float(b) - Float(a)) * easing.transform(x)))
            }
        }
        // Our brushes count in fractions of what they fill.
        func unit(_ p: CGPoint) -> SIMD2<Float> {
            SIMD2(p.x == .infinity ? 1 : Float(p.x / max(size.width, 1)), p.y == .infinity ? 1 : Float(p.y / max(size.height, 1)))
        }
        switch self {
        case let .linearGradient(easing, start, a, end, b):
            return Brush(kind: .linear, start: Color(1, 0, 1, Float(a)), end: Color(1, 0, 1, Float(b)), from: unit(start), to: unit(end), stops: stops(easing, a, b))
        case let .radialGradient(easing, center, a, radius, b):
            return Brush(kind: .radial, start: Color(1, 0, 1, Float(a)), end: Color(1, 0, 1, Float(b)), from: center.map(unit) ?? SIMD2(0.5, 0.5),
                         to: SIMD2(radius == .infinity ? 0 : Float(radius), 0), stops: stops(easing, a, b))
        case .brush(let b): return b
        }
    }
}
#endif
