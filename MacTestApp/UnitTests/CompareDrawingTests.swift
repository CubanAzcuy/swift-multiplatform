import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Drawing beside Compose 1.13.1: layer paint and outsets, progressive blur, shadow painters, vertices, mesh gradients.
@MainActor
final class CompareDrawingTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize().background(.white).testTag("all")) { content() } }
            try check(t)
        }
    }
#if canImport(UIKit)
    /// Red, green and blue of the node's picture, in points.
    private func pixels(_ t: ComposeUiTest, _ tag: String = "all") throws -> (CGFloat, CGFloat) -> [Int] {
        let image = try XCTUnwrap(t.onNodeWithTag(tag).captureToImage().cgImage), w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let c = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = CGFloat(w) / 200
        return { x, y in let i = (Int(y * scale) * w + Int(x * scale)) * 4; return (0..<3).map { Int(data[i + $0]) } }
    }
#endif
    private func close(_ a: [Int], _ b: [Int], _ by: Int = 6, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(zip(a, b).allSatisfy { abs($0 - $1) <= by }, "\(a) is not \(b) \(message)", file: file, line: line)
    }
    private let red = Color(1, 0, 0), green = Color(0, 1, 0), blue = Color(0, 0, 1), black = Color(0, 0, 0)

#if canImport(UIKit)
    func testAStateReadInDrawRedrawsWithoutRecomposing() throws {
        let on = mutableStateOf(false)
        var composed = 0
        try run({ composed += 1; Box(Modifier.empty.size(100, 100).drawBehind { $0.drawRect(on.value ? Color(1, 0, 0) : Color(0, 0, 1)) }) {} }) { t in
            close(try pixels(t)(50, 50), [0, 0, 255])
            let before = composed
            on.value = true
            try t.waitForIdle()
            close(try pixels(t)(50, 50), [255, 0, 0])
            XCTAssertEqual(composed, before)
        }
    }

    func testARecomposedDrawLambdaDrawsItsNewValue() throws {
        let color = mutableStateOf(Color(0, 0, 1))
        try run({ let c = color.value; Box(Modifier.empty.size(100, 100).drawBehind { $0.drawRect(c) }) {} }) { t in
            color.value = Color(1, 0, 0)
            try t.waitForIdle()
            close(try pixels(t)(50, 50), [255, 0, 0])
        }
    }

    func testStartCornersAreOnTheRightRightToLeft() throws {
        try run({
            CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                Box(Modifier.empty.size(100, 100).background(Color(1, 0, 0), in: RoundedCornerShape(topStart: 40))) {}
            }
        }) { t in
            // The box itself stays at the left: the parent that places it reads left to right.
            let p = try pixels(t)
            close(p(97, 3), [255, 255, 255], 6, "rounded: the top start corner")
            close(p(3, 3), [255, 0, 0], 6, "square: the top end corner")
        }
    }
#endif

    // GraphicsLayerTest: the layer's paint.
#if canImport(UIKit)
    func testALayersBlendModeAndColourFilter() throws {
        try run({
            Box(Modifier.size(200, 100).background(self.red)) {
                Box(Modifier.offset(x: 20, y: 20).size(40, 40).graphicsLayer(blendMode: .multiply).background(self.blue)) {}
                Box(Modifier.offset(x: 100, y: 20).size(40, 40).graphicsLayer(colorFilter: .tint(self.green)).background(self.blue)) {}
            }
        }) { t in
            let p = try pixels(t)
            close(p(40, 40), [0, 0, 0], 8, "blue times red")
            close(p(120, 40), [0, 255, 0])
            close(p(80, 40), [255, 0, 0])
        }
    }
#endif

    // GraphicsLayerTest: outsets make room round an offscreen layer.
#if canImport(UIKit)
    func testOutsetsOfAnOffscreenLayer() throws {
        func box(_ x: CGFloat, _ outsets: LayerOutsets) {
            Box(Modifier.offset(x: x, y: 50).size(40, 40).graphicsLayer(compositingStrategy: .offscreen, outsets: outsets)
                .drawBehind { $0.drawRect(Color(1, 0, 0), topLeft: CGPoint(x: -10, y: -10), size: CGSize(width: 60, height: 60)) }) {}
        }
        try run({ box(30, .zero); box(120, LayerOutsets(10)) }) { t in
            let p = try pixels(t)
            close(p(25, 70), [255, 255, 255], 6, "cut at the bounds")
            close(p(115, 70), [255, 0, 0]); close(p(165, 45), [255, 0, 0]); close(p(140, 70), [255, 0, 0])
        }
    }
#endif

    func testALayerScaledToNothing() throws {
        var bounds: CGRect?
        try run({
            Box(Modifier.offset(x: 50, y: 50).size(40, 40).graphicsLayer(scaleX: 0)) {
                Box(Modifier.size(20, 20).onGloballyPositioned { bounds = $0.boundsInRoot(clipBounds: true) }) {}
            }
        }) { _ in
            let b = try XCTUnwrap(bounds)
            XCTAssertTrue([b.minX, b.minY, b.width, b.height].allSatisfy { $0.isFinite }, "\(b)")
            XCTAssertEqual(b.width, 0, accuracy: 0.001)
        }
    }

    // ProgressiveBlurTest: sharp where the radius is 0, blurred where it is large.
#if canImport(UIKit)
    func testProgressiveBlur() throws {
        try run({
            Box(Modifier.size(200, 200).blur(.verticalGradient(startRadius: 0, endRadius: 24)).drawBehind { s in
                for i in 0..<20 { s.drawRect(Color(0, 0, 0), topLeft: CGPoint(x: CGFloat(i) * 10, y: 0), size: CGSize(width: 5, height: 200)) }
            }) {}
        }) { t in
            let p = try pixels(t)
            XCTAssertLessThan(p(102, 2)[0], 60, "sharp at the top"); XCTAssertGreaterThan(p(107, 2)[0], 200)
            let dark = p(102, 180)[0], light = p(107, 180)[0]
            XCTAssertLessThan(abs(dark - light), 40, "stripes run together at the bottom: \(dark) \(light)")
        }
    }
#endif

    // DropShadowPainterTest.
#if canImport(UIKit)
    func testDropShadowPainterHasASoftEdge() throws {
        try run({
            Box(Modifier.offset(x: 50, y: 50).size(80, 80).drawBehind { s in
                DropShadowPainter(.rectangle, GraphicsShadow(radius: 12, color: Color(0, 0, 0))).draw(s, size: s.size)
            }) {}
        }) { t in
            let p = try pixels(t)
            XCTAssertLessThan(p(90, 90)[0], 30, "full in the middle")
            let edge = p(50, 90)[0], out = p(44, 90)[0]
            XCTAssertTrue(edge > 70 && edge < 190, "half at the edge: \(edge)")
            XCTAssertTrue(out > edge && out < 250, "and on outward: \(out)")
            close(p(20, 90), [255, 255, 255])
        }
    }

    func testInnerShadowPainterFadesInwards() throws {
        try run({
            Box(Modifier.offset(x: 50, y: 50).size(80, 80).drawBehind { s in
                InnerShadowPainter(.rectangle, GraphicsShadow(radius: 12, color: Color(0, 0, 0))).draw(s, size: s.size)
            }) {}
        }) { t in
            let p = try pixels(t)
            close(p(90, 90), [255, 255, 255])
            XCTAssertLessThan(p(51, 90)[0], p(58, 90)[0]); XCTAssertLessThan(p(51, 90)[0], 200)
            close(p(45, 90), [255, 255, 255], 2, "never outside")
        }
    }
#endif

    // CanvasTest: drawVertices.
#if canImport(UIKit)
    func testVertices() throws {
        let vertices = Vertices(vertexMode: .Triangles,
                                positions: [CGPoint(x: 20, y: 20), CGPoint(x: 180, y: 20), CGPoint(x: 20, y: 180)],
                                textureCoordinates: [.zero, .zero, .zero], colors: [red, red, red], indices: [0, 1, 2])
        try run({
            Box(Modifier.size(200, 200).drawBehind { s in s.drawIntoCanvas { $0.drawVertices(vertices, .dst, Paint()) } }) {}
        }) { t in
            let p = try pixels(t)
            close(p(40, 40), [255, 0, 0]); close(p(150, 150), [255, 255, 255])
        }
    }
#endif

    // MeshGradientTest: the corners keep their colours, the middle is between them.
#if canImport(UIKit)
    func testMeshGradient() throws {
        let painter = MeshGradientPainter(rows: 1, columns: 1) { m in
            m.setVertex(row: 0, column: 0, position: CGPoint(x: 0, y: 0), color: Color(1, 0, 0))
            m.setVertex(row: 0, column: 1, position: CGPoint(x: 1, y: 0), color: Color(1, 0, 0))
            m.setVertex(row: 1, column: 0, position: CGPoint(x: 0, y: 1), color: Color(0, 0, 1))
            m.setVertex(row: 1, column: 1, position: CGPoint(x: 1, y: 1), color: Color(0, 0, 1))
        }
        try run({ Box(Modifier.size(200, 200).drawBehind { s in painter.draw(s, size: s.size) }) {} }) { t in
            let p = try pixels(t)
            close(p(100, 1), [255, 0, 0], 18); close(p(100, 198), [0, 0, 255], 18)
            let mixed = lerp(Color(1, 0, 0), Color(0, 0, 1), 0.5)
            close(p(100, 100), [Int(mixed.r * 255), Int(mixed.g * 255), Int(mixed.b * 255)], 8, "mixed in Oklab")
            close(p(3, 100), p(196, 100), 3)
        }
    }
#endif

    // ShaderTest, BrushTest.
#if canImport(UIKit)
    func testShadersAndTheLerpOfBrushes() throws {
        let shader = LinearGradientShader(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 200, y: 0), colors: [red, blue])
        try run({ Box(Modifier.size(200, 200).drawBehind { s in
            s.drawRect(ShaderBrush(shader), topLeft: .zero, size: CGSize(width: 100, height: 200))
        }) {} }) { t in
            let p = try pixels(t)
            XCTAssertGreaterThan(p(2, 100)[0], 230)
            XCTAssertGreaterThan(p(96, 100)[0], 60, "the gradient belongs to the drawing, not to the rectangle filled")
        }
        let a = Brush.verticalGradient([red, red]), b = Brush.verticalGradient([blue, blue])
        XCTAssertEqual(Interpolation.lerp(a, b, 0.5) as? Brush, Brush.verticalGradient([lerp(red, blue, 0.5), lerp(red, blue, 0.5)]))
        XCTAssertEqual(Interpolation.lerp(SolidColor(red), SolidColor(blue), 0.5) as? Brush, SolidColor(lerp(red, blue, 0.5)))
    }
#endif

    // CanvasTest: saveLayer with the paint's blend mode.
#if canImport(UIKit)
    func testSaveLayerBlends() throws {
        try run({ Box(Modifier.size(200, 200).drawBehind { s in
            s.drawRect(Color(1, 0, 0))
            s.drawIntoCanvas { c in
                let layer = Paint(); layer.blendMode = .multiply
                c.saveLayer(nil, layer)
                let p = Paint(); p.color = Color(0, 0, 1)
                c.drawRect(CGRect(x: 50, y: 50, width: 100, height: 100), p)
                c.restore()
            }
        }) {} }) { t in
            let p = try pixels(t)
            close(p(100, 100), [0, 0, 0], 8); close(p(20, 20), [255, 0, 0])
        }
    }
#endif

    func testDirectionsOfAPath() {
        let r = CGRect(x: 10, y: 10, width: 40, height: 20)
        for d in [Path.Direction.clockwise, .counterClockwise] {
            let rect = Path(), oval = Path(), round = Path()
            rect.addRect(r, d); oval.addOval(r, d)
            round.addRoundRect(RoundRect(left: 10, top: 10, right: 50, bottom: 30, radiusX: 5, radiusY: 5), d)
            for path in [rect, oval, round] {
                XCTAssertEqual(path.computeDirection(), d)
                XCTAssertEqual(path.getBounds().width, 40, accuracy: 0.1); XCTAssertEqual(path.getBounds().minX, 10, accuracy: 0.1)
            }
        }
    }

    // Painter: an alpha the painter doesn't apply itself fades its drawing as one picture.
#if canImport(UIKit)
    func testAPaintersAlphaFadesItAsOnePicture() throws {
        final class Two: Painter {
            override func onDraw(_ s: DrawScope) {
                s.drawRect(Color(0, 0, 0), size: CGSize(width: 60, height: 60))
                s.drawRect(Color(0, 0, 0), topLeft: CGPoint(x: 30, y: 30), size: CGSize(width: 60, height: 60))
            }
        }
        try run({ Box(Modifier.size(200, 200).drawBehind { s in s.draw(Two(), size: s.size, alpha: 0.5) }) {} }) { t in
            let p = try pixels(t)
            close(p(45, 45), p(10, 10), 4, "where they overlap is no darker")
            XCTAssertTrue(p(45, 45)[0] > 100 && p(45, 45)[0] < 160, "half: \(p(45, 45))")
        }
    }
#endif

    // PainterModifier: the painter's own size is scaled also where it doesn't size the node.
#if canImport(UIKit)
    func testPaintWithoutSizeToIntrinsics() throws {
        final class Small: Painter {
            override var intrinsicSize: CGSize { CGSize(width: 20, height: 20) }
            override func onDraw(_ s: DrawScope) { s.drawRect(Color(0, 0, 0)) }
        }
        try run({ Box(Modifier.size(100, 100).paint(Small(), sizeToIntrinsics: false)) {} }) { t in
            let p = try pixels(t)
            close(p(50, 50), [0, 0, 0]); close(p(10, 10), [255, 255, 255])
        }
    }
#endif

    // PathTest, PathMeasureTest, PathIteratorTest.
    func testPathsAsCompose() {
        let oval = Path(); oval.addOval(CGRect(x: 0, y: 0, width: 40, height: 20))
        XCTAssertTrue(oval.isConvex)
        let bent = Path(); bent.moveTo(0, 0); bent.lineTo(10, 0); bent.lineTo(2, 2); bent.lineTo(0, 10); bent.close()
        XCTAssertFalse(bent.isConvex)
        for d in [Path.Direction.clockwise, .counterClockwise] {
            let p = Path()
            p.addRoundRect(RoundRect(left: 0, top: 0, right: 100, bottom: 40, radiusX: 30, radiusY: 10), d)
            XCTAssertEqual(p.computeDirection(), d)
            XCTAssertEqual(p.getBounds().width, 100, accuracy: 0.1); XCTAssertEqual(p.getBounds().height, 40, accuracy: 0.1)
            XCTAssertFalse(p.contains(CGPoint(x: 2, y: 2)), "an oval corner"); XCTAssertTrue(p.contains(CGPoint(x: 30, y: 2)))
            XCTAssertTrue(p.contains(CGPoint(x: 2, y: 20)), "10 high, so the side is straight from 10 to 30")
        }
        // A piece of a curve is a curve again.
        let curve = Path(); curve.moveTo(0, 0); curve.cubicTo(0, 50, 100, 50, 100, 0)
        let measure = PathMeasure(); measure.setPath(curve, forceClosed: false)
        let piece = Path()
        XCTAssertTrue(measure.getSegment(10, 60, piece))
        var kinds: [PathSegment.Kind] = [], points = [Float](repeating: 0, count: 8), it = piece.iterator()
        while it.hasNext() { kinds.append(it.next(&points)) }
        XCTAssertEqual(kinds, [.move, .cubic])
        XCTAssertEqual(PathSegment(type: .line, points: [0, 0, 1, 1]).type, .line)
    }

    #if canImport(UIKit)   // elsewhere the platform's paint does it
    // PathEffect: a morphed stamp is bent with the path, a rotated one stays straight.
    func testAMorphedStampBends() {
        let circle = Path(); circle.addOval(CGRect(x: -20, y: -20, width: 40, height: 40))
        let bar = Path(); bar.addRect(CGRect(x: 0, y: -1, width: 30, height: 2))
        func stamped(_ style: StampedPathEffectStyle) -> CGRect {
            PathEffect.stampedPathEffect(shape: bar, advance: 1000, phase: 0, style: style).apply(circle.cgPath).boundingBoxOfPath
        }
        XCTAssertEqual(stamped(.rotate).width + stamped(.rotate).height, 32, accuracy: 1)
        XCTAssertGreaterThan(min(stamped(.morph).width, stamped(.morph).height), 10, "round the circle")
    }
    #endif

    // ColorFilterTest: the tints that mix hue and brightness, on a plain colour.
    func testNonSeparableTints() {
        let gray = Color(0.5, 0.5, 0.5)
        let colored = ColorFilter.tint(red, blendMode: .color).apply(gray)      // red's hue, gray's brightness
        XCTAssertEqual(0.3 * colored.r + 0.59 * colored.g + 0.11 * colored.b, 0.5, accuracy: 0.01)
        XCTAssertGreaterThan(colored.r, colored.g); XCTAssertEqual(colored.g, colored.b, accuracy: 0.001)
        let dark = ColorFilter.tint(gray, blendMode: .luminosity).apply(red)
        XCTAssertEqual(0.3 * dark.r + 0.59 * dark.g + 0.11 * dark.b, 0.5, accuracy: 0.01)
        let none = ColorFilter.tint(gray, blendMode: .saturation).apply(red)
        XCTAssertEqual(none.r, none.g, accuracy: 0.001, "gray has no saturation")
    }

    // An app's own Shape, and CornerBasedShape's copy and lerp.
    private struct Inset: CustomShape {
        var by: CGFloat
        func createOutline(size: CGSize, layoutDirection: LayoutDirection, density: Density) -> Outline {
            .Rounded(RoundRect(left: by, top: by, right: size.width - by, bottom: size.height - by, radiusX: 4, radiusY: 4))
        }
    }
#if canImport(UIKit)
    func testAnAppsOwnShape() throws {
        XCTAssertEqual(Inset(by: 2).shape, Shape(Inset(by: 2)))
        XCTAssertNotEqual(Inset(by: 2).shape, Inset(by: 3).shape)
        try run({
            Box(Modifier.offset(x: 50, y: 50).size(80, 80).background(self.red, in: Inset(by: 20).shape)) {}
        }) { t in
            let p = try pixels(t)
            close(p(90, 90), [255, 0, 0]); close(p(60, 90), [255, 255, 255], 6, "outside the shape's own rectangle")
        }
        try run({
            Box(Modifier.offset(x: 50, y: 50).size(80, 80).clip(Inset(by: 20).shape).background(self.red)) {}
        }) { t in
            let p = try pixels(t)
            close(p(90, 90), [255, 0, 0]); close(p(60, 90), [255, 255, 255], 6, "clipped by it")
        }
    }
#endif

    func testCopyAndLerpOfCornerShapes() throws {
        let size = CGSize(width: 100, height: 40)
        let squared = CutCornerShape(10).copy(topEnd: .Zero, bottomEnd: .Zero)
        XCTAssertEqual(squared, CutCornerShape(topStart: CornerSize(size: 10), topEnd: .Zero, bottomEnd: .Zero, bottomStart: CornerSize(size: 10)))
        let between = try XCTUnwrap(Interpolation.lerp(RoundedCornerShape(4), RoundedCornerShape(percent: 50), 0.5) as? Shape)
        guard case let .rounded(_, tl, _, _, _, _) = between.createOutline(size: size) else { return XCTFail("rounded") }
        XCTAssertEqual(tl, 12, accuracy: 0.01)
        let out = try XCTUnwrap(Interpolation.lerp(Shape.rectangle, RoundedCornerShape(8), 0.5) as? Shape)
        guard case let .rounded(_, half, _, _, _, _) = out.createOutline(size: size) else { return XCTFail("rounded") }
        XCTAssertEqual(half, 4, accuracy: 0.01)
    }

#if canImport(UIKit)
    func testDrawContextPairsItsSaves() throws {
        try run({ Box(Modifier.size(200, 200).drawBehind { s in
            s.drawContext.canvas.save()
            s.drawContext.transform.translate(left: 100, top: 0)
            s.drawRect(Color(1, 0, 0), size: CGSize(width: 50, height: 50))
            s.drawContext.canvas.restore()
            s.drawRect(Color(0, 0, 1), topLeft: CGPoint(x: 0, y: 100), size: CGSize(width: 50, height: 50))
        }) {} }) { t in
            let p = try pixels(t)
            close(p(125, 25), [255, 0, 0]); close(p(25, 25), [255, 255, 255]); close(p(25, 125), [0, 0, 255])
        }
    }
#endif

    func testReadPixelsIntoAPartOfABuffer() throws {
        let image = try XCTUnwrap(ImageBitmap(width: 4, height: 4, config: .argb8888, colorSpace: ColorSpaces.DisplayP3))
        XCTAssertEqual(image.colorSpace, ColorSpaces.DisplayP3)
        var buffer = [UInt32](repeating: 7, count: 20)
        image.readPixels(into: &buffer, startX: 1, startY: 1, width: 2, height: 2, bufferOffset: 3, stride: 5)
        XCTAssertEqual(buffer[3], 0); XCTAssertEqual(buffer[9], 0); XCTAssertEqual(buffer[5], 7); XCTAssertEqual(buffer.count, 20)
    }

    // ShaderTest, BrushTest: composite, transform, an app's own brush, and a picture as a brush.
    private struct Halves: CustomShaderBrush {
        func createShader(size: CGSize) -> Shader {
            LinearGradientShader(from: .zero, to: CGPoint(x: size.width, y: 0), colors: [Color(1, 0, 0), Color(1, 0, 0), Color(0, 0, 1), Color(0, 0, 1)],
                                 colorStops: [0, 0.5, 0.5, 1])
        }
    }
#if canImport(UIKit)
    func testAnAppsOwnBrushAndATransformedOne() throws {
        var turned = Brush(Halves())
        var m = Matrix(); m.scale(x: 0.5, y: 1); turned.transform = m
        try run({ Box(Modifier.size(200, 200).drawBehind { s in
            s.drawRect(Brush(Halves()), size: CGSize(width: 200, height: 100))
            s.drawRect(turned, topLeft: CGPoint(x: 0, y: 100), size: CGSize(width: 200, height: 100))
        }) {} }) { t in
            let p = try pixels(t)
            close(p(75, 50), [255, 0, 0]); close(p(125, 50), [0, 0, 255])
            close(p(25, 150), [255, 0, 0]); close(p(75, 150), [0, 0, 255], 8, "half as wide")
        }
    }
    func testACompositeBrush() throws {
        let brush = Brush.composite(SolidColor(Color(1, 0, 0)), SolidColor(Color(0, 0, 1)), .plus)
        try run({ Box(Modifier.size(200, 200).drawBehind { s in s.drawCircle(brush, radius: 50, center: CGPoint(x: 100, y: 100)) }) {} }) { t in
            let p = try pixels(t)
            close(p(100, 100), [255, 0, 255]); close(p(55, 55), [255, 255, 255], 6, "outside the circle")
        }
    }
#endif
#if canImport(UIKit)
    func testAPictureAsABrush() throws {
        var buffer = [UInt8](repeating: 0, count: 2 * 1 * 4)
        let context = try XCTUnwrap(CGContext(data: &buffer, width: 2, height: 1, bitsPerComponent: 8, bytesPerRow: 8,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)); context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)); context.fill(CGRect(x: 1, y: 0, width: 1, height: 1))
        let image = ImageBitmap(cgImage: try XCTUnwrap(context.makeImage()), density: 0.04)      // a pixel is 25 points
        try run({ Box(Modifier.size(200, 200).drawBehind { s in
            s.drawRect(ShaderBrush(ImageShader(image, .repeated, .repeated)), size: CGSize(width: 100, height: 100))
            s.drawImage(image, topLeft: CGPoint(x: 100, y: 100), alpha: 1)
        }) {} }) { t in
            let p = try pixels(t)
            close(p(10, 10), [255, 0, 0], 40); close(p(40, 10), [0, 0, 255], 40); close(p(60, 60), [255, 0, 0], 40, "again")
            close(p(150, 50), [255, 255, 255])
            close(p(112, 112), p(12, 12), 8, "drawImage of the same picture"); close(p(137, 112), p(37, 12), 8, "and its blue")
        }
    }
#endif

    /// Corners 60 wide and 20 high, on every side.
    private struct OvalCorners: CustomShape {
        func createOutline(size: CGSize, layoutDirection: LayoutDirection, density: Density) -> Outline {
            .Rounded(RoundRect(rect: CGRect(origin: .zero, size: size), cornerRadius: CornerRadius(60, 20)))
        }
    }
#if canImport(UIKit)
    func testOvalCornersStayInTheOutlineAndTheBorder() throws {
        let outline = OvalCorners().shape.createOutline(size: CGSize(width: 200, height: 100))
        XCTAssertEqual(outline.roundRect?.topLeftCornerRadius, CornerRadius(60, 20))
        guard case .rounded = outline else { return XCTFail("an oval corner keeps the outline rounded") }
        XCTAssertEqual(outline.roundRect?.topLeftCornerRadius.y, 20)
        XCTAssertEqual(outline.bounds, CGRect(x: 0, y: 0, width: 200, height: 100))
        try run({ Box(Modifier.size(200, 100).border(10, self.red, shape: OvalCorners().shape)) {} }) { t in
            let p = try pixels(t)
            close(p(100, 5), [255, 0, 0]); close(p(5, 50), [255, 0, 0]); close(p(100, 50), [255, 255, 255])
            close(p(3, 3), [255, 255, 255], 6, "outside the oval corner")
            close(p(65, 15), [255, 255, 255], 6, "inside the ring")
        }
    }
    func testAShadowOfAPathIsSoft() throws {
        let diamond = GenericShape { path, size, _ in
            path.moveTo(size.width / 2, 0); path.lineTo(size.width, size.height / 2); path.lineTo(size.width / 2, size.height); path.lineTo(0, size.height / 2)
        }
        try run({
            Box(Modifier.padding(50).size(100, 100).appearance { scope in
                scope.shape = diamond
                scope.dropShadow = Shadows(GraphicsShadow(radius: 20, color: self.black))
            }) {}
        }) { t in
            let p = try pixels(t)
            XCTAssertLessThan(p(100, 100)[0], 30, "dark in the middle")
            let edge = p(125, 75)[0]
            XCTAssertTrue(edge > 40 && edge < 220, "half on the edge: \(edge)")
        }
    }
#endif
    func testAPillStarHasTwiceAsManyCornersAsPoints() {
        let star = RoundedPolygon.pillStar(width: 4, height: 2, numVerticesPerRadius: 8, innerRadiusRatio: 0.5)
        XCTAssertEqual(star.features.count, 32, "a corner and an edge for each of the 16")
        let shape = PolygonShape.pillStar(numPoints: 8).shape.createOutline(size: CGSize(width: 200, height: 100))
        XCTAssertLessThanOrEqual(shape.bounds.width, 200.5); XCTAssertGreaterThan(shape.bounds.width, 100)
    }
#if canImport(UIKit)
    func testACompositeBrushInAShadow() throws {
        let brush = Brush.composite(SolidColor(Color(1, 0, 0)), SolidColor(Color(0, 0, 1)), .plus)
        try run({
            Box(Modifier.padding(50).size(100, 100).appearance { scope in scope.dropShadow = Shadows(GraphicsShadow(radius: 4, brush: brush)) }) {}
        }) { t in
            let p = try pixels(t)
            close(p(100, 100), [255, 0, 255]); close(p(10, 10), [255, 255, 255])
        }
    }
#endif
#if canImport(UIKit)
    func testAScreenTintOfAPicture() throws {
        var buffer = [UInt8](repeating: 0, count: 4)
        let context = try XCTUnwrap(CGContext(data: &buffer, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)); context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        let image = ImageBitmap(cgImage: try XCTUnwrap(context.makeImage()), density: 0.01)      // a pixel is 100 points
        try run({ Box(Modifier.size(200, 200).drawBehind { s in s.drawImage(image, colorFilter: ColorFilter.tint(Color(0, 1, 0), blendMode: .screen)) }) {} }) { t in
            let p = try pixels(t)
            close(p(50, 50), [255, 255, 0]); close(p(150, 150), [255, 255, 255])
        }
    }
#endif
#if canImport(UIKit)
    func testSkewTakesShearFactors() throws {
        try run({ Box(Modifier.size(200, 200).drawBehind { s in
            s.drawIntoCanvas { c in
                c.skew(0.5, 0)
                s.drawRect(Color(1, 0, 0), size: CGSize(width: 40, height: 100))
            }
        }) {} }) { t in
            let p = try pixels(t)
            close(p(65, 80), [255, 0, 0]); close(p(20, 80), [255, 255, 255])
        }
    }
    func testAnAppsCacheDrawModifierNode() throws {
        try run({ Box(Modifier.size(100, 100).then(CachedRed())) {} }) { t in close(try pixels(t)(50, 50), [255, 0, 0]) }
    }
#endif
}
private struct CachedRed: ModifierNodeElement {
    func create() -> CacheDrawModifierNode {
        CacheDrawModifierNode { cache in cache.onDrawBehind { s in s.drawRect(Color(1, 0, 0)) } }
    }
    func update(_ node: CacheDrawModifierNode) {}
    static func == (a: CachedRed, b: CachedRed) -> Bool { true }
}

/// Color's colour spaces.
@MainActor
final class CompareDrawingColorTests: XCTestCase {
    func testAColourKeepsItsColourSpace() {
        let p3 = Color(red: 1, green: 0, blue: 0, colorSpace: ColorSpaces.DisplayP3)
        XCTAssertTrue(p3.colorSpace === ColorSpaces.DisplayP3)
        XCTAssertEqual(p3.red, 1, accuracy: 0.001); XCTAssertEqual(p3.green, 0, accuracy: 0.001)
        XCTAssertGreaterThan(p3.r, 1.05, "drawn outside sRGB")
        XCTAssertEqual(p3.copy(alpha: 0.5).red, 1, accuracy: 0.001)
        XCTAssertTrue(p3.copy(alpha: 0.5).colorSpace === ColorSpaces.DisplayP3)
        let srgb = p3.convert(ColorSpaces.Srgb)
        XCTAssertEqual(srgb.r, 1, accuracy: 0.001, "clipped to sRGB"); XCTAssertEqual(srgb.g, 0, accuracy: 0.001)
        XCTAssertTrue(srgb.colorSpace === ColorSpaces.Srgb)
        let there = Color(0.5, 0.25, 0.75).convert(ColorSpaces.DisplayP3)
        XCTAssertNotEqual(there, Color(0.5, 0.25, 0.75), "another space is another colour, as in Compose")
        XCTAssertEqual(there.convert(ColorSpaces.Srgb).r, 0.5, accuracy: 0.002)
        XCTAssertEqual(ColorSpaces.Srgb.connect(ColorSpaces.DisplayP3).transformToColor(Color(0.5, 0.25, 0.75)), there)
        XCTAssertTrue(lerp(Color(1, 1, 1), p3, 1).colorSpace === ColorSpaces.DisplayP3)
        XCTAssertTrue(Color(0.2, 0.2, 0.2).compositeOver(p3).colorSpace === ColorSpaces.DisplayP3)
        XCTAssertTrue(Color(0.1, 0.2, 0.3).colorSpace === ColorSpaces.Srgb)
        XCTAssertEqual(MemoryLayout<Color>.stride, 20)
    }
}

extension CompareDrawingTests {
    // DrawContext: size and density can be set, `transform.inset` changes the size; CanvasDrawScope is itself a DrawScope.
    func testDrawContextCanBeSet() throws {
        var sizes: [CGSize] = [], densities: [CGFloat] = []
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Canvas(Modifier.size(100, 80)) { s in
                    sizes = [s.size]
                    s.drawContext.transform.inset(10)
                    sizes.append(s.size)
                    s.drawContext.size = CGSize(width: 5, height: 6)
                    sizes.append(s.size)
                    s.drawContext.density = 7
                    densities = [s.density]
                    s.drawIntoCanvas { canvas in
                        let other = CanvasDrawScope()
                        other.draw(Density(density: 2), .rtl, canvas, CGSize(width: 20, height: 30)) { o in
                            XCTAssertTrue(o === other)
                            sizes.append(other.size); densities.append(other.density)
                        }
                    }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(sizes, [CGSize(width: 100, height: 80), CGSize(width: 80, height: 60), CGSize(width: 5, height: 6), CGSize(width: 20, height: 30)])
            XCTAssertEqual(densities, [7, 2])
        }
    }
}
