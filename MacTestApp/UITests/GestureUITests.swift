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
        XCTAssertTrue(element(app, "Dropped: Hello from MetalCompose").waitForExistence(timeout: 4), "drop not delivered")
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
    private func run(native: Bool, start: Int = 0, _ gesture: (XCUIApplication) -> Void) {
        let app = XCUIApplication()
        var env = ["MC_SCREEN": "scrollmatch", "MC_NOPANEL": "1", "MC_TRACE_SECS": "6", "MC_START": "\(start)", "MC_STATS": "1"]
        if native { env["MC_NATIVE"] = "1" }
        app.launchEnvironment = env
        app.launch()
        sleep(2)
        gesture(app)
        sleep(5)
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
        app.buttons["Expand"].tap()
        usleep(150_000); shot(app, "size-mid")
        sleep(1); shot(app, "size-end")
    }
}
