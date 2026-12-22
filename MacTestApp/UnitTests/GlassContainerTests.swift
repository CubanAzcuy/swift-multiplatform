import XCTest
@testable import MetalCompose

/// GlassEffectContainer: which shapes become one, and where shapes come from and go.
@MainActor
final class GlassContainerTests: XCTestCase {
    private func piece(_ x: CGFloat, _ glass: Glass = .regular, alpha: Float = 1) -> GlassContainerState.Piece {
        .init(rect: CGRect(x: x, y: 0, width: 40, height: 40), glass: glass, shape: .capsule, alpha: alpha, interaction: nil)
    }
    private func counts(_ p: [GlassContainerState.Piece], _ spacing: CGFloat) -> [Int] {
        GlassContainerState.groups(p, spacing: spacing).map(\.count).sorted()
    }

    func testShapesGroupByGap() {
        XCTAssertEqual(counts([piece(0), piece(50), piece(100)], 10), [3], "chained by neighbours")
        XCTAssertEqual(counts([piece(0), piece(50), piece(111)], 10), [1, 2])
        XCTAssertEqual(counts([piece(0), piece(50)], 0), [1, 1])
        XCTAssertEqual(counts([piece(0), piece(45, .clear)], 10), [1, 1], "different materials never merge")
        XCTAssertEqual(counts([piece(0), piece(45, .regular.tint(.red))], 10), [2], "different tints do")
        XCTAssertEqual(counts((0..<11).map { piece(CGFloat($0) * 45) }, 10), [3, 8], "one draw takes 8 shapes")
    }

    private func draw(_ t: ComposeUiTest) throws { _ = try t.onRoot().captureToImage() }

    func testUnionIsOneShapeOverItsMembers() throws {
        var state: GlassContainerState?
        try runComposeUiTest { t in
            try t.setContent {
                GlassEffectContainer(spacing: 4) {
                    state = LocalGlassContainer.current
                    Row(spacing: 30) {
                        Box(Modifier.size(40).glassEffect().glassEffectUnion(id: 1, namespace: "n"))
                        Box(Modifier.size(40).glassEffect().glassEffectUnion(id: 1, namespace: "n"))
                        Box(Modifier.size(40).glassEffect())
                    }
                }
            }
            try self.draw(t)
            let p = try XCTUnwrap(state).pieces()
            XCTAssertEqual(p.count, 2)
            XCTAssertEqual(p[0].rect.width, 110, accuracy: 0.5)
            XCTAssertEqual(p[1].rect.width, 40, accuracy: 0.5)
        }
    }

    /// A shape that appears grows out of its neighbour, and flows back into it when it goes.
    func testShapeFlowsOutOfItsNeighbourAndBack() throws {
        var state: GlassContainerState?
        let more = mutableStateOf(false)
        try runComposeUiTest { t in
            try t.setContent {
                GlassEffectContainer(spacing: 20) {
                    state = LocalGlassContainer.current
                    Row(spacing: 10) {
                        Box(Modifier.size(40).glassEffect())
                        if more.value { Box(Modifier.size(40).glassEffect()) }
                    }
                }
            }
            try self.draw(t)
            let s = try XCTUnwrap(state), home = try XCTUnwrap(s.pieces().first).rect
            XCTAssertEqual(s.pieces().count, 1)

            t.mainClock.autoAdvance = false
            more.value = true
            t.mainClock.advanceTimeBy(48); try self.draw(t)
            let early = try XCTUnwrap(s.pieces().last).rect
            XCTAssertEqual(s.pieces().count, 2)
            XCTAssertLessThan(early.minX, home.maxX, "starts at the neighbour, not at its own place")
            t.mainClock.advanceTimeBy(3000); try self.draw(t)
            XCTAssertEqual(try XCTUnwrap(s.pieces().last).rect.minX, home.maxX + 10, accuracy: 0.5)

            more.value = false
            t.mainClock.advanceTimeBy(100); try self.draw(t)
            XCTAssertEqual(s.pieces().count, 2, "still flowing back")
            XCTAssertLessThan(try XCTUnwrap(s.pieces().last).rect.minX, home.maxX + 10)
            t.mainClock.advanceTimeBy(3000); try self.draw(t)
            XCTAssertEqual(s.pieces().count, 1)
        }
    }

    /// Same ID: the old shape turns into the new one, wherever that is.
    func testSameIDHandsTheShapeOver() throws {
        var state: GlassContainerState?
        let right = mutableStateOf(false)
        try runComposeUiTest { t in
            try t.setContent {
                GlassEffectContainer(spacing: 4) {
                    state = LocalGlassContainer.current
                    Box(Modifier.size(300, 60)) {
                        if right.value { Box(Modifier.offset(x: 200).size(60).glassEffect().glassEffectID("a", in: "n")) }
                        else { Box(Modifier.size(40).glassEffect().glassEffectID("a", in: "n")) }
                    }
                }
            }
            try self.draw(t)
            let s = try XCTUnwrap(state)
            t.mainClock.autoAdvance = false
            right.value = true
            t.mainClock.advanceTimeBy(48); try self.draw(t)
            XCTAssertEqual(s.pieces().count, 1)
            XCTAssertLessThan(try XCTUnwrap(s.pieces().first).rect.minX, 120, "on its way from the old place")
            t.mainClock.advanceTimeBy(3000); try self.draw(t)
            XCTAssertEqual(try XCTUnwrap(s.pieces().first).rect.width, 60, accuracy: 0.5)
        }
    }

    /// Light glass turns dark over dark grays and dark glass light over near white, each with some reluctance.
    func testToneFollowsTheBackdrop() throws {
        try runComposeUiTest { t in
            var tones: [GlassTone] = []
            try t.setContent {
                let scope = rememberCoroutineScope()
                tones = remember { [GlassTone(darkMode: false, scope: scope), GlassTone(darkMode: true, scope: scope)] }
            }
            let (day, night) = (tones[0], tones[1])
            func gray(_ v: Float) -> Float { GlassProbe.luminance(SIMD3(v, v, v)) }
            day.update(gray(0.5)); XCTAssertTrue(day.isLight.value)
            day.update(gray(0.3)); XCTAssertTrue(day.isLight.value)
            day.update(gray(0.2)); XCTAssertFalse(day.isLight.value)
            day.update(gray(0.447)); XCTAssertFalse(day.isLight.value, "black, then mid gray: stays dark")
            day.update(gray(1)); XCTAssertTrue(day.isLight.value)
            night.update(gray(0.8)); XCTAssertFalse(night.isLight.value)
            night.update(gray(0.9)); XCTAssertTrue(night.isLight.value)
            night.appearance(darkMode: false); night.update(gray(0.5)); XCTAssertTrue(night.isLight.value)
        }
    }

    /// The whole way: the renderer measures the backdrop, then the button's glass and label switch.
    func testGlassButtonTurnsDarkOverBlack() throws {
        try XCTSkipUnless(CupertinoMetrics.isGlass, "Liquid Glass is iOS 26 only")
        try runComposeUiTest { t in
            try t.setContent {
                ComposeTheme(colorScheme: ColorScheme.resolve(UITraitCollection(userInterfaceStyle: .light))) {
                    Box(Modifier.size(160).background(Color(0, 0, 0)).testTag("box"), contentAlignment: .center) { Button("Glass", style: .glass) {} }
                }
            }
            func brightest() throws -> Int {
                let img = try t.onNodeWithTag("box").captureToImage().cgImage!
                var px = [UInt8](repeating: 0, count: img.width * img.height * 4)
                CGContext(data: &px, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: img.width * 4,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                    .draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
                return stride(from: 0, to: px.count, by: 4).map { Int(px[$0]) }.max() ?? 0
            }
            _ = try brightest()                                   // this drawing measures the backdrop
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            try t.waitForIdle()
            XCTAssertGreaterThan(try brightest(), 230, "a white label on dark glass, also in light mode")
        }
    }
}
