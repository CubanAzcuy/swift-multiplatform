import XCTest

/// How both classes here start the app and keep pictures.
class RemoteCase: XCTestCase {
    fileprivate func shot(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["MC_SHOTS"] else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(folder)/\(name).png"))
    }

    fileprivate func open(_ page: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_PAGE": page, "MC_LIGHT": "0"]
        app.launch(); sleep(2)
        return app
    }

    /// The alert takes the focus and gives it back; Menu cancels it; Menu again goes up to the tabs.
}

/// Drives the test app with the remote.
final class RemoteTests: RemoteCase {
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

    func testAlertAndTabs() {
        let app = open("ours-tabs"), remote = XCUIRemote.shared
        XCTAssert(app.buttons["Alert"].waitForExistence(timeout: 10))
        remote.press(.down); remote.press(.select)
        XCTAssert(app.buttons["Delete"].waitForExistence(timeout: 5), "the button far below the tabs is reached")
        sleep(1); remote.press(.down); remote.press(.select)
        XCTAssert(app.buttons["Delete chosen"].waitForExistence(timeout: 5))
        sleep(1); shot("back-1"); remote.press(.select); sleep(1); shot("back-2")
        XCTAssert(app.buttons["OK"].waitForExistence(timeout: 5), "the focus came back to the button")
        sleep(1); remote.press(.menu)
        XCTAssert(app.buttons["Cancel chosen"].waitForExistence(timeout: 5), "Menu cancels")
        sleep(1); remote.press(.menu); usleep(500_000); remote.press(.right)
        XCTAssert(app.staticTexts["Two"].waitForExistence(timeout: 5), "Menu goes to the tabs, the focus changes the page")
        shot("tabs-end")
    }

    /// Menu, picker, dialog, sheet and a held select: each takes the focus and gives it back.
    func testWhatOpensOverThePage() {
        let app = open("ours-over"), remote = XCUIRemote.shared
        func press(_ b: XCUIRemote.Button) { remote.press(b); usleep(600_000) }
        press(.select)
        XCTAssert(app.buttons["Copy"].waitForExistence(timeout: 5)); press(.select)
        XCTAssert(app.buttons["Copied"].waitForExistence(timeout: 5), "the first item was chosen")
        XCTAssertFalse(app.buttons["Copy"].exists)
        press(.down); press(.select); press(.down); press(.down); press(.select)
        XCTAssert(app.buttons["Fruit, Plum"].waitForExistence(timeout: 5))
        press(.down); press(.select)
        XCTAssert(app.buttons["Cancel"].waitForExistence(timeout: 5)); press(.menu)
        XCTAssertFalse(app.buttons["Cancel"].exists)
        press(.down); press(.select)
        XCTAssert(app.buttons["Done"].waitForExistence(timeout: 5)); press(.select)
        XCTAssertFalse(app.buttons["Done"].exists)
        press(.down); remote.press(.select, forDuration: 0.8); usleep(600_000)
        XCTAssert(app.buttons["Held"].waitForExistence(timeout: 5), "holding opens the menu"); shot("held")
        press(.select)
        XCTAssert(app.buttons["Held it"].waitForExistence(timeout: 5))
        press(.select)
        XCTAssert(app.buttons["Pressed"].waitForExistence(timeout: 5), "a short press still presses")
    }

    /// Select opens a page and the focus goes along; Menu comes back to the row it came from.
    func testPushAndBack() {
        let app = open("ours-list"), remote = XCUIRemote.shared
        remote.press(.down); usleep(500_000); shot("push-0"); remote.press(.select); sleep(1); shot("push-1")
        XCTAssert(app.buttons["Audio page"].waitForExistence(timeout: 5))
        remote.press(.menu); sleep(1); shot("push-2")
        XCTAssertFalse(app.buttons["Audio page"].exists, "Menu goes back")
        remote.press(.select)
        XCTAssert(app.buttons["Audio page"].waitForExistence(timeout: 5), "the focus is on the row it came from")
    }

    /// The keyboard's own button under the letters. Menu would take back what was typed, as in any field of the system.
    private func finishTyping() {
        for _ in 0..<6 { XCUIRemote.shared.press(.down); usleep(300_000) }
        shot("done")
        XCUIRemote.shared.press(.select)
    }

    /// Select on a text field opens the TV's keyboard; what is typed there ends up in the field.
    func testTyping() {
        let app = open("ours"), remote = XCUIRemote.shared
        for _ in 0..<4 { remote.press(.down); usleep(300_000) }
        remote.press(.select); sleep(2); shot("typing-1")
        XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 5), "the keyboard is open")
        XCTAssert(app.staticTexts["Holds Text"].exists)
        remote.press(.select); sleep(1); shot("typing-2")
        finishTyping(); sleep(2); shot("typing-3")
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        let holds = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Holds '")).firstMatch.label
        XCTAssertEqual(holds.count, "Holds Text".count + 1, "one letter more: \(holds)"); XCTAssert(holds.hasPrefix("Holds Text"), holds)
        remote.press(.select)
        XCTAssert(app.keyboards.firstMatch.waitForExistence(timeout: 5), "the focus is on the field again")
    }

    /// The search page starts at the letters; a letter, a suggestion, a result.
    func testSearchPage() {
        let app = open("ours-search"), remote = XCUIRemote.shared
        remote.press(.select)
        XCTAssert(app.buttons["Result 0 a"].waitForExistence(timeout: 5), "a letter is typed")
        remote.press(.down); usleep(600_000); remote.press(.select)
        XCTAssert(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Result 0 s'")).firstMatch.waitForExistence(timeout: 5), "a suggestion fills the field")
        remote.press(.down); usleep(600_000); remote.press(.select)
        XCTAssert(app.buttons["Result 0 chosen"].waitForExistence(timeout: 5), "down again is in the results")
    }

    /// The tab bar leaves with the page and is back at its top.
    func testTabBarScrollsAway() {
        let app = open("ours-scroll"), remote = XCUIRemote.shared
        for _ in 0..<11 { remote.press(.down); usleep(350_000) }
        remote.press(.select); sleep(1); shot("away-1")
        XCTAssert(app.buttons["Row 10 chosen"].exists || app.buttons["Row 11 chosen"].exists)
        XCTAssertFalse(app.buttons["Two"].exists && app.buttons["Two"].isHittable, "the tab bar left with the page")
        let bar = app.buttons.matching(NSPredicate(format: "label == 'Listen'")).firstMatch
        XCTAssertFalse(bar.exists && bar.frame.maxY > 0 && bar.isHittable, "the tab bar left with the page")
        for _ in 0..<12 { remote.press(.up); usleep(350_000) }
        sleep(1); shot("away-2")
        remote.press(.right)
        XCTAssert(app.buttons["Two"].waitForExistence(timeout: 5), "up at the top the tabs have the focus, right goes to the next")
    }

    /// The sidebar: select goes into a tab's page, left and Menu come back.
    func testSidebar() {
        let app = open("ours-side"), remote = XCUIRemote.shared
        func go(_ b: [XCUIRemote.Button], _ name: String) {
            for x in b { remote.press(x); usleep(800_000) }
            XCTAssert(app.buttons["\(name) chosen"].waitForExistence(timeout: 5), name)
        }
        go([.down, .down, .select, .select], "Albums page")
        shot("side-2")
        go([.left, .up, .select, .select], "Two")
        go([.menu, .up, .select, .select], "Row 0")
        shot("side-3")
    }

    /// A field without a look opens the TV's keyboard; what is typed comes back.
    func testBasicField() {
        let app = open("ours-basic"), remote = XCUIRemote.shared
        remote.press(.down); usleep(500_000); remote.press(.select); sleep(3); shot("basic-1")
        XCTAssert(app.keyboards.firstMatch.exists || app.buttons["done"].exists || app.otherElements["UIKeyboardLayoutStar"].exists, "the keyboard is open")
        remote.press(.select); sleep(1)
        finishTyping(); sleep(2); shot("basic-2")
        XCTAssert(app.buttons["First"].exists)
        let holds = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Field holds '")).firstMatch.label
        XCTAssertEqual(holds.count, "Field holds Plain".count + 1, "one letter more: \(holds)"); XCTAssert(holds.hasPrefix("Field holds Plain"), holds)
    }

    /// The focused button goes: another has the focus, and the remote still works.
    func testFocusAfterTheFocusedButtonIsGone() {
        let app = open("ours-more"), remote = XCUIRemote.shared
        XCTAssert(app.buttons["Gone 1"].waitForExistence(timeout: 5))
        remote.press(.select); usleep(800_000)
        XCTAssertFalse(app.buttons["Gone 1"].exists)
        remote.press(.select); usleep(800_000)
        XCTAssertEqual(["Gone 2", "Gone 3"].filter { app.buttons[$0].exists }.count, 1, "a neighbour had the focus and is gone too")
        remote.press(.select); usleep(800_000)
        XCTAssertFalse(app.buttons["Gone 2"].exists || app.buttons["Gone 3"].exists)
        remote.press(.select); usleep(800_000)
        XCTAssertFalse(app.staticTexts["Said Nothing"].exists, "the row below has it when the first is empty")
    }
    /// Read from the right, left goes on in the row.
    func testLeftGoesOnInARowFromTheRight() {
        let app = open("ours-more"), remote = XCUIRemote.shared
        XCTAssert(app.buttons["First item"].waitForExistence(timeout: 5))
        XCTAssertGreaterThan(app.buttons["First item"].frame.minX, app.buttons["Second item"].frame.maxX)
        remote.press(.down); usleep(500_000)
        for _ in 0..<3 { remote.press(.right); usleep(500_000) }        // to the first, at the right end
        remote.press(.select)
        XCTAssert(app.staticTexts["Said First"].waitForExistence(timeout: 5))
        remote.press(.left); usleep(500_000); remote.press(.select)
        XCTAssert(app.staticTexts["Said Second"].waitForExistence(timeout: 5))
        remote.press(.right); usleep(500_000); remote.press(.select)
        XCTAssert(app.staticTexts["Said First"].waitForExistence(timeout: 5))
    }
    func testPlayPauseReachesTheFocusedPage() {
        let app = open("ours-more"), remote = XCUIRemote.shared
        XCTAssert(app.staticTexts["Played 0"].waitForExistence(timeout: 5))
        remote.press(.playPause)
        XCTAssert(app.staticTexts["Played 1"].waitForExistence(timeout: 5))
        remote.press(.playPause)
        XCTAssert(app.staticTexts["Played 2"].waitForExistence(timeout: 5))
    }
}

/// Probes, not tests: nothing here can fail. Run by name with MC_SHOTS, MC_MOTION or MC_ONLY.
final class RemoteProbes: RemoteCase {
    private static let over: [XCUIRemote.Button] = [.select, .down, .down, .menu, .down, .select, .menu, .down, .select, .down, .menu, .down, .select, .menu]
    private static let long: [XCUIRemote.Button] = Array(repeating: .right, count: 8) + [.left, .left, .left, .left, .left, .left] + Array(repeating: .down, count: 14) + Array(repeating: .up, count: 12)

    /// Pictures and frames of Apple's own controls at rest, focused and pressed (needs MC_SHOTS; a probe, not a test).
    func testNativeReference() throws {
        guard let folder = ProcessInfo.processInfo.environment["MC_SHOTS"] else { throw XCTSkip("set MC_SHOTS") }
        let remote = XCUIRemote.shared
        let only = ProcessInfo.processInfo.environment["MC_ONLY"]       // pages, "ours+ours-list"
        for (page, moves) in ([("native", [.right, .right, .right, .right, .down, .left, .left, .left, .down, .right, .down, .down, .down]),
                              ("native-list", [.down, .down, .down, .down, .down]), ("native-tabs", [.right, .left, .down, .select, .down]), ("native-fonts", []),
                              ("ours", [.right, .right, .right, .right, .down, .left, .left, .left, .down, .right, .down, .down, .down]),
                              ("native-over", Self.over), ("ours-over", Self.over),
                              ("native-long", Self.long), ("ours-long", Self.long), ("ours-tabs", [.right, .left, .down, .select, .down]),
                              ("ours-list", [.down, .down, .down, .down, .down])] as [(String, [XCUIRemote.Button])]).filter({ only == nil || only!.split(separator: "+").contains(Substring($0.0)) }) {
            for light in page == "native-fonts" || page.hasSuffix("long") ? [false] : [false, true] {
                let app = XCUIApplication()
                app.launchEnvironment = ["MC_PAGE": page, "MC_LIGHT": light ? "1" : "0"]
                app.launch(); sleep(2)
                let base = "\(page)-\(light ? "light" : "dark")"
                shot("\(base)-0")
                if !light { try? app.debugDescription.write(toFile: "\(folder)/\(base).txt", atomically: true, encoding: .utf8) }
                for (i, m) in moves.enumerated() { remote.press(m); usleep(700_000); shot("\(base)-\(i + 1)") }
            }
        }
    }

    /// Slow steps for a recording of how the focus moves and a press looks (Apple's page or, with MC_PAGE unset, ours).
    func testMotionForRecording() throws {
        guard ProcessInfo.processInfo.environment["MC_MOTION"] != nil else { throw XCTSkip("set MC_MOTION") }
        let app = XCUIApplication(), remote = XCUIRemote.shared
        app.launchEnvironment = ["MC_PAGE": ProcessInfo.processInfo.environment["MC_PAGE"] ?? "", "MC_LIGHT": "0"]
        app.launch(); sleep(3)
        for _ in 0..<2 { remote.press(.right); sleep(1) }
        for _ in 0..<2 { remote.press(.select); sleep(1) }
        remote.press(.select, forDuration: 0.6); sleep(1)
    }

    /// `MC_ONLY` = pages with a "+" between, `MC_STEPS` = buttons (d u l r s m) after each of which a picture is taken.
    func testPages() throws {
        let env = ProcessInfo.processInfo.environment
        guard let pages = env["MC_ONLY"] else { throw XCTSkip("needs MC_ONLY") }
        for page in pages.split(separator: "+").map(String.init) {
            _ = open(page); sleep(2)
            shot("\(page)-0")
            for (i, c) in (env["MC_STEPS"] ?? "").enumerated() {
                let b: [Character: XCUIRemote.Button] = ["d": .down, "u": .up, "l": .left, "r": .right, "s": .select, "m": .menu]
                if let b = b[c] { XCUIRemote.shared.press(b) }
                usleep(900_000); shot("\(page)-\(i + 1)")
            }
        }
    }
}
