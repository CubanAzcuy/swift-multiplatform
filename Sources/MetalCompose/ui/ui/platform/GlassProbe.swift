#if canImport(UIKit)
import Metal
import simd

/// Measures how bright the backdrop of one glass surface is, so the control can switch between light and dark glass as
/// iOS 26 does. The renderer copies twelve pixels of the backdrop it has captured anyway; when the GPU is done their
/// average luminance arrives on the main thread. Runs only in frames that draw the glass.
public final class GlassProbe: Equatable {
    /// Linear luminance, 0...1.
    public var onLuminance: ((Float) -> Void)?
    private var buffer: MTLBuffer?
    private var slot = 0
    private static let columns = 4, rows = 3, slots = 4          // more slots than frames in flight

    public init() {}
    public static func == (a: GlassProbe, b: GlassProbe) -> Bool { a === b }

    /// `region`: the target pixels `texture` covers (x, y, w, h); `rect`: the glass, in target pixels.
    func sample(_ texture: MTLTexture, region: SIMD4<Float>, rect: SIMD4<Float>, _ cb: MTLCommandBuffer, _ shared: inout MTLBlitCommandEncoder?) {
        guard onLuminance != nil, texture.pixelFormat == .rgba16Float else { return }
        let count = Self.columns * Self.rows, bytes = count * 8
        if buffer == nil { buffer = cb.device.makeBuffer(length: bytes * Self.slots, options: .storageModeShared) }
        if shared == nil { shared = cb.makeBlitCommandEncoder() }        // one for all lenses: each encoder costs the GPU a stop
        guard let buffer, let blit = shared else { return }
        slot = (slot + 1) % Self.slots
        let base = slot * bytes
        for i in 0..<count {
            let u = (Float(i % Self.columns) + 0.5) / Float(Self.columns), v = (Float(i / Self.columns) + 0.5) / Float(Self.rows)
            let x = (rect.x + rect.z * u - region.x) / region.z * Float(texture.width)
            let y = (rect.y + rect.w * v - region.y) / region.w * Float(texture.height)
            blit.copy(from: texture, sourceSlice: 0, sourceLevel: 0,
                      sourceOrigin: MTLOrigin(x: min(texture.width - 1, max(0, Int(x))), y: min(texture.height - 1, max(0, Int(y))), z: 0),
                      sourceSize: MTLSize(width: 1, height: 1, depth: 1),
                      to: buffer, destinationOffset: base + i * 8, destinationBytesPerRow: 8, destinationBytesPerImage: 8)
        }
        // Only the small buffer and a weak reference: no view, renderer or frame.
        cb.addCompletedHandler { [weak self] _ in
            let p = buffer.contents().advanced(by: base).assumingMemoryBound(to: UInt16.self)
            var sum: Float = 0
            for i in 0..<count {
                let c = SIMD3(TextureCache.halfToFloat(p[i * 4]), TextureCache.halfToFloat(p[i * 4 + 1]), TextureCache.halfToFloat(p[i * 4 + 2]))
                sum += Self.luminance(c)
            }
            let l = sum / Float(count)
            DispatchQueue.main.async { self?.onLuminance?(l) }
        }
    }

    /// Relative luminance of an sRGB-encoded color.
    static func luminance(_ c: SIMD3<Float>) -> Float {
        func linear(_ v: Float) -> Float {
            let v = min(1, max(0, v))
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(c.x) + 0.7152 * linear(c.y) + 0.0722 * linear(c.z)
    }
}
#endif
