import XCTest

/// Performs the same drag on the Compose control and on the UIKit control of the Compare screen, one after the
/// other, so a screen recording (`xcrun simctl io <id> recordVideo`) shows both lenses under identical touches.
final class CompareGlassUITests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    /// For the steps that only film or print: they assert nothing, so a default run lists them as skipped.
    private func filmOnly() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MC_FILM"] == "1", "films only on request (MC_FILM=1)")
    }

    private func launch(light: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "compare", "MC_NOPANEL": "1", "MC_LIGHT": light ? "1" : "0"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Switch"].waitForExistence(timeout: 20))
        return app
    }

    /// A point in the row titled `row`: `fx` 0...1 across the Compose (left) or UIKit (right) column.
    private func point(_ app: XCUIApplication, _ row: String, native: Bool, _ fx: CGFloat, dy: CGFloat = 0) -> XCUICoordinate {
        let label = app.staticTexts[row].firstMatch.frame
        let w = app.frame.width, col = (w - 40 - 28 - 33) / 2
        let x = 20 + 14 + (native ? col + 33 : 0) + col * fx
        return app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: label.maxY + 6 + 12 + 16 + dy))
    }

    private func drag(_ app: XCUIApplication, _ row: String, from: CGFloat, to: CGFloat, dy: CGFloat = 0, speed: XCUIGestureVelocity) {
        for native in [false, true] {
            point(app, row, native: native, from).press(forDuration: 0.35, thenDragTo: point(app, row, native: native, to, dy: dy),
                                                       withVelocity: speed, thenHoldForDuration: 0.8)
        }
    }

    func testSegmentedDrags() {
        let app = launch()
        // The two share their value: each drag starts on the segment the last one left selected.
        for (native, from, to) in [(false, 0.5, 1.15), (true, 0.83, 0.17), (false, 0.17, 0.83), (true, 0.83, 0.5), (true, 0.5, 1.15)] as [(Bool, CGFloat, CGFloat)] {
            point(app, "Segmented control", native: native, from).press(forDuration: 0.35, thenDragTo: point(app, "Segmented control", native: native, to),
                                                                        withVelocity: 900, thenHoldForDuration: 1.2)
        }
        XCTAssertTrue(app.staticTexts["Segmented control"].exists)
    }

    /// Held, then dragged down off the control and across: both keep following the finger, and the page stays put.
    func testHeldDragsOffTheControl() {
        let app = launch()
        let before = app.staticTexts["Segmented control"].firstMatch.frame.minY
        for (row, from, to) in [("Segmented control", 0.5, 0.17), ("Slider", 0.42, 0.9)] as [(String, CGFloat, CGFloat)] {
            for native in [false, true] {
                point(app, row, native: native, from).press(forDuration: 0.35,
                    thenDragTo: point(app, row, native: native, to, dy: 110), withVelocity: 250, thenHoldForDuration: 0.8)
                XCTAssertEqual(app.staticTexts["Segmented control"].firstMatch.frame.minY, before, accuracy: 1,
                               "\(row), native \(native): the page scrolled")
            }
        }
    }

    /// Films the lens at rising speeds, then at rising distances above and below the control, to measure how far it
    /// stretches and how far it follows the finger up and down.
    func testLensSpeedAndHeight() throws {
        try filmOnly()
        let app = launch()
        let row = "Segmented control"
        for native in [false, true] {
            for speed in [150, 300, 600, 1000, 1800] as [CGFloat] {
                for (from, to) in [(0.17, 0.83), (0.83, 0.17)] as [(CGFloat, CGFloat)] {
                    point(app, row, native: native, from).press(forDuration: 0.3, thenDragTo: point(app, row, native: native, to),
                        withVelocity: XCUIGestureVelocity(rawValue: speed), thenHoldForDuration: 0.5)
                }
            }
        }
    }

    /// The same for the finger above and below the control. Starts on the selected part: a native control lifts only there.
    func testLensHeight() throws {
        try filmOnly()
        let app = launch()
        for (row, at) in [("Segmented control", 0.5), ("Slider", 0.42), ("Switch", 0.27)] as [(String, CGFloat)] {
            for native in [false, true] {
                for dy in [-120, -40, -15, 15, 40, 120] as [CGFloat] {
                    point(app, row, native: native, at).press(forDuration: 0.3,
                        thenDragTo: point(app, row, native: native, at, dy: dy), withVelocity: 300, thenHoldForDuration: 0.6)
                }
            }
        }
        XCTAssertTrue(app.staticTexts["Switch"].exists)
    }

    /// Films pressed states: an unselected segment (held, then dragged), slider and switch at rising speeds.
    func testLensPressAndSpeed() throws {
        try filmOnly()
        let app = launch()
        for native in [false, true] {
            point(app, "Segmented control", native: native, 0.17).press(forDuration: 1)          // unselected, held
            Thread.sleep(forTimeInterval: 0.6)
            point(app, "Segmented control", native: native, 0.83).press(forDuration: 0.4,          // unselected, dragged
                thenDragTo: point(app, "Segmented control", native: native, 0.5), withVelocity: 200, thenHoldForDuration: 0.5)
            Thread.sleep(forTimeInterval: 0.6)
            for speed in [200, 1000] as [CGFloat] {
                for (a, b) in [(0.42, 0.85), (0.85, 0.42)] as [(CGFloat, CGFloat)] {
                    point(app, "Slider", native: native, a).press(forDuration: 0.3, thenDragTo: point(app, "Slider", native: native, b),
                        withVelocity: XCUIGestureVelocity(rawValue: speed), thenHoldForDuration: 0.6)
                }
            }
            for (a, b) in [(0.27, 0.1), (0.13, 0.32)] as [(CGFloat, CGFloat)] {
                point(app, "Switch", native: native, a).press(forDuration: 0.3, thenDragTo: point(app, "Switch", native: native, b),
                    withVelocity: 600, thenHoldForDuration: 0.6)
            }
        }
    }

    /// Films the buttons: held, and the glass one dragged far outside to both sides.
    func testButtonPresses() throws { try filmOnly(); buttonPresses(light: false) }
    func testButtonPressesLight() throws { try filmOnly(); buttonPresses(light: true) }
    private func buttonPresses(light: Bool) {
        let app = launch(light: light)
        app.swipeUp(velocity: .slow)
        Thread.sleep(forTimeInterval: 2.5)
        for native in [false, true] {
            point(app, "Button", native: native, 0.2).press(forDuration: 1.2)
            Thread.sleep(forTimeInterval: 0.5)
            point(app, "Button (glass)", native: native, 0.2).press(forDuration: 1.2)
            Thread.sleep(forTimeInterval: 0.5)
        }
        for native in [false, true] {
            // Sideways: up or down, the page scrolls instead.
            for (x, dy) in [(-0.3, 0), (0.9, 0)] as [(CGFloat, CGFloat)] {
                point(app, "Button (glass)", native: native, 0.2).press(forDuration: 0.3,
                    thenDragTo: point(app, "Button (glass)", native: native, x, dy: dy), withVelocity: 500, thenHoldForDuration: 0.7)
            }
        }
    }

    /// Presses SwiftUI's glass buttons and ours with the same touches, side by side and at the same instant (`MC_IPAD=glass-press`),
    /// for a recording of the screen: Tools/glass-press-ipad.sh.
    @MainActor func testGlassPress() throws { try filmOnly(); try glassPress(light: false) }
    @MainActor func testGlassPressLight() throws { try filmOnly(); try glassPress(light: true) }
    @MainActor private func glassPress(light: Bool) throws {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_IPAD": "glass-press", "MC_NOPANEL": "1", "MC_LIGHT": light ? "1" : "0"]
        app.launch()
        Thread.sleep(forTimeInterval: 3)
        let size = app.frame.size
        for row in [0.3, 0.5, 0.7] as [CGFloat] {
            // A held press, then a tap.
            for seconds in [1.2, 0.08] {
                var touches = TouchSequence()
                for x in [0.25, 0.75] as [CGFloat] { touches.hold(CGPoint(x: size.width * x, y: size.height * row), at: 0, seconds: seconds) }
                try touches.play()
                Thread.sleep(forTimeInterval: 1.5)
            }
        }
    }

    func testSwitchAndSliderDrags() {
        let app = launch()
        drag(app, "Switch", from: 0.27, to: -0.25, speed: 400)
        func values() -> [String] { app.sliders.allElementsBoundByIndex.map { "\($0.value ?? "-")" } }
        let before = values()
        drag(app, "Slider", from: 0.42, to: 1.1, speed: 700)
        XCTAssertNotEqual(values(), before, "neither slider followed the finger")
    }

    func testGlassButtonDrags() {
        let app = launch()
        app.swipeUp(velocity: .slow)
        Thread.sleep(forTimeInterval: 2.5)
        drag(app, "Button (glass)", from: 0.25, to: -0.2, speed: 200)     // ends outside the button
        XCTAssertTrue(app.staticTexts["Button (glass)"].exists)
    }

    /// Double-tap, then drag the end handle; long-press and swipe. Screenshots are attached for each state.
    func testTextSelection() throws {
        try filmOnly()
        let app = launch()
        app.swipeUp(velocity: .fast); app.swipeUp(velocity: .fast)
        Thread.sleep(forTimeInterval: 1.5)
        func shot(_ name: String) {
            let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
        }
        for native in [false, true] {
            let side = native ? "native" : "ours"
            let word = point(app, "Selectable text", native: native, 0.3, dy: 0)
            word.doubleTap()
            Thread.sleep(forTimeInterval: 0.8); shot("text-double-\(side)")
            point(app, "Selectable text", native: native, 0.95, dy: 70).tap()          // clears
            Thread.sleep(forTimeInterval: 0.5)
            word.press(forDuration: 0.8, thenDragTo: point(app, "Selectable text", native: native, 0.8, dy: 44),
                       withVelocity: 120, thenHoldForDuration: 0.5)
            Thread.sleep(forTimeInterval: 0.6); shot("text-swipe-\(side)")
        }
        // Both fields share one value. The keyboard scrolls the page, so the fields are found by what they show.
        point(app, "Text field", native: true, 0.3, dy: 1).tap()
        app.typeText("Hello brave world")
        // The keyboard covers the row until the page is scrolled up.
        point(app, "Button", native: false, 0.9, dy: 30).press(forDuration: 0.05,
            thenDragTo: point(app, "Activity indicator", native: false, 0.9, dy: -60), withVelocity: 500, thenHoldForDuration: 0.3)
        for native in [false, true] {
            Thread.sleep(forTimeInterval: 1)
            shot("field-before-\(native ? "native" : "ours")")
            point(app, "Text field", native: native, 0.5, dy: 1).doubleTap()
            Thread.sleep(forTimeInterval: 1)
            shot("field-double-\(native ? "native" : "ours")")
        }
    }

    /// The shadow section in dark and light mode, switched with the button in the navigation bar.
    func testShadowSectionInBothAppearances() {
        let app = launch()
        for _ in 0..<4 { app.swipeUp(velocity: .fast) }
        let toggle = app.navigationBars.buttons["Light or dark"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        for mode in ["dark", "light"] {
            for surface in ["Black", "Gray", "White", "Colour"] {
                let segment = app.descendants(matching: .any)[surface].firstMatch
                XCTAssertTrue(segment.exists)
                segment.tap()
                Thread.sleep(forTimeInterval: 0.6)
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "shadows-\(mode)-\(surface)"; shot.lifetime = .keepAlways
                add(shot)
            }
            toggle.tap()
            Thread.sleep(forTimeInterval: 0.5)
        }
    }

    /// Two circles of glass at fixed distances, ours beside SwiftUI's.
    func testGlassBridges() {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "glass", "MC_GLASS_HALF": "both", "MC_NOPANEL": "1"]
        app.launch()
        Thread.sleep(forTimeInterval: 1)
        let target = app.staticTexts["glassEffectUnion"].firstMatch
        for _ in 0..<6 where !(target.exists && target.frame.minY < app.frame.height - 60) { app.swipeUp(velocity: .slow) }
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(target.exists && target.frame.minY < app.frame.height, "the page never reached glassEffectUnion")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "bridges"; shot.lifetime = .keepAlways
        add(shot)
    }

    /// Glass buttons over greys and hues, in both appearances.
    func testButtonsOverShades() throws {
        try filmOnly()
        for light in ["0", "1"] {
            let app = XCUIApplication()
            app.launchEnvironment = ["MC_SCREEN": "glass", "MC_GLASS_HALF": "both", "MC_NOPANEL": "1", "MC_LIGHT": light, "MC_SHADES": "1"]
            app.launch()
            Thread.sleep(forTimeInterval: 1)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "shades-\(light)"; shot.lifetime = .keepAlways
            add(shot)
        }
    }

    /// Selection inside a text field, ours then UIKit's: tap places the cursor, double-tap selects a word, its handles
    /// drag, long-press moves the cursor, triple-tap selects everything, typing replaces it.
    func testFieldSelection() throws {
        try filmOnly()
        let app = launch()
        app.swipeUp(velocity: .fast); app.swipeUp(velocity: .fast)
        Thread.sleep(forTimeInterval: 1.5)
        func shot(_ name: String) {
            Thread.sleep(forTimeInterval: 0.7)
            let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
        }
        point(app, "Text field", native: true, 0.3, dy: 1).tap()
        app.typeText("Hello brave world")
        point(app, "Button", native: false, 0.9, dy: 30).press(forDuration: 0.05,
            thenDragTo: point(app, "Activity indicator", native: false, 0.9, dy: -60), withVelocity: 500, thenHoldForDuration: 0.3)
        Thread.sleep(forTimeInterval: 1)
        for native in [false, true] {
            let side = native ? "native" : "ours", field = "Text field"
            point(app, field, native: native, 0.28, dy: 1).tap(); shot("f1-tap-\(side)")
            Thread.sleep(forTimeInterval: 0.5)
            point(app, field, native: native, 0.5, dy: 1).doubleTap(); shot("f2-double-\(side)")
            point(app, field, native: native, 0.61, dy: 16).press(forDuration: 0.1,
                thenDragTo: point(app, field, native: native, 0.93, dy: 16), withVelocity: 200, thenHoldForDuration: 0.3); shot("f3-end-handle-\(side)")
            point(app, field, native: native, 0.33, dy: -16).press(forDuration: 0.1,
                thenDragTo: point(app, field, native: native, 0.05, dy: -16), withVelocity: 200, thenHoldForDuration: 0.3); shot("f4-start-handle-\(side)")
            point(app, field, native: native, 0.95, dy: 1).tap(); shot("f5-tap-end-\(side)")
            point(app, field, native: native, 0.2, dy: 1).press(forDuration: 0.8,
                thenDragTo: point(app, field, native: native, 0.5, dy: 1), withVelocity: 150, thenHoldForDuration: 0.2); shot("f6-long-\(side)")
            point(app, field, native: native, 0.5, dy: 1).tripleTapHere(); shot("f7-triple-\(side)")
        }
    }

    /// Slow, fast, stop, and back and forth, held after each: how long the lens swings while moving and at rest.
    func testLensSettling() throws {
        try filmOnly()
        let app = launch()
        for native in [false, true] {
            for speed in [120, 1200] as [CGFloat] {
                for (a, b) in [(0.42, 0.75), (0.75, 0.42)] as [(CGFloat, CGFloat)] {
                    point(app, "Slider", native: native, a).press(forDuration: 0.4, thenDragTo: point(app, "Slider", native: native, b),
                        withVelocity: XCUIGestureVelocity(rawValue: speed), thenHoldForDuration: 1.6)
                }
            }
        }
    }

    /// Prints how far each thumb goes for a finger that moves by a known distance.
    func testSliderTravel() {
        let app = launch()
        let sliders = app.sliders.allElementsBoundByIndex
        XCTAssertFalse(sliders.isEmpty, "no sliders to read")
        var moved = false
        func values() -> String { sliders.map { "\($0.value ?? "-")" }.joined(separator: " ") }
        for speed in [100, 1200] as [CGFloat] {
            for (a, d) in [(0.5, 0.05), (0.5, 0.1), (0.5, 0.2), (0.5, 0.3), (0.5, 0.45)] as [(CGFloat, CGFloat)] {
                for native in [false, true] {
                    for sign in [1, -1] as [CGFloat] {
                        let before = values()
                        point(app, "Slider", native: native, a).press(forDuration: 0.25, thenDragTo: point(app, "Slider", native: native, a + d * sign),
                            withVelocity: XCUIGestureVelocity(rawValue: speed), thenHoldForDuration: 0.25)
                        if values() != before { moved = true }
                        print("TRAVEL native=\(native) speed=\(speed) d=\(d * sign) before=[\(before)] after=[\(values())]")
                    }
                }
            }
        }
        XCTAssertTrue(moved, "no drag moved any slider")
    }

    /// Our iOS 26 bars through the same steps as `testNativeReference`.
    func testBars() throws {
        let app = XCUIApplication()
        // The tabs are tapped at places measured on this screen.
        app.launch()
        try XCTSkipUnless(app.frame.size == CGSize(width: 402, height: 874), "made for a 402 x 874 screen")
        func open(_ tab: Int) {
            app.launchEnvironment = ["MC_SCREEN": "bars", "MC_NOPANEL": "1", "MC_BARS_TAB": "\(tab)"]
            app.launch(); Thread.sleep(forTimeInterval: 1.5)
        }
        func shot(_ name: String) {
            Thread.sleep(forTimeInterval: 0.8)
            let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
        }
        let c = { (y: CGFloat) in app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)) }
        open(1); shot("b-toolbar")
        open(2); shot("b-controls")
        open(0); shot("b-tabs-0")
        c(0.6).press(forDuration: 0.05, thenDragTo: c(0.35), withVelocity: 400, thenHoldForDuration: 0.4)
        shot("b-tabs-min")
        c(0.3).press(forDuration: 0.05, thenDragTo: c(0.7), withVelocity: 600, thenHoldForDuration: 0.4)
        shot("b-tabs-back")
        c(0.7).press(forDuration: 0.05, thenDragTo: c(0.3), withVelocity: 600, thenHoldForDuration: 0.4)
        app.coordinate(withNormalizedOffset: CGVector(dx: 52 / 402, dy: 822.0 / 874)).tap()
        shot("b-tabs-tapped")
        app.coordinate(withNormalizedOffset: CGVector(dx: 350 / 402, dy: 822.0 / 874)).tap()
        shot("b-tabs-search")
    }

    /// "The bottom quarter turns black": a color option, another tab, and back. Screenshots of the real layers.
    func testTintThenTabs() {
        for light in ["1"] {
            let app = XCUIApplication()
            app.launchEnvironment = ["MC_SCREEN": "cupertino", "MC_LIGHT": light, "MC_NOPANEL": "1"]
            app.launch()
            XCTAssertTrue(app.staticTexts["Accent Tint"].waitForExistence(timeout: 20))
            func shot(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = "tint\(light)-\(n)"; a.lifetime = .keepAlways; add(a) }
            // The bar's own label: the lowest element of that name.
            func tab(_ n: String) {
                let f = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", n)).allElementsBoundByIndex.map(\.frame).max { $0.midY < $1.midY }
                guard let f, f.midY > app.frame.height * 0.8 else { return XCTFail("no tab \(n)") }
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY)).tap()
            }
            let row = app.staticTexts["Accent Tint"].frame
            let list = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Selected'")).firstMatch.frame
            // How much of the screen's bottom quarter is black: the light look has next to none.
            func black() -> Double {
                guard let image = XCUIScreen.main.screenshot().image.cgImage else { XCTFail("no screenshot"); return 1 }
                let w = 40, h = 40
                var p = [UInt8](repeating: 0, count: w * h * 4)
                p.withUnsafeMutableBytes { bytes in
                    let c = CGContext(data: bytes.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                    c?.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
                }
                // A context's memory starts at the picture's top row.
                let dark = (w * h * 3 / 4..<w * h).filter { Int(p[$0 * 4]) + Int(p[$0 * 4 + 1]) + Int(p[$0 * 4 + 2]) < 30 }
                return Double(dark.count) / Double(w * h / 4)
            }
            for (i, other) in ["Controls", "Present", "More", "Controls"].enumerated() {
                // The first swatch is the selected one at the start; they are 35 pt apart.
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: list.midX + CGFloat(i + 1) * 35, dy: row.midY)).tap()
                Thread.sleep(forTimeInterval: 0.4)
                shot("\(i)a-tinted")
                tab(other); Thread.sleep(forTimeInterval: 0.7); shot("\(i)b-\(other)")
                tab("Settings"); Thread.sleep(forTimeInterval: 0.15); shot("\(i)c-back"); Thread.sleep(forTimeInterval: 1); shot("\(i)d-settled")
                XCTAssertLessThan(black(), 0.5, "the bottom quarter is black after \(other)")
            }
        }
    }

    /// Search with the keyboard up, on the search tab and in the toolbar: the field stays above it and filters.
    func testSearchTyping() {
        for tab in [3, 1] {
            let app = XCUIApplication()
            app.launchEnvironment = ["MC_SCREEN": "bars", "MC_NOPANEL": "1", "MC_BARS_TAB": "\(tab)"]
            app.launch()
            let field = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Search' AND NOT (elementType IN {9, 48})")).element(boundBy: 0)
            Thread.sleep(forTimeInterval: 2)
            func shot(_ n: String) { let a = XCTAttachment(screenshot: app.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
            shot("search\(tab)-closed")
            let fields = app.textFields.allElementsBoundByIndex + app.searchFields.allElementsBoundByIndex
            let typing = fields.first ?? field
            typing.tap()
            Thread.sleep(forTimeInterval: 1.5)
            shot("search\(tab)-open")
            // On the keys: typeText looks for a UIKit text view with the focus.
            for k in ["H", "i"] { XCTAssertTrue(app.keys[k].waitForExistence(timeout: 3)); app.keys[k].tap() }
            Thread.sleep(forTimeInterval: 1)
            shot("search\(tab)-typed")
            XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "value == 'Hi' OR label == 'Hi'")).firstMatch.exists, "typed on tab \(tab)")
            let keyboard = app.keyboards.firstMatch
            XCTAssertTrue(keyboard.exists, "no keyboard on tab \(tab)")
            XCTAssertLessThanOrEqual(typing.frame.midY, keyboard.frame.minY, "the field is behind the keyboard on tab \(tab)")
        }
    }

    /// SwiftUI's own iOS 26 bars and sliders, as a reference for ours.
    func testNativeReference() throws {
        try filmOnly()
        func open(_ name: String, light: Bool = false) -> XCUIApplication {
            let app = XCUIApplication()
            app.launchEnvironment = ["MC_NATIVE": name, "MC_LIGHT": light ? "1" : "0"]
            app.launch(); Thread.sleep(forTimeInterval: 1)
            return app
        }
        func shot(_ app: XCUIApplication, _ name: String) {
            let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
        }
        var app = open("controls"); shot(app, "controls-0")
        app = open("controls", light: true); shot(app, "controls-1")
        app = open("toolbar"); shot(app, "toolbar-0")
        app = open("tabs"); shot(app, "tabs-0")
        let c = { (y: CGFloat) in app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)) }
        c(0.6).press(forDuration: 0.05, thenDragTo: c(0.35), withVelocity: 400, thenHoldForDuration: 0.4)
        Thread.sleep(forTimeInterval: 0.8); shot(app, "tabs-min")
        c(0.4).press(forDuration: 0.05, thenDragTo: c(0.5), withVelocity: 400, thenHoldForDuration: 0.4)
        Thread.sleep(forTimeInterval: 0.8); shot(app, "tabs-back")
        c(0.3).press(forDuration: 0.05, thenDragTo: c(0.7), withVelocity: 600, thenHoldForDuration: 0.4)
        Thread.sleep(forTimeInterval: 0.8); shot(app, "tabs-back2")
        c(0.7).press(forDuration: 0.05, thenDragTo: c(0.3), withVelocity: 600, thenHoldForDuration: 0.4)
        c(0.7).press(forDuration: 0.05, thenDragTo: c(0.3), withVelocity: 600, thenHoldForDuration: 0.4)
        c(0.3).press(forDuration: 0.02, thenDragTo: c(0.5), withVelocity: 2500, thenHoldForDuration: 0)
        Thread.sleep(forTimeInterval: 1); shot(app, "tabs-flick")
        c(0.7).press(forDuration: 0.05, thenDragTo: c(0.3), withVelocity: 600, thenHoldForDuration: 0.4)
        app.coordinate(withNormalizedOffset: CGVector(dx: 52 / 402, dy: 822.0 / 874)).tap()
        Thread.sleep(forTimeInterval: 1); shot(app, "tabs-tapped")
        app.tabBars.buttons["Search"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 0.8); shot(app, "tabs-search")
    }

    /// SwiftUI's lists, materials and scroll edges, light and dark, at rest and scrolled.
    func testNativeLists() throws { try filmOnly(); lists { ["MC_NATIVE": $0] } }
    /// Ours through the same steps.
    func testLists() throws { try filmOnly(); lists { ["MC_SCREEN": "bars", "MC_NOPANEL": "1", "MC_BARS_PAGE": $0] } }

    private func lists(_ environment: (String) -> [String: String]) {
        for light in [false, true] {
            for name in ["sections", "plain", "materials"] {
                let app = XCUIApplication()
                app.launchEnvironment = environment(name).merging(["MC_LIGHT": light ? "1" : "0"]) { a, _ in a }
                app.launch(); Thread.sleep(forTimeInterval: 0.6)
                func shot(_ n: String) {
                    let a = XCTAttachment(screenshot: app.screenshot()); a.name = "\(name)-\(light ? "l" : "d")\(n)"; a.lifetime = .keepAlways; add(a)
                }
                shot("0")
                guard name != "materials" else { continue }
                let c = { (y: CGFloat) in app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)) }
                c(0.7).press(forDuration: 0.05, thenDragTo: c(0.3), withVelocity: 600, thenHoldForDuration: 0.3)
                Thread.sleep(forTimeInterval: 0.6); shot("1")
            }
        }
    }

    /// Does a page still scroll when the finger rested on SwiftUI's interactive glass first? Prints how far it moved.
    func testNativeGlassScroll() {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_NATIVE": "glassscroll"]
        app.launch()
        let row = app.staticTexts["Row 2"]
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        for name in ["Glass button", "Glass shape"] {
            for hold in [0.05, 0.3, 1.0] {
                let e = name == "Glass button" ? app.buttons[name] : app.staticTexts[name]
                let from = e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)), y = row.frame.minY
                from.press(forDuration: hold, thenDragTo: from.withOffset(CGVector(dx: 0, dy: -90)), withVelocity: 300, thenHoldForDuration: 0.4)
                Thread.sleep(forTimeInterval: 0.4)
                XCTAssertTrue(row.exists && row.frame.minY.isFinite, "\(name) held \(hold): the row is gone")
                print("GLASSSCROLL \(name) held \(hold): moved \(y - row.frame.minY)")
                app.swipeDown(velocity: .fast); Thread.sleep(forTimeInterval: 1)
            }
        }
    }

    /// Which press lengths select a word: ours left, UIKit right.
    func testPressLengths() throws {
        try filmOnly()
        let app = launch()
        app.swipeUp(velocity: .fast); app.swipeUp(velocity: .fast)
        Thread.sleep(forTimeInterval: 1)
        for ms in [150, 250, 350, 450, 550] {
            for native in [false, true] {
                point(app, "Text field", native: native, 0.5, dy: -45).tap()      // drops the last selection
                Thread.sleep(forTimeInterval: 0.6)
                point(app, "Selectable text", native: native, 0.3).press(forDuration: Double(ms) / 1000)
                Thread.sleep(forTimeInterval: 0.6)
                let s = XCTAttachment(screenshot: app.screenshot()); s.name = "p\(ms)\(native ? "n" : "o")"; s.lifetime = .keepAlways; add(s)
            }
        }
    }

    /// Scrolls to the buttons over shades and stays there while Tools outside switch the glass settings.
    func testGlassShades() throws {
        try filmOnly()
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "glass", "MC_GLASS_HALF": "both", "MC_NOPANEL": "1", "MC_LIGHT": ProcessInfo.processInfo.environment["MC_LIGHT"] ?? "0"]
        app.launch()
        Thread.sleep(forTimeInterval: 1.5)
        for _ in 0..<4 { app.swipeUp(velocity: .fast) }
        NSLog("MCSHADES ready")
        Thread.sleep(forTimeInterval: 14)
    }

    /// The plus button whose menu splits off and flows back, ours then SwiftUI's. Filmed.
    func testGlassMenu() throws {
        try filmOnly()
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "glass", "MC_GLASS_HALF": "both", "MC_NOPANEL": "1", "MC_LIGHT": ProcessInfo.processInfo.environment["MC_LIGHT"] ?? "0"]
        app.launch()
        Thread.sleep(forTimeInterval: 1.5)
        for _ in 0..<4 where !app.descendants(matching: .any)["native plus"].firstMatch.isHittable { app.swipeUp(velocity: .slow) }
        Thread.sleep(forTimeInterval: 1)
        for plus in ["ours plus", "native plus"] {
            let b = app.descendants(matching: .any)[plus].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            for _ in 0..<4 { b.tap(); Thread.sleep(forTimeInterval: 1.2) }
        }
    }

    /// glassEffect and GlassEffectContainer next to SwiftUI's, in both appearances; then a shape splitting off.
    func testGlassScreen() throws {
        try filmOnly()
        for light in ["0", "1"] {
            let app = XCUIApplication()
            app.launchEnvironment = ["MC_SCREEN": "glass", "MC_GLASS_HALF": "both", "MC_NOPANEL": "1", "MC_LIGHT": light]
            app.launch()
            Thread.sleep(forTimeInterval: 2)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "glass-\(light)"; shot.lifetime = .keepAlways
            add(shot)
            guard light == "0" else { return }
            app.swipeUp()
            Thread.sleep(forTimeInterval: 1)
            for plus in ["ours plus", "native plus", "ours plus", "native plus"] {
                app.descendants(matching: .any)[plus].firstMatch.tap()
                Thread.sleep(forTimeInterval: 1)
            }
        }
    }
}

private extension XCUICoordinate {
    func tripleTapHere() { doubleTap(); tap() }
}
