import XCTest

/// Types with the keyboards that are switched on in the simulator (`AppleKeyboards`), first in Apple's text view, then in ours.
/// `MC_KEYS` = steps such as "n i h o n g o ! space ! return !": key names, and `!` for a picture. Without it the test is skipped.
final class ImeUITests: XCTestCase {
    func testCompose() throws {
        let env = ProcessInfo.processInfo.environment
        guard let steps = env["MC_KEYS"]?.split(separator: " ").map(String.init), let dir = env["MC_SHOTS"] else { throw XCTSkip("needs MC_KEYS and MC_SHOTS") }
        var typed: [String] = []
        for page in ["native-ime", "ours-ime"] {
            let app = XCUIApplication()
            app.launchEnvironment = ["MC_IPAD": page, "MC_NOPANEL": "1", "MC_LANG": env["MC_LANG"] ?? "ja", "MC_SIZE": env["MC_SIZE"] ?? "28"]
            app.launch()
            Thread.sleep(forTimeInterval: 1)
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 60, dy: 120)).tap()
            guard app.keyboards.firstMatch.waitForExistence(timeout: 8) else { XCTFail("\(page): no keyboard"); continue }
            Thread.sleep(forTimeInterval: 1)
            var shot = 0
            for s in steps {
                if s == "!" {
                    Thread.sleep(forTimeInterval: 0.7)
                    try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(page)-\(shot).png")); shot += 1
                    if shot == 1 { try app.keyboards.firstMatch.debugDescription.write(toFile: "\(dir)/\(page).txt", atomically: true, encoding: .utf8) }
                    continue
                }
                if s.contains(",") {            // a place, in points
                    let p = s.split(separator: ",").compactMap { Double($0) }
                    app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: p[0], dy: p[1])).tap(); continue
                }
                let name = NSPredicate(format: "label ==[c] %@ OR identifier ==[c] %@", s, s)
                let k = app.keyboards.keys.matching(name).firstMatch, b = app.keyboards.buttons.matching(name).firstMatch
                if k.exists { k.tap() } else if b.exists { b.tap() } else { XCTFail("\(page): no key \(s)") }
            }
            typed.append(app.descendants(matching: .any)["field"].firstMatch.value as? String ?? "")
        }
        // The same keys leave the same text in ours as in Apple's text view.
        XCTAssertEqual(typed.last, typed.first, "ours and Apple's text view hold different text")
    }
}
