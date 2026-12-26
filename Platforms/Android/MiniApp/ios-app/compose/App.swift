import MiniKit
import UIKit

@main
final class App: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        application.isIdleTimerDisabled = true
        let window = UIWindow(frame: UIScreen.main.bounds)
        let screen = ProcessInfo.processInfo.environment["MC_SPEED"] ?? "dashboard"
        let document = screen == "document" ? try! String(contentsOf: Bundle.main.url(forResource: "doc", withExtension: "md")!, encoding: .utf8) : ""
        window.rootViewController = MainIosKt.MiniViewController(screen: screen, document: document)
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
