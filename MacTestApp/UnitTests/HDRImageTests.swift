import XCTest
import Metal
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// 7.4.6 / 14.11: wide and HDR images keep their range (rgba16Float, extended sRGB), and a view presents EDR
/// only while HDR content is visible.
@MainActor
final class HDRImageTests: XCTestCase {
    override func tearDown() { ComposeView.assumeEDRDisplay = false }

    /// A 4×4 float image filled with one linear colour in `space`.
    private func image(_ space: CFString, _ rgb: (Float, Float, Float)) throws -> CGImage {
        let w = 4, h = 4
        var px = [Float](repeating: 1, count: w * h * 4)
        for i in 0..<(w * h) { px[i * 4] = rgb.0; px[i * 4 + 1] = rgb.1; px[i * 4 + 2] = rgb.2 }
        let data = Data(bytes: px, count: px.count * 4) as CFData
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.floatComponents.rawValue
                                | CGBitmapInfo.byteOrder32Little.rawValue)
        return try XCTUnwrap(CGImage(width: w, height: h, bitsPerComponent: 32, bitsPerPixel: 128, bytesPerRow: w * 16,
                                     space: CGColorSpace(name: space)!, bitmapInfo: info,
                                     provider: CGDataProvider(data: data)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
    }

    private func firstPixel(_ t: MTLTexture) -> [Float] {
        var h = [UInt16](repeating: 0, count: 4)
        h.withUnsafeMutableBytes { t.getBytes($0.baseAddress!, bytesPerRow: t.width * 8, from: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0) }
        return h.map(TextureCache.halfToFloat)
    }

    func testHalfToFloat() {
        XCTAssertEqual(TextureCache.halfToFloat(0x3C00), 1)        // 1.0
        XCTAssertEqual(TextureCache.halfToFloat(0xC000), -2)       // -2.0
        XCTAssertEqual(TextureCache.halfToFloat(0x3555), 0.333251953125)
        XCTAssertEqual(TextureCache.halfToFloat(0x0001), powf(2, -24))   // smallest subnormal
        XCTAssertEqual(TextureCache.halfToFloat(0x7BFF), 65504)    // max
        XCTAssertTrue(TextureCache.halfToFloat(0x7C00).isInfinite)
    }

    func testWideAndHDRImagesKeepTheirRange() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        // Display P3 pure green: outside sRGB, so its red is negative in extended sRGB.
        let p3 = ImageBitmap(cgImage: try image(CGColorSpace.linearDisplayP3, (0, 1, 0)))
        XCTAssertEqual(p3.config, .f16)
        let pt = try XCTUnwrap(TextureCache.shared.texture(for: p3, device: device))
        XCTAssertEqual(pt.pixelFormat, .rgba16Float)
        XCTAssertLessThan(firstPixel(pt)[0], -0.1, "P3 green keeps its out-of-sRGB red")
        XCTAssertFalse(p3.isHDR)

        // Linear 3× SDR white: HDR.
        let hdr = ImageBitmap(cgImage: try image(CGColorSpace.extendedLinearSRGB, (3, 3, 3)))
        let ht = try XCTUnwrap(TextureCache.shared.texture(for: hdr, device: device))
        XCTAssertGreaterThan(firstPixel(ht)[0], 1.3, "above SDR white (gamma-encoded)")
        XCTAssertTrue(hdr.isHDR)
        XCTAssertEqual(ht.label, TextureCache.hdrLabel)

        // Plain sRGB stays 8-bit.
        let srgb = ImageBitmap(cgImage: try XCTUnwrap(ImageBitmap(width: 4, height: 4)).cgImage)
        XCTAssertEqual(srgb.config, .argb8888)
        XCTAssertEqual(TextureCache.shared.texture(for: srgb, device: device)?.pixelFormat, .rgba8Unorm)
    }

    func testViewPresentsEDROnlyWhileHDRIsVisible() throws {
        ComposeView.assumeEDRDisplay = true
        let hdr = ImageBitmap(cgImage: try image(CGColorSpace.extendedLinearSRGB, (3, 3, 3)))
        let sdrP3 = ImageBitmap(cgImage: try image(CGColorSpace.linearDisplayP3, (0, 1, 0)))
        let show = mutableStateOf(0)
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                switch show.value {
                case 1: Image(bitmap: hdr, contentDescription: nil, modifier: Modifier.size(100, 100))
                case 2: Image(bitmap: sdrP3, contentDescription: nil, modifier: Modifier.size(100, 100))
                default: Box(Modifier.size(100, 100).background(Color(0.5, 0.5, 0.5))) {}
                }
            }
            let view = try XCTUnwrap(t.view)
            guard view.renderer.pixelFormat != .bgra8Unorm else { throw XCTSkip("no extended-range drawable here") }
            var nanos: Int64 = 1_000_000_000
            @MainActor func frames(_ n: Int) { for _ in 0..<n { nanos += 16_666_667; view.runTestFrame(nanos: nanos, draw: true) } }
            frames(2)
            XCTAssertFalse(view.isPresentingEDR)
            show.value = 2; try t.waitForIdle(); frames(2)
            XCTAssertFalse(view.isPresentingEDR, "wide colour alone isn't HDR")
            show.value = 1; try t.waitForIdle(); frames(2)
            XCTAssertTrue(view.isPresentingEDR, "HDR image visible: EDR drawable")
            XCTAssertEqual((view.layer as? CAMetalLayer)?.pixelFormat, .rgba16Float)
            show.value = 0; try t.waitForIdle(); frames(10)
            XCTAssertTrue(view.isPresentingEDR, "kept briefly (no flicker between formats)")
            frames(70)
            XCTAssertFalse(view.isPresentingEDR)
            XCTAssertEqual((view.layer as? CAMetalLayer)?.pixelFormat, view.renderer.pixelFormat)
        }
    }
}
