// Copyright 2025, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: the blur is the renderer's own pass over what is already drawn beneath, so the picked sources only say where there is one.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime

func platformIsBlurEnabledByDefault() -> Bool { true }

extension ContentDrawScope {
    func drawHazeContent(_ d: HazeBlurDraw) { drawContent(); drawHazeScrim(d.style) }
}
extension DrawScope {
    func drawHazeBlur(_ d: HazeBlurDraw) {
        // The pass knows neither noise nor other blend modes; plain tints are put together into one.
        var tint = Color(0, 0, 0, 0)
        for case let .tint(c, .srcOver) in d.style.colorEffects { tint = tint.a == 0 ? c : c.compositeOver(tint) }
        var fade: Float = 0
        if case let .linearGradient(_, start, a, end, b)? = d.style.progressive, start.y != end.y, a != b { fade = a > b ? 1 : -1 }
        var g = GlassSpec(rect: CGRect(origin: origin, size: size), radii: .zero, cornerStyle: 0, blur: RenderEffect.sigma(forRadius: d.style.blurRadius), refraction: 0, bezel: 0,
                          tint: tint, saturation: 1, highlight: 0, dispersion: 0, alpha: Float(d.style.alpha), edgeFade: fade, rimWidth: 0)
        g.adaptsToSetting = false
        recorder.addGlass(g)
    }
}
#endif
