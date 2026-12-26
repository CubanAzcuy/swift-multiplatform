import XCTest

/// The platform bridge on a simulator: the system's own questions, photo picker and notifications, on the "Phone services" page.
/// Each test says in its name what it needs; `xcrun simctl uninstall` before a run makes the questions come again.
final class PhoneServicesUITests: XCTestCase {
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    override func setUp() { continueAfterFailure = false }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "phone", "MC_NOPANEL": "1"]
        app.launch()
        XCTAssertTrue(button(app, "Pick a photo").waitForExistence(timeout: 20))
        return app
    }
    private func button(_ app: XCUIApplication, _ start: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
    }
    private func tap(_ app: XCUIApplication, _ start: String) {
        let b = button(app, start)
        for _ in 0..<6 where !b.isHittable { app.swipeUp() }
        for _ in 0..<6 where !b.isHittable { app.swipeDown() }
        b.tap()
    }
    /// The page's line that says what came back.
    private func expect(_ app: XCUIApplication, _ pattern: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        let text = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: timeout),
                      "no line like \(pattern) in \(app.staticTexts.allElementsBoundByIndex.map(\.label))", file: file, line: line)
    }
    private func answerQuestion(_ labels: [String]) {
        for label in labels {
            let b = springboard.buttons[label]
            if b.waitForExistence(timeout: 5) { b.tap(); return }
        }
        XCTFail("no question from the system: \(springboard.buttons.allElementsBoundByIndex.map(\.label))")
    }
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    func test1PhotosArePickedWithoutPermission() {
        let app = launch()
        tap(app, "Pick a photo")
        let photo = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo' OR label BEGINSWITH 'Screenshot'")).firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 20), app.debugDescription)
        shot("picker")
        // The picker is another process's view: its elements are found, but not "hittable".
        photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        expect(app, "Photo: .*, [0-9]+ bytes", timeout: 30)
        shot("picked")
    }

    func test2PickerCancelledAndCameraMissing() {
        let app = launch()
        tap(app, "Pick a photo")
        let cancel = app.buttons.matching(NSPredicate(format: "label IN {'Cancel', 'Close'}")).firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 20), app.debugDescription)
        cancel.tap()
        expect(app, "No photo chosen")
        tap(app, "Take a picture")
        expect(app, "unavailable .*")
    }

    func test3NotificationsAllowedShownAndTapped() {
        let app = launch()
        tap(app, "Notification permission")
        answerQuestion(["Allow"])
        expect(app, "Notifications: granted")
        // In front: a banner over the app.
        tap(app, "Post a notification")
        expect(app, "Notification: done")
        // The banner is not in SpringBoard's accessibility tree on this system, so it is tapped where it is; the screenshot shows it.
        sleep(2)
        shot("banner in front")
        tapBanner()
        expect(app, "Notification 1 was tapped")
        // Scheduled, and the app gone by then: the tap starts it, and the page hears of it when it is opened.
        sleep(6)      // the first banner has left
        tap(app, "Notification in 10 seconds")
        expect(app, "Scheduled: done")
        app.terminate()
        XCTAssertEqual(app.state, .notRunning)
        sleep(11)
        shot("banner with the app gone")
        tapBanner()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), "the tap did not start the app")
        let page = app.staticTexts["Phone services"].firstMatch
        // The list of pages is the whole screen on iPhone and the left column on iPad.
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.85)), high = app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.2))
        for _ in 0..<8 where !(page.exists && page.isHittable) { low.press(forDuration: 0.05, thenDragTo: high) }
        page.tap()
        expect(app, "Notification 2 was tapped")
        shot("tapped")
    }
    private func tapBanner() {
        // In points from the top: the banner sits there on iPhone and iPad alike.
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 66)).tap()
    }

    func test4PhotoLibraryQuestion() {
        XCUIApplication().resetAuthorizationStatus(for: .photos)     // asked again in every run
        let app = launch()
        tap(app, "Photo library permission")
        answerQuestion(["Allow Full Access", "Allow Access to All Photos"])
        expect(app, "Photo library: granted")
    }

    /// After `xcrun simctl privacy <device> revoke photos dev.swiftmultiplatform.lab`.
    func test5PhotoLibraryRefused() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MC_PHOTOS_REVOKED"] == "1", "needs `simctl privacy revoke` first (MC_PHOTOS_REVOKED=1)")
        let app = launch()
        expect(app, "Network: .*")
        XCTAssertTrue(button(app, "Photo library permission (permanentlyDenied)").waitForExistence(timeout: 10))
    }
    /// On iPad and Mac the share sheet is a popover, which the system ends the app over if it has no place.
    func test6ShareSheetOpensAndCloses() {
        let app = launch()
        tap(app, "Share")
        let sheet = app.otherElements["ActivityListView"].firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 10), "no share sheet:\n\(app.debugDescription)")
        shot("share sheet")
        XCTAssertEqual(app.state, .runningForeground)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap()
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: sheet)
        XCTAssertEqual(XCTWaiter().wait(for: [closed], timeout: 5), .completed, "the share sheet stayed")
    }
}
