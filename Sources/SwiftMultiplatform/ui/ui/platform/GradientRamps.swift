#if canImport(UIKit)
import UIKit
import Metal

/// Multi-stop gradients: each distinct stop list gets one 256-texel row of a shared RGBA8 ramp texture
/// (straight alpha, interpolated in sRGB like Skia's default). A row in use is never written again: a full table grows, into a
/// new texture, and one that got large starts over between two frames, when `generation` bumps and every layer is recorded again.
final class GradientRamps {
    static let shared = GradientRamps()
    static let width = 256, height = 256
    /// Where the table starts over at the next frame, and how far it grows inside one.
    static let large = 2048, largest = 8192

    private(set) var generation: UInt64 = 1
    private var tex: MTLTexture?
    private var rows: [[ColorStop]: Int] = [:]
    private var pixels: [UInt8] = []
    private var room = GradientRamps.height

    /// At the start of a frame. Frames still being drawn keep the texture they have.
    func beginFrame() {
        guard rows.count > Self.large else { return }
        rows.removeAll(); pixels.removeAll(); tex = nil; room = Self.height
        generation &+= 1
    }

    func texture(_ device: MTLDevice) -> MTLTexture? {
        if tex == nil {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: Self.width,
                                                             height: room, mipmapped: false)
            d.usage = .shaderRead
            d.storageMode = .shared
            tex = device.makeTexture(descriptor: d)
            tex?.label = "GradientRamps"
            write(0, rows.count)
        }
        return tex
    }

    func row(for stops: [ColorStop], device: MTLDevice) -> Int? {
        if let r = rows[stops] { return r }
        let r = rows.count
        if r >= room {
            guard room < Self.largest else { return nil }
            room *= 2
            tex = nil
        }
        var px = [UInt8](repeating: 0, count: Self.width * 4)
        let sorted = stops.sorted { $0.offset < $1.offset }
        for i in 0..<Self.width {
            let c = Self.sample(sorted, Float(i) / Float(Self.width - 1))
            px[i * 4] = UInt8(max(0, min(255, (c.r * 255).rounded())))
            px[i * 4 + 1] = UInt8(max(0, min(255, (c.g * 255).rounded())))
            px[i * 4 + 2] = UInt8(max(0, min(255, (c.b * 255).rounded())))
            px[i * 4 + 3] = UInt8(max(0, min(255, (c.a * 255).rounded())))
        }
        pixels += px
        rows[stops] = r
        if tex == nil { _ = texture(device) } else { write(r, 1) }
        return r
    }

    private func write(_ first: Int, _ count: Int) {
        guard count > 0, let tex else { return }
        let line = Self.width * 4
        pixels.withUnsafeBytes {
            tex.replace(region: MTLRegionMake2D(0, first, Self.width, count), mipmapLevel: 0, withBytes: $0.baseAddress! + first * line, bytesPerRow: line)
        }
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
