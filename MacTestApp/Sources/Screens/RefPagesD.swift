import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftUI
import UIKit

// Tabs the user can move and hide, Apple's and ours: `MC_IPAD=native-tabcustom`, `ours-tabcustom`.
// The page shows what the customization holds.

#if os(iOS) && !targetEnvironment(macCatalyst)
@available(iOS 26, *)
extension IPadPages {
@MainActor static func pageD(_ page: String) -> UIViewController? {
    switch page {
    case "native-tabcustom": UIHostingController(rootView: NTabCustom(placement: .sidebar))
    case "native-tabcustombar": UIHostingController(rootView: NTabCustom(placement: .tabBar))
    case "ours-tabcustom": ComposeUIViewController { OurTabCustom(.sidebar) }
    case "ours-tabcustombar": ComposeUIViewController { OurTabCustom(.tabBar) }
    case "ours-tints0": ComposeUIViewController { SwiftMultiplatformCupertino.List { OTints() } }
    case "ours-tints1": ComposeUIViewController { SwiftMultiplatformCupertino.NavigationStack { Column { OTints() } } }
    case "ours-tints2": ComposeUIViewController { SwiftMultiplatformCupertino.NavigationStack { SwiftMultiplatformCupertino.List { OTints() } } }
    case "ours-tints3": ComposeUIViewController { Column { OTints() } }
    case "native-tints0": UIHostingController(rootView: SwiftUI.List { NTints() })
    case "native-tints1": UIHostingController(rootView: SwiftUI.NavigationStack { SwiftUI.VStack { NTints() } })
    case "native-tints2": UIHostingController(rootView: SwiftUI.NavigationStack { SwiftUI.List { NTints() } })
    case "native-tints3": UIHostingController(rootView: SwiftUI.VStack { NTints() })
    default: pageE(page)
    }
}

/// The blue of a text button, a symbol, a slider, a bar and a link, by what they stand in (Increase Contrast).
struct NTints: SwiftUI.View {
    var body: some SwiftUI.View {
        SwiftUI.Button("MMMMMMMMMM") {}.buttonStyle(.borderless)
        SwiftUI.Label("Mail", systemImage: "envelope.fill")
        SwiftUI.Slider(value: .constant(1)); SwiftUI.ProgressView(value: 1)
        SwiftUI.Link("MMMMMMMMMM", destination: URL(string: "https://example.com")!)
    }
}

static func OTints() {
    SwiftMultiplatformCupertino.Button("MMMMMMMMMM", style: .borderless) {}
    SwiftMultiplatformCupertino.Label("Mail", systemImage: "envelope.fill")
    let v = remember { mutableStateOf(1.0) }
    SwiftMultiplatformCupertino.Slider(value: v); SwiftMultiplatformCupertino.ProgressView(value: 1)
}

static func OurTabCustom(_ placement: SwiftMultiplatformCupertino.AdaptableTabBarPlacement) {
    let custom = remember { mutableStateOf(SwiftMultiplatformCupertino.TabViewCustomization()) }, tab = remember { mutableStateOf(0) }
    func page(_ name: String) { Box(Modifier.fillMaxSize(), contentAlignment: .center) { SwiftMultiplatformCupertino.Text(name + " " + ((try? JSONEncoder().encode(custom.value)).map { String(decoding: $0, as: UTF8.self) } ?? "")) } }
    SwiftMultiplatformCupertino.TabView(selection: tab, style: .sidebarAdaptable, defaultPlacement: placement, customization: custom.binding) {
        SwiftMultiplatformCupertino.Tab("Watch", systemImage: "play", customizationID: "watch", customizationBehavior: .disabled) { page("Watch") }
        SwiftMultiplatformCupertino.Tab("Listen", systemImage: "music.note", customizationID: "listen") { page("Listen") }
        SwiftMultiplatformCupertino.Tab("Read", systemImage: "book", customizationID: "read") { page("Read") }
        SwiftMultiplatformCupertino.Tab("Draw", systemImage: "pencil", customizationID: "draw", defaultTabBarVisibility: .hidden) { page("Draw") }
        SwiftMultiplatformCupertino.TabSection("Library", customizationID: "library") {
            SwiftMultiplatformCupertino.Tab("Albums", systemImage: "square.stack", customizationID: "albums") { page("Albums") }
            SwiftMultiplatformCupertino.Tab("Artists", systemImage: "music.mic", customizationID: "artists") { page("Artists") }
        }
        SwiftMultiplatformCupertino.TabSection("Playlists", customizationID: "playlists") {
            SwiftMultiplatformCupertino.Tab("Mix", systemImage: "sparkles", customizationID: "mix") { page("Mix") }
        }
    }
}

struct NTabCustom: SwiftUI.View {
    let placement: SwiftUI.AdaptableTabBarPlacement
    @SwiftUI.State var custom = SwiftUI.TabViewCustomization()
    @SwiftUI.State var chosen = "watch"
    private func json() -> String { (try? JSONEncoder().encode(custom)).map { String(decoding: $0, as: UTF8.self) } ?? "" }
    var body: some SwiftUI.View {
        SwiftUI.TabView(selection: $chosen) {
            SwiftUI.Tab("Watch", systemImage: "play", value: "watch") { SwiftUI.Text("Watch \(json())").padding(40) }.customizationID("watch").customizationBehavior(.disabled, for: .sidebar, .tabBar)
            SwiftUI.Tab("Listen", systemImage: "music.note", value: "listen") { SwiftUI.Text("Listen \(json())").padding(40) }.customizationID("listen")
            SwiftUI.Tab("Read", systemImage: "book", value: "read") { SwiftUI.Text("Read \(json())").padding(40) }.customizationID("read")
            SwiftUI.Tab("Draw", systemImage: "pencil", value: "draw") { SwiftUI.Text("Draw \(json())").padding(40) }.customizationID("draw").defaultVisibility(.hidden, for: .tabBar)
            SwiftUI.TabSection("Library") {
                SwiftUI.Tab("Albums", systemImage: "square.stack", value: "albums") { SwiftUI.Text("Albums \(json())") }.customizationID("albums")
                SwiftUI.Tab("Artists", systemImage: "music.mic", value: "artists") { SwiftUI.Text("Artists \(json())") }.customizationID("artists")
            }.customizationID("library")
            SwiftUI.TabSection("Playlists") {
                SwiftUI.Tab("Mix", systemImage: "sparkles", value: "mix") { SwiftUI.Text("Mix \(json())") }.customizationID("mix")
            }.customizationID("playlists")
        }
        .tabViewStyle(.sidebarAdaptable)
        .defaultAdaptableTabBarPlacement(placement)
        .tabViewCustomization($custom)
    }
}
}
#endif
