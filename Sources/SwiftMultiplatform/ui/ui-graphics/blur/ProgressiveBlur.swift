/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the radii are points, a mask "shader" is a Brush (or a RuntimeShader). With ActualProgressiveBlurEffect and ProgressiveBlurRenderEffect as one value the renderers read.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A radius at a place along a gradient.
public struct BlurStop: Equatable, Hashable {
    public let fraction: Float
    public let radius: CGFloat
    public init(fraction: Float, radius: CGFloat) {
        precondition(fraction >= 0 && fraction <= 1, "fraction must be in 0..1 but was \(fraction)")
        precondition(radius >= 0, "radius must be >= 0 but was \(radius)")
        self.fraction = fraction; self.radius = radius
    }
    public init(_ fraction: Float, _ radius: CGFloat) { self.init(fraction: fraction, radius: radius) }
    static let MaxStops = 16
}

/// How the radius of a progressive blur changes over the layer.
public struct BlurRadiusSpec: Equatable {
    enum Kind {
        case uniform(CGFloat)
        case gradient(vertical: Bool, start: CGFloat, end: CGFloat)
        case gradientStops(vertical: Bool, [BlurStop])
        case linear(CGPoint, CGPoint, CGFloat, CGFloat)
        case linearStops(CGPoint, CGPoint, [BlurStop])
        case radial(CGFloat, CGFloat, center: CGPoint?, fallOffRadius: CGFloat?)
        case radialStops([BlurStop], center: CGPoint?, fallOffRadius: CGFloat?)
        case shader(maxRadius: CGFloat, (Density, CGSize) -> Brush)
    }
    let kind: Kind

    public func createRenderEffect(size: CGSize, density: Density, edgeTreatment: TileMode = .clamp) -> RenderEffect {
        if case let .uniform(r) = kind {
            return r > 0 ? .blur(radiusX: r, radiusY: r, edgeTreatment: edgeTreatment == .decal ? .decal : .clamp) : .offset(x: 0, y: 0)
        }
        return .progressiveBlur(ProgressiveBlurEffect(spec: self, size: size, density: density, edgeTreatment: edgeTreatment))
    }

    public static func uniform(_ radius: CGFloat) -> BlurRadiusSpec {
        requireNonNegative(radius, "radius"); return BlurRadiusSpec(kind: .uniform(radius))
    }
    public static func verticalGradient(startRadius: CGFloat, endRadius: CGFloat) -> BlurRadiusSpec {
        requireNonNegative(startRadius, "startRadius"); requireNonNegative(endRadius, "endRadius")
        return BlurRadiusSpec(kind: .gradient(vertical: true, start: startRadius, end: endRadius))
    }
    public static func verticalGradient(_ stops: [BlurStop]) -> BlurRadiusSpec {
        BlurRadiusSpec(kind: .gradientStops(vertical: true, validatedStops(stops)))
    }
    public static func horizontalGradient(startRadius: CGFloat, endRadius: CGFloat) -> BlurRadiusSpec {
        requireNonNegative(startRadius, "startRadius"); requireNonNegative(endRadius, "endRadius")
        return BlurRadiusSpec(kind: .gradient(vertical: false, start: startRadius, end: endRadius))
    }
    public static func horizontalGradient(_ stops: [BlurStop]) -> BlurRadiusSpec {
        BlurRadiusSpec(kind: .gradientStops(vertical: false, validatedStops(stops)))
    }
    public static func linearGradient(start: CGPoint, end: CGPoint, startRadius: CGFloat, endRadius: CGFloat) -> BlurRadiusSpec {
        requireNonNegative(startRadius, "startRadius"); requireNonNegative(endRadius, "endRadius")
        return BlurRadiusSpec(kind: .linear(start, end, startRadius, endRadius))
    }
    public static func linearGradient(start: CGPoint, end: CGPoint, stops: [BlurStop]) -> BlurRadiusSpec {
        BlurRadiusSpec(kind: .linearStops(start, end, validatedStops(stops)))
    }
    /// `center` nil is the middle, `fallOffRadius` nil half the smaller side.
    public static func radialGradient(startRadius: CGFloat, endRadius: CGFloat, center: CGPoint? = nil, fallOffRadius: CGFloat? = nil) -> BlurRadiusSpec {
        requireNonNegative(startRadius, "startRadius"); requireNonNegative(endRadius, "endRadius")
        requirePositiveFallOff(fallOffRadius)
        return BlurRadiusSpec(kind: .radial(startRadius, endRadius, center: center, fallOffRadius: fallOffRadius))
    }
    public static func radialGradient(stops: [BlurStop], center: CGPoint? = nil, fallOffRadius: CGFloat? = nil) -> BlurRadiusSpec {
        requirePositiveFallOff(fallOffRadius)
        return BlurRadiusSpec(kind: .radialStops(validatedStops(stops), center: center, fallOffRadius: fallOffRadius))
    }
    /// The alpha of what `block` gives, over the layer's size, is the share of `maxRadius` at each place.
    public static func shader(maxRadius: CGFloat, _ block: @escaping (Density, CGSize) -> Brush) -> BlurRadiusSpec {
        requireNonNegative(maxRadius, "maxRadius")
        return BlurRadiusSpec(kind: .shader(maxRadius: maxRadius, block))
    }

    private static func requireNonNegative(_ radius: CGFloat, _ name: String) {
        precondition(radius >= 0, "\(name) must be >= 0 but was \(radius)")
    }
    private static func requirePositiveFallOff(_ r: CGFloat?) {
        precondition(r == nil || !r!.isFinite || r! > 0, "fallOffRadius must be positive when specified")
    }
    private static func validatedStops(_ stops: [BlurStop]) -> [BlurStop] {
        precondition(stops.count >= 2 && stops.count <= BlurStop.MaxStops, "expected between 2 and \(BlurStop.MaxStops) stops but was \(stops.count)")
        return stops.sorted { $0.fraction < $1.fraction }
    }

    public static func == (a: BlurRadiusSpec, b: BlurRadiusSpec) -> Bool {
        switch (a.kind, b.kind) {
        case let (.uniform(x), .uniform(y)): return x == y
        case let (.gradient(v, s, e), .gradient(w, t, f)): return v == w && s == t && e == f
        case let (.gradientStops(v, s), .gradientStops(w, t)): return v == w && s == t
        case let (.linear(a, b, c, d), .linear(e, f, g, h)): return a == e && b == f && c == g && d == h
        case let (.linearStops(a, b, c), .linearStops(d, e, f)): return a == d && b == e && c == f
        case let (.radial(a, b, c, d), .radial(e, f, g, h)): return a == e && b == f && c == g && d == h
        case let (.radialStops(a, b, c), .radialStops(d, e, f)): return a == d && b == e && c == f
        default: return false       // a shader may give something else each time
        }
    }
}

/// Compose's ProgressiveBlurRenderEffect: the spec for a layer of one size.
public struct ProgressiveBlurEffect: Equatable {
    public let radius: BlurRadiusSpec
    public let size: CGSize
    public let density: Density
    public let edgeTreatment: TileMode
    init(spec: BlurRadiusSpec, size: CGSize, density: Density, edgeTreatment: TileMode) {
        radius = spec; self.size = size; self.density = density; self.edgeTreatment = edgeTreatment
        mask = ProgressiveBlurEffect.resolve(spec, size, density)
    }

    /// The largest radius in points (the shader holds it to 150 pixels), and where which share of it goes. Nil: nothing to blur.
    package let mask: ProgressiveBlurMask?

    package var isDecal: Bool { edgeTreatment == .decal }
    /// How far the result reaches past the layer's bounds, in points.
    var outset: CGFloat { isDecal ? min(mask?.maxRadius ?? 0, 150 / density.density).rounded(.up) : 0 }

    public static func == (a: ProgressiveBlurEffect, b: ProgressiveBlurEffect) -> Bool {
        a.radius == b.radius && a.size == b.size && a.density == b.density && a.edgeTreatment == b.edgeTreatment
    }

    private static func resolve(_ spec: BlurRadiusSpec, _ size: CGSize, _ density: Density) -> ProgressiveBlurMask? {
        func stops(_ list: [BlurStop]) -> (CGFloat, [Float], [Float])? {
            let most = list.map(\.radius).max() ?? 0
            guard most > 0 else { return nil }
            var intensities = list.map { Float($0.radius / most) }, positions = list.map(\.fraction)
            while positions.count < BlurStop.MaxStops { positions.append(1); intensities.append(intensities[list.count - 1]) }
            return (most, intensities, positions)
        }
        func two(_ s: CGFloat, _ e: CGFloat) -> (CGFloat, [Float], [Float])? { stops([BlurStop(0, s), BlurStop(1, e)]) }
        func linear(_ v: (CGFloat, [Float], [Float])?, _ a: CGPoint, _ b: CGPoint) -> ProgressiveBlurMask? {
            v.map { ProgressiveBlurMask(maxRadius: $0.0, source: .linear(a, b), intensities: $0.1, positions: $0.2) }
        }
        func radial(_ v: (CGFloat, [Float], [Float])?, _ center: CGPoint?, _ fallOff: CGFloat?) -> ProgressiveBlurMask? {
            let c = center.flatMap { $0.x.isNaN || $0.y.isNaN ? nil : $0 } ?? CGPoint(x: size.width / 2, y: size.height / 2)
            let r = fallOff.flatMap { $0.isFinite ? $0 : nil } ?? min(size.width, size.height) / 2
            return v.map { ProgressiveBlurMask(maxRadius: $0.0, source: .radial(c, r), intensities: $0.1, positions: $0.2) }
        }
        switch spec.kind {
        case .uniform: return nil
        case let .gradient(vertical, s, e):
            var m = linear(two(s, e), .zero, vertical ? CGPoint(x: 0, y: size.height) : CGPoint(x: size.width, y: 0))
            m?.twoPoint = true
            return m
        case let .gradientStops(vertical, list):
            return linear(stops(list), .zero, vertical ? CGPoint(x: 0, y: size.height) : CGPoint(x: size.width, y: 0))
        case let .linear(a, b, s, e): return linear(two(s, e), a, b)
        case let .linearStops(a, b, list): return linear(stops(list), a, b)
        case let .radial(s, e, c, f): return radial(two(s, e), c, f)
        case let .radialStops(list, c, f): return radial(stops(list), c, f)
        case let .shader(maxRadius, block):
            guard maxRadius > 0 else { return nil }
            #if canImport(UIKit)
            let brush = BrushAlpha.readable(block(density, size), size)
            #else
            let brush = block(density, size)
            #endif
            return ProgressiveBlurMask(maxRadius: maxRadius, source: .brush(brush), intensities: [], positions: [])
        }
    }

    func hash(into h: inout Hasher) {
        guard let m = mask else { return }
        h.combine(size.width); h.combine(size.height); h.combine(isDecal); h.combine(m.maxRadius)
        h.combine(m.intensities); h.combine(m.positions); h.combine(m.twoPoint)
        switch m.source {
        case let .linear(a, b): h.combine(0); h.combine(a.x); h.combine(a.y); h.combine(b.x); h.combine(b.y)
        case let .radial(c, r): h.combine(1); h.combine(c.x); h.combine(c.y); h.combine(r)
        case let .brush(unplaced):
            // As placed in the layer: a turned brush, a composite or an app's own differs only there.
            let b = unplaced.placed(in: CGRect(origin: .zero, size: size))
            h.combine(2); h.combine(b.kind); h.combine(b.from); h.combine(b.to); h.combine(b.tileMode.rawValue)
            h.combine(b.start.a); h.combine(b.end.a)
            for s in b.stops ?? [] { h.combine(s.offset); h.combine(s.color.a) }
            if let s = b.shader { h.combine(ObjectIdentifier(s)); h.combine(s.uniformBytes) }
            if let i = b.image { h.combine(ObjectIdentifier(i)); h.combine(b.tileModeY.rawValue) }
        }
    }
}

package struct ProgressiveBlurMask {
    package enum Source { case linear(CGPoint, CGPoint), radial(CGPoint, CGFloat), brush(Brush) }
    package var maxRadius: CGFloat
    package var source: Source
    package var intensities: [Float], positions: [Float]
    /// A vertical or horizontal gradient between two radii, which Compose does without a mask.
    package var twoPoint = false
}
#endif
