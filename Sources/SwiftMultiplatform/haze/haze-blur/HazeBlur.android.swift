// Copyright 2025, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: the values for Kotlin, which makes the RenderEffect (HazeBlur.android.kt).
#if os(Android) || os(Linux)
#if os(Android)   // Android only
import Android
#endif
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// RenderEffect came with Android 12. Before it Haze shows its tint.
func platformIsBlurEnabledByDefault() -> Bool { android_get_device_api_level() >= 31 }

/// Tells the source which layer it is drawn into.
struct HazeSourceLayerElement: ModifierNodeElement {
    func create() -> HazeSourceLayerNode { HazeSourceLayerNode() }
    func update(_ n: HazeSourceLayerNode) {}
}
final class HazeSourceLayerNode: ModifierNode, DrawModifierNode, TraversableNode {
    var traverseKey: AnyHashable { hazeSourceKey }
    func draw(_ scope: ContentDrawScope) {
        if let l = scope.recorder.layer, let s = findNearestAncestor(hazeSourceKey) as? HazeSourceNode, s.area.layer.value != l.id { s.area.layer.value = l.id }
        scope.drawContent()
    }
}

extension ContentDrawScope {
    /// Blurs this element's own content.
    func drawHazeContent(_ d: HazeBlurDraw) {
        guard android_get_device_api_level() >= 31 else { drawContent(); drawHazeScrim(d.style); return }
        // The content's layer is recorded, but only the effect draws it.
        let words = recorder.words.count, children = recorder.children.count
        drawContent()
        recorder.words.removeLast(recorder.words.count - words)
        guard recorder.children.count > children, let l = recorder.children.last else { return }
        recorder.addHaze(d, origin, [HazeBlurDraw.Source(layer: l.id, bounds: CGRect(origin: .zero, size: size))], own: true)
    }
}
extension DrawScope {
    func drawHazeBlur(_ d: HazeBlurDraw) {
        guard android_get_device_api_level() >= 31 else { drawHazeScrim(d.style); return }
        recorder.addHaze(d, origin, d.sources.filter { $0.layer != 0 }, own: false)
    }
}

extension Recorder {
    func addHaze(_ d: HazeBlurDraw, _ o: CGPoint, _ sources: [HazeBlurDraw.Source], own: Bool) {
        with(foldsTranslation: true) { dx, dy in
            put(Op.haze); let at = words.count; put(Int32(0))
            put(d.id); put((d.style.isBounded ? 1 : 0) | (own ? 2 : Int32(0)))
            for v in [o.x + dx, o.y + dy, d.size.width, d.size.height, d.layerBounds.minX, d.layerBounds.minY, d.layerBounds.maxX, d.layerBounds.maxY] { put(v * scale) }
            put(d.style.alpha); put(d.scale); put(Int32(bitPattern: d.style.backgroundColor.toArgb()))
            put(Int32(sources.count))
            for s in sources { put(s.layer); put((s.bounds.minX * scale).rounded()); put((s.bounds.minY * scale).rounded()) }
            // From here on what the RenderEffect is made of.
            put(d.style.blurRadius * scale * d.scale); put(d.style.noiseFactor); put(d.style.isBounded ? 0 : Int32(3))
            put(Int32(d.style.colorEffects.count))
            func blend(_ m: BlendMode) -> Int32 { Int32(BlendMode.allCases.firstIndex(of: m)!) }
            for e in d.style.colorEffects {
                switch e {
                case let .tint(c, m): put(Int32(0)); put(blend(m)); put(Int32(bitPattern: c.toArgb()))
                case let .tintBrush(b, m): put(Int32(1)); put(blend(m)); putBrush(b, d.size)
                case let .colorFilter(f, m): put(Int32(2)); put(blend(m)); for v in f.matrix.values { put(CGFloat(v)) }
                }
            }
            putBrush(d.style.mask, d.size); putBrush(d.style.progressive?.asBrush(d.size), d.size)
            words[at] = Int32(words.count - at - 1)
        }
    }
    /// A gradient after its length; 0 for none.
    private func putBrush(_ b: Brush?, _ size: CGSize) {
        guard let b else { put(Int32(0)); return }
        let at = words.count; put(Int32(0))
        putBrushShader(b, size)
        words[at] = Int32(words.count - at - 1)
    }
    /// A layer's own effect, innermost part first.
    func putEffect(_ e: RenderEffect?) {
        for e in e?.flattened ?? [] {
            switch e {
            case let .blur(x, y, edge): put(Int32(0)); put(x * scale); put(y * scale); put(Int32(edge.rawValue))
            case let .offset(x, y): put(Int32(1)); put(x * scale); put(y * scale)
            case .colorFilter(let f): put(Int32(2)); for v in f.matrix.values { put(CGFloat(v)) }
            case .progressiveBlur(let p):
                // ProgressiveBlurEffectV33.android.kt: kind, its length, decal, size, largest radius, the mask.
                guard let m = p.mask else { break }
                put(Int32(3)); let at = words.count; put(Int32(0))
                var kind: Int32 = 0
                if case .radial = m.source { kind = 2 } else if case .brush = m.source { kind = 3 } else if !m.twoPoint { kind = 1 }
                put(kind); put(p.isDecal ? 1 : Int32(0)); put(p.size.width * scale); put(p.size.height * scale); put(min(m.maxRadius * scale, 150))
                switch m.source {
                case let .linear(a, b):
                    put(a.x * scale); put(a.y * scale); put(b.x * scale); put(b.y * scale)
                    if m.twoPoint { put(CGFloat(m.intensities[0])); put(CGFloat(m.intensities[1])) }
                case let .radial(c, r): put(c.x * scale); put(c.y * scale); put(r * scale)
                case .brush(let b):
                    // The whole radius everywhere where there is no shader: one without AGSL, or two brushes in one.
                    let before = words.count
                    if b.shader.map(\.runs) != false { putBrush(b, p.size) }
                    // Nothing but the length, if anything: no shader.
                    if words.count <= before + 1 { words.removeSubrange(before...); putBrush(.solid(Color(1, 1, 1)), p.size) }
                }
                if kind == 1 || kind == 2 {
                    for v in m.intensities { put(CGFloat(v)) }
                    for v in m.positions { put(CGFloat(v)) }
                }
                words[at] = Int32(words.count - at - 1)
            case let .shader(s, name):
                // RenderEffect.createRuntimeShaderEffect. One without AGSL changes nothing.
                #if os(Android)
                guard s.runs else { s.explain(); break }
                put(Int32(4)); let at = words.count; put(Int32(0))
                putString(name); putShader(s, apply: false, from: .zero, local: nil, by: .zero)
                words[at] = Int32(words.count - at - 1)
                #endif
            case .chain: break
            }
        }
    }
}
#endif
