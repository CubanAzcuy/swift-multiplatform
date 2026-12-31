import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// The main pass encoded in parallel chunks (huge frames) must render exactly what one encoder renders,
/// including stencil clips that span chunk boundaries.
@MainActor
final class ParallelEncodeTests: XCTestCase {
    func testParallelMatchesSerial() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Box(Modifier.size(300, 300).background(Color(1, 1, 1)).testTag("root")) {
                    // A rotated rounded clip (stencil, forced below) around many layer-backed children, so the
                    // clipped region spans several chunks; plus a nested clip inside it.
                    Box(Modifier.offset(x: 20, y: 20).size(260, 260)
                            .graphicsLayer { $0.rotationZ = 12; $0.clip = true; $0.shape = RoundedCornerShape(40) }) {
                        Column {
                            for row in 0..<12 {
                                Row {
                                    for col in 0..<12 {
                                        Box(Modifier.graphicsLayer { $0.translationX = 0 }.size(25, 25)
                                                .background(Color(Float(row) / 12, Float(col) / 12, 0.5), cornerRadius: 4)) {
                                            Text("\(row * 12 + col)", size: 8)
                                        }
                                    }
                                }
                            }
                        }
                        Box(Modifier.offset(x: 80, y: 80).size(100, 100).graphicsLayer { $0.rotationZ = 30; $0.clip = true; $0.shape = RoundedCornerShape(30) }) {
                            Canvas(Modifier.graphicsLayer { $0.translationX = 0 }.fillMaxSize()) { s in
                                s.drawRect(Color(0, 0, 1), topLeft: CGPoint(x: -100, y: -100), size: CGSize(width: 300, height: 300))
                            }
                        }
                    }
                }
            }
            let view = try XCTUnwrap(t.view)
            view.frameBuilder.forceStencilClips = true
            view.renderer.parallelEncodeThreshold = .max
            let serial = try t.onNodeWithTag("root").captureToImage()
            XCTAssertEqual(view.renderer.lastParallelChunks, 0)
            view.renderer.parallelEncodeThreshold = 8
            let parallel = try t.onNodeWithTag("root").captureToImage()
            XCTAssertGreaterThan(view.renderer.lastParallelChunks, 1, "encoded in chunks")
            let a = try XCTUnwrap(serial.pngData()), b = try XCTUnwrap(parallel.pngData())
            XCTAssertEqual(a, b, "parallel encoding renders the same pixels")
        }
    }
}
