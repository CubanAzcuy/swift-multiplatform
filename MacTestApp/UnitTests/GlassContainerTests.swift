import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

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

    func testBlurIsTheCallersChoice() {
        let box = CGRect(x: 0, y: 0, width: 80, height: 40)
        func blur(_ g: Glass) -> CGFloat { g.spec(rect: box, shape: .capsule, dark: false, contrast: 0).blur }
        XCTAssertEqual(blur(.regular), 4); XCTAssertEqual(blur(.clear), 2.5)
        XCTAssertEqual(blur(.regular.blur(12).interactive()), 12); XCTAssertEqual(blur(.clear.blur(0)), 0)
        XCTAssertEqual(blur(.regular.blur(-3)), 0); XCTAssertEqual(blur(.regular.blur(90)), 25)
        XCTAssertNotEqual(Glass.regular, .regular.blur(12))
    }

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

    /// A centered menu closing: its shapes shrink into the button, which glides to its new place, and nothing comes out on the other side.
    func testAClosingMenuFlowsIntoItsButton() throws {
        var state: GlassContainerState?
        let open = mutableStateOf(true)
        try runComposeUiTest { t in
            try t.setContent {
                Box(Modifier.size(300, 100), contentAlignment: .center) {
                    GlassEffectContainer(spacing: 24) {
                        state = LocalGlassContainer.current
                        Row(spacing: 12) {
                            Box(Modifier.size(52).glassEffect().glassEffectID("plus", in: "n"))
                            if open.value {
                                for i in 0..<2 { key(i) { Box(Modifier.size(44).glassEffect().glassEffectID(i, in: "n")) { Text("\(i)") } } }
                            }
                        }
                    }
                }
            }
            try self.draw(t)
            let s = try XCTUnwrap(state)
            t.mainClock.autoAdvance = false
            func plus() throws -> CGRect { try XCTUnwrap(s.entries.first { $0.id?.id == AnyHashable("plus") }?.shown) }
            let before = try plus().midX
            open.value = false
            t.mainClock.advanceTimeBy(32); try self.draw(t)
            XCTAssertEqual(try plus().midX, before, accuracy: 25, "glides, doesn't jump")
            let gone = s.entries.filter(\.leaving)
            XCTAssertEqual(gone.count, 2)
            XCTAssertTrue(gone.allSatisfy { $0.parent?.id?.id == AnyHashable("plus") }, "both shrink into the shape that stays")
            for e in gone {
                let content = try XCTUnwrap(e.content, "what's on the shape is still drawn")
                XCTAssertFalse(content.segments.isEmpty)
                XCTAssertGreaterThan(content.resolvedProps().alpha, 0.3)
            }
            var last = before - 0.01, widest: CGFloat = 45
            for _ in 0..<60 {
                t.mainClock.advanceTimeBy(16); try self.draw(t)
                let home = try plus()
                XCTAssertGreaterThanOrEqual(home.midX, last - 0.5, "no swinging back"); last = home.midX
                for e in s.entries where e.leaving {
                    let r = try XCTUnwrap(e.shown)
                    XCTAssertGreaterThanOrEqual(r.midX, home.midX - 0.5, "came out on the other side")
                    XCTAssertLessThanOrEqual(r.width, widest + 0.5, "shrinks"); widest = max(r.width, 1)
                }
                widest = s.entries.filter(\.leaving).compactMap { $0.shown?.width }.max() ?? 1
            }
            t.mainClock.advanceTimeBy(2000); try self.draw(t)
            XCTAssertEqual(s.pieces().count, 1)
            XCTAssertEqual(try plus().midX, 150, accuracy: 0.5)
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

    /// Settings › Liquid Glass reaches all glass but `.clear`, colours keep their hue, and a drawing follows a change by itself.
    func testGlassFollowsTheSystemSetting() throws {
        let d = try XCTUnwrap(UserDefaults(suiteName: "mc.test.glass")); d.removePersistentDomain(forName: "mc.test.glass"); defer { d.removePersistentDomain(forName: "mc.test.glass") }
        XCTAssertEqual(SystemGlassSetting.value(in: d, slider: false), 0); XCTAssertEqual(SystemGlassSetting.value(in: d, slider: true), 0)
        d.set(1, forKey: "UIViewGlassLegibilitySetting"); XCTAssertEqual(SystemGlassSetting.value(in: d, slider: false), 1)
        for (stored, want) in [(0.0, Float(-1)), (0.5, 0), (0.75, 0.5), (1, 1), (7, 1)] {
            d.set(stored, forKey: "UIViewGlassTintAmount"); XCTAssertEqual(SystemGlassSetting.value(in: d, slider: true), want, accuracy: 0.001)
        }
        d.set("odd", forKey: "UIViewGlassTintAmount"); XCTAssertEqual(SystemGlassSetting.value(in: d, slider: true), 0)
        d.set(0.8, forKey: SystemGlassSetting.macSlider); XCTAssertEqual(SystemGlassSetting.value(in: d, slider: true, key: SystemGlassSetting.macSlider), 0.6, accuracy: 0.001)

        let was = LiquidGlass.tinting; defer { LiquidGlass.tinting = was }
        let box = CGRect(x: 0, y: 0, width: 80, height: 40)
        func tint(_ g: Glass, dark: Bool = false) -> Color { LiquidGlass.apply(to: g.spec(rect: box, shape: .capsule, dark: dark, contrast: 0)).tint }
        LiquidGlass.tinting = 0
        let plain = tint(.regular), night = tint(.regular, dark: true), clear = tint(.clear), red = tint(.regular.tint(Color(1, 0, 0)))
        LiquidGlass.tinting = 1
        let mac = LiquidGlass.macSlider
        XCTAssertEqual(tint(.regular).alpha, mac ? 0.75 : 0.79, accuracy: 0.01); XCTAssertEqual(tint(.regular).red, 1, accuracy: 0.01)
        XCTAssertEqual(tint(.regular, dark: true).alpha, mac ? 1 - (1 - night.alpha) / 2 : 0.685, accuracy: 0.01); XCTAssertLessThan(tint(.regular, dark: true).red, mac ? night.red : 0.05)
        XCTAssertEqual(tint(.clear), clear)
        XCTAssertGreaterThan(tint(.regular.tint(Color(1, 0, 0))).alpha, red.alpha); XCTAssertEqual(tint(.regular.tint(Color(1, 0, 0))).green, 0)
        LiquidGlass.tinting = -1
        XCTAssertLessThan(tint(.regular).alpha, plain.alpha); XCTAssertEqual(tint(.regular, dark: true).alpha, night.alpha, accuracy: 0.001)
        // Light glass of macOS 27 over black and white, at 0, 1/2, 3/4 and 1 of its slider.
        for (t, black) in [(Float(-1), Float(102)), (0, 133), (0.5, 156), (1, 179)] {
            let c = LiquidGlass.veil(Color(1, 1, 1, 133 / 255), t, dark: false, tone: -1, mac: true)
            XCTAssertEqual(c.alpha * c.red * 255, black, accuracy: 3, "\(t)"); XCTAssertEqual(c.red, 1, accuracy: 0.001)
        }
        let deep = LiquidGlass.veil(Color(0.3, 0.3, 0.3, 0.42), 1, dark: true, tone: -1, mac: true)
        XCTAssertEqual(deep.red * deep.alpha, 0.126, accuracy: 0.001, "as bright over black as before"); XCTAssertEqual(deep.alpha, 0.71, accuracy: 0.001)

        let reduce = LiquidGlass.reduced.value; defer { LiquidGlass.reduced.value = reduce }
        LiquidGlass.reduced.value = true                       // Reduce Transparency outweighs it and covers `.clear`, too
        XCTAssertEqual(tint(.regular).alpha, 0.98, accuracy: 0.001); XCTAssertEqual(tint(.regular, dark: true).alpha, 0.98, accuracy: 0.001)
        XCTAssertEqual(tint(.clear).alpha, 0.5, accuracy: 0.001); XCTAssertEqual(tint(.regular.tint(Color(1, 0, 0))).alpha, 1)
        LiquidGlass.reduced.value = false
        // A dark bar keeps its body, 25 of 255 over black; under Reduce Transparency it is 20 like all dark glass.
        var bar = GlassSpec(rect: box, radii: .zero, tint: Color(0.131, 0.131, 0.133, 0.75), dark: true); bar.isBar = true
        for (t, reduced) in [(Float(1), false), (0, true)] {
            LiquidGlass.tinting = t; LiquidGlass.reduced.value = reduced
            let c = LiquidGlass.apply(to: bar).tint
            XCTAssertEqual(c.red * c.alpha, reduced ? 0.0784 : 0.131 * 0.75, accuracy: 0.001); XCTAssertGreaterThan(c.alpha, 0.75)
        }
        LiquidGlass.reduced.value = false

        LiquidGlass.tinting = 0
        try runComposeUiTest { t in
            var draws = 0
            try t.setContent {
                Box(Modifier.size(80).drawBehind { s in draws += 1; s.drawGlass(Glass.regular.spec(rect: box, shape: .capsule, dark: false, contrast: 0)) })
            }
            try self.draw(t)
            let before = draws
            LiquidGlass.tinting = 1
            t.mainClock.advanceTimeByFrame(); try self.draw(t)
            XCTAssertGreaterThan(draws, before, "drawn again when the setting changes")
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
            let reduce = LiquidGlass.reduced.value; defer { LiquidGlass.reduced.value = reduce }
            LiquidGlass.reduced.value = true
            day.update(gray(0)); XCTAssertTrue(day.isLight.value, "Reduce Transparency: keeps to the appearance")
            LiquidGlass.reduced.value = false
            day.update(gray(0)); XCTAssertFalse(day.isLight.value)
        }
    }

    /// The whole way: the renderer measures the backdrop, then the button's glass and label switch.
    func testGlassButtonTurnsDarkOverBlack() throws {
        try XCTSkipUnless(CupertinoMetrics.isGlass, "Liquid Glass is iOS 26 only")
        try runComposeUiTest { t in
            try t.setContent {
                ComposeTheme(colorScheme: ColorScheme.resolve(UITraitCollection(userInterfaceStyle: .light))) {
                    Box(Modifier.size(160).background(Color(0, 0, 0)).testTag("box"), contentAlignment: .center) {
                        // On a Mac the label stays dark there, as Apple's.
                        CompositionLocalProvider(LocalControlLook.provides(.iOS)) { Button("Glass", style: .glass) {} }
                    }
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
