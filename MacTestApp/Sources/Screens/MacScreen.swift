import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// Our controls beside the real ones of AppKit (`AppKitPage/`), which only a Mac build can show. Left: ours. Right: Apple's.
/// `MC_SCREEN=mac`, `MC_MAC_PAGE=lists`; `MC_MAC_IDLE=1` draws ours as in an inactive window.
@Composable
func MacScreen() {
    let colors = LocalColorScheme.current, env = ProcessInfo.processInfo.environment
    let page = remember { mutableStateOf(["controls", "lists", "glass", "more"].firstIndex(of: env["MC_MAC_PAGE"] ?? "") ?? 0) }
    CompositionLocalProvider(LocalControlLook.provides(.mac), LocalControlActive.provides(env["MC_MAC_IDLE"] != nil ? false : nil)) {
        Column(Modifier.fillMaxSize().background(colors.background).windowInsetsPadding(WindowInsets.safeDrawing).padding(20), spacing: 12) {
            Row(spacing: 24, verticalAlignment: .center) {
                SegmentedControl(selection: page, segments: ["Controls", "Lists", "Glass", "More"])
            }
            if page.value == 3 { MacMorePage() } else if page.value == 2 { MacGlass() } else { Row(Modifier.fillMaxWidth().weight(1), spacing: 24) {
                Column(Modifier.width(330), spacing: 10) {
                    MacHeading("OURS · SwiftMultiplatform")
                    if page.value == 1 { MacOurLists() } else { MacOurs() }
                }
                #if targetEnvironment(macCatalyst)
                key(page.value) {
                    Column(Modifier.width(330).fillMaxHeight(), spacing: 10) {
                        MacHeading("APPLE · AppKit")
                        UIKitView(factory: { AppKitHost(page: page.value == 1 ? "lists" : "controls") }, modifier: Modifier.fillMaxWidth().weight(1))
                    }
                }
                #endif
            } }
        }
    }
}

/// Our controls with `LocalControlMaterial.provides(.glass)`, in light and dark over colors, which AppKit has no counterpart for.
@Composable
private func MacGlass() {
    CompositionLocalProvider(LocalControlMaterial.provides(.glass)) {
        Row(Modifier.fillMaxWidth().weight(1), spacing: 24) {
            for scheme in [ColorScheme.light, .dark] {
                key(scheme.isDark) {
                    CompositionLocalProvider(LocalColorScheme.provides(scheme)) {
                        Column(Modifier.width(370).fillMaxHeight().clip(.continuous(12)).background(scheme.isDark ? Color(0.118, 0.118, 0.118) : Color(1, 1, 1))
                                .drawBehind { s in
                                    // Something for the glass to pass on.
                                    for (i, c) in [Color(0.2, 0.5, 1), Color(1, 0.4, 0.3), Color(0.3, 0.8, 0.4), Color(1, 0.75, 0.2)].enumerated() {
                                        s.drawCircle(c.copy(alpha: 0.55), radius: 70, center: CGPoint(x: i % 2 == 0 ? 60 : s.size.width - 50, y: 90 + CGFloat(i) * 150))
                                    }
                                }.padding(20), spacing: 10) {
                            MacHeading(scheme.isDark ? "GLASS · dark" : "GLASS · light")
                            MacOurs()
                        }
                    }
                }
            }
        }
    }
}

@Composable
private func MacHeading(_ title: String) {
    Text(title, modifier: Modifier.padding(bottom: 4), size: 15, fontWeight: .bold, color: LocalColorScheme.current.label)
}

@Composable
private func MacOurs() {
    @Remembered var on = true
    @Remembered var off = false
    @Remembered var level = 0.6
    @Remembered var count = 3
    @Remembered var tab = 1
    @Remembered var fruit = "Pear"
    @Remembered var name = "Text"
    @Remembered var empty = ""
    @Remembered var query = ""
    let fruits = ["Apple", "Pear", "Plum"]
    Row(spacing: 8, verticalAlignment: .center) {
        Button("Button") {}
        Button("Button", style: .borderedProminent) {}
        Button("Button", style: .borderless) {}
        Button("Button", style: .plain) {}
    }
    Row(spacing: 8) {
        Button("Button", enabled: false) {}
        Button("Button", style: .borderedProminent, enabled: false) {}
        Button("Button", style: .glass) {}
        Button("Button", style: .glassProminent) {}
    }
    Row(spacing: 8, verticalAlignment: .center) {
        Button("Button", controlSize: .mini) {}
        Button("Button", controlSize: .small) {}
        Button("Button", controlSize: .large) {}
        Button("Button", controlSize: .extraLarge) {}
    }
    Row(spacing: 16, verticalAlignment: .center) {
        Toggle("Label", isOn: $on)
        Toggle("Label", isOn: $off)
        Toggle("Label", isOn: $on, enabled: false)
        Toggle("Label", isOn: $on, style: .button)
    }
    Row(spacing: 16, verticalAlignment: .center) {
        Toggle("Label", isOn: $on, style: .switch)
        Toggle("Label", isOn: $off, style: .switch)
        Toggle("Label", isOn: $on, style: .switch, enabled: false)
    }
    Slider(value: $level)
    Slider(value: $level, enabled: false)
    Row(spacing: 8, verticalAlignment: .center) {
        Stepper("Label", value: $count)
        Picker("Pick", selection: $fruit, options: fruits) { $0 }
        Menu("Menu", items: [MenuItem("One") {}, MenuItem("Two") {}])
    }
    Picker("Pick", selection: $fruit, options: fruits, style: .segmented) { $0 }
    Picker("Pick", selection: $fruit, options: fruits, style: .radioGroup) { $0 }
    TextField("Name", text: $name)
    TextField("Name", text: $empty)
    SecureField("Password", text: $name)
    ProgressView(value: 0.6)
    Divider()
    SearchField(text: $query)
}

@Composable
private func MacOurLists() {
    @Remembered var wifi = true
    @Remembered var open = true
    List(modifier: Modifier.fillMaxWidth().height(170)) {
        Section("Fruit") { ListRow(title: "Apple", role: nil); ListRow(title: "Pear", selected: true); ListRow(title: "Plum", role: nil) }
        Section("Nuts") { ListRow(title: "Almond", role: nil) }
    }
    List(style: .sidebar, modifier: Modifier.fillMaxWidth().height(130)) {
        Section("Mail") { ListRow(title: "Inbox", systemImage: "tray", selected: true); ListRow(title: "Sent", systemImage: "paperplane"); ListRow(title: "Trash", systemImage: "trash") }
    }
    Form(modifier: Modifier.fillMaxWidth().height(210)) {
        Section("General") {
            Toggle("Wi-Fi", isOn: $wifi)
            ListRow(title: "Name", value: "Mac", role: nil)
            Button("Button") {}
        }
    }
    GroupBox("Group") { Text("Content") }
    DisclosureGroup("More", isExpanded: $open) { Text("Inside") }
}

#if targetEnvironment(macCatalyst)
/// Holds the place of AppKit's views: a Catalyst app can't have them in a UIView, so a bundle built for macOS puts them into the
/// window itself, over this one.
final class AppKitHost: UIView {
    private let page: String
    private var native: AppKitPage?
    init(page: String) { self.page = page; super.init(frame: .zero); isUserInteractionEnabled = false }
    required init?(coder: NSCoder) { fatalError() }
    override func didMoveToWindow() { super.didMoveToWindow(); place() }
    override func layoutSubviews() { super.layoutSubviews(); place() }
    override func traitCollectionDidChange(_ previous: UITraitCollection?) { super.traitCollectionDidChange(previous); place() }
    private func place() {
        guard window != nil, bounds.width > 0 else { if window == nil { native?.detach(); native = nil }; return }
        if native == nil {
            guard let url = Bundle.main.builtInPlugInsURL?.appendingPathComponent("AppKitPage.bundle"), let bundle = Bundle(url: url) else { return }
            do { try bundle.loadAndReturnError() } catch { NSLog("AppKitPage.bundle: %@", "\(error)"); return }
            guard let type = bundle.principalClass as? AppKitPage.Type else { return }
            native = type.init()
        }
        native?.attach(page: page, frame: convert(bounds, to: nil), dark: traitCollection.userInterfaceStyle == .dark)
    }
}
#endif
