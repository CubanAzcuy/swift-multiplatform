import XCTest

/// Presses keys of a hardware keyboard on `native-focus` and `ours-focus`. `MC_KEYS`: tab, shift+tab, up, down, left, right, space, return, esc,
/// `!` a picture (XCUITest never delivers Return, not even to a UITextView), `x,y` a tap; what the page logged goes to `<page>.txt`.
final class FocusUITests: XCTestCase {
    /// Tab, arrows and Space do on our page what they do on SwiftUI's.
    @MainActor func testTheSameKeysDoTheSame() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "an iPhone has no focus without Full Keyboard Access")
        var said: [[String]] = []
        for page in ["native-focus", "ours-focus"] {
            let app = XCUIApplication()
            app.launchEnvironment = ["MC_IPAD": page, "MC_NOPANEL": "1", "MC_LIGHT": "1"]
            app.launch()
            let log = app.staticTexts["log"].firstMatch
            XCTAssertTrue(log.waitForExistence(timeout: 10), page)
            Thread.sleep(forTimeInterval: 1)
            var steps: [String] = []
            for (key, flags) in [(XCUIKeyboardKey.tab, XCUIElement.KeyModifierFlags()), (.downArrow, []), (.space, []), (.downArrow, []), (.space, []), (.upArrow, []), (.space, []),
                                 (.tab, []), (.tab, .shift), (.space, [])] {
                app.typeKey(key, modifierFlags: flags)
                Thread.sleep(forTimeInterval: 0.3)
                steps.append(log.label)
            }
            print("FOCUS|\(page)|\(steps)")
            said.append(steps)
        }
        XCTAssertTrue(said[0].contains { $0 != "-" }, "the keys reached nothing")
        XCTAssertEqual(said[1], said[0])
    }

    @MainActor func testKeys() throws {
        let env = ProcessInfo.processInfo.environment
        guard let steps = env["MC_KEYS"]?.split(separator: " ").map(String.init), let dir = env["MC_SHOTS"] else { throw XCTSkip("needs MC_KEYS and MC_SHOTS") }
        let keys: [String: XCUIKeyboardKey] = ["tab": .tab, "up": .upArrow, "down": .downArrow, "left": .leftArrow, "right": .rightArrow, "space": .space, "return": .return, "esc": .escape,
                                               "home": .home, "enter": .enter, "end": .end]
        for page in (env["MC_ONLY"] ?? "native-focus+ours-focus").split(separator: "+").map(String.init) {
            let app = XCUIApplication()
            app.launchEnvironment = ["MC_IPAD": page, "MC_NOPANEL": "1", "MC_LIGHT": env["MC_LIGHT"] ?? "1"]
            app.launch()
            Thread.sleep(forTimeInterval: 1.5)
            var shot = 0, log = ""
            for s in steps {
                if s == "!" {
                    Thread.sleep(forTimeInterval: 0.5)
                    try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(page)-\(shot).png")); shot += 1
                } else if s.contains(",") {
                    let p = s.split(separator: ",").compactMap { Double($0) }
                    app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: p[0], dy: p[1])).tap()
                } else if s == "newline" { app.typeKey("\n", modifierFlags: [])
                } else if s == "linefeed" { app.typeText("\n")
                } else if s.hasPrefix("shift+"), let k = keys[String(s.dropFirst(6))] { app.typeKey(k, modifierFlags: .shift)
                } else if let k = keys[s] { app.typeKey(k, modifierFlags: []) } else { XCTFail("no key \(s)") }
                Thread.sleep(forTimeInterval: 0.15)
                let l = app.staticTexts["log"].firstMatch
                log += "\(s): \(l.exists ? l.label : "?")\n"
            }
            try log.write(toFile: "\(dir)/\(page).txt", atomically: true, encoding: .utf8)
        }
    }
}
