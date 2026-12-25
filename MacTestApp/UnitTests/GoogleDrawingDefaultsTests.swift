import XCTest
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
