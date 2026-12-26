#if canImport(UIKit) && DEBUG   // @testable needs a testable (Debug) build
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
            try assertPartsLookAsOneQuad(t, hidden: 1)
        }
    }

    func testContinuousCornersAndCapsules() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Column(verticalArrangement: Arrangement.spacedBy(6.3)) {
                        Box(Modifier.size(360.3, 120).background(Color(0.1, 0.4, 0.9), shape: .continuous(24)))
                        Box(Modifier.size(360, 120).background(Color(0.9, 0.2, 0.3), shape: ContinuousRoundedCornerShape(16)))
                        Box(Modifier.size(360, 120).background(Color(0.2, 0.6, 0.3), shape: .continuous(percent: 50)))
                        Box(Modifier.size(360, 120).background(Color(0.7, 0.3, 0.8), shape: CircleShape))
                        Box(Modifier.size(150, 100).background(Color(0.3, 0.3, 0.3, 0.5), shape: .continuous(30)))
                    }
                }
            }
            try assertPartsLookAsOneQuad(t, hidden: 3)
        }
    }

    /// Only the frame is drawn; what it surrounds stays as it was.
    func testOutlines() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Column(verticalArrangement: Arrangement.spacedBy(5.3)) {
                        for (width, shape) in [(1, RoundedCornerShape(0)), (3.4, RoundedCornerShape(12)), (14, RoundedCornerShape(6)),
                                               (2, CircleShape), (30, RoundedCornerShape(24)), (1.5, .continuous(20))] as [(CGFloat, Shape)] {
                            Row(horizontalArrangement: Arrangement.spacedBy(7.7)) {
                                Box(Modifier.size(200.3, 90).border(width, Color(0.1, 0.4, 0.9), shape: shape))
                                Box(Modifier.size(150, 90).background(Color(0.9, 0.9, 0.6)).border(width, Color(0.9, 0.2, 0.3, 0.5), shape: shape))
                            }
                        }
                    }
                }
            }
            try assertPartsLookAsOneQuad(t, hidden: 1)
        }
    }

    /// `clip(shape).background(colour)`: on whole pixels, between them, half clear, faded, with something on top, and boxes that don't fill the clip.
    func testBoxesRoundedByTheirClip() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Column(verticalArrangement: Arrangement.spacedBy(6)) {
                        Box(Modifier.size(360, 100).clip(RoundedCornerShape(8)).background(Color(0.1, 0.4, 0.9))) {
                            Text("Rounded by its clip", modifier: Modifier.padding(12))
                            Box(Modifier.offset(x: -10, y: 70).size(60, 60).background(Color(1, 0.8, 0)))
                        }
                        Box(Modifier.size(360.4, 80.3).clip(RoundedCornerShape(20)).background(Color(0.9, 0.2, 0.3)))
                        Box(Modifier.size(360, 80).clip(CircleShape).background(Color(0.2, 0.6, 0.3, 0.5)))
                        Box(Modifier.size(360, 80).graphicsLayer { $0.alpha = 0.6; $0.clip = true; $0.shape = RoundedCornerShape(16) }.background(Color(0.2, 0.2, 0.7)))
                        Box(Modifier.size(360, 80).clip(RoundedCornerShape(16)).padding(horizontal: 10).background(Color(0.6, 0.2, 0.7)))
                        Box(Modifier.size(100, 40).clip(RoundedCornerShape(10)).background(Color(0.3, 0.3, 0.3)))
                    }
                }
            }
            try assertPartsLookAsOneQuad(t, hidden: 2)
        }
    }

    func testUnequalCornerRadii() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Column(verticalArrangement: Arrangement.spacedBy(9.3)) {
                        Box(Modifier.size(360.3, 140).background(Color(0.1, 0.4, 0.9),
                                shape: RoundedCornerShape(topStart: 4, topEnd: 40, bottomEnd: 0, bottomStart: 24)))
                        Box(Modifier.size(360, 140).background(Color(0.9, 0.2, 0.3),
                                shape: AbsoluteRoundedCornerShape(topLeft: 40, topRight: 0, bottomRight: 32, bottomLeft: 2)))
                        Box(Modifier.size(150, 100).background(Color(0.2, 0.6, 0.3, 0.5),
                                shape: RoundedCornerShape(topStart: 30, topEnd: 2, bottomEnd: 20, bottomStart: 0)))
                    }
                }
            }
            try assertPartsLookAsOneQuad(t, hidden: 3)
        }
    }

    func testCutCorners() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Column(verticalArrangement: Arrangement.spacedBy(9.3)) {
                        Box(Modifier.size(360.3, 140).background(Color(0.1, 0.4, 0.9), shape: CutCornerShape(30)))
                        Box(Modifier.size(360, 140).background(Color(0.9, 0.2, 0.3),
                                shape: CutCornerShape(topStart: 4, topEnd: 40, bottomEnd: 0, bottomStart: 24)))
                        Box(Modifier.size(360, 140).background(Color(0.2, 0.6, 0.3), shape: AbsoluteCutCornerShape(topLeft: 36, bottomRight: 12)))
                        Box(Modifier.size(150, 100).background(Color(0.3, 0.3, 0.3, 0.5), shape: CutCornerShape(30)))
                    }
                }
            }
            try assertPartsLookAsOneQuad(t, hidden: 4)
        }
    }

    func testRadiusPastHalfTheBox() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Column(verticalArrangement: Arrangement.spacedBy(9.3)) {
                        Box(Modifier.size(360.3, 120).background(Color(0.1, 0.4, 0.9), cornerRadius: 500))
                        Box(Modifier.size(120, 200).background(Color(0.9, 0.2, 0.3), cornerRadius: 90))
                        Box(Modifier.size(360, 120).drawBehind { s in s.drawRoundRect(Color(0.2, 0.6, 0.3), cornerRadius: 500) })
                        Box(Modifier.size(100, 100).background(Color(0.3, 0.3, 0.3, 0.5), cornerRadius: 70))
                    }
                }
            }
            try assertPartsLookAsOneQuad(t, hidden: 1)
        }
    }

    func testMirroredLayers() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Column(verticalArrangement: Arrangement.spacedBy(9.3)) {
                        Box(Modifier.size(360.3, 140).graphicsLayer { $0.scaleX = -1 }.background(Color(0.1, 0.4, 0.9),
                                shape: RoundedCornerShape(topStart: 4, topEnd: 40, bottomEnd: 0, bottomStart: 24)))
                        Box(Modifier.size(360, 140).graphicsLayer { $0.scaleX = -1; $0.scaleY = -1 }
                                .background(Color(0.9, 0.2, 0.3), shape: CutCornerShape(topStart: 30)))
                        Box(Modifier.size(150, 100).graphicsLayer { $0.scaleX = -1 }.background(Color(0.2, 0.6, 0.3, 0.5), cornerRadius: 20))
                    }
                }
            }
            try assertPartsLookAsOneQuad(t, hidden: 3)
        }
    }

    /// The rounded clip goes to the stencil, so the children have no clip of their own and may hide what is under them.
    func testOpaqueBoxesUnderAStencilClip() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Box(Modifier.offset(x: 40, y: 40).size(300, 420).graphicsLayer { $0.clip = true; $0.shape = RoundedCornerShape(80) }) {
                        Column {
                            Box(Modifier.graphicsLayer { $0.translationX = -20 }.size(360, 200).background(Color(0.1, 0.4, 0.9)))
                            Box(Modifier.graphicsLayer { $0.translationX = 20 }.size(360, 240).background(Color(0.9, 0.2, 0.3), cornerRadius: 24))
                        }
                    }
                }
            }
            try assertPartsLookAsOneQuad(t, hidden: 3, stencil: true)
        }
    }

    func testBlendModesOverALargeOpaqueBox() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Box(Modifier.offset(x: 10, y: 10).size(360, 600).background(Color(0.3, 0.7, 0.9)))
                    Box(Modifier.offset(x: 30, y: 30).size(320, 180).drawBehind { s in
                        s.drawRect(Color(0.9, 0.8, 0.2), blendMode: .multiply)
                    })
                    Box(Modifier.offset(x: 30, y: 230).size(320, 180).drawBehind { s in
                        s.drawRoundRect(Color(0.5, 0.2, 0.6), cornerRadius: 24, blendMode: .difference)
                    })
                    Box(Modifier.offset(x: 30, y: 430).size(320, 160).graphicsLayer { $0.blendMode = .multiply }
                            .background(Color(0.8, 0.4, 0.4), cornerRadius: 16))
                }
            }
            try assertPartsLookAsOneQuad(t, hidden: 2)
        }
    }

    /// Gradients are drawn in parts but hide nothing; a stroked border stays one quad.
    func testGradientsAndBordersOnLargeBoxes() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Column(verticalArrangement: Arrangement.spacedBy(9.3)) {
                        Box(Modifier.size(360.3, 140).background(Brush.verticalGradient([Color(1, 0, 0), Color(0, 0, 1)]),
                                shape: RoundedCornerShape(24)))
                        Box(Modifier.size(360, 140).background(Brush.horizontalGradient([Color(0, 1, 0), Color(0, 0, 1, 0.2)])))
                        Box(Modifier.size(360, 140).border(6, Color(0.1, 0.1, 0.1), shape: RoundedCornerShape(20)))
                        Box(Modifier.size(360, 140).background(Color(0.9, 0.8, 0.2), cornerRadius: 20)
                                .border(9.5, Color(0.2, 0.1, 0.6, 0.6), shape: RoundedCornerShape(20)))
                    }
                }
            }
            try assertPartsLookAsOneQuad(t, hidden: 2)
        }
    }

    func testGlassOverALargeOpaqueBox() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Box(Modifier.offset(x: 20, y: 20).size(350, 300).background(Color(0.2, 0.5, 0.9), cornerRadius: 24))
                    Box(Modifier.offset(x: 0, y: 250).size(390, 140).background(Color(0.9, 0.3, 0.1)))
                    Box(Modifier.offset(x: 80, y: 220).size(220, 90).glassEffect()) {}
                }
            }
            let view = try XCTUnwrap(t.view)
            view.renderer.countPasses()
            try assertPartsLookAsOneQuad(t, hidden: 3)
            XCTAssertGreaterThan(view.lastGlassPasses, 0, "the glass read what is under it")
        }
    }

    func testPartsEncodedInParallel() throws {
        let split = MetalRenderer.splitsRects
        defer { MetalRenderer.splitsRects = split }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.size(390, 640).background(Color(1, 1, 1)).testTag("root")) {
                    Column {
                        for row in 0..<4 {
                            Box(Modifier.graphicsLayer { $0.translationX = 0 }.size(380, 150)
                                    .background(Color(Float(row) / 4, 0.5, 0.8), cornerRadius: 20)) {
                                Row {
                                    for col in 0..<12 {
                                        Box(Modifier.graphicsLayer { $0.translationX = 0 }.size(25, 25)
                                                .background(Color(Float(col) / 12, 0.3, 0.2), cornerRadius: 6))
                                    }
                                }
                            }
                        }
                    }
                }
            }
            try assertPartsLookAsOneQuad(t, hidden: 5, threshold: 8)
        }
    }

    /// Draws the node "root" as one quad a shape, then in parts, and compares. `hidden`: at least so many large opaque shapes
    /// get draws of their own. `stencil`: child layers are clipped by the stencil. `threshold`: encoded in parallel from so many commands.
    /// Boxes on whole pixels have no soft edge and are one draw; those between pixels keep theirs.
    func testBoxesOnWholePixels() throws {
        let cuts = MetalRenderer.cutsSquareBoxes
        defer { MetalRenderer.cutsSquareBoxes = cuts }
        try runComposeUiTest(size: CGSize(width: 390, height: 640)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize().background(Color(1, 1, 1)).testTag("root")) {
                    Column {
                        for i in 0..<4 {
                            Box(Modifier.size(300, 34).background(i % 2 == 0 ? Color(0.95, 0.9, 0.97) : Color(0.3, 0.4, 0.8))) { Text("Row \(i)") }
                        }
                    }
                    Box(Modifier.offset(x: 20.2, y: 180.7).size(200.4, 70).background(Color(0.8, 0.2, 0.2)))
                    Box(Modifier.offset(x: 20, y: 270).size(200, 70).graphicsLayer { $0.scaleX = 1.013 }.background(Color(0.2, 0.6, 0.2)))
                    Box(Modifier.offset(x: 20, y: 360).size(300, 90).clip(RoundedCornerShape(20))) {
                        Box(Modifier.offset(x: 10, y: 10).size(280, 70).background(Color(0.9, 0.7, 0.1)))
                    }
                    Box(Modifier.offset(x: 300, y: 470).size(200, 100).background(Color(0.1, 0.1, 0.1)))      // past the edge of the view
                    Box(Modifier.offset(x: 20, y: 470).size(200, 100).background(Color(0.1, 0.5, 0.9), cornerRadius: 12))
                }
            }
            let view = try XCTUnwrap(t.view)
            MetalRenderer.cutsSquareBoxes = false
            let framed = try pixels(UIImage(cgImage: try XCTUnwrap(view.captureImage()))), calls = view.renderer.lastDrawCalls
            MetalRenderer.cutsSquareBoxes = true
            XCTAssertEqual(try pixels(UIImage(cgImage: try XCTUnwrap(view.captureImage()))), framed)
            XCTAssertLessThanOrEqual(view.renderer.lastDrawCalls, calls - 4, "a row is one draw")
        }
    }

    /// A background over all of the view becomes the colour the target is cleared to: the same picture, one shape less to fill.
    func testTheBackgroundIsThePaper() throws {
        let takes = FrameBuilder.takesPaper
        defer { FrameBuilder.takesPaper = takes }
        let backgrounds: [(String, Modifier, Bool)] = [
            ("plain", Modifier.background(Color(0.93, 0.31, 0.62)), true),
            ("two, the last is seen", Modifier.background(Color(1, 0, 0)).background(Color(0.2, 0.71, 0.4)), true),
            ("see-through", Modifier.background(Color(0.2, 0.7, 0.4, 0.5)), false),
            ("a see-through one over it", Modifier.background(Color(0.2, 0.7, 0.4)).background(Color(0, 0, 0, 0.3)), true),
            ("round corners", Modifier.background(Color(0.2, 0.7, 0.4), cornerRadius: 30), false),
            ("not to the edge", Modifier.padding(1).background(Color(0.2, 0.7, 0.4)), false),
            ("moved", Modifier.graphicsLayer { $0.translationX = 3 }.background(Color(0.2, 0.7, 0.4)), false),
            ("faded", Modifier.graphicsLayer { $0.alpha = 0.6 }.background(Color(0.2, 0.7, 0.4)), false),
            ("gradient", Modifier.background(Brush.verticalGradient([Color(1, 0, 0), Color(0, 0, 1)])), false),
        ]
        for (name, background, taken) in backgrounds {
            try runComposeUiTest(size: CGSize(width: 200, height: 300)) { t in
                try t.setContent {
                    Box(Modifier.fillMaxSize().then(background).testTag("root")) {
                        Text("Words", modifier: Modifier.offset(x: 20, y: 40))
                        Box(Modifier.offset(x: 30, y: 90).size(100, 60).background(Color(0, 0, 0, 0.4), cornerRadius: 12))
                    }
                }
                let view = try XCTUnwrap(t.view), scale = view.contentScaleFactor
                let size = CGSize(width: view.bounds.width * scale, height: view.bounds.height * scale)
                FrameBuilder.takesPaper = false
                let drawn = try pixels(UIImage(cgImage: try XCTUnwrap(view.captureImage())))
                FrameBuilder.takesPaper = true
                XCTAssertEqual(try pixels(UIImage(cgImage: try XCTUnwrap(view.captureImage()))), drawn, name)
                let frame = view.frameBuilder.build(root: view.rootNode, scale: scale, viewportPx: size, takesPaper: true)
                XCTAssertEqual(frame.paper != nil, taken, name)
            }
        }
    }

    private func assertPartsLookAsOneQuad(_ t: ComposeUiTest, hidden: Int, stencil: Bool = false, threshold: Int? = nil,
                                          file: StaticString = #filePath, line: UInt = #line) throws {
        let view = try XCTUnwrap(t.view)
        let forced = view.frameBuilder.forceStencilClips, least = view.renderer.parallelEncodeThreshold
        defer { view.frameBuilder.forceStencilClips = forced; view.renderer.parallelEncodeThreshold = least }
        if stencil { view.frameBuilder.forceStencilClips = true }
        if let threshold { view.renderer.parallelEncodeThreshold = threshold }
        MetalRenderer.splitsRects = false
        let whole = try pixels(try t.onNodeWithTag("root").captureToImage())
        let calls = view.renderer.lastDrawCalls
        if threshold != nil { XCTAssertGreaterThan(view.renderer.lastParallelChunks, 1, "encoded in chunks", file: file, line: line) }
        MetalRenderer.splitsRects = true
        let parts = try pixels(try t.onNodeWithTag("root").captureToImage())
        XCTAssertGreaterThanOrEqual(view.renderer.lastDrawCalls - calls, hidden, "the large opaque ones got draws of their own",
                                    file: file, line: line)
        if threshold != nil { XCTAssertGreaterThan(view.renderer.lastParallelChunks, 1, "encoded in chunks", file: file, line: line) }
        XCTAssertEqual(whole.count, parts.count, file: file, line: line)
        var most = 0, differ = 0
        for (a, b) in zip(whole, parts) where a != b {
            differ += 1
            most = max(most, abs(Int(a) - Int(b)))
        }
        XCTAssertLessThanOrEqual(most, 1, "\(differ) of \(whole.count) values differ", file: file, line: line)
        XCTAssertLessThan(differ, whole.count / 1000, file: file, line: line)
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
#endif
