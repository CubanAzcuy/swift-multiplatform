import XCTest

/// Drives the drag page of an iPhone's sheet (`MC_SHEET=native-pdrag`) while the simulator is being recorded: up to large, back to
/// medium, and down until it closes, three times.
final class SheetFilmUITests: XCTestCase {
    @MainActor func testDrags() throws {
        guard let page = ProcessInfo.processInfo.environment["MC_SHEET"] else { throw XCTSkip("films only on request") }
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_IPAD": page, "MC_LIGHT": "1", "MC_NOPANEL": "1"]
        app.launch()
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
