/*
 * Copyright 2019 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. The bitmap itself stays on Android's side (AndroidImageBitmap.android.kt); this is its number.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

public enum ImageBitmapConfig: Equatable { case argb8888, alpha8, rgb565, f16, gpu }

/// What Swift asks Android about bitmaps. Set in ComposeView.jni.android.swift; every one works on any thread.
enum AndroidBitmaps {
    nonisolated(unsafe) static var create: (_ width: Int32, _ height: Int32, _ config: Int32, _ hasAlpha: Bool, _ pixels: [Int32]?) -> Int32 = { _, _, _, _, _ in 0 }
    nonisolated(unsafe) static var read: (_ id: Int32, _ x: Int32, _ y: Int32, _ width: Int32, _ height: Int32) -> [Int32] = { _, _, _, _, _ in [] }
    nonisolated(unsafe) static var free: (Int32) -> Void = { _ in }
    nonisolated(unsafe) static var prepare: (Int32) -> Void = { _ in }
    /// A picture of a layer; 0 where there is none (Linux).
    static var layer: (_ layer: Int32, _ width: Int32, _ height: Int32) -> Int32 = { _, _, _ in 0 }
    /// An encoded picture, or where it is. The answer comes on the main thread, to `decoded`.
    nonisolated(unsafe) static var decode: (_ request: Int32, _ bytes: [UInt8]?, _ uri: String?, _ width: Int32, _ height: Int32, _ fit: Int32) -> Void = { _, _, _, _, _, _ in }
    /// Decodes on the calling thread: id, width, height, look; empty when it can't be read.
    nonisolated(unsafe) static var decodeNow: (_ bytes: [UInt8]) -> [Int32] = { _ in [] }
    /// `image`, or the lines of a vector drawable (see XmlVectorParser.android.kt); empty when there is no such drawable.
    nonisolated(unsafe) static var resource: (String) -> String = { _ in "" }
    /// Rows of RGBA bytes without gaps, premultiplied, straight from memory; `f16` has eight bytes a pixel. `p3`: the colours are Display P3.
    nonisolated(unsafe) static var fromBytes: (_ rgba: UnsafeRawBufferPointer, _ width: Int32, _ height: Int32, _ f16: Bool, _ hasAlpha: Bool, _ p3: Bool) -> Int32 = { _, _, _, _, _, _ in 0 }
    @MainActor static var waiting: [Int32: CheckedContinuation<ImageBitmap?, Never>] = [:]
    @MainActor static var last: Int32 = 0
    @MainActor static func decoded(_ request: Int32, _ image: ImageBitmap?) { waiting.removeValue(forKey: request)?.resume(returning: image) }
}

/// Compose's ImageBitmap: an android.graphics.Bitmap.
public final class ImageBitmap: Hashable, @unchecked Sendable {
    public let width: Int, height: Int
    public let config: ImageBitmapConfig
    public let hasAlpha: Bool
    /// Pixels to a dp. By default the screen's, so that a pixel of the picture is a pixel on the screen, as in Compose.
    public var density: CGFloat
    /// What the numbers of its pixels mean.
    public let colorSpace: ColorSpace
    let id: Int32

    /// Takes over a bitmap that Android has kept under `id`. `look`: the config, 8 for transparency, and from bit 4 the
    /// colour space's number in `ColorSpaces` (which is its place in android.graphics.ColorSpace.Named).
    init(id: Int32, width: Int32, height: Int32, look: Int32, density: CGFloat? = nil) {
        self.id = id; self.width = Int(width); self.height = Int(height); self.density = density ?? PixelGrid.scale
        config = [.argb8888, .alpha8, .rgb565, .f16, .gpu][Int(look & 7)]; hasAlpha = look & 8 != 0
        colorSpace = ImageBitmap.namedSpaces.indices.contains(Int(look >> 4)) ? ImageBitmap.namedSpaces[Int(look >> 4)] : ColorSpaces.Srgb
    }
    deinit { AndroidBitmaps.free(id) }

    /// The colour spaces Android names, in its order.
    private static let namedSpaces: [ColorSpace] = [ColorSpaces.Srgb, ColorSpaces.LinearSrgb, ColorSpaces.ExtendedSrgb, ColorSpaces.LinearExtendedSrgb,
        ColorSpaces.Bt709, ColorSpaces.Bt2020, ColorSpaces.DciP3, ColorSpaces.DisplayP3, ColorSpaces.Ntsc1953, ColorSpaces.SmpteC,
        ColorSpaces.AdobeRgb, ColorSpaces.ProPhotoRgb, ColorSpaces.Aces, ColorSpaces.Acescg, ColorSpaces.CieXyz, ColorSpaces.CieLab]

    /// An empty picture. `colorSpace` is one of those Android names (sRGB otherwise).
    public convenience init?(width: Int, height: Int, config: ImageBitmapConfig = .argb8888, hasAlpha: Bool = true, colorSpace: ColorSpace = ColorSpaces.Srgb) {
        self.init(width: width, height: height, config: config, hasAlpha: hasAlpha, pixels: nil, space: ImageBitmap.namedSpaces.firstIndex(of: colorSpace) ?? 0)
    }
    /// A picture made of colours: 0xAARRGGBB, a row after another.
    public convenience init?(pixels: [UInt32], width: Int, height: Int) {
        guard pixels.count >= width * height else { return nil }
        self.init(width: width, height: height, config: .argb8888, hasAlpha: true, pixels: pixels.map { Int32(bitPattern: $0) }, space: 0)
    }
    /// A picture from an image loader's own memory: RGBA bytes, the colours already multiplied by the transparency (a half float
    /// for each with `.f16`). They are copied. Works on any thread; without `density` a pixel of the picture is one on the screen.
    public convenience init?(rgba: UnsafeRawBufferPointer, width: Int, height: Int, bytesPerRow: Int? = nil, config: ImageBitmapConfig = .argb8888, hasAlpha: Bool = true,
                             isDisplayP3: Bool = false, density: CGFloat? = nil) {
        guard width > 0, height > 0, config == .argb8888 || config == .f16 else { return nil }
        let row = width * (config == .f16 ? 8 : 4), given = bytesPerRow ?? row
        guard given >= row, rgba.count >= given * (height - 1) + row else { return nil }
        func make(_ b: UnsafeRawBufferPointer) -> Int32 { AndroidBitmaps.fromBytes(b, Int32(width), Int32(height), config == .f16, hasAlpha, isDisplayP3) }
        let id: Int32
        if given == row { id = make(UnsafeRawBufferPointer(rebasing: rgba[0..<row * height])) } else {
            var tight = [UInt8](); tight.reserveCapacity(row * height)
            for y in 0..<height { tight.append(contentsOf: rgba[y * given..<y * given + row]) }
            id = tight.withUnsafeBytes(make)
        }
        guard id != 0 else { return nil }
        self.init(id: id, width: Int32(width), height: Int32(height), look: (config == .f16 ? 3 : 0) | (hasAlpha ? 8 : 0) | Int32(isDisplayP3 ? 7 : config == .f16 ? 2 : 0) << 4, density: density)
    }
    private convenience init?(width: Int, height: Int, config: ImageBitmapConfig, hasAlpha: Bool, pixels: [Int32]?, space: Int) {
        guard width > 0, height > 0 else { return nil }
        let c: Int32 = switch config { case .argb8888: 0; case .alpha8: 1; case .rgb565: 2; case .f16: 3; case .gpu: 4 }
        let id = AndroidBitmaps.create(Int32(width), Int32(height), c | Int32(space) << 4, hasAlpha, pixels)
        guard id != 0 else { return nil }
        self.init(id: id, width: Int32(width), height: Int32(height), look: c | (hasAlpha ? 8 : 0) | Int32(space) << 4)
    }

    /// Copies pixels into `buffer` as 0xAARRGGBB.
    public func readPixels(_ buffer: inout [UInt32], startX: Int = 0, startY: Int = 0, width w: Int? = nil, height h: Int? = nil) {
        let read = AndroidBitmaps.read(id, Int32(startX), Int32(startY), Int32(w ?? width), Int32(h ?? height)).map { UInt32(bitPattern: $0) }
        // Into the front of the caller's buffer, which keeps its size when it is large enough; a read that failed leaves it.
        if buffer.count < read.count { buffer = read } else { buffer.replaceSubrange(0..<read.count, with: read) }
    }
    /// Compose's `ByteArray.decodeToImageBitmap()`: decodes here and now, on the calling thread; nil if it can't be read.
    static func decodeNow(_ data: [UInt8]) -> ImageBitmap? {
        let r = AndroidBitmaps.decodeNow(data)
        guard r.count == 4, r[0] != 0 else { return nil }
        return ImageBitmap(id: r[0], width: r[1], height: r[2], look: r[3])
    }
    /// Sends the picture to the graphics memory now, rather than in the middle of the frame that draws it first. A decoded picture is sent
    /// already; Android lets go of one that has not been drawn for a while, so ask again before a kept one is shown anew. Costs next to
    /// nothing when it is still there.
    public func prepareToDraw() async { AndroidBitmaps.prepare(id) }

    /// A picture in the app's `res/drawable` folders, by its name without the ending.
    public static func imageResource(_ name: String) -> ImageBitmap? { AndroidResource(name).image }

    /// Decodes a PNG, JPEG, WebP, HEIF, GIF (first frame) or AVIF away from the main thread, the way up that its EXIF data says.
    /// `maxPixelSize` makes it smaller while decoding, which saves memory. Nil if it can't be read.
    public static func decode(_ data: [UInt8], maxPixelSize: Int? = nil, density: CGFloat? = nil) async -> ImageBitmap? { await decode(data, nil, Int32(maxPixelSize ?? 0), 0, 0, density) }
    /// How a picture is made to match a size in pixels. `inside` and `cover` never enlarge it and keep its shape.
    public enum DecodeFit: Int32, Sendable { case inside = 1, cover, exact }
    /// Decodes straight to the size an image loader wants. A side that is nil follows from the other one.
    public static func decode(_ data: [UInt8], width: Int?, height: Int?, fit: DecodeFit = .inside, density: CGFloat? = nil) async -> ImageBitmap? {
        await decode(data, nil, Int32(clamping: width ?? 0), Int32(clamping: height ?? 0), fit.rawValue, density)
    }
    /// `uri`: `content://`, `file://`, a path, or `asset:` and a name in the app's assets. Not from the network.
    public static func decode(contentsOf uri: String, maxPixelSize: Int? = nil, density: CGFloat? = nil) async -> ImageBitmap? { await decode(nil, uri, Int32(maxPixelSize ?? 0), 0, 0, density) }
    @MainActor private static func decode(_ bytes: [UInt8]?, _ uri: String?, _ width: Int32, _ height: Int32, _ fit: Int32, _ density: CGFloat?) async -> ImageBitmap? {
        AndroidBitmaps.last += 1
        let request = AndroidBitmaps.last
        let image = await withCheckedContinuation { c in
            AndroidBitmaps.waiting[request] = c
            AndroidBitmaps.decode(request, bytes, uri, width, height, fit)
        }
        if let density { image?.density = density }
        return image
    }

    public static func == (a: ImageBitmap, b: ImageBitmap) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}

#if os(Android)
/// Compose's `asImageBitmap` and `asAndroidBitmap`, with the android.graphics.Bitmap as a `JavaObject`. Neither copies: both
/// names are of one bitmap, and nothing here ever recycles it. It goes when Java finds no one holding it; an app that
/// calls `recycle` itself must not draw the picture after that, as in Compose.
public extension JavaObject {
    /// This Bitmap as an ImageBitmap; nil when the object is something else, or recycled. After changing its pixels,
    /// invalidate what draws it.
    func asImageBitmap(density: CGFloat? = nil) -> ImageBitmap? {
        let words = JavaObject.call("dev.swiftmultiplatform.Bridge", "keepImage", .object(self)).string?.split(separator: "\t").compactMap { Int32($0) } ?? []
        guard words.count == 4, words[0] != 0 else { return nil }
        return ImageBitmap(id: words[0], width: words[1], height: words[2], look: words[3], density: density)
    }
}
public extension ImageBitmap {
    /// The android.graphics.Bitmap itself, for Android's own calls. It outlives this ImageBitmap for as long as it is held.
    func asAndroidBitmap() -> JavaObject? { JavaObject.call("dev.swiftmultiplatform.Bridge", "imageObject", .int(id)).object }
}
#endif

public extension Array where Element == UInt8 {
    /// Compose's `ByteArray.decodeToImageBitmap()`: decodes here and now, on the calling thread; nil if it can't be read.
    func decodeToImageBitmap() -> ImageBitmap? { ImageBitmap.decodeNow(self) }
}

/// Decodes a picture away from the main thread; nil until it is there.
public func rememberImageBitmap(uri: String, maxPixelSize: Int? = nil, density: CGFloat? = nil,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> MutableState<ImageBitmap?> {
    let state = remember(uri, maxPixelSize, file: file, line: line, column: column) { mutableStateOf(ImageBitmap?.none) }
    LaunchedEffect(uri, maxPixelSize, density, file: file, line: line, column: column) { _ in
        state.value = await ImageBitmap.decode(contentsOf: uri, maxPixelSize: maxPixelSize, density: density)
    }
    return state
}
#endif
