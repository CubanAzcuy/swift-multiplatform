import XCTest
import Metal
@testable import SwiftMultiplatform

/// Drawing's defaults on Apple as Compose 1.13.1's.
@MainActor
final class GoogleDrawingDefaultsTests: XCTestCase {
    // Color.kt
    func testAZeroAlphaByteIsSeeThrough() {
        XCTAssertEqual(Color(0xFFFFFFFF).alpha, 1)
        XCTAssertEqual(Color(0x112233).alpha, 0)
        XCTAssertEqual(Color(0x00000000).alpha, 0)
        XCTAssertEqual(Color(Color(0, 0, 0, 0).toArgb()).alpha, 0)
    }

    func testNamedColoursAreComposes() {
        XCTAssertEqual(Color.Red.toArgb(), 0xFFFF0000)
        XCTAssertEqual(Color.Green.toArgb(), 0xFF00FF00)
        XCTAssertEqual(Color.Blue.toArgb(), 0xFF0000FF)
        XCTAssertEqual(Color.Yellow.toArgb(), 0xFFFFFF00)
        XCTAssertEqual(Color.Gray.toArgb(), 0xFF888888)
        XCTAssertEqual(Color.Black.toArgb(), 0xFF000000)
        XCTAssertEqual(Color.White.toArgb(), 0xFFFFFFFF)
        XCTAssertEqual(Color.Transparent.toArgb(), 0)
        XCTAssertFalse(Color.Unspecified.isSpecified)
    }
}
extension GoogleDrawingDefaultsTests {
    // AndroidPaint.android.kt: the paint's alpha is its colour's; whichever was set last holds.
    func testPaintAlphaIsTheColoursAlpha() {
        let paint = Paint()
        paint.alpha = 0.5
        XCTAssertEqual(paint.color.a, 0.5)
        paint.color = Color(1, 0, 0)
        XCTAssertEqual(paint.alpha, 1)
        paint.color = Color(1, 0, 0, 0.25)
        XCTAssertEqual(paint.alpha, 0.25)
        paint.alpha = 0.75
        XCTAssertEqual(paint.color, Color(1, 0, 0, 0.75))
    }
}
extension GoogleDrawingDefaultsTests {
    // AndroidPath.android.kt: without a Direction the shapes wind counterclockwise.
    func testShapesWindCounterclockwiseByDefault() {
        let rect = Path(), oval = Path(), round = Path(), corners = Path(), circular = Path()
        let r = CGRect(x: 10, y: 10, width: 40, height: 20)
        rect.addRect(r); oval.addOval(r)
        round.addRoundRect(RoundRect(left: 10, top: 10, right: 50, bottom: 30, radiusX: 5, radiusY: 5))
        corners.addRoundRect(r, cornerRadius: 5)
        circular.addOutline(.rounded(r, topLeft: 1, topRight: 2, bottomRight: 3, bottomLeft: 4))
        for path in [rect, oval, round, corners, circular] { XCTAssertEqual(path.computeDirection(), .counterClockwise) }
    }

    func testAShapeInsideAClockwiseOneIsAHole() {
        let p = Path()
        p.addRect(CGRect(x: 0, y: 0, width: 100, height: 100), .clockwise)
        p.addOval(CGRect(x: 25, y: 25, width: 50, height: 50))
        XCTAssertFalse(p.contains(CGPoint(x: 50, y: 50)))
        XCTAssertTrue(p.contains(CGPoint(x: 5, y: 5)))
    }
}
extension GoogleDrawingDefaultsTests {
    // Brush.kt: places are in points, and an unspecified centre is the middle.
    func testGradientPlacesAreComposes() {
        let colors = [Color.Red, Color.Blue]
        XCTAssertEqual(Brush.linearGradient(colors, end: Offset(x: 100, y: 0)).intrinsicSize.width, 100)
        XCTAssertEqual(Brush.linearGradient(colors), Brush.linearGradient(colors, start: .Zero, end: .Infinite))
        XCTAssertEqual(Brush.radialGradient(colors, center: .Unspecified, radius: .infinity), Brush.radialGradient(colors))
        XCTAssertEqual(Brush.sweepGradient(colors, center: .Unspecified), Brush.sweepGradient(colors))
    }
}
extension GoogleDrawingDefaultsTests {
    // DrawScope.kt: a line's width is Stroke.HairlineWidth unless said.
    func testLinesAreHairlinesByDefault() {
        XCTAssertEqual(DrawScope.DefaultLineWidth, StrokeStyle.hairlineWidth)
        XCTAssertEqual(Paint().strokeWidth, 0)
    }
}
#if os(Android)
extension GoogleDrawingDefaultsTests {
    // AndroidPaint.isAntiAlias: without it a pixel is drawn or it isn't; what comes after is smoothed again.
    func testAPaintWithoutAntiAliasDrawsHardEdges() throws {
        XCTAssertEqual(try halfDrawnPixels(smooth: [false]), 0)
        XCTAssertGreaterThan(try halfDrawnPixels(smooth: [true]), 0)
        XCTAssertGreaterThan(try halfDrawnPixels(smooth: [false, true]), 0)
    }
    // Stroke.HairlineWidth: a level line has no height, and is drawn all the same, with a brush that is painted in a layer too.
    func testALevelHairlineIsDrawnWithEveryBrush() throws {
        let red = Brush.solid(.Red), both = Brush.composite(red, .linearGradient([.Blue, .Green]), .srcOver)
        for (name, brush) in [("one color", nil), ("a brush", red), ("two brushes in one", both)] as [(String, Brush?)] {
            let bitmap = try XCTUnwrap(ImageBitmap(width: 40, height: 20, config: .argb8888))
            bitmap.density = 1
            let paint = Paint()
            paint.shader = brush
            Canvas(bitmap).drawLine(CGPoint(x: 5, y: 10.5), CGPoint(x: 35, y: 10.5), paint)
            var pixels = [UInt32](repeating: 0, count: 40 * 20)
            bitmap.readPixels(&pixels)
            XCTAssertGreaterThan(pixels.filter { $0 >> 24 != 0 }.count, 25, name)
        }
    }
    private func halfDrawnPixels(smooth: [Bool]) throws -> Int {
        let bitmap = try XCTUnwrap(ImageBitmap(width: 60, height: 60 * smooth.count, config: .argb8888))
        bitmap.density = 1
        let canvas = Canvas(bitmap)
        for (k, s) in smooth.enumerated() {
            let paint = Paint(), y = CGFloat(60 * k)
            paint.isAntiAlias = s
            canvas.drawCircle(CGPoint(x: 15.3, y: y + 15.3), 12, paint)
            canvas.drawLine(CGPoint(x: 5, y: y + 35), CGPoint(x: 55, y: y + 52), paint)
            paint.style = .stroke; paint.strokeWidth = 3
            let path = Path(); path.moveTo(32, y + 3); path.lineTo(57, y + 14); path.lineTo(35, y + 27)
            canvas.drawPath(path, paint)
        }
        var pixels = [UInt32](repeating: 0, count: bitmap.width * bitmap.height)
        bitmap.readPixels(&pixels)
        XCTAssertTrue(pixels.contains { $0 >> 24 == 255 }, "nothing was drawn")
        return pixels.filter { (1..<255).contains($0 >> 24) }.count
    }
}
#endif
extension GoogleDrawingDefaultsTests {
    // Shadow.kt: None is the default Shadow, opaque black, and is not drawn.
    func testNoShadowIsTheDefaultShadow() {
        XCTAssertEqual(SwiftMultiplatform.Shadow.None, SwiftMultiplatform.Shadow())
        XCTAssertEqual(SwiftMultiplatform.Shadow.None.color.alpha, 1)
    }
}
extension GoogleDrawingDefaultsTests {
    // Canvas.enableZ / disableZ: between them a layer with more elevation is drawn over a later one.
#if canImport(UIKit)
    func testEnableZOrdersLayersByElevation() throws {
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                let high = rememberGraphicsLayer(), low = rememberGraphicsLayer()
                Box(Modifier.empty.fillMaxSize().testTag("all").drawBehind { s in
                    high.record(s, size: CGSize(width: 100, height: 100)) { $0.drawRect(Color.Red) }
                    low.record(s, size: CGSize(width: 100, height: 100)) { $0.drawRect(Color.Blue) }
                    high.shadowElevation = 4
                    s.drawContext.canvas.enableZ()
                    s.drawLayer(high); s.drawLayer(low)
                    s.drawContext.canvas.disableZ()
                }) {}
            }
            let image = try XCTUnwrap(t.onNodeWithTag("all").captureToImage().cgImage)
            var pixel = [UInt8](repeating: 0, count: 4)
            let c = try XCTUnwrap(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            c.draw(image, in: CGRect(x: -image.width / 2, y: -image.height / 2, width: image.width, height: image.height))
            XCTAssertGreaterThan(pixel[0], 200, "the raised red layer is on top")
            XCTAssertLessThan(pixel[2], 60)
        }
    }
#endif
}
extension GoogleDrawingDefaultsTests {
    // SkPath::addRRect: along the left side first, upwards when clockwise, downwards when not. A dash or trim begins there.
    func testARoundRectStartsOnItsLeftSide() {
        func check(_ path: Path, _ start: CGPoint, _ next: CGPoint, _ line: UInt = #line) {
            let m = PathMeasure()
            m.setPath(path, forceClosed: false)
            let a = m.getPosition(0), b = m.getPosition(5)
            XCTAssertEqual(a.x, start.x, accuracy: 0.01, line: line); XCTAssertEqual(a.y, start.y, accuracy: 0.01, line: line)
            XCTAssertEqual(b.x, next.x, accuracy: 0.01, line: line); XCTAssertEqual(b.y, next.y, accuracy: 0.01, line: line)
        }
        for ry in [CGFloat(6), 4] {        // round corners and oval ones
            let r = RoundRect(left: 10, top: 10, right: 60, bottom: 40, radiusX: 6, radiusY: ry)
            let there = Path(), back = Path()
            there.addRoundRect(r, .clockwise); back.addRoundRect(r)
            check(there, CGPoint(x: 10, y: 40 - ry), CGPoint(x: 10, y: 35 - ry))
            check(back, CGPoint(x: 10, y: 10 + ry), CGPoint(x: 10, y: 15 + ry))
        }
    }

    // Skia: radii that don't fit on a side shrink together.
    func testRadiiThatDoNotFitShrinkTogether() {
        let p = Path()
        p.addRoundRect(CGRect(x: 0, y: 0, width: 100, height: 40), topLeft: 40, topRight: 0, bottomRight: 0, bottomLeft: 40)
        XCTAssertTrue(p.contains(CGPoint(x: 99, y: 1)))
        let q = Path()
        q.addRoundRect(CGRect(x: 0, y: 0, width: 100, height: 40), topLeft: 60, topRight: 0, bottomRight: 0, bottomLeft: 20)      // 80 on 40: halved
        XCTAssertFalse(q.contains(CGPoint(x: 5, y: 5)))
        XCTAssertTrue(q.contains(CGPoint(x: 30.5, y: 0.5)))
        XCTAssertTrue(q.contains(CGPoint(x: 4, y: 36.5)))
    }
}
// A rounded rectangle of half size `h` blurred by brute force: rows of y, each exact in x.
private func blurredRoundRect(_ p: CGPoint, _ h: CGSize, _ r: Double, _ s: Double) -> Double {
    let px = Double(p.x), py = Double(p.y), hx = Double(h.width), hy = Double(h.height)
    let a = max(-hy, py - 6 * s), b = min(hy, py + 6 * s)
    if b <= a { return 0 }
    let n = 2000, step = (b - a) / Double(n), root = s * 2.0.squareRoot()
    var v = 0.0
    for i in 0..<n {
        let y = a + (Double(i) + 0.5) * step, d = max(abs(y) - (hy - r), 0)
        let w = hx - r + max(0, r * r - d * d).squareRoot()
        v += 0.5 * (erf((w - px) / root) - erf((-w - px) / root)) * exp(-(y - py) * (y - py) / (2 * s * s)) / (s * (2 * Double.pi).squareRoot()) * step
    }
    return v
}

extension GoogleDrawingDefaultsTests {
    // Modifier.dropShadow: the fragment shader's blur against the reference, within 2 of 255.
#if canImport(UIKit)
    func testTheShadowShaderBlursAsAGaussian() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let library = try device.makeLibrary(source: Shaders.source + """

        kernel void probe(const device float4* at [[buffer(0)]], const device float4* shape [[buffer(1)]], device float* out [[buffer(2)]],
                          uint i [[thread_position_in_grid]]) {
            out[i] = shRoundRect(at[i].xy, shape[i].xy, shape[i].z, shape[i].w);
        }
        """, options: Shaders.options)
        let pipe = try device.makeComputePipelineState(function: try XCTUnwrap(library.makeFunction(name: "probe")))
        var points: [SIMD4<Float>] = [], shapes: [SIMD4<Float>] = [], wanted: [Double] = []
        for (hx, hy) in [(50.0, 30.0), (20, 20), (100, 8)] {
            for r in [0.0, 4, 12, 30] where r <= min(hx, hy) {
                for s in [0.5, 2.3, 17.8] {
                    for f in [(0.0, 0.0), (0.85, 0.85), (1.0, 0.0), (0.0, 1.0), (1.0, 1.0), (1.1, 0.5), (1.6, 1.6)] {
                        let p = CGPoint(x: f.0 * hx + 0.13, y: f.1 * hy - 0.21)
                        points.append(SIMD4(Float(p.x), Float(p.y), 0, 0)); shapes.append(SIMD4(Float(hx), Float(hy), Float(r), Float(s)))
                        wanted.append(blurredRoundRect(p, CGSize(width: hx, height: hy), r, s))
                    }
                }
            }
        }
        let a = try XCTUnwrap(device.makeBuffer(bytes: points, length: points.count * 16)), b = try XCTUnwrap(device.makeBuffer(bytes: shapes, length: shapes.count * 16))
        let out = try XCTUnwrap(device.makeBuffer(length: points.count * 4))
        let commands = try XCTUnwrap(device.makeCommandQueue()?.makeCommandBuffer()), encoder = try XCTUnwrap(commands.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipe)
        encoder.setBuffer(a, offset: 0, index: 0); encoder.setBuffer(b, offset: 0, index: 1); encoder.setBuffer(out, offset: 0, index: 2)
        let one = MTLSize(width: 1, height: 1, depth: 1)
        encoder.dispatchThreadgroups(MTLSize(width: points.count, height: 1, depth: 1), threadsPerThreadgroup: one)
        encoder.endEncoding(); commands.commit(); commands.waitUntilCompleted()
        let got = out.contents().bindMemory(to: Float.self, capacity: points.count)
        for i in 0..<points.count { XCTAssertEqual(Double(got[i]), wanted[i], accuracy: 2.0 / 255, "\(points[i]) in \(shapes[i])") }
    }

    // The same on the screen: a drop shadow of a square, black on white, beside what Compose's blur of it gives.
    func testADropShadowIsBlurredAsCompose() throws {
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                Box(Modifier.empty.fillMaxSize().background(.white).testTag("all")) {
                    Box(Modifier.empty.offset(x: 30, y: 30).size(40, 40).dropShadow(.rectangle, GraphicsShadow(radius: 8))) {}
                }
            }
            let image = try XCTUnwrap(t.onNodeWithTag("all").captureToImage().cgImage), w = image.width, h = image.height
            var data = [UInt8](repeating: 0, count: w * h * 4)
            let c = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            let scale = Double(w) / 100, sigma = 8 * scale * 0.57735 + 0.5
            for x in [50.0, 32, 29, 26, 23] {
                let px = (x * scale).rounded(.down), py = (50 * scale).rounded(.down)
                let cover = blurredRoundRect(CGPoint(x: px + 0.5 - 50 * scale, y: py + 0.5 - 50 * scale),
                                             CGSize(width: 20 * scale, height: 20 * scale), 0, sigma)
                XCTAssertEqual(Double(data[(Int(py) * w + Int(px)) * 4]), 255 * (1 - cover), accuracy: 3, "at \(x)")
            }
            // Compose's picture of the shadow ends the radius beyond the shape.
            XCTAssertEqual(data[(Int(50 * scale) * w + Int(20 * scale)) * 4], 255)
        }
    }
#endif
}
extension GoogleDrawingDefaultsTests {
    // ProgressiveBlur: a gradient as the mask keeps all its stops.
#if canImport(UIKit)
    func testAProgressiveBlursMaskKeepsEveryStop() throws {
        let colors = (0..<20).map { Color(0, 0, 0, Float($0 % 2)) }
        let spec = BlurRadiusSpec.shader(maxRadius: 10) { _, _ in Brush.verticalGradient(colors) }
        let effect = spec.createRenderEffect(size: CGSize(width: 100, height: 100), density: Density(density: 1))
        guard case let .progressiveBlur(p) = effect, let mask = p.mask else { return XCTFail("\(effect)") }
        let u = FrameBuilder.progressiveUniforms(p, mask, origin: .zero, size: SIMD2(100, 100), dir: SIMD2(1, 0), pxPerPt: 1, mask: false)
        XCTAssertEqual(u[14].bitPattern, 20)
        XCTAssertEqual(u.count, 16 + 2 * 20)
        XCTAssertEqual(u[16 + 2 * 19], 1)
        XCTAssertEqual(u[16 + 2 * 19 + 1], 1)
    }
#endif
}
extension GoogleDrawingDefaultsTests {
    // drawVertices with a RuntimeShader blends with the paint's advanced modes.
#if canImport(UIKit)
    func testVerticesWithARuntimeShaderMultiply() throws {
        let shader = RuntimeShader("struct Uniforms { float a; }; float4 effect(float2 p, Content c, constant Uniforms& u) { return float4(0.5, 1.0, 1.0, 1.0); }")
        let white = Color(1, 1, 1)
        let vertices = Vertices(vertexMode: .Triangles, positions: [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 0, y: 100)],
                                textureCoordinates: [.zero, .zero, .zero], colors: [white, white, white], indices: [0, 1, 2])
        let paint = Paint(); paint.shader = ShaderBrush(shader); paint.blendMode = .multiply
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                Box(Modifier.empty.fillMaxSize().background(Color(0.5, 0.5, 0.5)).testTag("all").drawWithContent { s in
                    s.drawContent()
                    s.drawIntoCanvas { $0.drawVertices(vertices, .dst, paint) }
                }) {}
            }
            let image = try XCTUnwrap(t.onNodeWithTag("all").captureToImage().cgImage), w = image.width, h = image.height
            var data = [UInt8](repeating: 0, count: w * h * 4)
            let c = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            let at = (h / 4 * w + w / 4) * 4
            XCTAssertEqual(Double(data[at]), 64, accuracy: 3)
            XCTAssertEqual(Double(data[at + 1]), 128, accuracy: 3)
        }
    }
#endif
}
extension GoogleDrawingDefaultsTests {
    // TextMotion.Animated: letters stand exactly where they fall, in large text as in small.
#if canImport(UIKit)
    func testAnimatedTextIsNotOnWholePixels() throws {
        var results: [TextMotion: TextLayoutResult] = [:]
        try runComposeUiTest(size: CGSize(width: 400, height: 200)) { t in
            try t.setContent {
                Column {
                    for motion in [TextMotion.Static, .Animated] {
                        BasicText("Animated motion", style: TextStyle(fontSize: 40.sp, textMotion: motion), onTextLayout: { results[motion] = $0 })
                    }
                }
            }
        }
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice()), atlas = GlyphAtlas(device: device)
        func offPixel(_ motion: TextMotion) throws -> Int {
            let r = try XCTUnwrap(results[motion]).render(try XCTUnwrap(atlas), scale: 3)
            return r.glyphs.filter { abs(($0.x - $0.entry.bearingX) * 3 - (($0.x - $0.entry.bearingX) * 3).rounded()) > 0.01 }.count
        }
        XCTAssertEqual(try offPixel(.Static), 0)
        XCTAssertGreaterThan(try offPixel(.Animated), 0)
    }
#endif
}
