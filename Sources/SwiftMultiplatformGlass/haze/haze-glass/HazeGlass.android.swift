// Copyright 2025, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: the values for Kotlin, which makes the RenderEffect (HazeGlass.android.kt).
#if os(Android) || os(Linux)
import SwiftMultiplatform
#if os(Android)   // Android only
import Android
#endif
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#if os(Linux) && canImport(SwiftMultiplatformSkia)
import SwiftMultiplatformSkia

/// Skia gets the glass's shaders before the first piece of glass is recorded.
private let skiaGlassShaders: Void = sc_glass_shaders(GlassShaders.fused, GlassShaders.rim)
#endif

/// The glass is a shader, which came with Android 13.
private let hasShaders = android_get_device_api_level() >= 33

extension DrawScope {
    func drawHazeGlass(_ d: HazeGlassDraw, dark: Bool) {
        guard hasShaders else { drawHazeGlassFallback(d, dark: dark); return }
        recorder.addHazeGlass(d, origin)
    }
    func drawHazeGlassRim(_ d: HazeGlassDraw) {
        let s = d.style
        guard s.specularIntensity > 0 || s.edgeShadow.a > 0 || s.rimHighlight.intensity * s.rimHighlight.width > 0 || s.edgeOutlineColor.a > 0 && s.edgeOutline.width > 0 else { return }
        guard hasShaders else { drawHazeGlassRimFallback(d); return }
        recorder.addHazeRim(d, origin)
    }
}

extension Recorder {
    /// The same start as a blur's words, then the glass's.
    func addHazeGlass(_ d: HazeGlassDraw, _ o: CGPoint) {
        #if os(Linux) && canImport(SwiftMultiplatformSkia)
        _ = skiaGlassShaders
        #endif
        with(foldsTranslation: true) { dx, dy in
            let s = d.style, optics = s.optics, k = scale * d.scale, sources = d.sources.filter { $0.layer != 0 }
            put(Op.haze); let at = words.count; put(Int32(0))
            put(d.id); put(Int32(4))
            for v in [o.x + dx, o.y + dy, d.size.width, d.size.height, d.layerBounds.minX, d.layerBounds.minY, d.layerBounds.maxX, d.layerBounds.maxY] { put(v * scale) }
            put(s.alpha); put(d.scale); put(Int32(bitPattern: s.backgroundColor.toArgb()))
            put(Int32(sources.count))
            for s in sources { put(s.layer); put((s.bounds.minX * scale).rounded()); put((s.bounds.minY * scale).rounded()) }
            put(d.blurRadius * k); put(d.depth); put(Int32(bitPattern: s.tint.toArgb()))
            var edge: CGFloat = -1
            if case .edge(let w) = optics.refractionProfile { edge = w * k }
            // In the order of GLASS_UNIFORMS in HazeGlass.android.kt.
            for v in [2 * d.scale, optics.refractionStrength, optics.refractionFoldStrength, s.ambientResponse, s.edgeSoftness * k, d.short * optics.refractionHeightFraction * k, edge, s.chromaticAberrationStrength,
                      CGFloat(s.surfaceProfile.rawValue), CGFloat(s.chromaticAberrationMode.rawValue), s.contrast, s.whitePoint, s.chromaMultiplier, optics.refractionDisplacement * k, s.contentNormalBlend, s.fresnelExponent] { put(v) }
            for i in 0..<4 { put(CGFloat(d.radii[i]) * k) }
            words[at] = Int32(words.count - at - 1)
        }
    }
    func addHazeRim(_ d: HazeGlassDraw, _ o: CGPoint) {
        #if os(Linux) && canImport(SwiftMultiplatformSkia)
        _ = skiaGlassShaders
        #endif
        with(foldsTranslation: true) { dx, dy in
            let s = d.style
            put(Op.hazeRim); let at = words.count; put(Int32(0))
            put((o.x + dx) * scale); put((o.y + dy) * scale); put(s.alpha); put(Int32(bitPattern: s.edgeShadow.toArgb())); put(Int32(bitPattern: s.edgeOutlineColor.toArgb()))
            put(d.size.width * scale); put(d.size.height * scale); put(d.light.x * scale); put(d.light.y * scale)
            for i in 0..<4 { put(CGFloat(d.radii[i]) * scale) }
            // In the order of RIM_UNIFORMS.
            for v in [2, s.specularIntensity, s.specularExponent, s.edgeSoftness * scale, s.rimHighlight.intensity, s.rimHighlight.width * scale, s.rimHighlight.sides,
                      s.edgeOutlineColor.a > 0 ? s.edgeOutline.width * scale : 0, s.edgeOutline.topAndBottomStrength, 1, 0] { put(v) }
            words[at] = Int32(words.count - at - 1)
        }
    }
}

#if os(Android)   // Android only
/// 0: the glass, 1: its rim. Kotlin asks once for each.
@_cdecl("Java_dev_swiftmultiplatform_haze_GlassShaders_source")
public func glassShaderSource(_ e: JNIEnvironment, _ cls: jclass, _ which: jint) -> jstring? {
    let u = Array((which == 0 ? GlassShaders.fused : GlassShaders.rim).utf16)
    return u.withUnsafeBufferPointer { e.pointee!.pointee.NewString!(e, $0.baseAddress, jsize($0.count)) }
}
#endif
#endif
