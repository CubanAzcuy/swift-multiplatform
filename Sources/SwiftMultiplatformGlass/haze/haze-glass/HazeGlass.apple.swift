// Copyright 2026, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: the glass is the renderer's own pass over what is already drawn beneath, set as near to Haze's as it goes.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit)
import SwiftMultiplatformRuntime
import SwiftMultiplatform

extension DrawScope {
    func drawHazeGlass(_ d: HazeGlassDraw, dark: Bool) {
        let o = d.style.optics, bend = min(o.refractionStrength * o.refractionDisplacement, d.short / 2)
        let width: CGFloat; if case .edge(let w) = o.refractionProfile { width = w } else { width = d.short * o.refractionHeightFraction }
        // The colour grading as a veil: towards white or black by the white point, then the tint.
        let w = d.style.whitePoint, veil = Color(w > 0 ? 1 : 0, w > 0 ? 1 : 0, w > 0 ? 1 : 0, Float(abs(w)))
        var g = GlassSpec(rect: CGRect(origin: origin, size: size), radii: d.radii, cornerStyle: d.style.shape.cornerStyle, blur: RenderEffect.sigma(forRadius: d.blurRadius * d.depth), refraction: min(bend * 0.45, d.short * 0.45),
                          bezel: min(width, d.short * 0.45), tint: d.style.tint.compositeOver(veil), saturation: Float(d.style.chromaMultiplier), highlight: Float(d.style.rimHighlight.intensity * 0.25),
                          dispersion: Float(d.style.chromaticAberrationStrength), dark: dark, alpha: Float(d.style.alpha), rimWidth: Float(d.style.rimHighlight.width))
        g.adaptsToSetting = false
        recorder.addGlass(g)
    }
    /// Part of the pass above.
    func drawHazeGlassRim(_ d: HazeGlassDraw) {}
}
#endif
