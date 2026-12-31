import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// `Modifier.placeholder`: what it covers, what it shows when it goes, and that the default highlight blends nothing.
@MainActor
final class PlaceholderTests: XCTestCase {
    private let red = Color(1, 0, 0), blue = Color(0, 0, 1), white = Color(1, 1, 1)

    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent { Box(Modifier.size(100, 100).background(.white).testTag("all")) { content() } }
            try check(t)
        }
    }

    /// Red, green and blue at a point of the 100 by 100 box.
    private func pixel(_ t: ComposeUiTest, _ x: CGFloat, _ y: CGFloat) throws -> [Int] {
#if canImport(UIKit)
        let image = try XCTUnwrap(t.onNodeWithTag("all").captureToImage().cgImage), w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let c = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = CGFloat(w) / 100, i = (Int(y * scale) * w + Int(x * scale)) * 4
        return (0..<3).map { Int(data[i + $0]) }
#else
        let image = try t.onNodeWithTag("all").captureToImage()
        let scale = CGFloat(image.width) / 100
        var px = [UInt32](repeating: 0, count: 1)
        image.readPixels(&px, startX: Int(x * scale), startY: Int(y * scale), width: 1, height: 1)
        return [Int((px[0] >> 16) & 0xFF), Int((px[0] >> 8) & 0xFF), Int(px[0] & 0xFF)]
#endif
    }

    private func close(_ a: [Int], _ b: [Int], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(zip(a, b).allSatisfy { abs($0 - $1) <= 6 }, "\(a) is not \(b)", file: file, line: line)
    }

    func testAVisiblePlaceholderCoversTheContent() throws {
        try run({ Box(Modifier.size(100, 100).placeholder(visible: true, color: self.blue).background(self.red)) {} }) { t in
            close(try pixel(t, 50, 50), [0, 0, 255])
            close(try pixel(t, 3, 3), [0, 0, 255])
            close(try pixel(t, 96, 96), [0, 0, 255])
        }
    }

    func testAPlaceholderKeepsToItsShape() throws {
        try run({ Box(Modifier.size(100, 100).placeholder(visible: true, color: self.blue, shape: .circle).background(self.red)) {} }) { t in
            close(try pixel(t, 50, 50), [0, 0, 255])
            close(try pixel(t, 3, 3), [255, 255, 255])
        }
    }

    func testAHiddenPlaceholderShowsTheContent() throws {
        try run({ Box(Modifier.size(100, 100).placeholder(visible: false, color: self.blue).background(self.red)) {} }) { t in
            close(try pixel(t, 50, 50), [255, 0, 0])
        }
    }

    func testTheContentComesWhenThePlaceholderGoes() throws {
        let loading = mutableStateOf(true)
        try run({ Box(Modifier.size(100, 100).placeholder(visible: loading.value, color: self.blue).background(self.red)) {} }) { t in
            loading.value = false
            try t.waitForIdle()
            close(try pixel(t, 50, 50), [255, 0, 0])
        }
    }

    /// Halfway through, the lighter band is in the middle, and nothing of the red content shows through it.
    func testTheDefaultHighlightMovesAndBlendsNothing() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                Box(Modifier.size(100, 100).background(.white).testTag("all")) {
                    Box(Modifier.size(100, 100).placeholder(visible: true, color: self.blue).background(self.red)) {}
                }
            }
            var lightest = 0
            for _ in 0..<19 {
                t.mainClock.advanceTimeBy(100)
                let p = try pixel(t, 50, 50)
                close(p, [p[0], p[0], 255])          // red content through it would set red apart from green
                lightest = max(lightest, p[0])
            }
            XCTAssertGreaterThan(lightest, 50)
        }
    }

    func testTheGradientIsOpaqueAndOnlyMoves() throws {
        let highlight = PlaceholderHighlight.gradient(highlightColor: Color(1, 1, 1, 0.5))
        XCTAssertEqual(highlight.alpha(progress: 0.3), 1)
        let brush = try XCTUnwrap(highlight.gradientBrush(color: blue, size: CGSize(width: 100, height: 20)))
        let stops = try XCTUnwrap(brush.stops)
        XCTAssertTrue(stops.allSatisfy { $0.color.alpha == 1 })
        let moved = highlight.moved(brush, progress: 0.5, width: 100)
        XCTAssertEqual(moved.stops, stops)
        XCTAssertEqual(moved.from.x, 0)
        XCTAssertEqual(moved.to.x, 100)
    }
}
