import XCTest

final class Shots: XCTestCase {
    func testShots() {
        let apps = ["ours": "dev.swiftmultiplatform.lab", "compose": "dev.swiftcompose.mini.kt",
                    "swiftui": "dev.swiftcompose.mini.swiftui", "flutter": "dev.swiftcompose.miniFlutter"]
        XCUIDevice.shared.orientation = .portrait
        for page in ["dashboard", "dashboardFull", "dashboardStill", "document"] {
            for (name, id) in apps.sorted(by: { $0.key < $1.key }) {
                let app = XCUIApplication(bundleIdentifier: id)
                app.launchEnvironment["MC_SPEED"] = page
                app.launch()
                sleep(6)
                let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                shot.name = "\(page)-\(name)"
                shot.lifetime = .keepAlways
                add(shot)
                app.terminate()
            }
        }
    }
}
