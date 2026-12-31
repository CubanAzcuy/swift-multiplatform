#if canImport(UIKit)
import XCTest
import UIKit
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Our glyph atlas must keep exactly as many positions per pixel as CoreGraphics does, or text differs from UIKit's.
final class NativeTextRoundingTests: XCTestCase {
    private func draw(_ px: CGFloat, _ x: CGFloat) -> [UInt8] {
        let w = 120, h = 90
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
        c.setFillColor(gray: 1, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: w, height: h)); c.setFillColor(gray: 0, alpha: 1)
        let f = UIFont.systemFont(ofSize: px) as CTFont
        var u = Array("a".utf16), g = [CGGlyph](repeating: 0, count: 1)
        CTFontGetGlyphsForCharacters(f, &u, &g, 1)
        var p = CGPoint(x: 20 + x, y: 30)
        CTFontDrawGlyphs(f, g, &p, 1, c)
        return [UInt8](UnsafeBufferPointer(start: c.data!.assumingMemoryBound(to: UInt8.self), count: w * h))
    }

    func testPositionsPerPixelMatchCoreGraphics() {
        for px in stride(from: 8.0, through: 60, by: 1) {
            var seen: [[UInt8]] = []
            for i in 0..<24 { let d = draw(px, CGFloat(i) / 24); if seen.last != d { seen.append(d) } }
            XCTAssertEqual(CGFloat(seen.count), GlyphAtlas.phaseSteps(UIFont.systemFont(ofSize: px) as CTFont, scale: 1), "\(px) px")
        }
    }
}
#endif
