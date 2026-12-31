import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// GraphicsLayer: a picture that is kept (Compose's AndroidGraphicsLayerTest, in short).
@MainActor
final class GraphicsLayerTests: XCTestCase {
#if canImport(UIKit)
    private func pixel(_ cg: CGImage, _ x: CGFloat, _ y: CGFloat, scale: CGFloat) -> SIMD4<Double> {
        var d = [UInt8](repeating: 0, count: 4)
        let c = CGContext(data: &d, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(cg, in: CGRect(x: -x * scale, y: -(CGFloat(cg.height) - y * scale), width: CGFloat(cg.width), height: CGFloat(cg.height)))
        return SIMD4(Double(d[0]), Double(d[1]), Double(d[2]), Double(d[3])) / 255
    }
    private func at(_ t: ComposeUiTest, _ x: CGFloat, _ y: CGFloat) throws -> SIMD4<Double> {
        let i = try t.onNodeWithTag("all").captureToImage()
        return pixel(try XCTUnwrap(i.cgImage), x, y, scale: i.scale)
    }
#endif
    private let red = SIMD4<Double>(1, 0, 0, 1), green = SIMD4<Double>(0, 1, 0, 1), blue = SIMD4<Double>(0, 0, 1, 1), white = SIMD4<Double>(1, 1, 1, 1)
    private func same(_ a: SIMD4<Double>, _ b: SIMD4<Double>, _ m: String = "", line: UInt = #line) {
        for i in 0..<4 { XCTAssertEqual(a[i], b[i], accuracy: 0.03, "\(m) \(a)", line: line) }
    }
    private func image(_ t: ComposeUiTest, _ l: GraphicsLayer) throws -> ImageBitmap {
        var out: ImageBitmap?, finished = false
        Task { @MainActor in out = await l.toImageBitmap(); finished = true }
        try t.waitUntil(timeoutMillis: 3000) { finished }
        return try XCTUnwrap(out)
    }

#if canImport(UIKit)
    /// Content, with a layer of its own in it, recorded by one element and drawn by another, moved and turned.
    func testDrawnElsewhere() throws {
        let where_ = mutableStateOf(CGFloat(0))
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            var recordings = 0
            try t.setContent {
                let layer = rememberGraphicsLayer()
                Box(Modifier.fillMaxSize().testTag("all").background(.white)) {
                    Box(Modifier.offset(x: 20, y: 30).size(40, 40).drawWithContent { s in recordings += 1; layer.record(s) { _ in s.drawContent() } }) {
                        Box(Modifier.size(20, 40).background(self.color(self.red)))
                        Box(Modifier.offset(x: 20, y: 0).size(20, 40).graphicsLayer { $0.alpha = 0.99 }.background(self.color(self.blue)))
                    }
                    Box(Modifier.offset(x: 100, y: 100).size(40, 40).drawBehind { s in
                        s.translate(left: where_.value) { s.drawLayer(layer) }
                    })
                }
            }
            same(try at(t, 30, 50), white, "recorded, not drawn")
            same(try at(t, 110, 120), red); same(try at(t, 130, 120), blue)
            let n = recordings
            where_.value = 50; try t.waitForIdle()
            let moved = recordings          // each picture taken below draws everything again
            same(try at(t, 110, 120), white); same(try at(t, 160, 120), red); same(try at(t, 180, 120), blue)
            XCTAssertGreaterThan(n, 0)
            XCTAssertLessThanOrEqual(moved, n + 1, "moving the copy records the source at most once more")
        }
    }
#endif
    private func color(_ c: SIMD4<Double>) -> Color { Color(Float(c.x), Float(c.y), Float(c.z)) }

#if canImport(UIKit)
    /// What was recorded stays, whatever the state says later; only another recording changes it.
    func testKeepsWhatWasRecorded() throws {
        let now = mutableStateOf(red), tick = mutableStateOf(0)
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            let layer = GraphicsLayer()
            var recorded = false
            try t.setContent {
                Box(Modifier.fillMaxSize().testTag("all").background(.white).drawBehind { s in
                    _ = tick.value
                    if !recorded { recorded = true; layer.record(s, size: CGSize(width: 50, height: 50)) { $0.drawRect(self.color(now.value)) } }
                    s.drawLayer(layer)
                })
            }
            same(try at(t, 25, 25), red); same(try at(t, 75, 75), white)
            now.value = green; tick.value = 1; try t.waitForIdle()
            same(try at(t, 25, 25), red, "the old picture")
            layer.topLeft = CGPoint(x: 50, y: 50); try t.waitForIdle()
            same(try at(t, 25, 25), white); same(try at(t, 75, 75), red, "topLeft alone moves it")
        }
    }

    /// Alpha is the whole picture's: what lies underneath in it doesn't show through.
    func testAlphaFadesTheGroup() throws {
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                let layer = rememberGraphicsLayer()
                Box(Modifier.fillMaxSize().testTag("all").background(.white).drawBehind { s in
                    layer.record(s) { $0.drawRect(self.color(self.red)); $0.drawRect(self.color(self.blue)) }
                    layer.alpha = 0.5
                    s.drawLayer(layer)
                })
            }
            same(try at(t, 50, 50), SIMD4(0.5, 0.5, 1, 1))
        }
    }

    /// Drawn twice, once turned; the layers inside turn with it. So do the layers of content drawn in a `rotate`.
    func testTransformsReachLayersInside() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize().testTag("all").background(.white)) {
                    Box(Modifier.size(100, 100).drawWithContent { s in s.rotate(180) { s.drawContent() } }) {
                        Box(Modifier.size(50, 100).graphicsLayer { $0.scaleX = 1; $0.compositingStrategy = .offscreen }.background(self.color(self.red)))
                    }
                }
            }
            same(try at(t, 25, 50), white); same(try at(t, 75, 50), red)
        }
    }
#endif

#if canImport(UIKit)
    /// Its own pixels, clear around them, though the window behind is white.
    func testToImageBitmap() throws {
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            let layer = GraphicsLayer()
            try t.setContent {
                Box(Modifier.fillMaxSize().background(.white).drawWithContent { s in
                    layer.record(s, size: CGSize(width: 40, height: 20)) { $0.drawRect(self.color(self.green), topLeft: .zero, size: CGSize(width: 20, height: 20)) }
                })
            }
            let b = try image(t, layer)
            XCTAssertEqual(CGFloat(b.width) / b.density, 40, accuracy: 0.5); XCTAssertEqual(CGFloat(b.height) / b.density, 20, accuracy: 0.5)
            same(pixel(b.cgImage, 10, 10, scale: b.density), green)
            same(pixel(b.cgImage, 30, 10, scale: b.density), .zero, "clear")
            layer.release(); XCTAssertTrue(layer.isReleased)
        }
    }
#endif

#if canImport(UIKit)
    /// Recorded where nothing is drawn; made when it is first drawn.
    func testRecordedOutsideOfDrawing() throws {
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            let layer = GraphicsLayer()
            layer.record(size: CGSize(width: 50, height: 100)) { $0.drawRect(self.color(self.blue)) }
            layer.clip = true
            try t.setContent { Box(Modifier.fillMaxSize().testTag("all").background(.white).drawBehind { $0.drawLayer(layer) }) }
            same(try at(t, 25, 50), blue); same(try at(t, 75, 50), white)
        }
    }

    /// The list it was recorded in scrolls on: the layers in the picture stay where they are in it.
    func testStaysTogetherWhenItsSourceMoves() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            let layer = GraphicsLayer(), scroll = ScrollState()
            var recorded = false
            try t.setContent {
                Row(Modifier.fillMaxSize().testTag("all").background(.white)) {
                    Column(Modifier.width(100).fillMaxHeight().verticalScroll(scroll)) {
                        Box(Modifier.size(100, 40).drawWithContent { s in
                            if !recorded { recorded = true; layer.record(s) { _ in s.drawContent() } }
                            s.drawLayer(layer)
                        }) { Box(Modifier.offset(x: 0, y: 20).size(100, 20).graphicsLayer { $0.alpha = 0.99 }.background(self.color(self.red))) }
                        Box(Modifier.size(100, 400))
                    }
                    Box(Modifier.width(100).fillMaxHeight().drawBehind { $0.drawLayer(layer) })
                }
            }
            same(try at(t, 50, 30), red); same(try at(t, 150, 30), red)
            Task { @MainActor in await scroll.scrollTo(15) }
            try t.waitForIdle()
            same(try at(t, 50, 15), red, "scrolled"); same(try at(t, 150, 30), red, "the copy stays"); same(try at(t, 150, 10), white)
        }
    }
#endif
}
