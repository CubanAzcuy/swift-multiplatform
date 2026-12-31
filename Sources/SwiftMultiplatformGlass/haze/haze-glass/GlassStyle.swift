// Copyright 2025, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: translated to Swift, with GlassDefaults. Any `Shape` made of round corners works; the responses to touch and the clear glass's sharp detail are left out.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// How glass looks. Styles add up: `a.then(b)` is `a` with what `b` sets on top. Every style starts from `regular`.
///
///     GlassStyle.regular.then { $0.shape(.rounded(28)); $0.tint(Color.black.copy(alpha: 0.1)); $0.blurRadius(12) }
public struct GlassStyle {
    private var styles: [(GlassStyleScope) -> Void] = []
    /// All that the blocks take from outside, for a style the library makes: two with the same are the same.
    var inputs: Inputs?
    struct Inputs: Equatable { let dark: Bool, shape: Shape, tint: Color, blur: CGFloat }
    /// Sets nothing.
    public init() {}
    public init(_ block: @escaping (GlassStyleScope) -> Void) { styles = [block] }
    public func then(_ other: GlassStyle) -> GlassStyle { var s = self; s.styles += other.styles; s.inputs = nil; return s }
    public func then(_ block: @escaping (GlassStyleScope) -> Void) -> GlassStyle { then(GlassStyle(block)) }
    func replay(_ scope: GlassStyleScope) { for s in styles { s(scope) } }

    /// Frosted glass, for light and dark surroundings.
    public static let regular = GlassStyle { s in (s.isDark ? regularDark : regularLight).replay(s) }
    public static let regularLight = GlassStyle { s in
        // What isn't part of this look stays as earlier styles set it.
        let old = s.resolved
        var new = ResolvedGlassStyle(shape: old.shape, tint: old.tint)
        new.backgroundColor = old.backgroundColor; new.fallbackColor = old.fallbackColor; new.alpha = old.alpha; new.lightPosition = old.lightPosition
        s.resolved = new
    }
    public static let regularDark = GlassStyle { s in
        regularLight.replay(s)
        s.specularIntensity(0.38); s.edgeShadow(Color(0, 0, 0, 0.32)); s.ambientResponse(0.08); s.contrast(-0.31); s.whitePoint(-0.23); s.chromaMultiplier(1.25)
        s.edgeOutline(Color(0, 0, 0, 0.6), 0.7, topAndBottomStrength: 0.1); s.rimHighlight(0.25, 1, 0)
    }
    /// Barely blurred, with strong bending at the edge.
    public static let clear = GlassStyle { s in
        s.resolved.isClear = true
        s.optics(.clear); s.specularIntensity(0.55); s.edgeShadow(Color(0, 0, 0, 0.1)); s.ambientResponse(0.08); s.edgeSoftness(1); s.chromaticAberrationStrength(0.04)
        s.surfaceProfile(.circle); s.chromaticAberrationMode(.simple); s.contrast(0.08); s.whitePoint(0.17); s.chromaMultiplier(1.05); s.contentNormalBlend(0.1)
        s.specularExponent(16); s.fresnelExponent(2.5); s.edgeOutline(Color(0, 0, 0, 0.58), 0.7, topAndBottomStrength: 0); s.rimHighlight(1, 1, 0)
    }
}

public let LocalGlassStyle = compositionLocalOf { GlassStyle() }

public final class GlassStyleScope {
    var resolved = ResolvedGlassStyle()
    let isDark: Bool
    init(isDark: Bool) { self.isDark = isDark }
    private func unit(_ v: CGFloat) -> CGFloat { precondition(v >= 0 && v <= 1, "must be in 0...1"); return v }
    private func signed(_ v: CGFloat) -> CGFloat { precondition(v >= -1 && v <= 1, "must be in -1...1"); return v }
    private func length(_ v: CGFloat) -> CGFloat { precondition(v.isFinite && v >= 0, "must be finite and not negative"); return v }

    /// A shape with round corners.
    public func shape(_ shape: Shape) { resolved.shape = shape }
    public func optics(_ optics: GlassOptics) { resolved.optics = optics }
    public func optics(_ transform: (inout GlassOptics) -> Void) { transform(&resolved.optics) }
    /// Short for changing the optics' blur.
    public func blurRadius(_ radius: CGFloat) { resolved.optics.blurRadius = .fixed(length(radius)) }
    public func specularIntensity(_ intensity: CGFloat) { resolved.specularIntensity = unit(intensity) }
    public func edgeShadow(_ color: Color) { resolved.edgeShadow = color }
    /// A bright line inside the edge: full strength at the top and bottom, `sides` of it at the left and right.
    public func rimHighlight(_ intensity: CGFloat, _ width: CGFloat, _ sides: CGFloat) { resolved.rimHighlight = (unit(intensity), length(width), unit(sides)) }
    /// A line just outside the edge.
    public func edgeOutline(_ color: Color, _ width: CGFloat, topAndBottomStrength: CGFloat = 1) { resolved.edgeOutlineColor = color; resolved.edgeOutline = (length(width), unit(topAndBottomStrength)) }
    public func ambientResponse(_ response: CGFloat) { resolved.ambientResponse = unit(response) }
    /// Lies under the sources, for where they are see-through.
    public func backgroundColor(_ color: Color) { resolved.backgroundColor = color }
    /// Drawn in place of the glass where that isn't possible.
    public func fallbackColor(_ color: Color?) { resolved.fallbackColor = color }
    public func tint(_ color: Color) { resolved.tint = color }
    public func edgeSoftness(_ softness: CGFloat) { resolved.edgeSoftness = length(softness) }
    /// Where the light stands, relative to the glass.
    public func lightPosition(_ alignment: Alignment) { resolved.lightPosition = alignment }
    public func chromaticAberrationStrength(_ strength: CGFloat) { resolved.chromaticAberrationStrength = unit(strength) }
    public func surfaceProfile(_ profile: SurfaceProfile) { resolved.surfaceProfile = profile }
    public func chromaticAberrationMode(_ mode: ChromaticAberrationMode) { resolved.chromaticAberrationMode = mode }
    public func alpha(_ alpha: CGFloat) { resolved.alpha = min(max(alpha, 0), 1) }
    public func contrast(_ contrast: CGFloat) { resolved.contrast = signed(contrast) }
    public func whitePoint(_ whitePoint: CGFloat) { resolved.whitePoint = signed(whitePoint) }
    public func chromaMultiplier(_ multiplier: CGFloat) { precondition(multiplier >= 0 && multiplier <= 2); resolved.chromaMultiplier = multiplier }
    public func contentNormalBlend(_ blend: CGFloat) { resolved.contentNormalBlend = unit(blend) }
    public func specularExponent(_ exponent: CGFloat) { resolved.specularExponent = length(exponent) }
    public func fresnelExponent(_ exponent: CGFloat) { resolved.fresnelExponent = length(exponent) }
}

/// The values of `GlassDefaults` and of the light `regular` style, until something else is set.
struct ResolvedGlassStyle {
    var shape = Shape.rounded(16), tint = Color(0, 0, 0, 0)
    var optics = GlassOptics.regular, isClear = false
    var specularIntensity: CGFloat = 0.48, edgeShadow = Color(0, 0, 0, 0.14), ambientResponse: CGFloat = 0.15
    var backgroundColor = Color(0, 0, 0, 0), fallbackColor: Color?
    var edgeSoftness: CGFloat = 1, lightPosition = Alignment.center
    var chromaticAberrationStrength: CGFloat = 0, surfaceProfile = SurfaceProfile.circle, chromaticAberrationMode = ChromaticAberrationMode.simple
    var alpha: CGFloat = 1, contrast: CGFloat = 0, whitePoint: CGFloat = 0.55, chromaMultiplier: CGFloat = 1.5, contentNormalBlend: CGFloat = 0.15
    var specularExponent: CGFloat = 24, fresnelExponent: CGFloat = 3
    var rimHighlight: (intensity: CGFloat, width: CGFloat, sides: CGFloat) = (0.7, 1, 0)
    var edgeOutlineColor = Color(0, 0, 0, 0.58), edgeOutline: (width: CGFloat, topAndBottomStrength: CGFloat) = (0.7, 0.42)

    static func resolve(local: GlassStyle, explicit: GlassStyle, isDark: Bool) -> ResolvedGlassStyle {
        let s = GlassStyleScope(isDark: isDark)
        GlassStyle.regular.replay(s); local.replay(s); explicit.replay(s)
        return s.resolved
    }
}
#endif
