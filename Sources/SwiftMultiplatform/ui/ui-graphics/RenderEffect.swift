/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import Foundation
import CoreGraphics
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's RenderEffect (android.graphics.RenderEffect): a post-processing effect applied to a graphics
/// layer's rasterized content. Effects run as GPU passes on the layer's offscreen texture before it is
/// composited; the texture grows by the effect's outsets (an unbounded blur or an offset draws outside the
/// layer bounds).
public indirect enum RenderEffect: Equatable {
    /// Gaussian blur; radius in points, converted to sigma like Skia (`0.57735 × r + 0.5`).
    /// `edgeTreatment`: `.clamp` stays inside the layer bounds (edge pixels extend), `.decal` blurs into
    /// transparency and draws outside the bounds; `.repeated` / `.mirror` tile the content.
    case blur(radiusX: CGFloat, radiusY: CGFloat, edgeTreatment: TileMode = .clamp)
    /// Moves the content (points).
    case offset(x: CGFloat, y: CGFloat)
    /// Applies a color filter (matrix on unpremultiplied color, like Android).
    case colorFilter(ColorFilter)
    /// A Metal fragment function over the content (Android's `createRuntimeShaderEffect`).
    case shader(RuntimeShader, uniformShaderName: String)
    /// A blur whose radius changes over the layer (`BlurRadiusSpec.createRenderEffect`).
    case progressiveBlur(ProgressiveBlurEffect)
    /// `outer(inner(content))` (Android's `createChainEffect`).
    case chain(outer: RenderEffect, inner: RenderEffect)

    public static func createBlurEffect(_ radiusX: CGFloat, _ radiusY: CGFloat, _ edgeTreatment: TileMode = .clamp) -> RenderEffect {
        .blur(radiusX: radiusX, radiusY: radiusY, edgeTreatment: edgeTreatment)
    }
    public static func createOffsetEffect(_ x: CGFloat, _ y: CGFloat) -> RenderEffect { .offset(x: x, y: y) }
    public static func createColorFilterEffect(_ filter: ColorFilter) -> RenderEffect { .colorFilter(filter) }
    public static func createRuntimeShaderEffect(_ shader: RuntimeShader, _ uniformShaderName: String) -> RenderEffect {
        .shader(shader, uniformShaderName: uniformShaderName)
    }
    public static func createChainEffect(_ outer: RenderEffect, _ inner: RenderEffect) -> RenderEffect {
        .chain(outer: outer, inner: inner)
    }
    /// `inner.then(outer)`: applies `outer` to this effect's output.
    public func then(_ outer: RenderEffect) -> RenderEffect { .chain(outer: outer, inner: self) }

    /// RenderEffect needs Android 12; before that nothing happens.
    public func isSupported() -> Bool {
        #if os(Android) || os(Linux)
        if flattened.contains(where: { if case .progressiveBlur = $0 { return true } else { return false } }) {
            return android_get_device_api_level() >= 33     // runtime shaders
        }
        return android_get_device_api_level() >= 31
        #else
        return true
        #endif
    }

    /// The effects in application order (innermost first).
    var flattened: [RenderEffect] {
        if case let .chain(outer, inner) = self { return inner.flattened + outer.flattened }
        return [self]
    }

    /// Skia's blur radius → sigma conversion (Android's RenderEffect blur).
    static func sigma(forRadius r: CGFloat) -> CGFloat { r > 0 ? 0.57735 * r + 0.5 : 0 }

    /// How far the output extends past the layer bounds, in points (Compose/RenderNode outsets).
    public var outsets: LayerOutsets {
        var o = LayerOutsets()
        for e in flattened {
            switch e {
            case let .blur(rx, ry, edge):
                guard edge == .decal else { continue }   // bounded treatments sample inside the bounds
                let ex = ceil(3 * Self.sigma(forRadius: rx)), ey = ceil(3 * Self.sigma(forRadius: ry))
                o = LayerOutsets(left: o.left + ex, top: o.top + ey, right: o.right + ex, bottom: o.bottom + ey)
            case let .offset(x, y):
                // Content moves; the texture must hold it wherever it lands.
                o = LayerOutsets(left: max(o.left, o.left - x), top: max(o.top, o.top - y),
                                 right: max(o.right, o.right + x), bottom: max(o.bottom, o.bottom + y))
            case let .progressiveBlur(p):
                let r = p.outset
                o = LayerOutsets(left: o.left + r, top: o.top + r, right: o.right + r, bottom: o.bottom + r)
            default: break
            }
        }
        return o
    }

    func hash(into h: inout Hasher) {
        for e in flattened {
            switch e {
            case let .blur(rx, ry, edge): h.combine(1); h.combine(rx); h.combine(ry); h.combine(edge.rawValue)
            case let .offset(x, y): h.combine(2); h.combine(x); h.combine(y)
            case let .colorFilter(f): h.combine(3); h.combine(f.matrix.values)
            case let .progressiveBlur(p): h.combine(5); p.hash(into: &h)
            case let .shader(s, _): h.combine(4); h.combine(ObjectIdentifier(s)); h.combine(s.source); h.combine(s.uniformBytes)
            case .chain: break
            }
        }
    }
}

/// Compose's `BlurEffect(radiusX, radiusY, edgeTreatment)`.
public func BlurEffect(_ radiusX: CGFloat, _ radiusY: CGFloat, _ edgeTreatment: TileMode = .clamp) -> RenderEffect {
    .blur(radiusX: radiusX, radiusY: radiusY, edgeTreatment: edgeTreatment)
}
/// The blur applied to the output of `renderEffect`.
public func BlurEffect(_ renderEffect: RenderEffect?, _ radiusX: CGFloat, _ radiusY: CGFloat? = nil, _ edgeTreatment: TileMode = .clamp) -> RenderEffect {
    let blur = BlurEffect(radiusX, radiusY ?? radiusX, edgeTreatment)
    return renderEffect?.then(blur) ?? blur
}
/// Compose's `OffsetEffect(offsetX, offsetY)`.
public func OffsetEffect(_ offsetX: CGFloat, _ offsetY: CGFloat) -> RenderEffect { .offset(x: offsetX, y: offsetY) }
public func OffsetEffect(_ renderEffect: RenderEffect?, _ offsetX: CGFloat, _ offsetY: CGFloat) -> RenderEffect {
    renderEffect?.then(.offset(x: offsetX, y: offsetY)) ?? .offset(x: offsetX, y: offsetY)
}

/// Extra space around a layer that its effects draw into (points). Offscreen textures grow by this much.
public struct LayerOutsets: Equatable {
    public var left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat
    public init(left: CGFloat = 0, top: CGFloat = 0, right: CGFloat = 0, bottom: CGFloat = 0) {
        precondition(left >= 0 && top >= 0 && right >= 0 && bottom >= 0, "Layer outsets must be non-negative")
        self.left = left; self.top = top; self.right = right; self.bottom = bottom
    }
    public init(_ all: CGFloat) { self.init(left: all, top: all, right: all, bottom: all) }
    public init(vertical: CGFloat, horizontal: CGFloat) { self.init(left: horizontal, top: vertical, right: horizontal, bottom: vertical) }
    public static let zero = LayerOutsets()
    public static let Zero = zero
    public var isZero: Bool { left == 0 && top == 0 && right == 0 && bottom == 0 }
    /// Union with a symmetric pad (e.g. a shadow).
    func union(_ pad: CGFloat) -> LayerOutsets {
        LayerOutsets(left: max(left, pad), top: max(top, pad), right: max(right, pad), bottom: max(bottom, pad))
    }
    func union(_ o: LayerOutsets) -> LayerOutsets {
        LayerOutsets(left: max(left, o.left), top: max(top, o.top), right: max(right, o.right), bottom: max(bottom, o.bottom))
    }
}

/// Compose's BlurredEdgeTreatment: `Rectangle` (default) clips to the bounds and clamps edges,
/// `Unbounded` blurs into transparency past the bounds, or any shape to clip to.
public struct BlurredEdgeTreatment: Equatable {
    public let shape: Shape?
    public init(_ shape: Shape?) { self.shape = shape }
    public static let Rectangle = BlurredEdgeTreatment(.rectangle)
    public static let Unbounded = BlurredEdgeTreatment(nil)
    public static let rectangle = Rectangle, unbounded = Unbounded
}

/// A Metal fragment function run over a layer's content: the MSL analogue of Android's AGSL RuntimeShader.
///
/// The source defines `float4 effect(float2 fragCoord, Content content, constant Uniforms& u)` and,
/// optionally, `struct Uniforms { ... };` (float/int scalars, vectors and arrays). `fragCoord` and
/// `content.size` are in layer points; `content.eval(p)` samples the content (premultiplied, transparent
/// outside). Return a premultiplied color.
///
/// ```swift
/// let wave = RuntimeShader("""
///     struct Uniforms { float time; };
///     float4 effect(float2 p, Content content, constant Uniforms& u) {
///         return content.eval(p + float2(sin(p.y * 0.1 + u.time) * 6.0, 0.0));
///     }
///     """)
/// wave.setFloatUniform("time", t)
/// Modifier.graphicsLayer { $0.renderEffect = .createRuntimeShaderEffect(wave, "content") }
/// ```
public final class RuntimeShader: Equatable {
    public let source: String
    struct Field { let offset: Int; let scalars: Int; let isInt: Bool }
    let layout: [String: Field]
    /// Byte size of `struct Uniforms` (MSL layout).
    public let uniformSize: Int
    /// Byte offset of a uniform in `struct Uniforms`, or nil if there is none by that name.
    public func uniformOffset(_ name: String) -> Int? { layout[name]?.offset }
    private(set) var uniformBytes: Data
    /// Bumped on every uniform change (draw signatures).
    private(set) var version = 0

    /// `uniformShaderName` marking a ShaderBrush pass: output = effect × content coverage.
    static let brushCoverage = "\u{0}brush"

    public init(_ msl: String) {
        source = msl
        (layout, uniformSize) = Self.parseUniforms(msl)
        uniformBytes = Data(count: max(16, uniformSize))
    }

    public static func == (a: RuntimeShader, b: RuntimeShader) -> Bool { a === b && a.version == b.version }

    public func setFloatUniform(_ name: String, _ values: Float...) { setFloatUniform(name, values) }
    public func setFloatUniform(_ name: String, _ values: [Float]) {
        guard let f = layout[name] else { assertionFailure("RuntimeShader has no uniform '\(name)'"); return }
        write(f, values.prefix(f.scalars).map { $0.bitPattern })
    }
    public func setIntUniform(_ name: String, _ values: Int32...) {
        guard let f = layout[name] else { assertionFailure("RuntimeShader has no uniform '\(name)'"); return }
        write(f, values.prefix(f.scalars).map { UInt32(bitPattern: $0) })
    }
    /// Sets a float4 uniform to a premultiplied color (Android's `setColorUniform`).
    public func setColorUniform(_ name: String, _ color: Color) {
        setFloatUniform(name, [color.r * color.a, color.g * color.a, color.b * color.a, color.a])
    }

    private func write(_ f: Field, _ bits: [UInt32]) {
        uniformBytes.withUnsafeMutableBytes { raw in
            for (i, b) in bits.enumerated() { raw.storeBytes(of: b, toByteOffset: f.offset + i * 4, as: UInt32.self) }
        }
        version &+= 1
    }

    /// Lays out `struct Uniforms { ... }` with MSL rules (float/int 4, 2-vectors 8, 3/4-vectors 16).
    static func parseUniforms(_ src: String) -> ([String: Field], Int) {
        #if os(Android) || os(Linux)      // Metal shader source: unused
        return ([:], 0)
        #else
        guard let start = src.range(of: "struct Uniforms"),
              let open = src[start.upperBound...].firstIndex(of: "{"),
              let close = src[open...].firstIndex(of: "}") else { return ([:], 0) }
        let body = src[src.index(after: open)..<close]
        var out: [String: Field] = [:]
        var offset = 0, maxAlign = 4
        for decl in body.split(separator: ";") {
            let parts = decl.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" })
            guard parts.count >= 2 else { continue }
            let type = String(parts[0])
            for rawName in parts[1...].joined().split(separator: ",") {
                var name = String(rawName), count = 1
                if let lb = name.firstIndex(of: "["), let rb = name.firstIndex(of: "]") {
                    count = Int(name[name.index(after: lb)..<rb]) ?? 1
                    name = String(name[..<lb])
                }
                let isInt = type.hasPrefix("int") || type.hasPrefix("uint")
                let n = Int(type.last.flatMap { Int(String($0)) } ?? 1)
                let comps = (type.hasSuffix("float") || type.hasSuffix("int")) ? 1 : n
                let size = comps == 1 ? 4 : comps == 2 ? 8 : 16
                let align = size
                maxAlign = max(maxAlign, align)
                offset = (offset + align - 1) / align * align
                out[name] = Field(offset: offset, scalars: count == 1 ? comps : count * (size / 4), isInt: isInt)
                offset += size * count
            }
        }
        return (out, (offset + maxAlign - 1) / maxAlign * maxAlign)
        #endif
    }

    /// The full library source: Content helper, the user's code and the entry points (`mc_effect`, and
    /// `mc_brush` which multiplies by the content's coverage).
    var librarySource: String {
        """
        #include <metal_stdlib>
        using namespace metal;
        struct Content {
            texture2d<float> tex; float2 texSize; float2 origin; float scale; float2 size;
            float4 eval(float2 p) const {
                constexpr sampler s(filter::linear, address::clamp_to_zero);
                return tex.sample(s, (origin + p * scale) / texSize);
            }
        };
        \(layout.isEmpty && !source.contains("struct Uniforms") ? "struct Uniforms { float _unused; };" : "")
        #line 1
        \(source)
        struct MCQuadOut { float4 position [[position]]; };
        vertex MCQuadOut mc_fullscreen(uint vid [[vertex_id]]) {
            float2 p = float2((vid << 1) & 2, vid & 2);
            MCQuadOut o; o.position = float4(p * 2.0 - 1.0, 0.0, 1.0); return o;
        }
        fragment float4 mc_effect(MCQuadOut in [[stage_in]], texture2d<float> tex [[texture(0)]],
                                  constant Uniforms& u [[buffer(0)]], constant float4* geo [[buffer(1)]]) {
            Content c{tex, float2(tex.get_width(), tex.get_height()), geo[0].xy, geo[0].z, geo[1].xy};
            return effect((in.position.xy - c.origin) / c.scale, c, u);
        }
        fragment float4 mc_brush(MCQuadOut in [[stage_in]], texture2d<float> tex [[texture(0)]],
                                 constant Uniforms& u [[buffer(0)]], constant float4* geo [[buffer(1)]]) {
            Content c{tex, float2(tex.get_width(), tex.get_height()), geo[0].xy, geo[0].z, geo[1].xy};
            float2 p = (in.position.xy - c.origin) / c.scale;
            return effect(p, c, u) * c.eval(p).a;
        }
        """
    }
}
#endif
