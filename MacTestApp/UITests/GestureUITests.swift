import XCTest

/// Real touch gestures the simulator hooks can't script (long press, press-and-drag, status-bar tap).
/// XCUITest injects zero-jitter touches through the system, so UIKit's own recognizers see them.
final class GestureUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ env: [String: String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = env.merging(["MC_NOPANEL": "1"]) { a, _ in a }
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    /// Opens a menu and closes it with a tap beside it, twice, then picks an item: SwiftUI's (`native`) and ours, for filming.
    private func menu(_ env: [String: String]) {
        let app = launch(env.merging(["MC_MENU_TAP": "1", "MC_LIGHT": "1"]) { a, _ in a })
        let button = element(app, "Actions")
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        for _ in 0..<2 {
            button.tap()
            XCTAssertTrue(element(app, "Copy").waitForExistence(timeout: 3), "the menu did not open")
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.9)).tap()
            XCTAssertTrue(element(app, "Copy").waitForNonExistence(timeout: 3), "the menu did not close")
        }
        button.tap()
        element(app, "Copy").tap()
        XCTAssertTrue(element(app, "Copy").waitForNonExistence(timeout: 3), "picking an item did not close the menu")
    }
    func testMenuNative() { menu(["MC_NATIVE": "menu-actions"]) }
    func testMenuOurs() { menu(["MC_SCREEN": "bars", "MC_BARS_PAGE": "menu-actions"]) }

    /// Taps the search field, types and cancels, with a picture of each state: SwiftUI's and ours.
    private func search(_ name: String, _ env: [String: String]) {
        let app = launch(env.merging(["MC_LIGHT": "1"]) { a, _ in a })
        func picture(_ state: String) {
            sleep(1)
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = "search-\(name)-\(state)"; a.lifetime = .keepAlways
            add(a)
        }
        let field = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Search' OR placeholderValue == 'Search'")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        picture("rest")
        field.tap()
        picture("focused")
        // On the keys: typeText looks for a UIKit text view with the focus.
        for k in ["R", "o", "w"] { app.keyboards.keys[k].firstMatch.tap() }
        picture("typed")
        let close = app.descendants(matching: .any).matching(NSPredicate(format: "label IN {'Close', 'Cancel', 'close'}")).firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 3), "no way to leave the search")
        close.tap()
        picture("closed")
    }
    func testSearchNative() { search("native", ["MC_NATIVE": "nav-search"]) }
    func testSearchOurs() { search("ours", ["MC_SCREEN": "bars", "MC_BARS_PAGE": "nav-search"]) }

    /// 11.2.13: long-press a lazy item → UIKit context menu with our actions; "Move to top" runs the action.
    func testContextMenu() {
        let app = launch(["MC_SCREEN": "lazylayouts", "MC_LAZYMODE": "7"])
        let item = element(app, "Item 3")
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        item.press(forDuration: 1.2)
        let move = app.buttons["Move to top"]
        XCTAssertTrue(move.waitForExistence(timeout: 3), "context menu did not open")
        XCTAssertTrue(app.buttons["Share"].exists)
        XCTAssertTrue(app.buttons["Delete"].exists)
        move.tap()
        // Item 3 is now first: above Item 0.
        sleep(1)
        // Item 3 left its slot: Item 2 and Item 4 are now neighbours (Compose keeps the first visible key
        // anchored, so Item 3 at index 0 may sit just above the viewport).
        let one = element(app, "Item 1"), two = element(app, "Item 2"), four = element(app, "Item 4")
        XCTAssertTrue(four.waitForExistence(timeout: 2))
        // Row pitch from two neighbours; Item 4 must now be exactly one pitch below Item 2.
        let pitch = two.frame.minY - one.frame.minY
        XCTAssertEqual(four.frame.minY - two.frame.minY, pitch, accuracy: 2, "Item 3 still sits between Item 2 and Item 4")
    }

    /// 11.2.12: press-and-drag the chip onto the drop box → the target receives the text.
    func testDragAndDrop() {
        let app = launch(["MC_SCREEN": "input"])
        let chip = element(app, "Drag me")
        var tries = 0
        while !(chip.exists && chip.isHittable) && tries < 8 { app.swipeUp(velocity: .slow); tries += 1 }
        XCTAssertTrue(chip.isHittable, "drag source not on screen")
        let box = element(app, "Drop text here")
        XCTAssertTrue(box.exists)
        chip.press(forDuration: 1.0, thenDragTo: box, withVelocity: .slow, thenHoldForDuration: 0.5)
        XCTAssertTrue(element(app, "Dropped: Hello from SwiftMultiplatform").waitForExistence(timeout: 4), "drop not delivered")
    }

    /// 11.2.10: scroll down, tap the status bar → the main scroll container animates to the top.
    func testStatusBarScrollsToTop() {
        let app = launch(["MC_SCREEN": "lazylayouts", "MC_LAZYMODE": "0", "MC_STT_DEBUG": "1"])
        XCTAssertTrue(element(app, "Item 0.0").waitForExistence(timeout: 5))
        for _ in 0..<4 { app.swipeUp() }
        sleep(1)
        XCTAssertFalse(element(app, "Item 0.0").exists, "list did not scroll")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.0)).withOffset(CGVector(dx: 0, dy: 20)).tap()   // over the clock (the centre is the Dynamic Island)
        XCTAssertTrue(element(app, "Item 0.0").waitForExistence(timeout: 3), "status bar tap did not scroll to top")
    }

    private func labelStartingWith(_ app: XCUIElement, _ prefix: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    /// detectDragGestures inside a verticalScroll: the square follows the finger (the scroll must not steal it).
    func testDragInsideScroll() {
        let app = launch(["MC_SCREEN": "input"])
        let square = element(app, "drag square")
        XCTAssertTrue(square.waitForExistence(timeout: 5))
        XCTAssertTrue(element(app, "square 0,0").exists)
        let start = square.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let a1 = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a1.name = "before"; a1.lifetime = .keepAlways; add(a1)
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 50, dy: 40)))
        sleep(1)
        let a2 = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a2.name = "after"; a2.lifetime = .keepAlways; add(a2)
        let moved = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'square ' AND label != 'square 0,0'")).firstMatch
        XCTAssertTrue(moved.waitForExistence(timeout: 3), "accessibility never reported the move")
        let label = moved.label
        let xy = label.replacingOccurrences(of: "square ", with: "").split(separator: ",").compactMap { Double($0) }
        XCTAssertEqual(xy.count, 2, label)
        XCTAssertGreaterThan(xy.first ?? 0, 25, "square did not follow horizontally: \(label)")
        XCTAssertGreaterThan(xy.last ?? 0, 20, "square did not follow vertically (scroll stole it?): \(label)")
    }

    /// detectTransformGestures: a real two-finger pinch scales the box.
    func testPinch() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("XCUIElement.pinch is iOS-only")
        #else
        let app = launch(["MC_SCREEN": "input"])
        let box = element(app, "pinch 1.0×")
        XCTAssertTrue(box.waitForExistence(timeout: 5))
        var tries = 0
        while !box.isHittable && tries < 4 { app.swipeUp(velocity: .slow); tries += 1 }
        box.pinch(withScale: 2.0, velocity: 1.5)
        let changed = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'pinch ' AND label != 'pinch 1.0×'")).firstMatch
        XCTAssertTrue(changed.waitForExistence(timeout: 3), "pinch did not change the scale")
        let label = changed.label
        let value = Double(label.replacingOccurrences(of: "pinch ", with: "").replacingOccurrences(of: "×", with: "")) ?? 0
        XCTAssertGreaterThan(value, 1.3, "pinch did not scale: \(label)")
        #endif
    }

    /// anchoredDraggable thumb: dragging it right settles at "end" (not just the Toggle button).
    func testAnchoredThumbDrag() {
        let app = launch(["MC_SCREEN": "input"])
        let thumb = element(app, "thumb")
        XCTAssertTrue(thumb.waitForExistence(timeout: 5))
        XCTAssertTrue(element(app, "start").exists)
        let c = thumb.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        c.press(forDuration: 0.05, thenDragTo: c.withOffset(CGVector(dx: 140, dy: 0)))
        XCTAssertTrue(element(app, "end").waitForExistence(timeout: 3), "thumb drag did not settle at end")
    }
}

/// Native-motion calibration: identical gestures on a Compose verticalScroll and a real UIScrollView. The apps
/// log per-frame offsets ("TRACE compose|native ..."), compared offline (Tools/ScrollMatch).
final class ScrollMatchUITests: XCTestCase {
    // Traces are compared by Tools/ScrollMatch: nothing here can fail on them, so only on request.
    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MC_TRACE"] == "1", "scroll traces only on request (MC_TRACE=1)")
    }

    private func run(native: Bool, start: Int = 0, screen: String = "scrollmatch", trace: Int = 6, length: Int = 60000, _ gesture: (XCUIApplication) -> Void) {
        let app = XCUIApplication()
        var env = ["MC_SCREEN": screen, "MC_NOPANEL": "1", "MC_TRACE_SECS": "\(trace)", "MC_START": "\(start)", "MC_LENGTH": "\(length)", "MC_GESTURE_DEBUG": "1"]
        if native { env["MC_NATIVE"] = "1" }
        if let s = ProcessInfo.processInfo.environment["MC_SHADOW"] { env["MC_SHADOW"] = s }   // Apple's scroll view under the same finger
        app.launchEnvironment = env
        app.launch()
        sleep(2)
        gesture(app)
        sleep(native ? 2 : 5)
    }
    private func center(_ app: XCUIApplication) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)) }

    /// Fling up (decay).
    func fling(_ app: XCUIApplication) {
        let c = center(app)
        c.press(forDuration: 0.01, thenDragTo: c.withOffset(CGVector(dx: 0, dy: -250)), withVelocity: 2500, thenHoldForDuration: 0)
    }
    /// At the top, pull down 220 pt slowly, hold, release at rest (rubber band + bounce back).
    func pull(_ app: XCUIApplication) {
        let c = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        c.press(forDuration: 0.05, thenDragTo: c.withOffset(CGVector(dx: 0, dy: 220)), withVelocity: 400, thenHoldForDuration: 0.3)
    }
    /// From 400 pt down, fling toward the top: decays into the edge and bounces.
    func flingIntoTop(_ app: XCUIApplication) {
        let c = center(app)
        c.press(forDuration: 0.01, thenDragTo: c.withOffset(CGVector(dx: 0, dy: 200)), withVelocity: 2500, thenHoldForDuration: 0)
    }

    /// Throws at three speeds on both, for fitting UIScrollView's release-velocity filter.
    func throwAt(_ v: CGFloat, _ dy: CGFloat) -> (XCUIApplication) -> Void {
        { app in let c = self.center(app); c.press(forDuration: 0.01, thenDragTo: c.withOffset(CGVector(dx: 0, dy: -dy)), withVelocity: XCUIGestureVelocity(v), thenHoldForDuration: 0) }
    }
    func testThrowsNative() { for (v, d) in [(800.0, 150.0), (1600, 200), (4000, 300)] { run(native: true, throwAt(v, d)) } }
    func testThrowsCompose() { for (v, d) in [(800.0, 150.0), (1600, 200), (4000, 300)] { run(native: false, throwAt(v, d)) } }

    /// Large title: pulled down and let go, then let go half open. Filmed.
    private func title(_ env: [String: String]) {
        let app = XCUIApplication()
        app.launchEnvironment = env.merging(["MC_NOPANEL": "1"]) { a, _ in a }
        app.launch()
        sleep(2)
        pull(app)
        sleep(2)
        let c = center(app)
        for dy in [-34.0, 30] {
            c.press(forDuration: 0.05, thenDragTo: c.withOffset(CGVector(dx: 0, dy: dy)), withVelocity: 120, thenHoldForDuration: 0.3)
            sleep(2)
        }
    }
    /// UIScrollView's release velocity after the finger rested for a while (logged as MCPAN).
    func testHoldNative() {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "scrollmatch", "MC_NATIVE": "1", "MC_START": "2000", "MC_NOPANEL": "1", "MC_GESTURE_DEBUG": "1"]
        app.launch()
        sleep(2)
        let c = center(app)
        for hold in [0, 0.03, 0.06, 0.1, 0.15, 0.3] {
            c.press(forDuration: 0.05, thenDragTo: c.withOffset(CGVector(dx: 0, dy: -100)), withVelocity: 400, thenHoldForDuration: hold)
            sleep(1)
        }
    }
    /// Which way a half open title goes: each from the top, by distance and speed. Filmed.
    private func snaps(_ env: [String: String]) {
        let app = XCUIApplication()
        app.launchEnvironment = env.merging(["MC_NOPANEL": "1"]) { a, _ in a }
        app.launch()
        sleep(2)
        let c = center(app)
        for (dy, v) in [(34.0, 60.0), (42, 60), (30, 250), (30, 500), (20, 1000), (75, 60)] {
            c.press(forDuration: 0.05, thenDragTo: c.withOffset(CGVector(dx: 0, dy: -dy)), withVelocity: XCUIGestureVelocity(v), thenHoldForDuration: 0)
            sleep(1)
            c.press(forDuration: 0.05, thenDragTo: c.withOffset(CGVector(dx: 0, dy: 250)), withVelocity: 1500, thenHoldForDuration: 0)
            sleep(1)
        }
    }
    func testSnapsCompose() { snaps(["MC_SCREEN": "bars", "MC_BARS_TAB": "0"]) }
    func testSnapsNative() { snaps(["MC_NATIVE": "tabs"]) }
    func testTitleCompose() { title(["MC_SCREEN": "bars", "MC_BARS_TAB": "0"]) }
    func testTitleNative() { title(["MC_NATIVE": "tabs"]) }

    /// A throw, then a finger that lands on the moving list and rests: UIScrollView stops at once.
    private func catching(_ app: XCUIApplication) {
        let c = CGPoint(x: app.frame.midX, y: app.frame.midY + 100)
        var s = TouchSequence(), h = TouchSequence()
        s.flick(from: c, dy: -200, seconds: 0.1, at: 0)
        h.hold(c, at: 0, seconds: 0.5)
        XCTAssertNoThrow(try s.play())
        Thread.sleep(forTimeInterval: 0.4)
        XCTAssertNoThrow(try h.play())
    }
    /// Five quick flicks the same way: UIScrollView gets faster and faster.
    private func flicks(_ app: XCUIApplication) { series(app, n: 7, gap: 0.35, dy: 200, turnAt: 99) }
    /// One event each: XCTest squeezes the pauses out of a single record.
    private func series(_ app: XCUIApplication, n: Int, gap: Double, dy: CGFloat, turnAt: Int) {
        let c = CGPoint(x: app.frame.midX, y: app.frame.midY + 100)
        let start = Date()
        for i in 0..<n {
            Thread.sleep(until: start.addingTimeInterval(Double(i) * gap))
            var s = TouchSequence()
            s.flick(from: c, dy: i >= turnAt ? dy : -dy, seconds: 0.1, at: 0)
            XCTAssertNoThrow(try s.play())
        }
    }
    /// What makes quick flicks add up on UIScrollView: how many, how far apart, how fast, and whether turning round resets it.
    /// Each release logs its speed and landing point (MCPAN), so nothing depends on the frame rate.
    func testFlickRulesNative() {
        for (n, gap, dy, turnAt) in [(10, 0.35, 200, 99), (8, 0.7, 200, 99), (8, 0.35, 100, 99), (9, 0.35, 200, 6)] as [(Int, Double, CGFloat, Int)] {
            run(native: true, start: 5000) { self.series($0, n: n, gap: gap, dy: dy, turnAt: turnAt) }
        }
    }
    /// How the finger ends decides the throw: steady, slowing down as it lifts (real fingers), resting, speeding up. Points per 1/60 s.
    static let endings: [(String, [CGFloat])] = [
        ("steady", Array(repeating: 40, count: 6)),
        ("slows a little", [40, 40, 40, 40, 32, 24]),
        ("slows a lot", [40, 40, 40, 30, 15, 6]),
        ("slow last step", [40, 40, 40, 40, 40, 4]),
        ("two slow steps", [40, 40, 40, 40, 6, 4]),
        ("rests 1", [40, 40, 40, 40, 40, 0]),
        ("rests 2", [40, 40, 40, 40, 40, 0, 0]),
        ("rests 3", [40, 40, 40, 40, 40, 0, 0, 0]),
        ("speeds up", [6, 12, 20, 32, 44, 56]),
        ("fast, slows", [60, 80, 80, 60, 30, 10]),
        ("short", [30, 40, 20]),
    ]
    private func endings(_ app: XCUIApplication) {
        let c = CGPoint(x: app.frame.midX, y: app.frame.midY + 150)
        for (_, steps) in Self.endings {
            var s = TouchSequence()
            s.path(from: c, steps: steps.map { -$0 })
            XCTAssertNoThrow(try s.play())
            Thread.sleep(forTimeInterval: 1.6)
        }
    }
    /// Quick flicks over a small distance: hardly any touch samples, so one bad one decides the throw. Direction changes, so
    /// they don't add up.
    static let shortFlicks: [[CGFloat]] = [[60], [30, 30], [20, 40], [40, 20], [15, 15, 15], [10, 50], [50, 10], [25, 25, 25], [10, 20, 40], [40, 20, 10], [80], [12, 60, 12],
                                           [8, 30], [20, 20, 5], [100], [6, 6, 60], [30], [20, 60]]
    private func shorts(_ app: XCUIApplication) {
        for (i, steps) in Self.shortFlicks.enumerated() {
            let sign: CGFloat = i % 2 == 0 ? -1 : 1
            var s = TouchSequence()
            s.path(from: CGPoint(x: app.frame.midX, y: app.frame.midY), steps: steps.map { $0 * sign })
            XCTAssertNoThrow(try s.play())
            Thread.sleep(forTimeInterval: 1.3)
        }
    }
    func testShortFlicksCompose() { run(native: false, start: 5000, shorts) }
    /// Slow drags: steady at 20 to 240 pt/s, and let go while still moving.
    private func slowly(_ app: XCUIApplication) {
        let c = CGPoint(x: app.frame.midX, y: app.frame.midY + 100)
        for step in [0.33, 0.7, 1.3, 2.4, 4] as [CGFloat] {
            var s = TouchSequence()
            s.path(from: c, steps: Array(repeating: -step, count: step < 1 ? 80 : 50))
            XCTAssertNoThrow(try s.play())
            Thread.sleep(forTimeInterval: 1.2)
        }
    }
    /// Around the release speed below which UIScrollView just stops: steady, slowing down, speeding up.
    private func aroundTheLimit(_ app: XCUIApplication) {
        let c = CGPoint(x: app.frame.midX, y: app.frame.midY + 100)
        for v in stride(from: 3.6, through: 5.4, by: 0.2) as StrideThrough<CGFloat> {
            for tail in [[v, v, v], [v + 2, v + 1, v - 0.5], [v - 2, v - 1, v + 1]] {
                var s = TouchSequence()
                s.path(from: c, steps: Array(repeating: -v, count: 12) + tail.map { -$0 })
                XCTAssertNoThrow(try s.play())
                Thread.sleep(forTimeInterval: 0.7)
            }
        }
    }
    /// Which pauses keep a series of flicks going, by flick length; and slow releases around the limit.
    private func pauses(_ app: XCUIApplication) {
        let c = CGPoint(x: app.frame.midX, y: app.frame.midY + 100)
        func series(_ steps: [CGFloat], _ gap: TimeInterval) {
            for _ in 0..<4 {                                                 // one record each: a second path would be a second finger
                var s = TouchSequence()
                s.path(from: c, steps: steps)
                XCTAssertNoThrow(try s.play())
                Thread.sleep(forTimeInterval: gap)
            }
            Thread.sleep(forTimeInterval: 1.9)
        }
        for v in [7, 8, 8.5, 9] as [CGFloat] { series(Array(repeating: -v, count: 8), 0.15) }
        for gap in [0.65, 0.75, 0.85, 0.95, 1.05, 1.15, 1.25] { series(Array(repeating: -16, count: 8), gap) }
    }
    func testPausesCompose() { run(native: false, start: 500, pauses) }
    /// Quick flicks up and down on a page hardly longer than the screen: each hits an edge, the next starts in the bounce.
    private func backAndForth(_ app: XCUIApplication) {
        let c = CGPoint(x: app.frame.midX, y: app.frame.midY)
        for pause in [0.15, 0.3, 0.5, 0.8] {
            for i in 0..<8 {
                var s = TouchSequence()
                s.flick(from: c, dy: i % 2 == 0 ? -150 : 150, seconds: 0.08, at: 0)
                XCTAssertNoThrow(try s.play())
                Thread.sleep(forTimeInterval: pause)
            }
        }
    }
    /// Pulled past the top, turned round and thrown the other way in one touch: let go while the page is still stretched.
    private func thrownOutOfAPull(_ app: XCUIApplication) {
        let c = CGPoint(x: app.frame.midX, y: app.frame.midY - 100)
        for tail in [Array(repeating: -20, count: 14), Array(repeating: 0, count: 24), Array(repeating: -10, count: 20)] as [[CGFloat]] {
            var s = TouchSequence()
            s.path(from: c, steps: Array(repeating: 20, count: 17) + [8, 0, -8] + tail)
            XCTAssertNoThrow(try s.play())
            Thread.sleep(forTimeInterval: 1.8)
            var back = TouchSequence()
            back.flick(from: c, dy: 300, seconds: 0.1, at: 0)
            XCTAssertNoThrow(try back.play())
            Thread.sleep(forTimeInterval: 1.8)
        }
    }
    func testThrownOutOfAPullNative() { run(native: true, trace: 16, thrownOutOfAPull); sleep(3) }
    func testThrownOutOfAPullCompose() { run(native: false, trace: 16, thrownOutOfAPull) }
    /// Do quick flicks add up less on a short page? Same series on three page lengths.
    func testFlicksByPageLengthNative() {
        for length in [4800, 9000, 60000] { run(native: true, length: length, eight) }
    }
    private func eight(_ app: XCUIApplication) {
        for _ in 0..<8 {
            var s = TouchSequence()
            s.path(from: CGPoint(x: app.frame.midX, y: app.frame.midY + 100), steps: Array(repeating: -14, count: 8))
            XCTAssertNoThrow(try s.play())
            Thread.sleep(forTimeInterval: 0.2)
        }
    }
    /// The same throws on each of Apple's scrolling containers (ScrollKindsController): one fast, one slower.
    func testScrollKindsNative() {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_NATIVE": "scrollkinds", "MC_TRACE_SECS": "30"]
        app.launch()
        sleep(3)
        for steps in [Array(repeating: -36, count: 8)] as [[CGFloat]] {
            for i in [0, 4, 5, 1, 2, 3] {
                var s = TouchSequence()
                s.path(from: CGPoint(x: app.frame.width * (CGFloat(i) + 0.4) / 6, y: app.frame.midY + 150), steps: steps)
                XCTAssertNoThrow(try s.play())
                Thread.sleep(forTimeInterval: 1.6)
            }
        }
        sleep(12)
    }
    func testBackAndForthCompose() { run(native: false, start: 0, screen: "compare", backAndForth) }
    func testReleaseLimitCompose() { run(native: false, start: 5000, aroundTheLimit) }
    func testSlowCompose() { run(native: false, start: 5000, slowly) }
    func testEndingsCompose() { run(native: false, endings) }
    func testEndingsNative() { run(native: true, endings) }
    /// When the series of quick flicks starts over: `plan` is (pause before, points, what).
    private enum Step { case flick(CGFloat, after: Double), hold(Double, after: Double), drag(CGFloat, after: Double) }
    private func play(_ plan: [Step], _ app: XCUIApplication) {
        let c = CGPoint(x: app.frame.midX, y: app.frame.midY + 100)
        for step in plan {
            var s = TouchSequence()
            switch step {
            case .flick(let d, let t): Thread.sleep(forTimeInterval: t); s.flick(from: c, dy: -d, seconds: 0.1, at: 0)
            case .hold(let secs, let t): Thread.sleep(forTimeInterval: t); s.hold(c, at: 0, seconds: secs)
            case .drag(let d, let t): Thread.sleep(forTimeInterval: t); s.flick(from: c, dy: -d, seconds: 0.6, at: 0)
            }
            XCTAssertNoThrow(try s.play())
        }
    }
    private func five(_ d: CGFloat = 150) -> [Step] { (0..<5).map { _ in .flick(d, after: 0.2) } }
    func testFlickResetGapsNative() {
        for gap in [0.9, 1.4] { run(native: true, start: 5000) { self.play((0..<6).map { _ in .flick(150, after: gap) }, $0) } }
        run(native: true, start: 5000) { self.play(self.five() + [.flick(150, after: 2.2), .flick(150, after: 0.2)], $0) }
    }
    /// Four flicks each: the last one shows whether the series was still on. By pause, then by speed.
    func testFlickResetLimitsNative() {
        func four(_ d: CGFloat, _ gap: Double) -> [Step] { [.flick(d, after: 2)] + (0..<3).map { _ in .flick(d, after: gap) } }
        run(native: true, start: 5000) { self.play(four(150, 0.5) + four(150, 0.6) + four(150, 0.7) + four(150, 0.8), $0) }
        run(native: true, start: 5000) { self.play(four(20, 0.1) + four(30, 0.1) + four(45, 0.1) + four(30, 0.5), $0) }
    }
    func testFlickResetTouchNative() {
        run(native: true, start: 5000) { self.play(self.five() + [.hold(0.3, after: 0.2), .flick(150, after: 0.2), .flick(150, after: 0.2)], $0) }
        run(native: true, start: 5000) { self.play(self.five() + [.drag(150, after: 0.2), .flick(150, after: 0.2), .flick(150, after: 0.2)], $0) }
        run(native: true, start: 2000) { self.play((0..<18).map { _ in .flick(70, after: 0.15) }, $0) }
    }
    func testCatchCompose() { run(native: false, catching) }
    func testCatchNative() { run(native: true, catching) }
    func testFlicksCompose() { run(native: false, flicks) }
    func testFlicksNative() { run(native: true, flicks) }

    func testFlingCompose() { run(native: false, fling) }
    func testFlingNative() { run(native: true, fling) }
    func testPullCompose() { run(native: false, pull) }
    func testPullNative() { run(native: true, pull) }
    func testEdgeCompose() { run(native: false, start: 400, flingIntoTop) }
    func testEdgeNative() { run(native: true, start: 400, flingIntoTop) }
}

/// State kept across scrolling, reuse and jumps (rememberSaveable in LazyColumn items).
final class StateUITests: XCTestCase {
    private func wait(_ e: XCUIElement, _ secs: TimeInterval = 5) -> Bool {
        let p = NSPredicate(format: "exists == true")
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: p, object: e)], timeout: secs) == .completed
    }

    func testLazyRowSelectionSurvivesScroll() {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "lazy", "MC_NOPANEL": "1"]
        app.launch()
        let row = app.buttons["row 2, #2"]
        XCTAssertTrue(wait(row), "row 2 not found")
        row.tap()
        XCTAssertTrue(wait(app.buttons["row 2, ✓ #2"]), "tap didn't select row 2")
        // Scroll far enough to recycle the row (and its slot) several times over.
        for _ in 0..<6 { app.swipeUp(velocity: .fast) }
        sleep(1)
        XCTAssertFalse(app.buttons["row 2, ✓ #2"].exists, "row 2 should be off screen")
        // Reused slots must not leak the selection to other rows.
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label CONTAINS '✓'")).count, 0,
                       "selection leaked into a reused row")
        app.buttons["Top"].tap()
        XCTAssertTrue(wait(app.buttons["row 2, ✓ #2"]), "selection lost after scrolling back")
        // And after a jump away and back.
        app.buttons["Middle"].tap(); sleep(1)
        app.buttons["Top"].tap()
        XCTAssertTrue(wait(app.buttons["row 2, ✓ #2"]), "selection lost after scrollToItem jump")
    }

    func testTextFieldTextSurvivesScrollInLazyList() {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "basics", "MC_NOPANEL": "1", "MC_NOTE": "hello state"]
        app.launch()
        let field = app.descendants(matching: .any)["note field"]
        XCTAssertTrue(wait(field), "note field not found")
        let placeholder = app.staticTexts["Note (kept when scrolled away)"]
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: placeholder)
        XCTAssertEqual(XCTWaiter().wait(for: [gone], timeout: 5), .completed, "text never reached the field")
        // Scroll the field far away (its item is disposed and its slot reused) and back.
        for _ in 0..<5 { app.swipeUp(velocity: .fast) }
        sleep(1)
        XCTAssertFalse(field.exists, "field should be off screen")
        for _ in 0..<8 { app.swipeDown(velocity: .fast) }
        sleep(2)
        XCTAssertTrue(wait(field), "field didn't come back")
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = "note-back"; a.lifetime = .keepAlways; add(a)
        XCTAssertFalse(placeholder.exists, "text lost after scrolling away (placeholder shown again)")
    }

    /// A flick that starts on the pinned sticky header and moves up out of the list must still scroll
    /// (the pan is routed by where the touch began, as UIScrollView does).
    func testFlickFromStickyHeaderScrolls() {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "lazylayouts", "MC_LAZYMODE": "0", "MC_NOPANEL": "1"]
        app.launch()
        let header = app.staticTexts["Section 0"]
        XCTAssertTrue(wait(header), "header missing")
        XCTAssertTrue(app.staticTexts["Item 0.0"].exists)
        let c = header.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        c.press(forDuration: 0.01, thenDragTo: c.withOffset(CGVector(dx: 0, dy: -160)), withVelocity: 1500, thenHoldForDuration: 0)
        sleep(3)
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = "after-header-flick"; a.lifetime = .keepAlways; add(a)
        XCTAssertFalse(app.staticTexts["Item 0.0"].exists, "flick starting on the sticky header didn't scroll: \(app.staticTexts.allElementsBoundByIndex.prefix(30).map { $0.label + "@" + String(Int($0.frame.minY)) })")
    }
}

/// androidx.compose.animation on device: content enters, exits and leaves the composition.
final class TransitionUITests: XCTestCase {
    private func wait(_ e: XCUIElement, exists: Bool = true, _ secs: TimeInterval = 5) -> Bool {
        let p = NSPredicate(format: "exists == \(exists ? "true" : "false")")
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: p, object: e)], timeout: secs) == .completed
    }
    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    func testTransitions() {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "animation", "MC_NOPANEL": "1"]
        app.launch()
        let panel = app.staticTexts["AnimatedVisibility panel"]
        XCTAssertTrue(wait(panel), "panel should start visible")
        shot(app, "initial")

        // AnimatedVisibility: exit runs, then the content leaves the composition (and the semantics tree).
        app.buttons["Hide panel"].tap()
        usleep(120_000); shot(app, "exiting")
        XCTAssertTrue(wait(panel, exists: false), "panel never left after its exit")
        app.buttons["Show panel"].tap()
        usleep(120_000); shot(app, "entering")
        XCTAssertTrue(wait(panel), "panel didn't come back")

        // AnimatedContent: old and new content both exist mid-transition; only the new one after.
        app.buttons["Count +1"].tap()
        usleep(60_000); shot(app, "content-mid")
        XCTAssertTrue(wait(app.staticTexts["count 1"]), "count 1 missing: \(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'count' OR label CONTAINS 'transition'")).allElementsBoundByIndex.map { "\($0.elementType.rawValue):\($0.label)" })")
        XCTAssertTrue(wait(app.staticTexts["count 0"], exists: false), "old AnimatedContent content never disposed")

        // Crossfade.
        app.buttons["Next tab"].tap()
        XCTAssertTrue(wait(app.staticTexts["Crossfade tab 1"]))
        XCTAssertTrue(wait(app.staticTexts["Crossfade tab 0"], exists: false), "old crossfade content never disposed")

        // updateTransition: runs then idles.
        app.buttons["Select"].tap()
        let seen = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'updateTransition'")).allElementsBoundByIndex.map(\.label)
        XCTAssertTrue(seen.contains("updateTransition running") || wait(app.staticTexts["updateTransition running"], 1), "transition didn't start: \(seen)")
        XCTAssertTrue(wait(app.staticTexts["updateTransition idle"], 5), "transition never settled")

        // animateContentSize.
        let below = app.staticTexts["updateTransition idle"]
        let rest = below.frame.minY
        app.buttons["Expand"].tap()
        usleep(150_000); shot(app, "size-mid")
        sleep(1); shot(app, "size-end")
        XCTAssertGreaterThan(below.frame.minY, rest + 5, "the card never grew")
    }
}

/// Swipes that start on a native view inside a Compose page scroll the page, as in a UIScrollView.
final class NativeViewScrollUITests: XCTestCase {
    private func moved(_ screen: String, _ marker: String, x: CGFloat, y: CGFloat, by dx: CGFloat = 0, _ dy: CGFloat = -160, hold: TimeInterval = 0.01) -> CGFloat {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": screen, "MC_NOPANEL": "1", "MC_NOSIDEBAR": "1", "MC_GLASS_HALF": "both"]
        app.launch()
        let label = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", marker)).firstMatch
        XCTAssertTrue(label.waitForExistence(timeout: 8))
        // Below the screen: bring it up first, from the side that is ours.
        for _ in 0..<4 where label.frame.midY + y > app.frame.height * 0.85 {
            let s = app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.7))
            s.press(forDuration: 0.01, thenDragTo: s.withOffset(CGVector(dx: 0, dy: -250)), withVelocity: 800, thenHoldForDuration: 0.3)
            sleep(1)
        }
        let before = label.frame.minY
        let c = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.width * x, dy: label.frame.midY + y))
        c.press(forDuration: hold, thenDragTo: c.withOffset(CGVector(dx: dx, dy: dy)), withVelocity: 1200, thenHoldForDuration: 0.3)
        sleep(1)
        // A marker that is gone has scrolled away only if the app still runs.
        return label.exists ? before - label.frame.minY : app.state == .runningForeground ? 999 : 0
    }
    func testGlassPage() {
        XCTAssertGreaterThan(moved("glass", ".clear", x: 0.25, y: 60), 100, "ours")
        XCTAssertGreaterThan(moved("glass", ".clear", x: 0.75, y: 60), 100, "SwiftUI glass")
    }
    func testComparePage() {
        XCTAssertGreaterThan(moved("compare", "Button", x: 0.6, y: 45), 100, "UIButton")
        XCTAssertGreaterThan(moved("compare", "Slider", x: 0.75, y: 45), 100, "up and down on a UISlider")
        XCTAssertGreaterThan(moved("compare", "Selectable text", x: 0.75, y: 60), 100, "UITextView")
        XCTAssertLessThan(abs(moved("compare", "Slider", x: 0.7, y: 45, by: 120, 0)), 5, "sideways the slider keeps it")
    }
}
