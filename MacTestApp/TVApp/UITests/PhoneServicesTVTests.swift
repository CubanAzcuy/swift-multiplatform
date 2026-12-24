import XCTest

/// The platform bridge on Apple TV: what the system can't do must say so, and nothing may crash.
final class PhoneServicesTVTests: XCTestCase {
    func testWhatAppleTVCannotDoSaysSo() {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_PAGE": "phone"]
        app.launch()
        sleep(3)
        shot("page")
        press(app, "Pick a photo")
        expect(app, "unsupported .*")
        press(app, "Share")
        expect(app, "Share: unsupported .*")
        press(app, "Post a notification")
        expect(app, "Notification: unsupported .*")
        press(app, "Take a picture")
        sleep(5)
        shot("camera")
        XCTAssertEqual(app.state, .runningForeground)
    }
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    /// Moves the focus down (or up) to the button and selects it.
    private func press(_ app: XCUIApplication, _ start: String) {
        let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
        for direction in [XCUIRemote.Button.down, .up] {
            for _ in 0..<30 where !(b.exists && b.hasFocus) { XCUIRemote.shared.press(direction) }
        }
        XCTAssertTrue(b.hasFocus, "no focus on \(start)")
        XCUIRemote.shared.press(.select)
    }
    private func expect(_ app: XCUIApplication, _ pattern: String) {
        let text = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 10), "no line like \(pattern) in \(app.staticTexts.allElementsBoundByIndex.map(\.label))")
    }
}
