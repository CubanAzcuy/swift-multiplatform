import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformPlatformBridge

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        PlatformBridge.start()      // a tap on a notification may be what started the app
        if ProcessInfo.processInfo.environment["MC_NO_AUTOOBS"] != nil { ComposeObservation.isAutomaticTrackingEnabled = false }
        #if !targetEnvironment(simulator) && !targetEnvironment(macCatalyst)
        UserDefaults.standard.register(defaults: ["MC_SHADOW": true])       // records real swipes next to Apple's scrolling
        #endif
        return true
    }
    #if !os(tvOS)
    override func buildMenu(with builder: UIMenuBuilder) { super.buildMenu(with: builder); MenuBar.build(with: builder) }
    #endif
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate, UISplitViewControllerDelegate {
    var window: UIWindow?
    private let launchScreen = ProcessInfo.processInfo.environment["MC_SCREEN"].flatMap(LabScreen.init(rawValue:))

    /// iPhone (collapsed): start on the test list unless a screen was requested via MC_SCREEN.
    func splitViewController(_ svc: UISplitViewController,
                             topColumnForCollapsingToProposedTopColumn proposed: UISplitViewController.Column) -> UISplitViewController.Column {
        launchScreen == nil ? .primary : .secondary
    }

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        if let bench = SpeedPage.controller() {
            SpeedPage.size(windowScene)
            let window = UIWindow(windowScene: windowScene)
            window.overrideUserInterfaceStyle = .light
            window.rootViewController = bench
            window.makeKeyAndVisible()
            self.window = window
            return
        }
        #if targetEnvironment(macCatalyst)
        windowScene.sizeRestrictions?.minimumSize = CGSize(width: 900, height: 640)
        windowScene.titlebar?.titleVisibility = .visible
        windowScene.title = "SwiftMultiplatform Lab"
        #endif

        let split = UISplitViewController(style: .doubleColumn)
        split.primaryBackgroundStyle = .sidebar
        split.preferredDisplayMode = ProcessInfo.processInfo.environment["MC_NOSIDEBAR"] != nil ? .secondaryOnly : .oneBesideSecondary
        split.preferredPrimaryColumnWidth = 220
        // Beside the test, never over it: screens with their own bar hide UIKit's, and with it the button that would
        // bring the list back after a stray swipe or tap has closed it.
        split.preferredSplitBehavior = .tile
        split.presentsWithGesture = false

        let host = HostViewController()
        split.delegate = self
        let sidebar = SidebarViewController { [weak split] screen in
            host.show(screen)
            split?.show(.secondary)   // collapsed (iPhone): push the test; no-op when both columns are visible
        }
        split.setViewController(UINavigationController(rootViewController: sidebar), for: .primary)
        // The test screens get a real navigation bar (title, and the back button / edge swipe to the list when
        // the split collapses on iPhone).
        let detailNav = UINavigationController(rootViewController: host)
        detailNav.navigationBar.prefersLargeTitles = false
        split.setViewController(detailNav, for: .secondary)

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = ipadReferenceController() ?? nativeReferenceController() ?? split
        window.overrideUserInterfaceStyle = ProcessInfo.processInfo.environment["MC_LIGHT"] == "1" ? .light : .dark
        window.makeKeyAndVisible()
        self.window = window
        host.show(launchScreen ?? .basics)
    }
}
