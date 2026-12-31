import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// DrawScope.drawIntoCanvas / drawContext.canvas: Compose's imperative Canvas + Paint.
@MainActor
final class GraphicsCanvasTests: XCTestCase {
#if canImport(UIKit)
    private func render(_ draw: @escaping (DrawScope) -> Void) throws -> UIImage {
        var img: UIImage?
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.size(200, 200).background(Color(1, 1, 1)).testTag("root")) {
                    Canvas(Modifier.size(200, 200)) { s in draw(s) }
                }
            }
            img = try t.onNodeWithTag("root").captureToImage()
        }
        return try XCTUnwrap(img)
    }
#endif

    private func paint(_ c: Color, alpha: CGFloat = 1) -> Paint { let p = Paint(); p.color = c; p.alpha = alpha; return p }

#if canImport(UIKit)
    func testSaveRestoreTranslateRotate() throws {
        let img = try render { s in
            s.drawIntoCanvas { c in
                c.save()
                c.translate(50, 0)
                c.drawRect(CGRect(x: 0, y: 0, width: 20, height: 20), self.paint(Color(1, 0, 0)))
                c.restore()
                c.drawRect(CGRect(x: 0, y: 0, width: 20, height: 20), self.paint(Color(0, 0, 1)))
                c.save()
                c.translate(100, 100)
                c.rotate(90)            // about the canvas origin: (x, y) → (-y, x)
                c.drawRect(CGRect(x: 0, y: 0, width: 40, height: 10), self.paint(Color(0, 0.6, 0)))
                c.restore()
            }
        }
        XCTAssertGreaterThan(try XCTUnwrap(pixel(img, 60, 10)).r, 0.9, "translated red")
        XCTAssertGreaterThan(try XCTUnwrap(pixel(img, 10, 10)).b, 0.9, "restored: blue at the origin")
        let g = try XCTUnwrap(pixel(img, 95, 130))
        XCTAssertGreaterThan(g.g, 0.5); XCTAssertLessThan(g.r, 0.2, "rotated rect is vertical, left of x = 100")
        XCTAssertGreaterThan(try XCTUnwrap(pixel(img, 120, 105)).r, 0.9, "nothing to the right")
    }

    func testClipLastsUntilRestore() throws {
        let img = try render { s in
            s.drawIntoCanvas { c in
                c.save()
                c.clipRect(CGRect(x: 0, y: 0, width: 30, height: 200))
                c.drawRect(CGRect(x: 0, y: 0, width: 200, height: 100), self.paint(Color(0, 0.6, 0)))
                c.restore()
                c.drawRect(CGRect(x: 0, y: 100, width: 200, height: 100), self.paint(Color(0, 0, 1)))
            }
        }
        XCTAssertGreaterThan(try XCTUnwrap(pixel(img, 10, 50)).g, 0.5, "inside the clip")
        XCTAssertGreaterThan(try XCTUnwrap(pixel(img, 100, 50)).r, 0.9, "clipped away")
        XCTAssertGreaterThan(try XCTUnwrap(pixel(img, 100, 150)).b, 0.9, "after restore: unclipped")
    }

    func testSaveLayerGroupAlphaAndClipPath() throws {
        let img = try render { s in
            s.drawIntoCanvas { c in
                c.saveLayer(nil, self.paint(Color(0, 0, 0), alpha: 0.5))
                c.drawRect(CGRect(x: 0, y: 0, width: 60, height: 60), self.paint(Color(1, 0, 0)))
                c.drawRect(CGRect(x: 30, y: 30, width: 60, height: 60), self.paint(Color(1, 0, 0)))
                c.restore()
                c.save()
                let circle = Path(); circle.addOval(CGRect(x: 120, y: 120, width: 60, height: 60))
                c.clipPath(circle)
                c.drawRect(CGRect(x: 100, y: 100, width: 100, height: 100), self.paint(Color(0, 0, 1)))
                c.restore()
            }
        }
        let single = try XCTUnwrap(pixel(img, 10, 10)), overlap = try XCTUnwrap(pixel(img, 45, 45))
        XCTAssertEqual(single.g, 0.5, accuracy: 0.05, "group alpha 0.5 over white")
        XCTAssertEqual(overlap.g, single.g, accuracy: 0.03, "overlap isn't darker: one group alpha")
        XCTAssertGreaterThan(try XCTUnwrap(pixel(img, 150, 150)).b, 0.9, "inside the circle")
        XCTAssertGreaterThan(try XCTUnwrap(pixel(img, 122, 122)).r, 0.9, "outside the circle (corner) clipped")
    }

    func testPaintAlphaAndDrawContext() throws {
        let img = try render { s in
            let c = s.drawContext.canvas
            c.drawCircle(CGPoint(x: 100, y: 100), 30, self.paint(Color(0, 0, 0), alpha: 0.5))
            XCTAssertEqual(s.drawContext.size, CGSize(width: 200, height: 200))
        }
        XCTAssertEqual(try XCTUnwrap(pixel(img, 100, 100)).r, 0.5, accuracy: 0.05)
    }
#endif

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
