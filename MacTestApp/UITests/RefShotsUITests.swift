import XCTest

/// Pictures of the reference pages on any simulator. `MC_TAPS` is a list of "x,y" taps, "x,y>x,y" drags (held at the end, so
/// that nothing is thrown) and "t:words" to type.
final class RefShotsUITests: XCTestCase {
    @MainActor func testPictures() throws {
        let env = ProcessInfo.processInfo.environment
        guard let folder = env["MC_SHOTS"], let pages = env["MC_ONLY"] else { throw XCTSkip("pictures only on request") }
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = env["MC_LANDS"] == "1" ? .landscapeLeft : .portrait
        for page in pages.split(separator: "+") {
            for light in (env["MC_LIGHTS"] ?? "1,0").split(separator: ",").map(String.init) {
                let app = XCUIApplication()
                app.launchEnvironment = ["MC_IPAD": String(page), "MC_LIGHT": light]
                app.launch()
                Thread.sleep(forTimeInterval: 2)
                let origin = app.coordinate(withNormalizedOffset: .zero)
                func at(_ s: Substring) -> XCUICoordinate { let p = s.split(separator: ",").compactMap { Double($0) }; return origin.withOffset(CGVector(dx: p[0], dy: p[1])) }
                for step in (env["MC_TAPS"] ?? "").split(separator: " ") {
                    if step.hasPrefix("w:") { Thread.sleep(forTimeInterval: Double(step.dropFirst(2)) ?? 0) }
                    else if step.hasPrefix("t:") { app.typeText(String(step.dropFirst(2))) }
                    else if step.contains(">") {
                        let ends = step.split(separator: ">")
                        at(ends[0]).press(forDuration: 0.05, thenDragTo: at(ends[1]), withVelocity: .slow, thenHoldForDuration: 0.4)
                    } else { at(step).tap() }
                    Thread.sleep(forTimeInterval: 1.2)
                }
                try app.windows.firstMatch.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(page)-\(light == "1" ? "light" : "dark").png"))
            }
        }
    }
}
