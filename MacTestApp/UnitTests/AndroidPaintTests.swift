#if os(Android) || os(Linux)
import XCTest
import SwiftMultiplatformFoundation
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Hard edges and hairlines on a bitmap, as android.graphics draws them.
@MainActor
final class AndroidPaintTests: XCTestCase {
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
