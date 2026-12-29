import XCTest

/// Uses any installed app by hand: `MC_APP` is its bundle id, `MC_STEPS` what to do, one after the other, `MC_SHOTS` the folder for pictures.
/// `x,y` a tap (parts of the screen, 0 to 1), `type:text` (`_` is a space), `up` a swipe up in the middle, `edge` the swipe back, `wait:seconds`,
/// `key:up|down|left|right|select|menu|playPause` (Apple TV's remote), `again` ends and starts the app, `shot:name` a picture, `texts:name` every text.
final class DriveUITests: XCTestCase {
    @MainActor func testDrive() throws {
        let env = ProcessInfo.processInfo.environment
        guard let id = env["MC_APP"], let steps = env["MC_STEPS"], let dir = env["MC_SHOTS"] else { throw XCTSkip("needs MC_APP, MC_STEPS and MC_SHOTS") }
        let app = XCUIApplication(bundleIdentifier: id)
        app.launch()
        for step in steps.split(separator: " ").map(String.init) {
            let part = step.split(separator: ":", maxSplits: 1).map(String.init), value = part.count > 1 ? part[1] : ""
            switch part[0] {
            case "wait": Thread.sleep(forTimeInterval: Double(value) ?? 1)
            case "again": app.terminate(); app.launch()
            case "shot": try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(value).png"))
            case "texts": try app.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: "\n").write(toFile: "\(dir)/\(value).txt", atomically: true, encoding: .utf8)
            #if os(tvOS)
            case "key":
                let keys: [String: XCUIRemote.Button] = ["up": .up, "down": .down, "left": .left, "right": .right, "select": .select, "menu": .menu, "playPause": .playPause]
                XCUIRemote.shared.press(try XCTUnwrap(keys[value], value))
            #else
            case "type": app.typeText(value.replacingOccurrences(of: "_", with: " "))
            case "up": point(app, 0.5, 0.7).press(forDuration: 0.05, thenDragTo: point(app, 0.5, 0.45))
            case "edge": point(app, 0.001, 0.5).press(forDuration: 0.05, thenDragTo: point(app, 0.8, 0.5))
            #endif
            default:
                #if os(tvOS)
                XCTFail("no step \(step)")
                #else
                let p = step.split(separator: ",").compactMap { Double($0) }
                guard p.count == 2 else { XCTFail("no step \(step)"); continue }
                point(app, p[0], p[1]).tap()
                #endif
            }
        }
        XCTAssertNotEqual(app.state, .notRunning)
    }
    #if !os(tvOS)
    @MainActor private func point(_ app: XCUIApplication, _ x: Double, _ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
    #endif
}
