import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// AnimatedImageVector (SF Symbol effects) via rememberAnimatedVectorPainter.
@MainActor
final class AnimatedImageVectorTests: XCTestCase {
#if canImport(UIKit)
    /// Bright pixels in the capture (the symbol is drawn white on black).
    private func ink(_ img: UIImage) -> Int {
        guard let cg = img.cgImage else { return 0 }
        let w = cg.width, h = cg.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var n = 0
        for i in stride(from: 0, to: data.count, by: 4) where data[i] > 128 { n += 1 }
        return n
    }

    private func run(_ v: AnimatedSymbol, startAtEnd: Bool = false,
                     _ body: (ComposeUiTest, MutableState<Bool>, () throws -> Int) throws -> Void) throws {
        let atEnd = mutableStateOf(startAtEnd)
        try runComposeUiTest(size: CGSize(width: 120, height: 120)) { t in
            try t.setContent {
                Box(Modifier.size(120, 120).background(Color(0, 0, 0)).testTag("root"), contentAlignment: .center) {
                    Image(painter: rememberAnimatedVectorPainter(v, atEnd: atEnd.value), contentDescription: nil,
                          modifier: Modifier.size(80, 80))
                }
            }
            try body(t, atEnd) { self.ink(try t.onNodeWithTag("root").captureToImage()) }
        }
    }
#endif

#if canImport(UIKit)
    func testBounceSquashesThenReturns() throws {
        try run(.symbol("heart.fill", effect: .bounce, pointSize: 60)) { t, atEnd, ink in
            let rest = try ink()
            XCTAssertGreaterThan(rest, 1000)
            t.mainClock.autoAdvance = false
            atEnd.value = true
            t.mainClock.advanceTimeBy(96)
            let squashed = try ink()
            XCTAssertLessThan(Double(squashed), Double(rest) * 0.85, "scaled down mid-bounce (\(squashed) vs \(rest))")
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(Double(try ink()), Double(rest), accuracy: Double(rest) * 0.02, "back at rest")
        }
    }

    func testReplaceEndsOnTheOtherSymbol() throws {
        var endInk = 0
        try run(.symbol("circle.fill", effect: .replace(to: "minus"), pointSize: 60), startAtEnd: true) { _, _, ink in endInk = try ink() }
        try run(.symbol("circle.fill", effect: .replace(to: "minus"), pointSize: 60)) { t, atEnd, ink in
            let start = try ink()
            XCTAssertGreaterThan(start, endInk * 2, "a filled circle has more ink than a minus")
            atEnd.value = true
            try t.waitForIdle()
            XCTAssertEqual(Double(try ink()), Double(endInk), accuracy: Double(endInk) * 0.05, "atEnd shows the replacement")
            atEnd.value = false
            try t.waitForIdle()
            XCTAssertEqual(Double(try ink()), Double(start), accuracy: Double(start) * 0.02, "and back")
        }
    }
#endif
}
