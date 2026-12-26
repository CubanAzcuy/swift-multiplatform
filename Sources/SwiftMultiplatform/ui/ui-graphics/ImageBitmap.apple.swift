/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import Metal
import ImageIO

// androidx.compose.ui.graphics.ImageBitmap, backed by a Metal texture uploaded on first draw.

/// Compose's ImageBitmapConfig. Storage is RGBA8 premultiplied sRGB, or `f16` (rgba16Float, extended sRGB) for
/// wide-gamut, deep and HDR images, which would otherwise clamp.
public enum ImageBitmapConfig: Equatable { case argb8888, alpha8, rgb565, f16, gpu }

/// How much of an image's dynamic range to keep when decoding (Android's `ColorMode` / iOS `UIImage.DynamicRange`).
public enum ImageDynamicRange: Equatable { case standard, high }

/// Compose's ImageBitmap: decoded pixels plus a GPU texture created lazily and kept in a shared LRU
/// cache (evicted textures are re-uploaded on the next draw).
public final class ImageBitmap: Hashable, @unchecked Sendable {
    public let cgImage: CGImage
    public var width: Int { cgImage.width }
    public var height: Int { cgImage.height }
    /// `.f16` when the source is wide gamut, more than 8 bits per component, or extended range (HDR).
    public var config: ImageBitmapConfig { Self.needsFloat(cgImage) ? .f16 : .argb8888 }
    /// What the numbers of its pixels mean.
    public var colorSpace: ColorSpace {
        switch cgImage.colorSpace?.name {
        case CGColorSpace.displayP3?: return ColorSpaces.DisplayP3
        case CGColorSpace.extendedSRGB?: return ColorSpaces.ExtendedSrgb
        case CGColorSpace.linearSRGB?: return ColorSpaces.LinearSrgb
        case CGColorSpace.adobeRGB1998?: return ColorSpaces.AdobeRgb
        default: return ColorSpaces.Srgb
        }
    }
    /// An empty picture with 16 bit floats (`.f16`) or in Display P3; otherwise as `init(width:height:)`.
    public convenience init?(width: Int, height: Int, config: ImageBitmapConfig, hasAlpha: Bool = true, colorSpace: ColorSpace = ColorSpaces.Srgb) {
        let float = config == .f16
        let name = colorSpace == ColorSpaces.DisplayP3 ? CGColorSpace.displayP3 : float || colorSpace == ColorSpaces.ExtendedSrgb ? CGColorSpace.extendedSRGB : CGColorSpace.sRGB
        let alpha = (hasAlpha ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue
        let info = float ? alpha | CGBitmapInfo.floatComponents.rawValue | CGBitmapInfo.byteOrder16Little.rawValue : alpha
        guard width > 0, height > 0, let space = CGColorSpace(name: name),
              let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: float ? 16 : 8, bytesPerRow: 0, space: space, bitmapInfo: info),
              let img = ctx.makeImage() else { return nil }
        self.init(cgImage: img, density: PixelGrid.scale)
    }
    /// Compose's `ByteArray.decodeToImageBitmap()`: decodes here and now, on the calling thread; nil if it can't be read.
    static func decodeNow(_ data: Data) -> ImageBitmap? {
        guard let src = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        return decodeSync(src, maxPixelSize: nil, density: PixelGrid.scale)
    }

    /// Peak luminance after upload relative to SDR white (linear; > 1 is HDR content). 1 until uploaded.
    public internal(set) var headroom: Float = 1
    public var isHDR: Bool { headroom > 1.001 }

    static func needsFloat(_ img: CGImage) -> Bool {
        guard let cs = img.colorSpace else { return false }
        if img.bitsPerComponent > 8 || img.bitmapInfo.contains(.floatComponents) { return true }
        if CGColorSpaceUsesExtendedRange(cs) || cs.isWideGamutRGB { return true }
        if #available(iOS 14.0, macCatalyst 14.0, *), CGColorSpaceUsesITUR_2100TF(cs) { return true }
        return false
    }
    /// Pixels per point (UIImage.scale): an @3x asset of 300 px is 100 pt wide when drawn.
    public var density: CGFloat = 1
    public var hasAlpha: Bool {
        switch cgImage.alphaInfo { case .none, .noneSkipFirst, .noneSkipLast: return false; default: return true }
    }

    /// Texture while cached; owned by `TextureCache`.
    var texture: MTLTexture?

    public init(cgImage: CGImage, density: CGFloat = 1) { self.cgImage = cgImage; self.density = max(density, 0.01) }

    /// Blank bitmap (Compose's `ImageBitmap(width, height)`).
    public convenience init?(width: Int, height: Int) {
        guard width > 0, height > 0,
              let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let img = ctx.makeImage() else { return nil }
        self.init(cgImage: img, density: PixelGrid.scale)
    }

    /// The density at which a pixel of a picture is one on the screen: for decoders of their own.
    public static var screenDensity: CGFloat { PixelGrid.scale }

    /// Asset catalog / bundle image (Compose's `ImageBitmap.imageResource`).
    public static func imageResource(_ name: String, bundle: Bundle = .main) -> ImageBitmap? {
        UIImage(named: name, in: bundle, compatibleWith: nil)?.asImageBitmap()
    }

    /// Reads pixels into `buffer` as straight ARGB `UInt32`s (Compose's `readPixels`).
    public func readPixels(_ buffer: inout [UInt32], startX: Int = 0, startY: Int = 0,
                           width w: Int? = nil, height h: Int? = nil) {
        let w = w ?? width, h = h ?? height
        // Into the front of the caller's buffer, which keeps its size when it is large enough.
        if buffer.count < w * h { buffer = [UInt32](repeating: 0, count: w * h) }
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &rgba, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        ctx.draw(cgImage, in: CGRect(x: -startX, y: startY + h - height, width: width, height: height))
        for i in 0..<(w * h) {
            let a = rgba[i * 4 + 3]
            func un(_ v: UInt8) -> UInt32 { a == 0 ? 0 : UInt32(min(255, Int(v) * 255 / Int(a))) }
            buffer[i] = UInt32(a) << 24 | un(rgba[i * 4]) << 16 | un(rgba[i * 4 + 1]) << 8 | un(rgba[i * 4 + 2])
        }
    }

    public static func == (a: ImageBitmap, b: ImageBitmap) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}

// MARK: - Async decode (ImageIO)

public extension ImageBitmap {
    /// Decodes off the main thread. With `maxPixelSize`, ImageIO downsamples while decoding (memory
    /// stays proportional to the display size, as Coil/Glide do on Android). EXIF orientation is applied.
    /// `dynamicRange: .high` keeps HDR (PQ / HLG, gain-map photos) as extended range: drawn brighter than
    /// SDR white on EDR displays (the view switches its drawable to EDR while such images are on screen).
    /// Without `density` a pixel of the picture is one on the screen, as in Compose.
    static func decode(_ data: Data, maxPixelSize: Int? = nil, density: CGFloat? = nil,
                       dynamicRange: ImageDynamicRange = .standard) async -> ImageBitmap? {
        await Task.detached(priority: .userInitiated) {
            guard let src = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary)
            else { return nil }
            return decodeSync(src, maxPixelSize: maxPixelSize, density: density ?? PixelGrid.scale, dynamicRange: dynamicRange)
        }.value
    }

    static func decode(contentsOf url: URL, maxPixelSize: Int? = nil, density: CGFloat? = nil,
                       dynamicRange: ImageDynamicRange = .standard) async -> ImageBitmap? {
        await Task.detached(priority: .userInitiated) {
            guard let src = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary)
            else { return nil }
            return decodeSync(src, maxPixelSize: maxPixelSize, density: density ?? PixelGrid.scale, dynamicRange: dynamicRange)
        }.value
    }

    static func decodeSync(_ src: CGImageSource, maxPixelSize: Int?, density: CGFloat,
                           dynamicRange: ImageDynamicRange = .standard) -> ImageBitmap? {
        var opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,   // decode now, on this background thread
        ]
        if dynamicRange == .high, #available(iOS 17.0, macCatalyst 17.0, *) {
            opts[kCGImageSourceDecodeRequest] = kCGImageSourceDecodeToHDR     // also applies gain maps
        }
        if let m = maxPixelSize { opts[kCGImageSourceThumbnailMaxPixelSize] = m }
        else if let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
                let w = props[kCGImagePropertyPixelWidth] as? Int, let h = props[kCGImagePropertyPixelHeight] as? Int {
            opts[kCGImageSourceThumbnailMaxPixelSize] = max(w, h)
        }
        guard let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return ImageBitmap(cgImage: img, density: density)
    }

    /// Uploads the texture on a background thread so the first draw doesn't (Android's `prepareToDraw`).
    func prepareToDraw(device: MTLDevice? = MTLCreateSystemDefaultDevice()) async {
        guard texture == nil, let device else { return }
        let image = cgImage
        let up = await Task.detached(priority: .userInitiated) { TextureCache.upload(image, device: device) }.value
        await MainActor.run { if let up { self.headroom = up.headroom; TextureCache.shared.adopt(self, up.texture) } }
    }
}

/// Loads an image off the main thread and returns it as state (nil while loading). Keys restart it.
public func rememberImageBitmap(url: URL, maxPixelSize: Int? = nil, density: CGFloat? = nil,
                                dynamicRange: ImageDynamicRange = .standard,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> MutableState<ImageBitmap?> {
    let state = remember(url, maxPixelSize, file: file, line: line, column: column) { mutableStateOf(ImageBitmap?.none) }
    LaunchedEffect(url, maxPixelSize, density, dynamicRange, file: file, line: line, column: column) { _ in
        let bmp = await ImageBitmap.decode(contentsOf: url, maxPixelSize: maxPixelSize, density: density, dynamicRange: dynamicRange)
        await bmp?.prepareToDraw()
        state.value = bmp
    }
    return state
}

public extension Data {
    /// Compose's `ByteArray.decodeToImageBitmap()`: decodes here and now, on the calling thread; nil if it can't be read.
    func decodeToImageBitmap() -> ImageBitmap? { ImageBitmap.decodeNow(self) }
}
public extension Array where Element == UInt8 {
    func decodeToImageBitmap() -> ImageBitmap? { ImageBitmap.decodeNow(Data(self)) }
}

public extension UIImage {
    /// Compose's `asImageBitmap()`. Orientation is baked in.
    func asImageBitmap() -> ImageBitmap {
        if imageOrientation == .up, let cg = cgImage { return ImageBitmap(cgImage: cg, density: scale) }
        let r = UIGraphicsImageRenderer(size: size, format: { let f = UIGraphicsImageRendererFormat(); f.scale = scale; return f }())
        let img = r.image { _ in draw(at: .zero) }
        guard let cg = img.cgImage else { return ImageBitmap(width: 1, height: 1)! }      // a picture of no size
        return ImageBitmap(cgImage: cg, density: scale)
    }
}

public extension ImageBitmap {
    /// Compose's `asAndroidBitmap()` counterpart.
    func asUIImage(scale: CGFloat = 1) -> UIImage { UIImage(cgImage: cgImage, scale: scale, orientation: .up) }
}

/// LRU of image textures with a byte budget. Purged on memory warnings; made volatile in the
/// background (purged pages are re-uploaded on next use).
final class TextureCache {
    static let shared = TextureCache()

    var budgetBytes = 192 << 20
    private struct Entry { weak var bitmap: ImageBitmap?; let bytes: Int; var tick: UInt64 }
    private var entries: [ObjectIdentifier: Entry] = [:]
    private var bytes = 0
    private var tick: UInt64 = 0
    private(set) var isVolatile = false

    func texture(for bitmap: ImageBitmap, device: MTLDevice) -> MTLTexture? {
        tick &+= 1
        if isVolatile { setPurgeable(false) }
        let id = ObjectIdentifier(bitmap)
        if let t = bitmap.texture {
            entries[id]?.tick = tick
            return t
        }
        guard let up = TextureCache.upload(bitmap.cgImage, device: device) else { return nil }
        let t = up.texture
        bitmap.headroom = up.headroom
        bitmap.texture = t
        store(bitmap, t)
        return t
    }

    /// A dead bitmap's entry may still sit at this address: its bytes go with it.
    private func store(_ bitmap: ImageBitmap, _ t: MTLTexture) {
        let id = ObjectIdentifier(bitmap), size = t.allocatedSize
        bytes += size - (entries[id]?.bytes ?? 0)
        entries[id] = Entry(bitmap: bitmap, bytes: size, tick: tick)
        evict()
    }

    private func evict() {
        entries = entries.filter { if $0.value.bitmap == nil { bytes -= $0.value.bytes; return false }; return true }
        guard bytes > budgetBytes else { return }
        for (id, e) in entries.sorted(by: { $0.value.tick < $1.value.tick }) where bytes > budgetBytes {
            e.bitmap?.texture = nil      // recordings that use it keep it alive until they are re-recorded
            bytes -= e.bytes
            entries[id] = nil
        }
    }

    func trimMemory() {
        for e in entries.values { e.bitmap?.texture = nil }
        entries.removeAll()
        bytes = 0
    }

    /// Before encoding a frame: every cached image texture must be resident, including ones only cached
    /// layers reference (they don't go through `texture(for:)`). Encoding a volatile or purged texture
    /// aborts at `commit` under Metal validation / GPU capture. True if iOS discarded any (re-record).
    func makeResident() -> Bool {
        guard isVolatile else { return false }
        let before = entries.count
        setPurgeable(false)
        return entries.count != before
    }

    func setPurgeable(_ volatile: Bool) {
        guard volatile != isVolatile else { return }
        isVolatile = volatile
        for (id, e) in entries {
            guard let t = e.bitmap?.texture else { continue }
            if t.setPurgeableIfAllowed(volatile ? .volatile : .nonVolatile) == .empty, !volatile {
                e.bitmap?.texture = nil; bytes -= e.bytes; entries[id] = nil
            }
        }
    }

    /// Registers a texture uploaded elsewhere (prepareToDraw).
    func adopt(_ bitmap: ImageBitmap, _ t: MTLTexture) {
        guard bitmap.texture == nil else { return }
        tick &+= 1
        bitmap.texture = t
        store(bitmap, t)
    }

    private static let uploadQueueLock = NSLock()
    private static var uploadQueue: MTLCommandQueue?

    /// IEEE 754 half → Float (portable: Swift's Float16 is unavailable on Intel Macs).
    static func halfToFloat(_ h: UInt16) -> Float {
        let sign: UInt32 = UInt32(h & 0x8000) << 16
        let exp = Int((h >> 10) & 0x1F), man = UInt32(h & 0x3FF)
        if exp == 0 {                                   // zero / subnormal
            let v = Float(man) / 1024 * powf(2, -14)
            return sign != 0 ? -v : v
        }
        if exp == 31 { return Float(bitPattern: sign | 0x7F80_0000 | (man << 13)) }   // inf / NaN
        return Float(bitPattern: sign | UInt32(exp - 15 + 127) << 23 | (man << 13))
    }

    /// Label of textures holding HDR (extended range > 1) content: frames drawing one go EDR.
    static let hdrLabel = "ImageBitmap.hdr"

    /// Wide / deep / HDR images: premultiplied extended-sRGB rgba16Float, so P3 and values above SDR white
    /// survive. Returns the brightest component (headroom).
    private static func uploadFloat(_ image: CGImage, device: MTLDevice) -> (texture: MTLTexture, headroom: Float)? {
        let w = image.width, h = image.height
        var pixels = [UInt16](repeating: 0, count: w * h * 4)   // IEEE half bits (Float16 isn't on x86_64 macOS)
        let ok = pixels.withUnsafeMutableBytes { raw -> Bool in
            let info = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.floatComponents.rawValue
                | CGBitmapInfo.byteOrder16Little.rawValue
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 16, bytesPerRow: w * 8,
                                      space: CGColorSpace(name: CGColorSpace.extendedSRGB)!, bitmapInfo: info) else { return false }
            ctx.interpolationQuality = .none
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        // Peak linear luminance relative to SDR white (premultiplied values un-premultiplied by alpha): wide
        // gamut alone pushes single components past 1 (P3 green is ~1.04 green in extended sRGB) without being
        // brighter than white.
        @inline(__always) func lin(_ v: Float) -> Float { v < 0 ? -powf(-v, 2.2) : powf(v, 2.2) }
        var peak: Float = 0
        // An 8-bit picture in an ordinary space, wide or not, has nothing brighter than white: not scanned.
        let extended = image.bitmapInfo.contains(.floatComponents) || image.bitsPerComponent > 8
            || image.colorSpace.map { CGColorSpaceUsesExtendedRange($0) || CGColorSpaceUsesITUR_2100TF($0) } != false
        if extended { for i in stride(from: 0, to: pixels.count, by: 4) {
            let a = halfToFloat(pixels[i + 3])
            guard a > 0.004 else { continue }
            let r = halfToFloat(pixels[i]) / a, g = halfToFloat(pixels[i + 1]) / a, b = halfToFloat(pixels[i + 2]) / a
            guard max(r, g, b) > 1 else { continue }
            peak = max(peak, 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b))
        } }
        let mips = w > 1 || h > 1
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: w, height: h, mipmapped: mips)
        d.usage = .shaderRead
        d.storageMode = .shared
        guard let t = device.makeTexture(descriptor: d) else { return nil }
        let headroom = max(1, peak)
        t.label = headroom > 1.001 ? hdrLabel : "ImageBitmap.f16"
        pixels.withUnsafeBytes {
            t.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: w * 8)
        }
        if mips { generateMips(t, device: device) }
        return (t, headroom)
    }

    private static func generateMips(_ t: MTLTexture, device: MTLDevice) {
        uploadQueueLock.lock()
        if uploadQueue == nil { uploadQueue = device.makeCommandQueue() }
        let queue = uploadQueue
        uploadQueueLock.unlock()
        if let cb = queue?.makeCommandBuffer(), let blit = cb.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: t)
            blit.endEncoding()
            cb.commit()
            cb.waitUntilCompleted()   // a different queue than the renderer's: finish before first use
        }
    }

    /// Premultiplied sRGB RGBA8 with a full mip chain (FilterQuality low/medium/high sample mips); wide, deep
    /// and HDR sources go to rgba16Float (`uploadFloat`).
    /// Thread-safe: used from the main thread on first draw and from background prepareToDraw.
    static func upload(_ image: CGImage, device: MTLDevice) -> (texture: MTLTexture, headroom: Float)? {
        let w = image.width, h = image.height
        guard w > 0, h > 0, w <= 16384, h <= 16384 else { return nil }
        if ImageBitmap.needsFloat(image) { return uploadFloat(image, device: device) }
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let ok = pixels.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .none
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        let mips = w > 1 || h > 1
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: mips)
        d.usage = .shaderRead
        d.storageMode = .shared
        guard let t = device.makeTexture(descriptor: d) else { return nil }
        t.label = "ImageBitmap"
        pixels.withUnsafeBytes {
            t.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: w * 4)
        }
        if mips { generateMips(t, device: device) }
        return (t, 1)
    }
}
#endif
