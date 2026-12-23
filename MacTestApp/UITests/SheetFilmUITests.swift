import XCTest

/// Drives a page while the simulator is being recorded. `MC_SHEET=native-pdrag`: an iPhone's sheet up to large, back to medium, and
/// down until it closes, three times. `MC_FILM=<page>` with `MC_LAND=1`: the page turned to landscape, left to run; with
/// `MC_TAPS="x,y x,y"` (points): tapped there in turn, three times over.
final class SheetFilmUITests: XCTestCase {
    @MainActor private func launch(_ page: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_IPAD": page, "MC_LIGHT": "1", "MC_NOPANEL": "1"]
        app.launch()
        return app
    }

    @MainActor func testFilm() throws {
        let env = ProcessInfo.processInfo.environment
        guard let page = env["MC_FILM"] else { throw XCTSkip("films only on request") }
        XCUIDevice.shared.orientation = env["MC_LAND"] == "1" ? .landscapeLeft : .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = launch(page)
        let taps = (env["MC_TAPS"] ?? "").split(separator: " ").map { $0.split(separator: ",").compactMap { Double($0) } }
        guard !taps.isEmpty else { Thread.sleep(forTimeInterval: 12); return }
        Thread.sleep(forTimeInterval: 2)
        for _ in 0..<3 {
            for p in taps {
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: p[0], dy: p[1])).tap()
                Thread.sleep(forTimeInterval: 1.2)
            }
        }
    }

    @MainActor func testDrags() throws {
        guard let page = ProcessInfo.processInfo.environment["MC_SHEET"] else { throw XCTSkip("films only on request") }
        let app = launch(page)
        Thread.sleep(forTimeInterval: 2)
        func point(_ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)) }
        func drag(_ from: Double, _ to: Double) {
            point(from).press(forDuration: 0.05, thenDragTo: point(to), withVelocity: 600, thenHoldForDuration: 0)
            Thread.sleep(forTimeInterval: 1.5)
        }
        for _ in 0..<3 {
            drag(0.52, 0.20)      // the grabber at medium, up
            drag(0.12, 0.45)      // and down again from large
            drag(0.52, 0.85)      // down and away
            Thread.sleep(forTimeInterval: 1.5)
        }
    }
}
