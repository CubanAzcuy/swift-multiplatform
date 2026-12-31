// Copyright 2026, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: translated to Swift, with what one element needs of GlassRuntimeEffect and GlassRenderParams. Not here: glass that flows
// together (hazeGlassContainer), the responses to touch, continuous corners, and the sharp detail over the refraction.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform

public extension Modifier {
    /// Lays glass behind this element's content: what `input` shows there, bent at the edge, blurred and tinted.
    /// `.content` is not supported for glass: the element then draws as if it had no effect.
    __consuming func hazeGlass(_ input: HazeInput, style: GlassStyle = GlassStyle(), performanceMode: HazePerformanceMode? = nil, expandLayerBounds: Bool = true) -> Modifier {
        then(HazeGlassElement(input: input, style: style, mode: performanceMode, expand: expandLayerBounds))
    }
    __consuming func hazeGlass(_ state: HazeState, style: GlassStyle = GlassStyle(), performanceMode: HazePerformanceMode? = nil) -> Modifier {
        hazeGlass(.sources(state), style: style, performanceMode: performanceMode)
    }
}

struct HazeGlassElement: ModifierNodeElement {
    let input: HazeInput, style: GlassStyle, mode: HazePerformanceMode?, expand: Bool
    static func == (a: Self, b: Self) -> Bool {
        // Styles are closures: the same only where the style says what went into it.
        a.style.inputs != nil && a.style.inputs == b.style.inputs && a.mode == b.mode && a.expand == b.expand && a.input.isSame(as: b.input)
    }
    func create() -> HazeGlassNode { HazeGlassNode(self) }
    func update(_ n: HazeGlassNode) { n.config = self; n.version.value += 1 }
}

/// One piece of glass. Lengths are in points, relative to the element's own corner.
struct HazeGlassDraw {
    let id: Int32, size: CGSize, style: ResolvedGlassStyle, scale: CGFloat
    let sources: [HazeBlurDraw.Source], layerBounds: CGRect
    let radii: SIMD4<Float>, light: CGPoint
    var short: CGFloat { min(size.width, size.height) }
    var depth: CGFloat { min(max(style.optics.depth.resolve(short), 0), 1) }
    var blurRadius: CGFloat { style.optics.blurRadius.resolve(short) }
}

final class HazeGlassNode: HazeEffectNode, DrawModifierNode {
    var config: HazeGlassElement
    init(_ c: HazeGlassElement) { config = c }

    func draw(_ scope: ContentDrawScope) {
        _ = version.value
        let dark = currentValueOf(LocalColorScheme).isDark
        let s = ResolvedGlassStyle.resolve(local: currentValueOf(LocalGlassStyle), explicit: config.style, isDark: dark)
        guard case .sources(let state, let selection) = config.input, s.alpha > 0, scope.size.width > 0, scope.size.height > 0 else { scope.drawContent(); return }
        let scale = (config.mode ?? currentValueOf(LocalHazePerformanceMode)).resolveBlurInputScale(), own = CGRect(origin: .zero, size: scope.size), direction = currentValueOf(LocalLayoutDirection), rtl = direction == .rtl
        let h = s.lightPosition.h.fraction(rtl: rtl), v = s.lightPosition.v.fraction
        func glass(_ sources: [HazeBlurDraw.Source], _ layer: CGRect) -> HazeGlassDraw {
            HazeGlassDraw(id: id, size: scope.size, style: s, scale: scale, sources: sources, layerBounds: layer, radii: s.shape.radii(for: scope.size, direction), light: CGPoint(x: scope.size.width * h, y: scope.size.height * v))
        }
        let plain = glass([], own)
        // calculateGlassSamplePaddingPx: as far as the blur and the bending can reach.
        // An edge that bends only looks inwards, so it needs no more around it (unlike the original, which always counts it).
        let bend: CGFloat; if case .edge = s.optics.refractionProfile { bend = 0 } else { bend = s.optics.refractionDisplacement * s.optics.refractionStrength * (1 + 0.5 * s.chromaticAberrationStrength) }
        let reach = (plain.depth > 0 ? plain.blurRadius : 0) + bend + max(s.edgeSoftness, s.edgeOutline.width)
        if let b = behind(state, selection, expanded: config.expand ? own.insetBy(dx: -reach, dy: -reach) : own, always: false) { scope.drawHazeGlass(glass(b.sources, b.layer), dark: dark) }
        scope.drawContent()
        scope.drawHazeGlassRim(plain)
    }
}

extension DrawScope {
    /// FallbackGlassDelegate, without its picture behind: an even colour that covers as much as the blur would.
    func drawHazeGlassFallback(_ d: HazeGlassDraw, dark: Bool) {
        let automatic = d.style.isClear || !dark ? Color(1, 1, 1) : Color(0, 0, 0)
        let fill = d.style.fallbackColor ?? automatic.copy(alpha: Float(min(d.depth * min(d.blurRadius / 25, 1), 1)))
        for c in [fill, d.style.tint] where c.a > 0 { drawRoundRect(c.copy(alpha: c.a * Float(d.style.alpha)), cornerRadius: CGFloat(d.radii.max())) }
    }
    func drawHazeGlassRimFallback(_ d: HazeGlassDraw) {
        let r = CGFloat(d.radii.max()), w = d.style.rimHighlight.width
        if w > 0, d.style.rimHighlight.intensity > 0 {
            drawRoundRect(Color(1, 1, 1, Float(d.style.rimHighlight.intensity * d.style.alpha)), topLeft: CGPoint(x: w / 2, y: w / 2), size: CGSize(width: size.width - w, height: size.height - w), cornerRadius: max(r - w / 2, 0), style: .stroke(width: w))
        }
    }
}
#endif
