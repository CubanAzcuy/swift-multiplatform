// SPDX-License-Identifier: Apache-2.0
// What the Skia player draws, read from its pixels: layers in order of their height, inner shadows, a blur that grows, text in more than one colour.
#if os(Linux) && canImport(SwiftMultiplatformSkia)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform

final class SkiaDrawingTests: XCTestCase {
    private typealias CGFloat = Double

    @MainActor private func picture(_ size: Int = 200, _ content: @escaping () -> Void) -> [[(r: Int, g: Int, b: Int)]] {
        let host = SkiaHost(width: Double(size), height: Double(size), density: 1) { Box(Modifier.empty.fillMaxSize().background(.white)) { content() } }
        defer { host.close() }
        host.advance(200)
        return (0 ..< size).map { y in (0 ..< size).map { x in let p = host.pixel(x, y); return (Int(p >> 16) & 255, Int(p >> 8) & 255, Int(p) & 255) } }
    }

    /// Canvas.enableZ: a layer with more elevation is drawn over a later one, and only between enableZ and disableZ.
    func testEnableZOrdersLayersByElevation() {
        MainActor.assumeIsolated {
            for ordered in [true, false] {
                let p = picture(100) {
                    let high = rememberGraphicsLayer(), low = rememberGraphicsLayer()
                    Box(Modifier.empty.fillMaxSize().drawBehind { s in
                        high.record(s, size: CGSize(width: 100, height: 100)) { $0.drawRect(Color(255, 0, 0)) }
                        low.record(s, size: CGSize(width: 100, height: 100)) { $0.drawRect(Color(0, 0, 255)) }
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
            let across = Brush.horizontalGradient([Color(255, 0, 0), Color(0, 0, 255)])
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
            let shadow = Shadow(color: Color(255, 0, 0), offset: CGPoint(x: 0, y: 70), blurRadius: 0)
            let p = picture { Text(buildAnnotatedString { b in b.withStyle(SpanStyle(shadow: shadow)) { $0.append("HHH") } }, style: TextStyle(fontSize: 40.sp)) }
            var red = 0
            for y in 75 ..< 130 { for x in 0 ..< 200 where p[y][x].r > 200 && p[y][x].g < 80 { red += 1 } }
            XCTAssertGreaterThan(red, 100)
        }
    }
}
#endif
