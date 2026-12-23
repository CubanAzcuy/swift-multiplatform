import MetalCompose
import UIKit

/// The test app for Apple TV: components one after the other, driven with the remote.
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.overrideUserInterfaceStyle = ProcessInfo.processInfo.environment["MC_LIGHT"] == "1" ? .light : .dark
        w.rootViewController = ComposeUIViewController { TVScreen() }
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

@Composable
func TVScreen() {
    let taps = remember { mutableStateOf(0) }, on = remember { mutableStateOf(true) }, part = remember { mutableStateOf(0) }
    let colors = LocalColorScheme.current
    Column(Modifier.fillMaxSize().background(colors.background).padding(horizontal: 80, vertical: 60), spacing: 40) {
        Text("MetalCompose on Apple TV", style: LocalTypography.current.title2, color: colors.label)
        Row(spacing: 40, verticalAlignment: .center) {
            Button("Play") { taps.value += 1 }
            Button("Pressed \(taps.value) times") { taps.value += 1 }
            Button("Delete", role: .destructive) { taps.value = 0 }
        }
        SegmentedControl(selection: part, segments: ["Watch", "Listen", "Read"], modifier: .width(700))
        List {
            Section("Settings") {
                Toggle("Subtitles", isOn: on)
                ListRow(title: "Audio", value: "English", onClick: { taps.value += 1 })
                ListRow(title: "Quality", value: "4K", onClick: { taps.value += 1 })
            }
        }
    }
}
