#if canImport(UIKit)
import UIKit
import Metal

/// Multi-stop gradients: each distinct stop list gets one 256-texel row of a shared RGBA8 ramp texture
/// (straight alpha, interpolated in sRGB like Skia's default). When all 256 rows are used the table
/// resets and `generation` bumps, so layers re-record with fresh rows.
final class GradientRamps {
    static let shared = GradientRamps()
    static let width = 256, height = 256

    private(set) var generation: UInt64 = 1
    private var tex: MTLTexture?
    private var rows: [[ColorStop]: Int] = [:]

    func texture(_ device: MTLDevice) -> MTLTexture? {
        if tex == nil {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: Self.width,
                                                             height: Self.height, mipmapped: false)
            d.usage = .shaderRead
            d.storageMode = .shared
            tex = device.makeTexture(descriptor: d)
            tex?.label = "GradientRamps"
        }
        return tex
    }

    func row(for stops: [ColorStop], device: MTLDevice) -> Int? {
        if let r = rows[stops] { return r }
        guard let t = texture(device) else { return nil }
        if rows.count >= Self.height { rows.removeAll(); generation &+= 1 }
        let r = rows.count
        var px = [UInt8](repeating: 0, count: Self.width * 4)
        let sorted = stops.sorted { $0.offset < $1.offset }
        for i in 0..<Self.width {
            let c = Self.sample(sorted, Float(i) / Float(Self.width - 1))
            px[i * 4] = UInt8(max(0, min(255, (c.r * 255).rounded())))
            px[i * 4 + 1] = UInt8(max(0, min(255, (c.g * 255).rounded())))
            px[i * 4 + 2] = UInt8(max(0, min(255, (c.b * 255).rounded())))
            px[i * 4 + 3] = UInt8(max(0, min(255, (c.a * 255).rounded())))
        }
        px.withUnsafeBytes {
            t.replace(region: MTLRegionMake2D(0, r, Self.width, 1), mipmapLevel: 0, withBytes: $0.baseAddress!,
                      bytesPerRow: Self.width * 4)
        }
        rows[stops] = r
        return r
    }

    static func sample(_ stops: [ColorStop], _ t: Float) -> Color {
        guard let first = stops.first, let last = stops.last else { return .clear }
        if t <= first.offset { return first.color }
        if t >= last.offset { return last.color }
        for k in 1..<stops.count where t <= stops[k].offset {
            let a = stops[k - 1], b = stops[k]
            let f = b.offset > a.offset ? (t - a.offset) / (b.offset - a.offset) : 1
            return Color(a.color.r + (b.color.r - a.color.r) * f, a.color.g + (b.color.g - a.color.g) * f,
                         a.color.b + (b.color.b - a.color.b) * f, a.color.a + (b.color.a - a.color.a) * f)
        }
        return last.color
    }
}
#endif
