import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino

/// RenderEffect passes on real Metal: blur edge treatments, offsets, chains, color filters, RuntimeShaders,
/// and outsets (content drawn past the layer bounds).
final class RenderEffectTests: XCTestCase {
#if canImport(UIKit)
    /// White 200×100 root, a 40×40 red box at (80, 30) with `mod` applied; returns the root image.
    private func render(_ mod: Modifier) throws -> UIImage {
        var img: UIImage?
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            try t.setContent {
                Box(Modifier.size(200, 100).background(Color(1, 1, 1)).testTag("root")) {
                    Box(Modifier.offset(x: 80, y: 30).then(mod).size(40, 40).background(Color(1, 0, 0)))
                }
            }
            img = try t.onNodeWithTag("root").captureToImage()
        }
        return try XCTUnwrap(img)
    }
#endif

#if canImport(UIKit)
    func testBlurRectangleStaysInBounds() throws {
        let img = try render(Modifier.blur(6))
        let outside = try XCTUnwrap(pixel(img, 76, 50))
        XCTAssertEqual(outside.g, 1, accuracy: 0.02, "Rectangle treatment: nothing leaks outside the bounds")
        let centre = try XCTUnwrap(pixel(img, 100, 50))
        XCTAssertEqual(centre.r, 1, accuracy: 0.02); XCTAssertEqual(centre.g, 0, accuracy: 0.05, "clamped edges keep the centre solid")
        let edge = try XCTUnwrap(pixel(img, 81, 50))
        XCTAssertEqual(edge.g, 0, accuracy: 0.1, "clamp: edge pixels extend instead of fading to transparent")
    }

    func testBlurUnboundedBleedsPastBounds() throws {
        let img = try render(Modifier.blur(6, edgeTreatment: .Unbounded))
        let outside = try XCTUnwrap(pixel(img, 76, 50))
        XCTAssertLessThan(outside.g, 0.9, "decal blur draws outside the layer (outsets)")
        XCTAssertGreaterThan(outside.g, 0.3)
        let edge = try XCTUnwrap(pixel(img, 80.5, 50))
        XCTAssertGreaterThan(edge.g, 0.25, "edge fades toward transparent")
    }

    func testLargeBlurDownsamplesSmoothly() throws {
        let img = try render(Modifier.blur(40, edgeTreatment: .Unbounded))
        // Monotonic falloff from the centre outward (no blockiness from the downsampled passes).
        var last: CGFloat = -1
        for x in stride(from: 100, through: 150, by: 5) {
            let g = try XCTUnwrap(pixel(img, CGFloat(x), 50)).g
            XCTAssertGreaterThanOrEqual(g + 0.02, last, "x=\(x)")
            last = g
        }
        XCTAssertGreaterThan(try XCTUnwrap(pixel(img, 100, 50)).g, 0.2, "a wide blur spreads the red out")
    }

    func testOffsetEffectMovesContent() throws {
        let img = try render(Modifier.graphicsLayer { $0.renderEffect = OffsetEffect(30, 0) })
        XCTAssertEqual(try XCTUnwrap(pixel(img, 85, 50)).g, 1, accuracy: 0.02, "original spot is empty")
        XCTAssertEqual(try XCTUnwrap(pixel(img, 140, 50)).g, 0, accuracy: 0.02, "content moved 30 pt right")
    }

    func testChainOffsetThenColorFilter() throws {
        let effect = RenderEffect.createChainEffect(.createColorFilterEffect(.tint(Color(0, 0, 1))), OffsetEffect(0, 20))
        let img = try render(Modifier.graphicsLayer { $0.renderEffect = effect })
        let p = try XCTUnwrap(pixel(img, 100, 85))
        XCTAssertEqual(p.b, 1, accuracy: 0.02); XCTAssertEqual(p.r, 0, accuracy: 0.02, "tinted blue and moved down")
        XCTAssertEqual(try XCTUnwrap(pixel(img, 100, 35)).g, 1, accuracy: 0.02, "top of the old spot is empty")
    }

    func testRuntimeShaderInvertsAndReadsUniforms() throws {
        let shader = RuntimeShader("""
            struct Uniforms { float amount; float2 unused; float4 tint; };
            float4 effect(float2 p, Content content, constant Uniforms& u) {
                float4 c = content.eval(p);
                float3 inv = c.a - c.rgb;                  // premultiplied invert
                return float4(mix(c.rgb, inv, u.amount) * u.tint.rgb, c.a);
            }
            """)
        shader.setFloatUniform("amount", 1)
        shader.setFloatUniform("tint", 1, 1, 0.5, 1)
        let img = try render(Modifier.graphicsLayer { $0.renderEffect = .createRuntimeShaderEffect(shader, "content") })
        let p = try XCTUnwrap(pixel(img, 100, 50))
        XCTAssertEqual(p.r, 0, accuracy: 0.03); XCTAssertEqual(p.g, 1, accuracy: 0.03)
        XCTAssertEqual(p.b, 0.5, accuracy: 0.03, "red inverted to cyan, then blue × tint.b from the float4 at offset 16")
    }

    func testRuntimeShaderCoordinatesArePoints() throws {
        // Left half of the layer only: fragCoord.x < content.size.x / 2.
        let shader = RuntimeShader("""
            float4 effect(float2 p, Content content, constant Uniforms& u) {
                return p.x < content.size.x * 0.5 ? content.eval(p) : float4(0.0);
            }
            """)
        let img = try render(Modifier.graphicsLayer { $0.renderEffect = .createRuntimeShaderEffect(shader, "content") })
        XCTAssertEqual(try XCTUnwrap(pixel(img, 90, 50)).g, 0, accuracy: 0.02)
        XCTAssertEqual(try XCTUnwrap(pixel(img, 110, 50)).g, 1, accuracy: 0.02)
    }
#endif

#if canImport(UIKit)        // Metal Shading Language's layout of uniforms
    func testUniformLayoutFollowsMSLRules() {
        let s = RuntimeShader("struct Uniforms { float a; float2 b; float3 c; int d; float e[3]; };\nfloat4 effect(float2 p, Content c, constant Uniforms& u) { return 0; }")
        XCTAssertEqual(s.uniformOffset("a"), 0)
        XCTAssertEqual(s.uniformOffset("b"), 8)
        XCTAssertEqual(s.uniformOffset("c"), 16)
        XCTAssertEqual(s.uniformOffset("d"), 32)
        XCTAssertEqual(s.uniformOffset("e"), 36)
        XCTAssertEqual(s.uniformSize, 48)
    }
#endif

#if canImport(UIKit)
    /// 60×60 parent centred at (100, 50) with `parent` applied (it clips); its child layer is a 200×200 red
    /// square that overflows it. Only the parent's clip shape may show red.
    private func renderClipped(_ parent: Modifier) throws -> UIImage {
        var img: UIImage?
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            try t.setContent {
                Box(Modifier.size(200, 100).background(Color(1, 1, 1)).testTag("root")) {
                    Box(Modifier.offset(x: 70, y: 20).size(60, 60).then(parent)) {
                        // A plain child layer (not offscreen) whose drawing overflows its bounds on every side.
                        Canvas(Modifier.graphicsLayer { $0.translationX = 0 }.fillMaxSize()) { s in
                            s.drawRect(Color(1, 0, 0), topLeft: CGPoint(x: -100, y: -100), size: CGSize(width: 260, height: 260))
                        }
                    }
                }
            }
            img = try t.onNodeWithTag("root").captureToImage()
        }
        return try XCTUnwrap(img)
    }
#endif

#if canImport(UIKit)
    func testRotatedAncestorClipIsExactForChildLayers() throws {
        let img = try renderClipped(Modifier.graphicsLayer { $0.rotationZ = 45; $0.clip = true })
        XCTAssertEqual(try XCTUnwrap(pixel(img, 100, 50)).g, 0, accuracy: 0.02, "centre is inside")
        XCTAssertEqual(try XCTUnwrap(pixel(img, 100, 12)).g, 0, accuracy: 0.02, "top corner of the diamond is inside")
        // Inside the rotated square's AABB but outside the diamond: the scissor alone would let red through.
        XCTAssertEqual(try XCTUnwrap(pixel(img, 66, 16)).g, 1, accuracy: 0.02)
        XCTAssertEqual(try XCTUnwrap(pixel(img, 134, 84)).g, 1, accuracy: 0.02)
    }

    func testRoundedAncestorClipIsExactForChildLayers() throws {
        let img = try renderClipped(Modifier.graphicsLayer { $0.shape = RoundedCornerShape(30); $0.clip = true })
        XCTAssertEqual(try XCTUnwrap(pixel(img, 72, 22)).g, 1, accuracy: 0.02, "rounded corner stays clear")
        XCTAssertEqual(try XCTUnwrap(pixel(img, 100, 22)).g, 0, accuracy: 0.02, "edge midpoint is inside")
        XCTAssertEqual(try XCTUnwrap(pixel(img, 100, 50)).g, 0, accuracy: 0.02)
    }
#endif

#if canImport(UIKit)
    /// Counts partially covered pixels across the diamond's edge (child layer content at a rotated clip).
    private func edgeRamp(stencilOnly: Bool) throws -> Int {
        if stencilOnly { setenv("MC_STENCIL_CLIPS", "1", 1) } else { unsetenv("MC_STENCIL_CLIPS") }
        defer { unsetenv("MC_STENCIL_CLIPS") }
        let img = try renderClipped(Modifier.graphicsLayer { $0.rotationZ = 30; $0.clip = true })
        guard let cg = img.cgImage else { return 0 }
        // Scan a full row of device pixels through the middle; count values strictly between red and white.
        let w = cg.width, h = cg.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var partial = 0
        for y in stride(from: h / 4, to: 3 * h / 4, by: 3) {
            for x in 0..<w {
                let g = Int(data[(y * w + x) * 4 + 1])
                if g > 25 && g < 230 { partial += 1 }
            }
        }
        return partial
    }
#endif

#if canImport(UIKit)
    func testAncestorClipEdgesAreAntialiased() throws {
        let aa = try edgeRamp(stencilOnly: false)
        let stencil = try edgeRamp(stencilOnly: true)
        print("EDGE partial pixels: aa \(aa) stencil \(stencil)")
        XCTAssertGreaterThan(aa, 20, "antialiased ancestor clip gives partially covered edge pixels")
        XCTAssertLessThan(stencil, aa / 4, "stencil-only edges are hard (control)")
    }
#endif

#if canImport(UIKit)
    func testNestedStencilClipsPopCorrectly() throws {
        // A rotated clip inside a rounded clip, then a sibling after both: the sibling must draw normally.
        var img: UIImage?
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            try t.setContent {
                Box(Modifier.size(200, 100).background(Color(1, 1, 1)).testTag("root")) {
                    Box(Modifier.offset(x: 10, y: 10).size(80, 80).graphicsLayer { $0.shape = RoundedCornerShape(20); $0.clip = true }) {
                        Box(Modifier.offset(x: 10, y: 10).size(60, 60).graphicsLayer { $0.rotationZ = 30; $0.clip = true }) {
                            Canvas(Modifier.graphicsLayer { $0.translationX = 0 }.fillMaxSize()) { s in
                                s.drawRect(Color(1, 0, 0), topLeft: CGPoint(x: -100, y: -100), size: CGSize(width: 260, height: 260))
                            }
                        }
                    }
                    Box(Modifier.offset(x: 120, y: 10).graphicsLayer { $0.alpha = 0.999 }.size(60, 60).background(Color(0, 0, 1)))
                }
            }
            img = try t.onNodeWithTag("root").captureToImage()
        }
        let i = try XCTUnwrap(img)
        XCTAssertEqual(try XCTUnwrap(pixel(i, 50, 50)).g, 0, accuracy: 0.02, "innermost clip shows red")
        XCTAssertEqual(try XCTUnwrap(pixel(i, 12, 12)).g, 1, accuracy: 0.02, "outer rounded corner clear")
        let sib = try XCTUnwrap(pixel(i, 150, 40))
        XCTAssertEqual(sib.b, 1, accuracy: 0.02); XCTAssertEqual(sib.r, 0, accuracy: 0.02, "sibling after the pops draws")
    }

    func testWideColorSurvivesOffscreenLayers() throws {
        let p3Red = Color(red: 1, green: 0, blue: 0, alpha: 1, colorSpace: .displayP3)
        XCTAssertTrue(p3Red.isWideGamut)
        var img: UIImage?
        var extended = false
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            try t.setContent {
                Row(Modifier.size(200, 100).background(Color(1, 1, 1)).testTag("root")) {
                    Box(Modifier.size(60, 60).graphicsLayer { $0.alpha = 0.5; $0.compositingStrategy = .offscreen }.background(p3Red))
                    Box(Modifier.size(60, 60).graphicsLayer { $0.alpha = 0.5; $0.compositingStrategy = .modulateAlpha }.background(p3Red))
                    Box(Modifier.size(60, 60).blur(4).background(p3Red))
                }
            }
            img = try t.onNodeWithTag("root").captureToImage()
            extended = t.view?.isExtendedRange ?? false
        }
        let i = try XCTUnwrap(img)
        XCTAssertGreaterThan(try XCTUnwrap(pixel(i, 150, 30)).r, 0.9, "the blurred box draws")
        try XCTSkipUnless(extended, "drawable is 8-bit sRGB here (simulator); P3 can't be told apart")
        let offscreen = try XCTUnwrap(pixel(i, 30, 30)), direct = try XCTUnwrap(pixel(i, 90, 30))
        XCTAssertEqual(offscreen.g, direct.g, accuracy: 0.02, "P3 keeps its saturation through an offscreen layer")
        XCTAssertEqual(offscreen.b, direct.b, accuracy: 0.02)
        let blurred = try XCTUnwrap(pixel(i, 150, 30))
        XCTAssertGreaterThan(blurred.r, 0.9, "blur passes run on the rgba16Float target")
    }

    func testShaderBrushFillsOnlyTheShape() throws {
        // Red left of x = 100 (root coordinates of the layer), blue right of it.
        let split = RuntimeShader("""
            struct Uniforms { float splitX; };
            float4 effect(float2 p, Content content, constant Uniforms& u) {
                return p.x < u.splitX ? float4(1, 0, 0, 1) : float4(0, 0, 1, 1);
            }
            """)
        split.setFloatUniform("splitX", 100)
        var img: UIImage?
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            try t.setContent {
                Box(Modifier.size(200, 100).background(Color(1, 1, 1)).testTag("root")) {
                    Box(Modifier.size(200, 40).background(ShaderBrush(split)))
                    Canvas(Modifier.offset(x: 0, y: 40).size(200, 60)) { s in
                        s.drawCircle(ShaderBrush(split), radius: 30, center: CGPoint(x: 100, y: 30))
                    }
                }
            }
            img = try t.onNodeWithTag("root").captureToImage()
        }
        let i = try XCTUnwrap(img)
        let l = try XCTUnwrap(pixel(i, 50, 20)), r = try XCTUnwrap(pixel(i, 150, 20))
        XCTAssertEqual(l.r, 1, accuracy: 0.02); XCTAssertEqual(l.b, 0, accuracy: 0.02, "background left = red")
        XCTAssertEqual(r.b, 1, accuracy: 0.02); XCTAssertEqual(r.r, 0, accuracy: 0.02, "background right = blue")
        let cl = try XCTUnwrap(pixel(i, 85, 70)), cr = try XCTUnwrap(pixel(i, 115, 70))
        XCTAssertEqual(cl.r, 1, accuracy: 0.02); XCTAssertEqual(cl.g, 0, accuracy: 0.02, "circle left half red")
        XCTAssertEqual(cr.b, 1, accuracy: 0.02); XCTAssertEqual(cr.g, 0, accuracy: 0.02, "circle right half blue")
        let outside = try XCTUnwrap(pixel(i, 20, 70))
        XCTAssertEqual(outside.g, 1, accuracy: 0.02, "coverage: nothing outside the circle")
        let corner = try XCTUnwrap(pixel(i, 75, 45))
        XCTAssertEqual(corner.g, 1, accuracy: 0.02, "circle's bounding-box corner stays white")
    }

    /// Spot shadow vs a CALayer shadow (radius e, offset y e/2, opacity 0.19), sampled below and beside the box.
    func testShadowMatchesCALayer() throws {
        let e: CGFloat = 8
        var img: UIImage?
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            try t.setContent {
                Box(Modifier.size(200, 100).background(Color(1, 1, 1)).testTag("root")) {
                    Box(Modifier.offset(x: 70, y: 20).size(60, 40).graphicsLayer {
                        $0.shadowElevation = e; $0.ambientShadowColor = Color(0, 0, 0, 0)
                    }.background(Color(1, 1, 1)))
                }
            }
            img = try t.onNodeWithTag("root").captureToImage()
        }
        let ours = try XCTUnwrap(img)

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 100), format: {
            let f = UIGraphicsImageRendererFormat(); f.scale = ours.scale; return f }())
        let ca = renderer.image { ctx in
            let root = CALayer(); root.frame = CGRect(x: 0, y: 0, width: 200, height: 100); root.backgroundColor = UIColor.white.cgColor
            let box = CALayer(); box.frame = CGRect(x: 70, y: 20, width: 60, height: 40); box.backgroundColor = UIColor.white.cgColor
            box.shadowColor = UIColor.black.cgColor; box.shadowOpacity = 0.19; box.shadowRadius = e
            box.shadowOffset = CGSize(width: 0, height: e / 2)
            root.addSublayer(box)
            root.render(in: ctx.cgContext)
        }
        let below = try XCTUnwrap(pixel(ca, 100, 64)).g
        try XCTSkipIf(below > 0.995, "CALayer.render(in:) drew no shadow here; nothing to calibrate against")
        var report: [String] = []
        for (x, y) in [(100.0, 61.0), (100.0, 64.0), (100.0, 68.0), (100.0, 72.0), (133.0, 40.0), (137.0, 40.0), (100.0, 18.0)] {
            let a = try XCTUnwrap(pixel(ours, x, y)).g, b = try XCTUnwrap(pixel(ca, x, y)).g
            report.append("(\(x),\(y)) ours \(String(format: "%.3f", a)) CA \(String(format: "%.3f", b))")
            XCTAssertEqual(a, b, accuracy: 0.015, "(\(x), \(y))")
        }
        print("SHADOW", report.joined(separator: "  "))
    }

    func testShadowFollowsLayerAlphaAndModifier() throws {
        var img: UIImage?
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            try t.setContent {
                Box(Modifier.size(200, 100).background(Color(1, 1, 1)).testTag("root")) {
                    Box(Modifier.offset(x: 20, y: 20).size(50, 40).shadow(10, shape: RoundedCornerShape(8), spotColor: Color(1, 0, 0)).background(Color(1, 1, 1)))
                    Box(Modifier.offset(x: 120, y: 20).size(50, 40).graphicsLayer { $0.alpha = 0; $0.shadowElevation = 10 }.background(Color(1, 1, 1)))
                }
            }
            img = try t.onNodeWithTag("root").captureToImage()
        }
        let i = try XCTUnwrap(img)
        let under = try XCTUnwrap(pixel(i, 45, 66))
        XCTAssertLessThan(under.g, 0.97, "a shadow shows below the box")
        XCTAssertGreaterThan(under.r, under.g + 0.01, "spot colour tints it")
        XCTAssertEqual(try XCTUnwrap(pixel(i, 145, 66)).g, 1, accuracy: 0.01, "alpha 0 layer has no shadow")
    }
#endif

    func testOutsets() {
        XCTAssertEqual(BlurEffect(10, 10, .clamp).outsets, .zero)
        let o = BlurEffect(10, 0, .decal).outsets
        XCTAssertEqual(o.left, ceil(3 * (0.57735 * 10 + 0.5)))
        XCTAssertEqual(o.top, 0)
        let off = OffsetEffect(5, -7).outsets
        XCTAssertEqual(off, LayerOutsets(left: 0, top: 7, right: 5, bottom: 0))
    }

#if canImport(UIKit)
    private func pixel(_ img: UIImage, _ x: CGFloat, _ y: CGFloat) -> (r: CGFloat, g: CGFloat, b: CGFloat)? {
        guard let cg = img.cgImage else { return nil }
        var data = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let s = img.scale
        ctx.draw(cg, in: CGRect(x: -x * s, y: -(CGFloat(cg.height) - y * s), width: CGFloat(cg.width), height: CGFloat(cg.height)))
        return (CGFloat(data[0]) / 255, CGFloat(data[1]) / 255, CGFloat(data[2]) / 255)
    }
#endif
}
