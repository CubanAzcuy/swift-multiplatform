import XCTest

/// Pictures of a phone's search at rest, in use and typing, Apple's and ours, into `MC_SHOTS`. `MC_ONLY` = page+page.
final class SearchUITests: XCTestCase {
    func testSearch() throws {
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["MC_SHOTS"], let pages = env["MC_ONLY"]?.split(separator: "+") else { throw XCTSkip("needs MC_SHOTS and MC_ONLY") }
        let light = env["MC_LIGHT"] ?? "1", tone = light == "1" ? "light" : "dark"
        for page in pages {
            let app = XCUIApplication()
            app.launchEnvironment = ["MC_IPAD": String(page), "MC_NOPANEL": "1", "MC_LIGHT": light]
            app.launch()
            Thread.sleep(forTimeInterval: 1.5)
            func shot(_ n: String) throws {
                try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(page)-\(n)-\(tone).png"))
                try app.debugDescription.write(toFile: "\(dir)/\(page)-\(n).txt", atomically: true, encoding: .utf8)
            }
            try shot("rest")
            let field = app.searchFields.firstMatch
            guard field.waitForExistence(timeout: 3) else { XCTFail("\(page): no search field"); continue }
            field.tap()
            Thread.sleep(forTimeInterval: 1.5)
            try shot("use")
            field.typeText("Ro")
            Thread.sleep(forTimeInterval: 1)
            try shot("typing")
        }
    }
}
