import XCTest

/// Photographs the iPad pages (`IPadReference.swift`), Apple's and ours: `MC_SHOTS=<folder>`, `MC_ONLY=native-tabs+ours-tabs`,
/// `MC_LANDS=0+1`, `MC_TAPS=x,y` taps there before the picture (points).
final class IPadPagesUITests: XCTestCase {
    @MainActor func testPictures() throws {
        let env = ProcessInfo.processInfo.environment
        guard let folder = env["MC_SHOTS"], let pages = env["MC_ONLY"], UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("pictures only on request") }
        defer { XCUIDevice.shared.orientation = .portrait }
        for land in (env["MC_LANDS"] ?? "1").split(separator: "+") {
            XCUIDevice.shared.orientation = land == "1" ? .landscapeLeft : .portrait
            for page in pages.split(separator: "+") {
                for light in ["1", "0"] {
                    let app = XCUIApplication()
                    app.launchEnvironment = ["MC_IPAD": String(page), "MC_LIGHT": light]
                    app.launch()
                    Thread.sleep(forTimeInterval: 1.5)
                    for tap in (env["MC_TAPS"] ?? "").split(separator: " ") {
                        let p = tap.split(separator: ",").compactMap { Double($0) }
                        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: p[0], dy: p[1])).tap()
                        Thread.sleep(forTimeInterval: 1.2)
                    }
                    let name = "\(page)-\(light == "1" ? "light" : "dark")\(land == "1" ? "-land" : "")"
                    try app.windows.firstMatch.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
                    if light == "1" { try app.debugDescription.write(toFile: folder + "/\(name).txt", atomically: true, encoding: .utf8) }
                }
            }
        }
    }
}
