import XCTest

/// Drives the test app with the remote.
final class RemoteTests: XCTestCase {
    private func shot(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["MC_SHOTS"] else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(folder)/\(name).png"))
    }

    func testSelectAndMove() {
        continueAfterFailure = false
        let app = XCUIApplication(), remote = XCUIRemote.shared
        app.launch()
        let play = app.buttons["Play"]
        XCTAssert(play.waitForExistence(timeout: 20))
        sleep(1); shot("tv-1-start")
        remote.press(.select)
        XCTAssert(app.buttons["Pressed 1 times"].waitForExistence(timeout: 5), "the first button has the focus from the start")
        remote.press(.right); sleep(1); shot("tv-2-right")
        remote.press(.select)
        XCTAssert(app.buttons["Pressed 2 times"].waitForExistence(timeout: 5))
        remote.press(.right); remote.press(.select)
        XCTAssert(app.buttons["Pressed 0 times"].waitForExistence(timeout: 5), "Delete")
        for _ in 0..<3 { remote.press(.down) }
        sleep(1); shot("tv-3-down")
    }
}
