import XCTest
import VisionKit
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// 8.3.19: LiveTextImage puts an ImageAnalysisInteraction over the image (contents rect from ContentScale),
/// passes non-text touches to Compose, and analyses the image where VisionKit supports it.
@MainActor
final class LiveTextTests: XCTestCase {
    private func textImage() -> ImageBitmap {
        let r = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 200), format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }())
        let img = r.image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 200))
            ("HELLO 2026" as NSString).draw(at: CGPoint(x: 30, y: 60), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 56), .foregroundColor: UIColor.black])
        }
        return ImageBitmap(cgImage: img.cgImage!)
    }

    func testContentsRectMatchesContentScale() {
        let fit = imageContentsRect(src: CGSize(width: 400, height: 200), dst: CGSize(width: 300, height: 300),
                                    contentScale: .fit, alignment: .center)
        XCTAssertEqual(fit.minX, 0, accuracy: 1e-6); XCTAssertEqual(fit.width, 1, accuracy: 1e-6)
        XCTAssertEqual(fit.height, 0.5, accuracy: 1e-6); XCTAssertEqual(fit.minY, 0.25, accuracy: 1e-6)
        let crop = imageContentsRect(src: CGSize(width: 400, height: 200), dst: CGSize(width: 300, height: 300),
                                     contentScale: .crop, alignment: .center)
        XCTAssertEqual(crop.height, 1, accuracy: 1e-6); XCTAssertEqual(crop.width, 2, accuracy: 1e-6)
        XCTAssertEqual(crop.minX, -0.5, accuracy: 1e-6)
    }

    func testOverlayAndAnalysis() throws {
        guard #available(iOS 16.0, macCatalyst 17.0, *) else { throw XCTSkip("VisionKit interaction needs iOS 16") }
        let bitmap = textImage()
        var tapped = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                LiveTextImage(bitmap: bitmap, contentDescription: "sign",
                              modifier: Modifier.size(300, 300).clickable { tapped += 1 }.testTag("img"))
            }
            t.mainClock.advanceTimeByFrame()
            try t.waitForIdle()
            let view = try XCTUnwrap(t.view)
            let overlay = try XCTUnwrap(view.subviews.compactMap { $0 as? InteropContainerView }.first?.subviews.first as? LiveTextOverlayView)
            XCTAssertEqual(overlay.convert(overlay.bounds, to: view), CGRect(x: 0, y: 0, width: 300, height: 300))
            XCTAssertEqual(overlay.contentsRectUnit.minY, 0.25, accuracy: 1e-3)
            // No text under the point (or no analysis yet): Compose gets the touch.
            XCTAssertTrue(view.hitTest(CGPoint(x: 10, y: 10), with: nil) === view)
            try t.onNodeWithTag("img").performClick()
            XCTAssertEqual(tapped, 1)

        }
    }

    func testAnalysisFindsText() throws {
        guard #available(iOS 16.0, macCatalyst 17.0, *), ImageAnalyzer.isSupported else { throw XCTSkip("ImageAnalyzer not supported here") }
        let bitmap = textImage()
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent { LiveTextImage(bitmap: bitmap, contentDescription: "sign", modifier: Modifier.size(300, 300)) }
            t.mainClock.advanceTimeByFrame()
            try t.waitForIdle()
            let view = try XCTUnwrap(t.view)
            let overlay = try XCTUnwrap(view.subviews.compactMap { $0 as? InteropContainerView }.first?.subviews.first as? LiveTextOverlayView)
            let deadline = Date().addingTimeInterval(15)
            while !overlay.hasAnalysis, Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
            XCTAssertTrue(overlay.hasAnalysis, "analysis finished")
            let analysis = try XCTUnwrap(overlay.interaction.analysis)
            XCTAssertTrue(analysis.hasResults(for: .text), "found the text: \(analysis.transcript)")
            XCTAssertTrue(analysis.transcript.contains("HELLO"), analysis.transcript)
        }
    }
}
