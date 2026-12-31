// Copyright 2026, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: translated to Swift, with OpticalSizeValue, RefractionProfile, SurfaceProfile and ChromaticAberrationMode; `progressive` is left out.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// How the glass bends and blurs what is behind it.
public struct GlassOptics: Equatable {
    public var refractionStrength: CGFloat, refractionHeightFraction: CGFloat, refractionDisplacement: CGFloat
    /// How much of the blur is mixed over the sharp picture.
    public var depth: OpticalSizeValue
    public var blurRadius: OpticalSizeValue
    public var refractionFoldStrength: CGFloat, refractionDetailIntensity: CGFloat
    public var refractionProfile: RefractionProfile

    public init(refractionStrength: CGFloat = 0.7, refractionHeightFraction: CGFloat = 0.25, refractionDisplacement: CGFloat = 15, depth: OpticalSizeValue = .fixed(1),
                blurRadius: OpticalSizeValue = .fixed(14), refractionFoldStrength: CGFloat = 0, refractionDetailIntensity: CGFloat = 0.76, refractionProfile: RefractionProfile = .surface) {
        self.refractionStrength = refractionStrength; self.refractionHeightFraction = refractionHeightFraction; self.refractionDisplacement = refractionDisplacement
        self.depth = depth; self.blurRadius = blurRadius; self.refractionFoldStrength = refractionFoldStrength
        self.refractionDetailIntensity = refractionDetailIntensity; self.refractionProfile = refractionProfile
    }
    public static let regular = GlassOptics(
        refractionHeightFraction: 0.15, refractionDisplacement: 48,
        depth: .responsive([.init(64, 0.65), .init(176, 1), .init(220, 1)]),
        blurRadius: .responsive([.init(64, 20), .init(176, 24), .init(220, 25)]),
        refractionDetailIntensity: 0, refractionProfile: .edge(width: 20))
    public static let clear = GlassOptics(refractionStrength: 0.85, refractionHeightFraction: 0.35, refractionDisplacement: 56, blurRadius: .fixed(1.25), refractionProfile: .edge(width: 28))
}

/// A value that can depend on the glass's shorter side.
public enum OpticalSizeValue: Equatable {
    public struct Point: Equatable {
        public let shortestDimension: CGFloat, value: CGFloat
        public init(_ shortestDimension: CGFloat, _ value: CGFloat) { self.shortestDimension = shortestDimension; self.value = value }
    }
    case fixed(CGFloat)
    /// At least two points, from small to large.
    case responsive([Point])

    func resolve(_ side: CGFloat) -> CGFloat {
        switch self {
        case .fixed(let v): return v
        case .responsive(let p):
            guard let upper = p.firstIndex(where: { $0.shortestDimension >= side }) else { return p.last!.value }
            guard upper > 0, side > 0 else { return p[0].value }
            let a = p[upper - 1], b = p[upper], t = min(max((side - a.shortestDimension) / (b.shortestDimension - a.shortestDimension), 0), 1)
            return a.value + (b.value - a.value) * t * t * (3 - 2 * t)
        }
    }
}

/// Where the glass bends: over its whole surface, or in a band along the edge.
public enum RefractionProfile: Equatable { case surface, edge(width: CGFloat) }
public enum SurfaceProfile: Int32 { case circle, squircle, concave, lip }
public enum ChromaticAberrationMode: Int32 { case simple, full }
#endif
