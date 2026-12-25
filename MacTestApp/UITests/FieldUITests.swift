import XCTest

/// Types into each field of the "fields" pages with XCUITest, Apple's and ours, and writes the element trees to `MC_SHOTS`.
final class FieldUITests: XCTestCase {
    private func open(_ page: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_IPAD": page, "MC_NOPANEL": "1", "MC_LIGHT": "1"]
        app.launch()
        Thread.sleep(forTimeInterval: 1)
        return app
    }

    func testTypeText() throws {
        let dir = ProcessInfo.processInfo.environment["MC_SHOTS"]
        for page in ["native-fields", "ours-fields"] {
            let app = open(page)
            func dump(_ n: String) { if let dir { try? app.debugDescription.write(toFile: "\(dir)/\(page)-\(n).txt", atomically: true, encoding: .utf8) } }
            dump("rest")
            let fields: [(String, XCUIElement, String)] = [
                ("name", app.textFields.element(boundBy: 0), "ada"),
                ("password", app.secureTextFields.firstMatch, "abc"),
                ("greeting", app.textFields.element(boundBy: 1), "!"),
                ("notes", app.textViews.firstMatch, "note"),
                ("search", app.searchFields.firstMatch, "find"),
            ]
            for (name, field, text) in fields {
                guard field.waitForExistence(timeout: 3) else { XCTFail("\(page): no element for \(name)"); continue }
                // At the right end, so what is typed follows what is there.
                field.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
                Thread.sleep(forTimeInterval: 0.8)
                dump(name)
                let before = field.value as? String
                field.typeText(text)
                Thread.sleep(forTimeInterval: 0.3)
                // A password shows dots, so only that it changed can be seen.
                if name == "password" { XCTAssertNotEqual(field.value as? String, before, "\(page): nothing arrived in \(name)") }
                else { XCTAssertTrue((field.value as? String ?? "").contains(text), "\(page): \(name) holds \(field.value as? String ?? "nil"), not \(text)") }
                print("FIELD|\(page)|\(name)|value=\(field.value as? String ?? "nil")|label=\(field.label)|placeholder=\(field.placeholderValue ?? "nil")")
            }
            dump("done")
        }
    }
}
