import XCTest
@testable import SwiftMultiplatform

/// A filled shape drawn in parts (its inside without the work of an edge) gives the picture one quad gives.
@MainActor
final class SplitRectTests: XCTestCase {
    func testShapesInPartsLookAsOneQuad() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Column(verticalArrangement: Arrangement.spacedBy(9.3)) {
                        for (i, radius) in [CGFloat(0), 3, 16, 24.5, 40].enumerated() {
                            Row(horizontalArrangement: Arrangement.spacedBy(7.7)) {
                                Box(Modifier.size(150.3, 80).background(Color(0.1, 0.4, 0.9), cornerRadius: radius))
                                Box(Modifier.size(90, 80).background(Color(0.9, 0.2, 0.3, 0.5), cornerRadius: radius))
                                Box(Modifier.size(80, 80).graphicsLayer { $0.scaleX = 0.4 + CGFloat(i) * 0.3; $0.rotationZ = i == 3 ? 20 : 0; $0.alpha = 0.7 }
                                        .background(Color(0.2, 0.6, 0.3), cornerRadius: radius))
                            }
                        }
                    }
                    Box(Modifier.offset(x: 330, y: 0).size(60, 400).clipToBounds().background(Color(0.8, 0.8, 0.2))) {
                        Box(Modifier.offset(x: 10, y: 350).size(100, 100).clipToBounds().background(Color(0.3, 0.1, 0.5)))
                    }
                    Box(Modifier.offset(x: 40, y: 470).size(300, 150).clip(RoundedCornerShape(30))
                            .background(Brush.verticalGradient([Color(1, 0, 0), Color(0, 0, 1)]))) {
                        Box(Modifier.offset(x: -20, y: 60).size(200, 200).background(Color(0, 0, 0, 0.4), cornerRadius: 12))
                    }
                }
            }
            MetalRenderer.splitsRects = false
            let view = try XCTUnwrap(t.view)
            let whole = try pixels(try t.onNodeWithTag("root").captureToImage())
            let calls = view.renderer.lastDrawCalls
            MetalRenderer.splitsRects = true
            let parts = try pixels(try t.onNodeWithTag("root").captureToImage())
            XCTAssertGreaterThan(view.renderer.lastDrawCalls, calls, "the large opaque ones got draws of their own")
            XCTAssertEqual(whole.count, parts.count)
            var most = 0, differ = 0
            for i in 0..<whole.count {
                let d = abs(Int(whole[i]) - Int(parts[i]))
                if d > 0 { differ += 1; most = max(most, d) }
            }
            XCTAssertLessThanOrEqual(most, 1, "\(differ) of \(whole.count) values differ")
            XCTAssertLessThan(differ, whole.count / 1000)
        }
    }

    private func pixels(_ image: UIImage) throws -> [UInt8] {
        let cg = try XCTUnwrap(image.cgImage)
        var out = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let c = CGContext(data: &out, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        try XCTUnwrap(c).draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        return out
    }
}
