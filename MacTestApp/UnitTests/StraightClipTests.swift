#if canImport(UIKit) && DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// A straight clip on whole pixels is cut by the scissor: the picture is the one the shaders' clip gives.
@MainActor
final class StraightClipTests: XCTestCase {
    func testOnWholePixels() {
        let target = CGRect(x: 0, y: 0, width: 300, height: 600)
        XCTAssertEqual(FrameBuilder.onWholePixels(CGRect(x: 10, y: 19.999, width: 100, height: 50.0005), target), CGRect(x: 10, y: 20, width: 100, height: 50))
        XCTAssertEqual(FrameBuilder.onWholePixels(CGRect(x: -20.4, y: -1e6, width: 1e4, height: 2e6), target), target, "edges outside don't matter")
        XCTAssertNil(FrameBuilder.onWholePixels(CGRect(x: 10.5, y: 20, width: 100, height: 50), target))
        XCTAssertNil(FrameBuilder.onWholePixels(CGRect(x: 10, y: 19.996, width: 100, height: 50), target), "nearly is not enough: it would show")
        XCTAssertNil(FrameBuilder.onWholePixels(CGRect(x: 10, y: 20, width: 100, height: 50.4), target))
    }

    func testTheSamePicture() throws {
        let cuts = FrameBuilder.cutsStraightClips
        defer { FrameBuilder.cutsStraightClips = cuts }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            let text = String(repeating: "Words that run on, ", count: 12)
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    // On whole pixels, between them, turned, made larger, one in the other, and under round corners.
                    Box(Modifier.offset(x: 10, y: 10).size(170, 90).clipToBounds().background(Color(0.9, 0.95, 1))) { Text(text, modifier: Modifier.offset(x: -8, y: -6).requiredSize(260, 200)) }
                    Box(Modifier.offset(x: 200.4, y: 10.2).size(170.3, 90.7).clipToBounds().background(Color(1, 0.9, 0.9))) { Text(text, modifier: Modifier.offset(x: -8, y: -6).requiredSize(260, 200)) }
                    Box(Modifier.offset(x: 30, y: 140).size(120, 90).graphicsLayer { $0.rotationZ = 12; $0.clip = true }.background(Color(0.9, 1, 0.9))) { Text(text, modifier: Modifier.requiredSize(200, 200)) }
                    Box(Modifier.offset(x: 220, y: 140).size(100, 90).graphicsLayer { $0.scaleX = 1.13; $0.scaleY = 0.9; $0.clip = true }.background(Color(1, 1, 0.8))) { Text(text, modifier: Modifier.requiredSize(200, 200)) }
                    Box(Modifier.offset(x: 10, y: 270).size(360, 150).clipToBounds().background(Color(0.2, 0.3, 0.8))) {
                        Box(Modifier.offset(x: 250, y: 90).size(200, 100).clipToBounds().background(Color(1, 0.8, 0.2), cornerRadius: 20)) { Text(text) }
                        Box(Modifier.offset(x: -10, y: -10).size(120, 100).background(Color(0, 0, 0, 0.4), cornerRadius: 12))
                    }
                    Box(Modifier.offset(x: 10, y: 440).size(360, 150).clip(RoundedCornerShape(30)).background(Color(0.8, 0.8, 0.8))) {
                        Box(Modifier.size(360, 70).clipToBounds().background(Color(0.3, 0.6, 0.4))) { Text(text) }
                    }
                }
            }
            let view = try XCTUnwrap(t.view)
            FrameBuilder.cutsStraightClips = true
            let cut = try pixels(view)
            FrameBuilder.cutsStraightClips = false
            let shaded = try pixels(view)
            XCTAssertEqual(cut.count, shaded.count)
            let row = cut.count / (640 * Int(view.contentScaleFactor)) / 4
            // The shaders soften the pixels at the corners of a box that isn't scaled the same both ways, though the clip covers them whole.
            let k = view.contentScaleFactor, scaled = CGRect(x: 213.5 * k, y: 144.5 * k, width: 113 * k, height: 81 * k)
            func isAtItsCorner(_ x: Int, _ y: Int) -> Bool {
                min(abs(CGFloat(x) - scaled.minX), abs(CGFloat(x) - scaled.maxX)) < 3 && min(abs(CGFloat(y) - scaled.minY), abs(CGFloat(y) - scaled.maxY)) < 3
            }
            let off = stride(from: 0, to: cut.count, by: 4).filter { i in
                let d = (0..<4).map { abs(Int(cut[i + $0]) - Int(shaded[i + $0])) }.max()!
                return d > (isAtItsCorner(i / 4 % row, i / 4 / row) ? 10 : 1)
            }
            XCTAssertEqual(off.count, 0, off.prefix(8).map { i in
                "(\(i / 4 % row), \(i / 4 / row)): \(cut[i..<i + 4].map(Int.init)) for \(shaded[i..<i + 4].map(Int.init))"
            }.joined(separator: ", "))
        }
    }

    /// In a faded layer, which keeps its picture as long as nothing inside has changed.
    func testAClipSwitchedOnInAFadedLayerShows() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            let clips = mutableStateOf(false)
            try t.setContent {
                Box(Modifier.size(200, 200).background(Color(1, 1, 1)).testTag("root")) {
                    Box(Modifier.size(200, 200).graphicsLayer { $0.alpha = 0.5; $0.compositingStrategy = .offscreen }) {
                        Box(Modifier.offset(x: 20, y: 20).size(60, 60).graphicsLayer { $0.clip = clips.value }) {
                            Box(Modifier.requiredSize(120, 120).background(Color(1, 0, 0)))
                        }
                    }
                }
            }
            let view = try XCTUnwrap(t.view)
            let open = [UInt8](try XCTUnwrap(try XCTUnwrap(view.captureImage(redrawAll: false)).dataProvider?.data) as Data)
            clips.value = true
            try t.waitForIdle()
            let cut = [UInt8](try XCTUnwrap(try XCTUnwrap(view.captureImage(redrawAll: false)).dataProvider?.data) as Data)
            XCTAssertNotEqual(open, cut)
        }
    }

    private func pixels(_ view: ComposeView) throws -> [UInt8] {
        [UInt8](try XCTUnwrap(try XCTUnwrap(view.captureImage()).dataProvider?.data) as Data)
    }
}
#endif
