// SPDX-License-Identifier: Apache-2.0
// What the Skia player draws, read from its pixels: layers in order of their height, inner shadows, a blur that grows, text in more than one colour.
#if os(Linux) && canImport(SwiftMultiplatformSkia)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

final class SkiaDrawingTests: XCTestCase {
    private typealias CGFloat = Double

    @MainActor private func picture(_ size: Int = 200, _ content: @escaping () -> Void) -> [[(r: Int, g: Int, b: Int)]] {
        let host = SkiaHost(width: Double(size), height: Double(size), density: 1) { Box(Modifier.empty.fillMaxSize().background(.white)) { content() } }
        defer { host.close() }
        host.advance(200)
        let all = host.rgba().bytes
        return (0 ..< size).map { y in (0 ..< size).map { x in let p = (y * size + x) * 4; return (Int(all[p]), Int(all[p + 1]), Int(all[p + 2])) } }
    }

    /// A line thinner than a pixel is Skia's own thin stroke, the same as that stroke along a path: not a turned box of that width.
    func testALineThinnerThanAPixelIsDrawnAsItsPath() {
        MainActor.assumeIsolated {
            for width in [0.0, 0.3, 0.75] {
                let from = CGPoint(x: 10.2, y: 20.6), to = CGPoint(x: 180.4, y: 90.1)
                let line = picture { Box(Modifier.empty.fillMaxSize().drawBehind { $0.drawLine(Color(0, 0, 0), start: from, end: to, strokeWidth: width) }) {} }
                let path = picture {
                    Box(Modifier.empty.fillMaxSize().drawBehind { s in
                        let p = Path(); p.moveTo(from.x, from.y); p.lineTo(to.x, to.y)
                        s.drawPath(p, color: Color(0, 0, 0), style: Stroke(width: width))
                    }) {}
                }
                var different = 0, drawn = 0
                for y in 0 ..< 200 { for x in 0 ..< 200 {
                    if line[y][x].r < 250 { drawn += 1 }
                    if abs(line[y][x].r - path[y][x].r) > 2 { different += 1 }
                } }
                XCTAssertGreaterThan(drawn, 100, "width \(width): the line is drawn")
                XCTAssertEqual(different, 0, "width \(width): the same pixels as the stroke along a path")
            }
        }
    }

    /// Canvas.enableZ: a layer with more elevation is drawn over a later one, and only between enableZ and disableZ.
    func testEnableZOrdersLayersByElevation() {
        MainActor.assumeIsolated {
            for ordered in [true, false] {
                let p = picture(100) {
                    let high = rememberGraphicsLayer(), low = rememberGraphicsLayer()
                    Box(Modifier.empty.fillMaxSize().drawBehind { s in
                        high.record(s, size: CGSize(width: 100, height: 100)) { $0.drawRect(Color(1, 0, 0)) }
                        low.record(s, size: CGSize(width: 100, height: 100)) { $0.drawRect(Color(0, 0, 1)) }
                        high.shadowElevation = 4
                        if ordered { s.drawContext.canvas.enableZ() }
                        s.drawLayer(high); s.drawLayer(low)
                        if ordered { s.drawContext.canvas.disableZ() }
                    }) {}
                }[50][50]
                XCTAssertEqual(ordered ? p.r : p.b, 255, "ordered \(ordered): \(p)")
                XCTAssertEqual(ordered ? p.b : p.r, 0, "ordered \(ordered): \(p)")
            }
        }
    }

    /// The spread of an inner shadow goes along the edge, inside, also of a shape that is no rectangle.
    func testInnerShadowOfAFreeShape() {
        MainActor.assumeIsolated {
            let triangle = GenericShape { path, size, _ in
                path.moveTo(0, 0); path.lineTo(size.width, 0); path.lineTo(0, size.height); path.close()
            }
            let p = picture {
                Box(Modifier.empty.offset(x: 50, y: 50).size(100, 100).innerShadow(triangle, GraphicsShadow(radius: 0, color: .black, spread: 8))) {}
            }
            XCTAssertLessThan(p[80][54].r, 60, "left edge"); XCTAssertLessThan(p[54][80].r, 60, "top edge"); XCTAssertLessThan(p[97][97].r, 60, "slanted edge")
            XCTAssertEqual(p[75][75].r, 255, "the middle"); XCTAssertEqual(p[45][80].r, 255, "above"); XCTAssertEqual(p[120][120].r, 255, "past the slant")
        }
    }

    /// ProgressiveBlurTest: sharp where the radius is 0, blurred where it is large.
    func testProgressiveBlur() {
        MainActor.assumeIsolated {
            let p = picture {
                Box(Modifier.empty.size(200, 200).blur(.verticalGradient(startRadius: 0, endRadius: 24)).drawBehind { s in
                    for i in 0 ..< 20 { s.drawRect(Color(0, 0, 0), topLeft: CGPoint(x: CGFloat(i) * 10, y: 0), size: CGSize(width: 5, height: 200)) }
                }) {}
            }
            XCTAssertLessThan(p[2][102].r, 60, "sharp at the top"); XCTAssertGreaterThan(p[2][107].r, 200)
            XCTAssertLessThan(abs(p[180][102].r - p[180][107].r), 40, "stripes run together at the bottom: \(p[180][102]) \(p[180][107])")
        }
    }

    /// Columns of ink of a text of blocks: how red, green and blue each side is.
    @MainActor private func ink(_ content: @escaping () -> Void) -> (left: (r: Int, g: Int, b: Int), right: (r: Int, g: Int, b: Int), count: Int, columns: Range<Int>) {
        let p = picture(200, content)
        var dark: [(x: Int, c: (r: Int, g: Int, b: Int))] = []
        for y in 0 ..< 200 { for x in 0 ..< 200 where min(p[y][x].r, p[y][x].g, p[y][x].b) < 100 { dark.append((x, p[y][x])) } }
        guard let first = dark.map(\.x).min(), let last = dark.map(\.x).max() else { return ((0, 0, 0), (0, 0, 0), 0, 0 ..< 0) }
        func mean(_ side: [(x: Int, c: (r: Int, g: Int, b: Int))]) -> (r: Int, g: Int, b: Int) {
            let n = max(1, side.count); return (side.reduce(0) { $0 + $1.c.r } / n, side.reduce(0) { $0 + $1.c.g } / n, side.reduce(0) { $0 + $1.c.b } / n)
        }
        let quarter = (last - first) / 4
        return (mean(dark.filter { $0.x < first + quarter }), mean(dark.filter { $0.x > last - quarter }), dark.count, first ..< last + 1)
    }

    /// AndroidTextPaint: a brush over a whole text, and over one span of it.
    func testTextTakesABrush() {
        MainActor.assumeIsolated {
            let across = Brush.horizontalGradient([Color(1, 0, 0), Color(0, 0, 1)])
            let whole = ink { Text("HHHHHH", style: TextStyle(brush: across, fontSize: 40.sp)) }
            XCTAssertGreaterThan(whole.left.r, whole.left.b + 80, "starts red: \(whole)"); XCTAssertGreaterThan(whole.right.b, whole.right.r + 80, "ends blue: \(whole)")

            let span = ink { Text(buildAnnotatedString { b in b.withStyle(SpanStyle(brush: across)) { $0.append("HHHHHH") } }, style: TextStyle(fontSize: 40.sp)) }
            XCTAssertGreaterThan(span.left.r, span.left.b + 80, "a span starts red: \(span)"); XCTAssertGreaterThan(span.right.b, span.right.r + 80, "and ends blue: \(span)")
        }
    }

    /// A stroke leaves the inside of the letters empty, for a whole text and for one span.
    func testTextTakesAStroke() {
        MainActor.assumeIsolated {
            let line = DrawStyle.stroke(width: 1), filled = ink { Text("HHH", style: TextStyle(fontSize: 60.sp, fontWeight: .black)) }
            let whole = ink { Text("HHH", style: TextStyle(fontSize: 60.sp, fontWeight: .black, drawStyle: line)) }
            let span = ink { Text(buildAnnotatedString { b in b.withStyle(SpanStyle(drawStyle: line)) { $0.append("HHH") } }, style: TextStyle(fontSize: 60.sp, fontWeight: .black)) }
            XCTAssertGreaterThan(whole.count, 50); XCTAssertLessThan(whole.count, filled.count * 2 / 3, "whole \(whole.count) of \(filled.count)")
            XCTAssertGreaterThan(span.count, 50); XCTAssertLessThan(span.count, filled.count * 2 / 3, "span \(span.count) of \(filled.count)")
        }
    }

    /// A span's own shadow stands beside its letters.
    func testASpanHasAShadow() {
        MainActor.assumeIsolated {
            let shadow = Shadow(color: Color(1, 0, 0), offset: CGPoint(x: 0, y: 70), blurRadius: 0)
            let p = picture { Text(buildAnnotatedString { b in b.withStyle(SpanStyle(shadow: shadow)) { $0.append("HHH") } }, style: TextStyle(fontSize: 40.sp)) }
            var red = 0
            for y in 75 ..< 130 { for x in 0 ..< 200 where p[y][x].r > 200 && p[y][x].g < 80 { red += 1 } }
            XCTAssertGreaterThan(red, 100)
        }
    }

    /// ShaderScreen's: red up to `edge` pixels, then blue.
    private func halves(_ edge: Float) -> RuntimeShader {
        let s = RuntimeShader(agsl: """
            uniform float edge;
            half4 main(float2 p) { return p.x < edge ? half4(1, 0, 0, 1) : half4(0, 0, 1, 1); }
            """)
        s.setFloatUniform("edge", edge)
        return s
    }

    /// RuntimeShader with Android's source: a shape, a colour and a picture given to it, one that does not compile.
    func testAnAppsOwnShader() {
        MainActor.assumeIsolated {
            XCTAssertTrue(RuntimeShader.isSupported)
            let half = halves(40)
            let p = picture { Box(Modifier.empty.fillMaxSize().drawBehind { $0.drawRect(ShaderBrush(half)) }) {} }
            XCTAssertEqual(p[20][38].r, 255); XCTAssertEqual(p[20][38].b, 0); XCTAssertEqual(p[20][42].b, 255); XCTAssertEqual(p[20][42].r, 0)

            let mixed = RuntimeShader(agsl: """
                uniform shader under; layout(color) uniform half4 ink; uniform int2 from;
                half4 main(float2 p) { return p.y < float(from.y) ? ink : under.eval(p); }
                """)
            mixed.setColorUniform("ink", Color(0, 1, 0)); mixed.setIntUniform("from", 0, 100); mixed.setInputShader("under", ShaderBrush(half))
            let q = picture { Box(Modifier.empty.fillMaxSize().drawBehind { $0.drawRect(ShaderBrush(mixed)) }) {} }
            XCTAssertEqual(q[50][20].g, 255); XCTAssertEqual(q[50][20].r, 0); XCTAssertEqual(q[150][20].r, 255); XCTAssertEqual(q[150][60].b, 255)

            let broken = RuntimeShader(agsl: "half4 main(float2 p) { return nothing; }")
            let none = picture { Box(Modifier.empty.fillMaxSize().drawBehind { $0.drawRect(ShaderBrush(broken)) }) {} }
            XCTAssertEqual(none[50][50].r, 255); XCTAssertEqual(none[50][50].b, 255)
        }
    }

    /// The same shader in words, over what a layer draws, and as the mask of a blur.
    func testAnAppsOwnShaderInTextLayersAndBlurs() {
        MainActor.assumeIsolated {
            let half = halves(60)
            let words = ink { Text(buildAnnotatedString { b in b.withStyle(SpanStyle(brush: ShaderBrush(half))) { $0.append("HHHHHH") } }, style: TextStyle(fontSize: 40.sp)) }
            XCTAssertGreaterThan(words.left.r, 200, "\(words)"); XCTAssertGreaterThan(words.right.b, 200, "\(words)")

            // The words are not laid out again when only a uniform changes.
            let blue = mutableStateOf(false), host = SkiaHost(width: 200, height: 100, density: 1) {
                Box(Modifier.empty.fillMaxSize().background(.white)) {
                    Text(buildAnnotatedString { b in b.withStyle(SpanStyle(brush: ShaderBrush(half))) { $0.append("HHHHHH") } },
                         modifier: Modifier.empty.drawBehind { _ in half.setFloatUniform("edge", blue.value ? 0 : 500) }, style: TextStyle(fontSize: 40.sp, fontWeight: .black))
                }
            }
            defer { host.close() }
            for later in [false, true] {
                blue.value = later
                host.advance(100)
                let line = (0 ..< 150).map { host.pixel($0, 25) }
                let red = line.filter { $0 >> 16 & 255 > 200 && $0 & 255 < 80 }.count, ink = line.filter { $0 & 255 > 200 && $0 >> 16 & 255 < 80 }.count
                XCTAssertGreaterThan(later ? ink : red, 5); XCTAssertEqual(later ? red : ink, 0)
            }

            let moved = RuntimeShader(agsl: "uniform shader content; half4 main(float2 p) { return content.eval(p).bgra; }")
            let p = picture { Box(Modifier.empty.size(100, 100).graphicsLayer { $0.renderEffect = .createRuntimeShaderEffect(moved, "content") }.background(Color(1, 0, 0))) {} }
            XCTAssertEqual(p[50][50].b, 255); XCTAssertEqual(p[50][50].r, 0)

            let mask = RuntimeShader(agsl: "half4 main(float2 p) { return half4(0, 0, 0, p.x < 100 ? 0 : 1); }")
            let both = Brush.composite(ShaderBrush(mask), .solid(Color(0, 0, 0)), .srcIn)
            for brush in [ShaderBrush(mask), both] {
                let b = picture {
                    Box(Modifier.empty.size(200, 200).blur(.shader(maxRadius: 16) { _, _ in brush }).drawBehind { s in
                        for i in 0 ..< 20 { s.drawRect(Color(0, 0, 0), topLeft: CGPoint(x: CGFloat(i) * 10, y: 0), size: CGSize(width: 5, height: 200)) }
                    }) {}
                }
                XCTAssertGreaterThan(b[100][47].r - b[100][42].r, 200, "sharp at the left"); XCTAssertLessThan(abs(b[100][157].r - b[100][152].r), 40, "blurred at the right")
            }
        }
    }

    /// Without a picture of its own, a drag carries what the source draws.
    func testADragHasThePictureOfItsSource() {
        MainActor.assumeIsolated {
            let host = SkiaHost(width: 200, height: 200, density: 1) {
                Box(Modifier.empty.size(100, 50).dragAndDropSource { _ in .text("hello") }.background(Color(1, 0, 0)))
            }
            defer { host.close() }
            var pixel: [UInt32] = []       // read at once, as a window does: the picture goes when the call is over
            host.view.startDrag = { id, _, _ in pixel = AndroidBitmaps.read(id, 10, 10, 1, 1).map { UInt32(bitPattern: $0) }; return true }
            host.advance(50)
            let finger = AndroidFinger(id: 1, x: 20, y: 20, pressure: 1, type: .touch)
            host.view.touch(.down, changed: 1, [finger], uptimeMs: host.now)
            host.advance(700)
            host.view.touch(.up, changed: 1, [finger], uptimeMs: host.now)
            XCTAssertEqual(pixel, [0xFFFF0000])
        }
    }
}
#endif
