import XCTest
import UIKit
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
@testable import SwiftMultiplatformLab

/// SwiftUI's `.buttonStyle(.glass(_:))`.
@MainActor
final class GlassButtonStyleTests: XCTestCase {
    func testRegularIsTheGlassStyle() {
        XCTAssertEqual(ButtonStyle.glass(.regular), .glass)
        XCTAssertNotEqual(ButtonStyle.glass(.clear), .glass)
        XCTAssertNotEqual(ButtonStyle.glass(.regular.tint(Color(1, 0, 0))), .glass)
    }

    func testClearHasTheGlassSizeAndFires() throws {
        var taps = 0
        try runComposeUiTest(size: CGSize(width: 240, height: 160)) { t in
            try t.setContent {
                Column(spacing: 12) {
                    Button("Glass", modifier: Modifier.testTag("regular"), style: .glass) {}
                    Button("Glass", modifier: Modifier.testTag("clear"), style: .glass(.clear)) { taps += 1 }
                }
            }
            let regular = try t.onNodeWithTag("regular").fetchSemanticsNode().boundsInRoot
            let clear = try t.onNodeWithTag("clear").fetchSemanticsNode().boundsInRoot
            XCTAssertEqual(clear.size, regular.size)
            try t.onNodeWithTag("clear").performClick()
            try t.waitForIdle()
            XCTAssertEqual(taps, 1)
        }
    }

    func testClearKeepsMoreOfTheBackdropThanRegular() throws {
        let regular = try contrast(.glass), clear = try contrast(.glass(.clear))
        XCTAssertGreaterThan(clear, regular * 1.5, "variance inside the capsule: clear \(clear), regular \(regular)")
    }

    /// Variance of the pixels inside a wide button's capsule, left of its label, over black and white stripes.
    private func contrast(_ style: ButtonStyle) throws -> Double {
        var result = 0.0
        try runComposeUiTest(size: CGSize(width: 240, height: 100)) { t in
            try t.setContent {
                Box(Modifier.testTag("host").fillMaxSize().drawBehind { s in
                    s.drawRect(Color(1, 1, 1), size: s.size)
                    for x in stride(from: CGFloat(0), to: s.size.width, by: 16) {
                        s.drawRect(Color(0, 0, 0), topLeft: CGPoint(x: x, y: 0), size: CGSize(width: 8, height: s.size.height))
                    }
                }, contentAlignment: .center) {
                    Button("A", modifier: Modifier.testTag("button").width(200), style: style) {}
                }
            }
            let b = try t.onNodeWithTag("button").fetchSemanticsNode().boundsInRoot
            let cg = try XCTUnwrap(t.onNodeWithTag("host").captureToImage().cgImage)
            var data = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
            let ctx = CGContext(data: &data, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            // Well inside the rim, where neither the refraction nor the label reaches.
            var values: [Double] = []
            let k = CGFloat(cg.width) / 240      // pixels per point
            for y in Int((b.midY - 5) * k)..<Int((b.midY + 5) * k) {
                for x in Int((b.minX + 30) * k)..<Int((b.midX - 30) * k) { values.append(Double(data[(y * cg.width + x) * 4 + 1])) }
            }
            let mean = values.reduce(0, +) / Double(values.count)
            result = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count)
        }
        return result
    }
}
