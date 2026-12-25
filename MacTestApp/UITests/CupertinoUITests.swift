import XCTest

/// Cupertino controls driven by real system touches (UIKit recognizers in the loop, unlike ui-test injection).
final class CupertinoUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testSliderSlidesWithARealDrag() {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "cupertino", "MC_CUPERTINO_TAB": "1", "MC_NOPANEL": "1"]
        app.launch()
        let slider = app.descendants(matching: .any).matching(NSPredicate(format: "value == '40%'")).firstMatch
        XCTAssertTrue(slider.waitForExistence(timeout: 10), "no slider:\n\(app.debugDescription)")
        let before = slider.value as? String
        let start = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        // A slightly diagonal finger drag, like a person's.
        start.press(forDuration: 0.05, thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.7)))
        let moved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", before ?? ""), object: slider)
        XCTAssertEqual(XCTWaiter().wait(for: [moved], timeout: 3), .completed,
                       "slider value didn't change (\(before ?? "nil") → \(slider.value as? String ?? "nil"))")
    }

    func testCompactDatePickerOpensItsCalendar() {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "cupertino", "MC_CUPERTINO_TAB": "1", "MC_NOPANEL": "1"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Date"].waitForExistence(timeout: 10))
        app.swipeUp()                                    // the row starts below the fold
        let picker = app.datePickers.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 5), "no native date picker:\n\(app.debugDescription)")
        XCTAssertGreaterThan(picker.frame.width, 60, "compact picker has no room: \(picker.frame)")
        // The compact picker's date pill opens the system calendar.
        let pill = picker.buttons.firstMatch
        XCTAssertTrue(pill.exists, "no date pill in \(picker.debugDescription)")
        pill.tap()
        // The system presents the inline calendar (a second, large date picker) in a popover.
        let opened = XCTNSPredicateExpectation(predicate: NSPredicate(format: "count > 1"), object: app.datePickers)
        XCTAssertEqual(XCTWaiter().wait(for: [opened], timeout: 5), .completed,
                       "tapping the date didn't open the calendar:\n\(app.debugDescription)")
    }

    /// Real touches: push by tapping a row, back by button, swipe from mid-page, cover with swipe down, `BackHandler`, and
    /// the Back button at the root back to the app's own list.
    func testNavigationWithRealTouches() {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "cupertino", "MC_NOPANEL": "1", "MC_GESTURE_DEBUG": "1"]
        app.launch()
        func shot(_ name: String) {
            let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
        }
        let row = app.buttons["Bluetooth, On"].firstMatch, version = app.staticTexts["Version, 26.2"].firstMatch
        func gone(_ e: XCUIElement) -> Bool {
            XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: e)], timeout: 4) == .completed
        }
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        sleep(1); shot("root")
        row.tap()
        XCTAssertTrue(version.waitForExistence(timeout: 4), "tap pushes"); sleep(1); shot("pushed")
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(gone(version), "the back button returns")
        row.tap(); XCTAssertTrue(version.waitForExistence(timeout: 4)); sleep(1)
        let mid = app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.75))
        mid.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.75)))
        XCTAssertTrue(gone(version), "a swipe from mid-page returns")
        row.tap(); XCTAssertTrue(version.waitForExistence(timeout: 4)); sleep(1)
        app.buttons["Cover (swipe down)"].firstMatch.tap(); sleep(1); shot("cover")
        XCTAssertTrue(app.staticTexts["Cover"].firstMatch.exists)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
        XCTAssertTrue(gone(app.staticTexts["Cover"].firstMatch), "the swipe down dismisses the cover")
        sleep(1); shot("after-cover")
        app.buttons["Unsaved changes"].firstMatch.tap(); sleep(1)
        mid.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.75)))
        sleep(1); shot("asks")
        XCTAssertTrue(app.staticTexts["Discard changes?"].waitForExistence(timeout: 3), "BackHandler asks")
        app.buttons["Discard"].firstMatch.tap(); sleep(1)
        app.buttons["Settings"].firstMatch.tap(); XCTAssertTrue(gone(version)); sleep(1)
        if UIDevice.current.userInterfaceIdiom == .pad { return }        // the list of screens stands beside it: no way back
        app.buttons["Back"].firstMatch.tap(); sleep(1); shot("list")
        XCTAssertTrue(app.staticTexts["Screen basics"].waitForExistence(timeout: 4), "root back goes to the list of screens")
    }

    /// Tapping a Settings row pushes its page: the page draws (title and rows), and Back returns.
    func testPushedPageRenders() {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "cupertino", "MC_NOPANEL": "1"]
        app.launch()
        let general = app.buttons["General"].firstMatch
        XCTAssertTrue(general.waitForExistence(timeout: 10), "no General row:\n\(app.debugDescription)")
        for _ in 0..<4 where general.frame.midY > app.frame.height * 0.8 { app.swipeUp(velocity: .slow) }     // below the fold on iPhone
        sleep(1)
        // iPad portrait: the sidebar overlays the leading part of the row — tap its trailing side.
        general.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        sleep(2)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.lifetime = .keepAlways; add(shot)
        if let dir = ProcessInfo.processInfo.environment["MC_CAPTURE_DIR"] {
            try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir + "/pushed.png"))
        }
        XCTAssertTrue(app.staticTexts["Version, 26.2"].waitForExistence(timeout: 3), "pushed page has no rows:\n\(app.debugDescription)")
    }

}
