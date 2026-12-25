import XCTest

/// Photographs the pages of `RefPagesC.swift`, Apple's and ours: `MC_SHOTS=<folder>`, `MC_ONLY=native-menu-1+ours-menu-1`.
/// `MC_TAPS="x,y x,y"` taps there first (points; `x,y,hold` long-presses, `x,y,x2,y2` drags). `MC_HOLD="x,y,x2,y2"`: a picture
/// with the finger still down after that slide. `MC_LIGHT=1` for light only.
final class MenuUITests: XCTestCase {
    @MainActor func testPictures() throws {
        let env = ProcessInfo.processInfo.environment
        guard let folder = env["MC_SHOTS"], let pages = env["MC_ONLY"] else { throw XCTSkip("pictures only on request") }
        let url = URL(fileURLWithPath: folder)
        for page in pages.split(separator: "+") {
            for light in (env["MC_LIGHT"].map { [$0] } ?? ["1", "0"]) {
                let app = XCUIApplication()
                app.launchEnvironment = ["MC_IPAD": String(page), "MC_LIGHT": light, "MC_NOPANEL": "1"]
                app.launch()
                Thread.sleep(forTimeInterval: 1.5)
                func point(_ x: Double, _ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)) }
                for tap in (env["MC_TAPS"] ?? "").split(separator: " ") {
                    let p = tap.split(separator: ",").compactMap { Double($0) }
                    if p.count == 2 { point(p[0], p[1]).tap() }
                    else if p.count == 3 { point(p[0], p[1]).press(forDuration: p[2]) }
                    else { point(p[0], p[1]).press(forDuration: 0.05, thenDragTo: point(p[2], p[3])) }
                    Thread.sleep(forTimeInterval: 1.5)
                }
                let name = "\(page)-\(light == "1" ? "light" : "dark")"
                if let hold = env["MC_HOLD"] {
                    let p = hold.split(separator: ",").compactMap { Double($0) }
                    let from = point(p[0], p[1]), to = point(p[2], p[3])
                    let done = expectation(description: "held")
                    DispatchQueue.global().asyncAfter(deadline: .now() + 2.5) {
                        do { try XCUIScreen.main.screenshot().pngRepresentation.write(to: url.appendingPathComponent(name + "-held.png")) }
                        catch { XCTFail("\(name)-held.png: \(error)") }
                        done.fulfill()
                    }
                    from.press(forDuration: 0.3, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 3)
                    wait(for: [done], timeout: 10)
                } else {
                    try XCUIScreen.main.screenshot().pngRepresentation.write(to: url.appendingPathComponent(name + ".png"))
                    if light == "1" { try app.debugDescription.write(toFile: folder + "/\(name).txt", atomically: true, encoding: .utf8) }
                }
            }
        }
    }
}
