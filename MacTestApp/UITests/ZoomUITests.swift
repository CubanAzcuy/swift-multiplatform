#if !targetEnvironment(macCatalyst)     // a Mac app has no pinch in XCUITest
import XCTest

/// Drives the "zoom" pages while the simulator is filmed. `MC_ONLY` = a page, `MC_STEPS` = steps: "tap x,y", "drag x,y x,y speed hold",
/// "pinch", "wait s".
final class ZoomUITests: XCTestCase {
    /// What a UIScrollView (limits 1 and 3) gives of a pinch past its limits: prints "asked zoom" pairs. The numbers are in ZoomableScrollTests.
    func testNativeZoomBand() throws {
        for (page, scale, velocity) in [("max", 2.5, 2.0), ("min", 0.3, -1.0)] {
            let app = XCUIApplication()
            app.launchEnvironment = ["MC_IPAD": "native-zoomband-\(page)", "MC_NOPANEL": "1"]
            app.launch()
            XCTAssertTrue(app.staticTexts["log"].waitForExistence(timeout: 10))
            app.scrollViews.firstMatch.pinch(withScale: scale, velocity: velocity)
            Thread.sleep(forTimeInterval: 1)
            print("ZOOMBAND|\(page)|\(app.staticTexts["log"].label)")
            XCTAssertGreaterThan(app.staticTexts["log"].label.count, 20)
        }
    }

    func testDrive() throws {
        let env = ProcessInfo.processInfo.environment
        guard let page = env["MC_ONLY"], let steps = env["MC_STEPS"] else { throw XCTSkip("needs MC_ONLY and MC_STEPS") }
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_IPAD": page, "MC_NOPANEL": "1", "MC_LIGHT": env["MC_LIGHT"] ?? "1"]
        app.launch()
        Thread.sleep(forTimeInterval: 1.5)
        func point(_ s: String) -> XCUICoordinate {
            let p = s.split(separator: ",").compactMap { Double($0) }
            return app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: p[0], dy: p[1]))
        }
        for step in steps.split(separator: ";") {
            let w = step.split(separator: " ").map(String.init)
            switch w[0] {
            case "tap": point(w[1]).tap()
            case "drag": point(w[1]).press(forDuration: 0.05, thenDragTo: point(w[2]), withVelocity: XCUIGestureVelocity(Double(w[3])!), thenHoldForDuration: Double(w[4])!)
            case "pinch": app.pinch(withScale: 0.3, velocity: -1.5)
            default: Thread.sleep(forTimeInterval: Double(w[1])!)
            }
            Thread.sleep(forTimeInterval: 1)
        }
    }
}
#endif
