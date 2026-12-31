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
    case "ours-tints0": ComposeUIViewController { SwiftMultiplatform.List { OTints() } }
    case "ours-tints1": ComposeUIViewController { SwiftMultiplatform.NavigationStack { Column { OTints() } } }
    case "ours-tints2": ComposeUIViewController { SwiftMultiplatform.NavigationStack { SwiftMultiplatform.List { OTints() } } }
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
    SwiftMultiplatform.Button("MMMMMMMMMM", style: .borderless) {}
    SwiftMultiplatform.Label("Mail", systemImage: "envelope.fill")
    let v = remember { mutableStateOf(1.0) }
    SwiftMultiplatform.Slider(value: v); SwiftMultiplatform.ProgressView(value: 1)
}

static func OurTabCustom(_ placement: SwiftMultiplatform.AdaptableTabBarPlacement) {
    let custom = remember { mutableStateOf(SwiftMultiplatform.TabViewCustomization()) }, tab = remember { mutableStateOf(0) }
    func page(_ name: String) { Box(Modifier.fillMaxSize(), contentAlignment: .center) { SwiftMultiplatform.Text(name + " " + ((try? JSONEncoder().encode(custom.value)).map { String(decoding: $0, as: UTF8.self) } ?? "")) } }
    SwiftMultiplatform.TabView(selection: tab, style: .sidebarAdaptable, defaultPlacement: placement, customization: custom.binding) {
        SwiftMultiplatform.Tab("Watch", systemImage: "play", customizationID: "watch", customizationBehavior: .disabled) { page("Watch") }
        SwiftMultiplatform.Tab("Listen", systemImage: "music.note", customizationID: "listen") { page("Listen") }
        SwiftMultiplatform.Tab("Read", systemImage: "book", customizationID: "read") { page("Read") }
        SwiftMultiplatform.Tab("Draw", systemImage: "pencil", customizationID: "draw", defaultTabBarVisibility: .hidden) { page("Draw") }
        SwiftMultiplatform.TabSection("Library", customizationID: "library") {
            SwiftMultiplatform.Tab("Albums", systemImage: "square.stack", customizationID: "albums") { page("Albums") }
            SwiftMultiplatform.Tab("Artists", systemImage: "music.mic", customizationID: "artists") { page("Artists") }
        }
        SwiftMultiplatform.TabSection("Playlists", customizationID: "playlists") {
            SwiftMultiplatform.Tab("Mix", systemImage: "sparkles", customizationID: "mix") { page("Mix") }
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
