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
        // The buttons by their place on the page, from the first, which has the focus.
        press(10)
        shot("photo")
        expect(app, "unsupported .*")
        press(14)
        expect(app, "Share: unsupported .*")
        press(16)
        expect(app, "Notification: unsupported .*")
        press(7)
        sleep(5)
        shot("camera")
        expect(app, "(unsupported|denied|restricted) .*camera.*")        // an Apple TV has none
        XCTAssertEqual(app.state, .runningForeground)
    }
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    private var place = 0
    /// Moves the focus to the button at `index` and selects it.
    private func press(_ index: Int) {
        while place != index {
            XCUIRemote.shared.press(place < index ? .down : .up)
            place += place < index ? 1 : -1
            usleep(400_000)
        }
        XCUIRemote.shared.press(.select)
        sleep(1)
    }
    private func expect(_ app: XCUIApplication, _ pattern: String) {
        let text = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 10), "no line like \(pattern) in \(app.staticTexts.allElementsBoundByIndex.map(\.label))")
    }
}
