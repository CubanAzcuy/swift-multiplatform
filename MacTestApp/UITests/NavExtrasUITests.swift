import XCTest

/// The finger for `RefPagesF.swift`, on Apple's pages and ours: `MC_SHOTS=<folder>`, `MC_ONLY=native-hide+ours-hide`. Each page's motion.txt and pictures land there.
final class NavExtrasUITests: XCTestCase {
    @MainActor func testMotion() throws {
        let env = ProcessInfo.processInfo.environment
        guard let folder = env["MC_SHOTS"], let pages = env["MC_ONLY"] else { throw XCTSkip("only on request") }
        for page in pages.split(separator: "+").map(String.init) {
            let app = XCUIApplication()
            app.launchEnvironment = ["MC_IPAD": page, "MC_LIGHT": env["MC_LIGHT"] ?? "1", "MC_NOPANEL": "1"]
            app.launch(); Thread.sleep(forTimeInterval: 2)
            func shot(_ n: String) {
                do { try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(folder)/\(page)-\(n).png")) }
                catch { XCTFail("\(page)-\(n).png: \(error)") }
            }
            func dump() {
                do { try app.debugDescription.write(toFile: "\(folder)/\(page).txt", atomically: true, encoding: .utf8) }
                catch { XCTFail("\(page).txt: \(error)") }
            }
            func drag(_ y0: CGFloat, _ y1: CGFloat, _ seconds: Double, x: CGFloat = 300) throws {
                var t = TouchSequence(); let n = max(2, Int(seconds * 60))
                var f = (0...n).map { (at: seconds * Double($0) / Double(n), to: CGPoint(x: x, y: y0 + (y1 - y0) * CGFloat($0) / CGFloat(n))) }
                f.append((seconds + 0.3, CGPoint(x: x, y: y1)))          // rests, so nothing is thrown
                t.fingers.append(f); try t.play(); Thread.sleep(forTimeInterval: 1.2)
            }
            if let list = env["MC_DRAGS"] {        // "y0,y1,seconds y0,y1,seconds"
                for (i, d) in list.split(separator: " ").enumerated() {
                    let v = d.split(separator: ",").compactMap { Double($0) }
                    try drag(v[0], v[1], v[2]); shot("d\(i)")
                }
            } else if page.contains("-kb-") {
                (page.contains("editor") ? app.textViews.firstMatch : app.textFields.firstMatch).tap(); Thread.sleep(forTimeInterval: 1.2)
                print("KB", page, "up", app.keyboards.count)
                shot("0"); try drag(400, 360, 0.3); shot("1")
                if app.keyboards.count > 0 { try drag(350, 700, 0.8); shot("2") }
                if app.keyboards.count > 0 { try drag(450, 800, 0.8); shot("3") }
                print("KB", page, app.keyboards.count)
            } else if page.contains("hide") {
                shot("0"); try drag(600, 585, 0.2); try drag(600, 560, 0.3); shot("1"); try drag(600, 400, 0.4); shot("2"); try drag(400, 420, 0.3); shot("3"); try drag(300, 500, 0.3); shot("4")
                try drag(600, 300, 0.4); app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); Thread.sleep(forTimeInterval: 1); shot("5")
            } else if page.contains("history") {
                shot("0")
                let done = expectation(description: "held")
                DispatchQueue.global().asyncAfter(deadline: .now() + 2.5) { shot("held"); done.fulfill() }
                var t = TouchSequence(); t.fingers.append([(0, CGPoint(x: 38, y: 84)), (3.5, CGPoint(x: 38, y: 84))]); try t.play()
                wait(for: [done], timeout: 10); Thread.sleep(forTimeInterval: 0.6); shot("1")
                dump()
                let row = app.buttons["Albums"].firstMatch
                if row.exists { row.tap(); Thread.sleep(forTimeInterval: 1); shot("2") }
            } else if page.contains("find") {
                app.buttons["Find"].firstMatch.tap(); Thread.sleep(forTimeInterval: 1.5); shot("0"); app.typeText("cat"); Thread.sleep(forTimeInterval: 1); shot("1")
                dump()
            } else if page.contains("subtitle") {
                shot("0"); try drag(600, 500, 0.3); shot("1")
            } else { (app.buttons["Open"].exists ? app.buttons["Open"] : app.staticTexts["Open"]).firstMatch.tap(); Thread.sleep(forTimeInterval: 2); shot("0"); dump() }
            app.terminate()
        }
    }
}
