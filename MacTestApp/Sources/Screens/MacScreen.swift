import SwiftUI
import MetalCompose

/// The Mac look of the controls beside SwiftUI's own, which in a Mac app are the system's. Left: ours. Right: Apple's.
/// `MC_SCREEN=mac`; `MC_MAC_IDLE=1` draws ours as in an inactive window. On iPhone and iPad the left side still shows the Mac look.
@Composable
func MacScreen() {
    let colors = LocalColorScheme.current
    let idle = ProcessInfo.processInfo.environment["MC_MAC_IDLE"] != nil
    CompositionLocalProvider(LocalControlLook.provides(.mac), LocalControlActive.provides(idle ? false : nil)) {
        MetalCompose.Row(MetalCompose.Modifier.fillMaxSize().background(colors.background).windowInsetsPadding(WindowInsets.safeDrawing).padding(20), spacing: 24) {
            MetalCompose.Column(MetalCompose.Modifier.width(330), spacing: 10) { MacOurs() }
            UIKitView(factory: { UIHostingController(rootView: MacNative()).view! }, modifier: MetalCompose.Modifier.width(330).fillMaxHeight(), update: { $0.backgroundColor = .clear })
        }
    }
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
    let fruits = ["Apple", "Pear", "Plum"]
    MetalCompose.Row(spacing: 8, verticalAlignment: .center) {
        MetalCompose.Button("Button") {}
        MetalCompose.Button("Button", style: .borderedProminent) {}
        MetalCompose.Button("Button", style: .borderless) {}
        MetalCompose.Button("Button", style: .plain) {}
    }
    MetalCompose.Row(spacing: 8) {
        MetalCompose.Button("Button", enabled: false) {}
        MetalCompose.Button("Button", style: .borderedProminent, enabled: false) {}
        MetalCompose.Button("Button", style: .glass) {}
        MetalCompose.Button("Button", style: .glassProminent) {}
    }
    MetalCompose.Row(spacing: 8, verticalAlignment: .center) {
        MetalCompose.Button("Button", controlSize: .mini) {}
        MetalCompose.Button("Button", controlSize: .small) {}
        MetalCompose.Button("Button", controlSize: .large) {}
        MetalCompose.Button("Button", controlSize: .extraLarge) {}
    }
    MetalCompose.Row(spacing: 16, verticalAlignment: .center) {
        MetalCompose.Toggle("Label", isOn: $on)
        MetalCompose.Toggle("Label", isOn: $off)
        MetalCompose.Toggle("Label", isOn: $on, enabled: false)
        MetalCompose.Toggle("Label", isOn: $on, style: .button)
    }
    MetalCompose.Row(spacing: 16, verticalAlignment: .center) {
        MetalCompose.Toggle("Label", isOn: $on, style: .switch)
        MetalCompose.Toggle("Label", isOn: $off, style: .switch)
        MetalCompose.Toggle("Label", isOn: $on, style: .switch, enabled: false)
    }
    MetalCompose.Slider(value: $level)
    MetalCompose.Slider(value: $level, enabled: false)
    MetalCompose.Row(spacing: 16, verticalAlignment: .center) {
        MetalCompose.Stepper("Label", value: $count)
        MetalCompose.Picker("Pick", selection: $fruit, options: fruits) { $0 }
        MetalCompose.Menu("Menu", items: [MenuItem("One") {}, MenuItem("Two") {}])
    }
    MetalCompose.Picker("Pick", selection: $fruit, options: fruits, style: .segmented) { $0 }
    MetalCompose.Picker("Pick", selection: $fruit, options: fruits, style: .radioGroup) { $0 }
    MetalCompose.TextField("Name", text: $name)
    MetalCompose.TextField("Name", text: $empty)
    MetalCompose.SecureField("Password", text: $name)
    MetalCompose.ProgressView(value: 0.6)
    MetalCompose.Divider()
    MetalCompose.SearchField(text: $empty)
}

private struct MacNative: SwiftUI.View {
    @State private var on = true
    @State private var off = false
    @State private var level = 0.6
    @State private var count = 3
    @State private var fruit = "Pear"
    @State private var name = "Text"
    @State private var empty = ""
    var body: some SwiftUI.View {
        SwiftUI.VStack(alignment: .leading, spacing: 10) {
            SwiftUI.HStack(spacing: 8) {
                SwiftUI.Button("Button") {}
                SwiftUI.Button("Button") {}.buttonStyle(.borderedProminent)
                SwiftUI.Button("Button") {}.buttonStyle(.borderless)
                SwiftUI.Button("Button") {}.buttonStyle(.plain)
            }
            SwiftUI.HStack(spacing: 8) {
                SwiftUI.Button("Button") {}.disabled(true)
                SwiftUI.Button("Button") {}.buttonStyle(.borderedProminent).disabled(true)
                if #available(iOS 26, *) {
                    SwiftUI.Button("Button") {}.buttonStyle(.glass)
                    SwiftUI.Button("Button") {}.buttonStyle(.glassProminent)
                }
            }
            SwiftUI.HStack(spacing: 8) {
                SwiftUI.Button("Button") {}.controlSize(.mini)
                SwiftUI.Button("Button") {}.controlSize(.small)
                SwiftUI.Button("Button") {}.controlSize(.large)
                SwiftUI.Button("Button") {}.controlSize(.extraLarge)
            }
            SwiftUI.HStack(spacing: 16) {
                SwiftUI.Toggle("Label", isOn: $on)
                SwiftUI.Toggle("Label", isOn: $off)
                SwiftUI.Toggle("Label", isOn: $on).disabled(true)
                SwiftUI.Toggle("Label", isOn: $on).toggleStyle(.button)
            }.fixedSize()
            SwiftUI.HStack(spacing: 16) {
                SwiftUI.Toggle("Label", isOn: $on)
                SwiftUI.Toggle("Label", isOn: $off)
                SwiftUI.Toggle("Label", isOn: $on).disabled(true)
            }.toggleStyle(.switch).fixedSize()
            SwiftUI.Slider(value: $level)
            SwiftUI.Slider(value: $level).disabled(true)
            SwiftUI.HStack(spacing: 16) {
                SwiftUI.Stepper("Label", value: $count)
                SwiftUI.Picker("Pick", selection: $fruit) { options }
                SwiftUI.Menu("Menu") { SwiftUI.Button("One") {}; SwiftUI.Button("Two") {} }
            }.fixedSize()
            SwiftUI.Picker("Pick", selection: $fruit) { options }.pickerStyle(.segmented).fixedSize()
            SwiftUI.Picker("Pick", selection: $fruit) { options }.pickerStyle(.inline).fixedSize()
            SwiftUI.TextField("Name", text: $name).textFieldStyle(.roundedBorder)
            SwiftUI.TextField("Name", text: $empty).textFieldStyle(.roundedBorder)
            SwiftUI.SecureField("Password", text: $name).textFieldStyle(.roundedBorder)
            SwiftUI.ProgressView(value: 0.6)
            SwiftUI.Divider()
            SwiftUI.Spacer()
        }
    }
    private var options: some SwiftUI.View { ForEach(["Apple", "Pear", "Plum"], id: \.self) { SwiftUI.Text($0).tag($0) } }
}
