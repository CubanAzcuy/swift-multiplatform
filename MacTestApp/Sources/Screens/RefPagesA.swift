import MetalCompose
import SwiftUI
import UIKit

// The bars' extras, Apple's and ours with the same content: title menu, secondary actions, search in the bar, scroll edges, safe area bars.

#if os(iOS) && !targetEnvironment(macCatalyst)
@available(iOS 26, *)
extension IPadPages {
    static func barExtras(_ page: String) -> UIViewController? {
        var name = page, compact = false
        if name.hasSuffix("-compact") { name.removeLast(8); compact = true }
        let c: UIViewController? = switch name {
        case "native-titlemenu": UIHostingController(rootView: NTitleMenu())
        case "native-secondary1": UIHostingController(rootView: NSecondary(count: 1))
        case "native-secondary3": UIHostingController(rootView: NSecondary(count: 3))
        case "native-search": UIHostingController(rootView: NSearch())
        case "native-searchtabs": UIHostingController(rootView: NSearchTabs())
        case "ours-titlemenu": ComposeUIViewController { OurTitleMenu() }
        case "ours-secondary1": ComposeUIViewController { OurSecondary(1) }
        case "ours-secondary3": ComposeUIViewController { OurSecondary(3) }
        case "ours-search": ComposeUIViewController { OurSearch() }
        case "ours-searchtabs": ComposeUIViewController { OurSearchTabs() }
        case "ours-hard": ComposeUIViewController { OurEdge(hard: true) }
        case "ours-soft": ComposeUIViewController { OurEdge(hard: false) }
        case "ours-nobg": ComposeUIViewController { OurNoBackground() }
        case "ours-safebar": ComposeUIViewController { OurSafeBar() }
        case "native-hard": UIHostingController(rootView: NEdge(hard: true))
        case "native-soft": UIHostingController(rootView: NEdge(hard: false))
        case "native-nobg": UIHostingController(rootView: NNoBackground())
        case "native-safebar": UIHostingController(rootView: NSafeBar())
        default: nil
        }
        if compact { c?.traitOverrides.horizontalSizeClass = .compact }
        return c
    }

    private static func rows(_ n: Int) { List { for i in 0..<n { ListRow(title: "Row \(i)") } } }

    static func OurTitleMenu() {
        NavigationStack {
            NavigationTitle("Letter", displayMode: .inline)
            ToolbarTitleMenu(items: [MenuItem("Rename", systemImage: "pencil") {}, MenuItem("Duplicate", systemImage: "plus.square.on.square") {}, MenuItem("Move", systemImage: "folder") {}])
            rows(5)
        }
    }

    static func OurSecondary(_ count: Int) {
        NavigationStack {
            NavigationTitle("Page", displayMode: .inline)
            ToolbarItem(placement: .secondaryAction) { ToolbarButton("Flag", systemImage: "flag") {} }
            if count > 1 {
                ToolbarItem(placement: .secondaryAction) { ToolbarButton("Pin", systemImage: "pin") {} }
                ToolbarItem(placement: .secondaryAction) { ToolbarButton("Print", systemImage: "printer") {} }
            }
            ToolbarItem(placement: .primaryAction) { ToolbarButton("Add", systemImage: "plus") {} }
            rows(5)
        }
    }

    static func OurSearch() {
        let text = remember { mutableStateOf("") }
        NavigationStack {
            NavigationTitle("Mail")
            Searchable(text: Binding(text))
            ToolbarItem(placement: .primaryAction) { ToolbarButton("Add", systemImage: "plus") {} }
            rows(20)
        }
    }

    static func OurSearchTabs() {
        let tab = remember { mutableStateOf(0) }
        TabView(selection: tab, style: .sidebarAdaptable, defaultPlacement: .tabBar) {
            Tab("Watch", systemImage: "play") { OurSearch() }
            Tab("Listen", systemImage: "music.note") { Text("Two") }
        }
    }

    static func stripe(_ i: Int) -> MetalCompose.Color { i % 2 == 0 ? MetalCompose.Color(1, 0.22, 0.235) : MetalCompose.Color(0, 0.533, 1) }
    private static func stripes(_ n: Int) {
        let state = rememberScrollState()
        LaunchedEffect(true) { _ in for _ in 0..<60 { _ = await withFrameNanos() }; state.scrollTo(220) }
        List(style: .plain, state: state) {
            for i in 0..<n {
                key(i) {
                    Box(Modifier.fillMaxWidth().height(44).background(stripe(i)), contentAlignment: .centerStart) {
                        Text("Stripe \(i) of the page under the bar", modifier: Modifier.padding(start: 16), color: .white)
                    }
                }
            }
        }
    }

    static func OurEdge(hard: Bool) {
        NavigationStack {
            NavigationTitle("Edge", displayMode: .inline)
            ToolbarItem(placement: .primaryAction) { ToolbarButton("Add", systemImage: "plus") {} }
            ScrollEdgeEffect(hard ? .hard : .soft, for: .top)
            stripes(40)
        }
    }

    static func OurNoBackground() {
        NavigationStack {
            NavigationTitle("", displayMode: .inline)
            ToolbarItem(placement: .principal) { Text("Own title view", color: LocalColorScheme.current.red) }
            ToolbarItem(placement: .topBarTrailing, sharedBackgroundVisibility: .hidden) { ToolbarButton("Flag", systemImage: "flag") {} }
            ToolbarItem(placement: .topBarTrailing) { ToolbarButton("Add", systemImage: "plus") {} }
            ToolbarItem(placement: .topBarTrailing) { ToolbarButton("Pin", systemImage: "pin") {} }
            ToolbarItem(placement: .topBarLeading, sharedBackgroundVisibility: .hidden) { ToolbarButton("Plain") {} }
            rows(5)
        }
    }

    static func OurSafeBar() {
        NavigationStack {
            NavigationTitle("Bars", displayMode: .inline)
            SafeAreaBar(edge: .top) { Box(Modifier.fillMaxWidth().height(44), contentAlignment: .center) { Text("Top safe bar") } }
            SafeAreaBar(edge: .bottom) { Box(Modifier.fillMaxWidth().height(44), contentAlignment: .center) { Text("Bottom safe bar") } }
            stripes(40)
        }
    }

    struct NTitleMenu: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List(0..<5, id: \.self) { SwiftUI.Text("Row \($0)") }
                    .navigationTitle("Letter").navigationBarTitleDisplayMode(.inline)
                    .toolbarTitleMenu {
                        SwiftUI.Button("Rename", systemImage: "pencil") {}
                        SwiftUI.Button("Duplicate", systemImage: "plus.square.on.square") {}
                        SwiftUI.Button("Move", systemImage: "folder") {}
                    }
            }
        }
    }

    struct NSecondary: SwiftUI.View {
        let count: Int
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List(0..<5, id: \.self) { SwiftUI.Text("Row \($0)") }
                    .navigationTitle("Page").navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        SwiftUI.ToolbarItem(placement: .secondaryAction) { SwiftUI.Button("Flag", systemImage: "flag") {} }
                        if count > 1 {
                            SwiftUI.ToolbarItem(placement: .secondaryAction) { SwiftUI.Button("Pin", systemImage: "pin") {} }
                            SwiftUI.ToolbarItem(placement: .secondaryAction) { SwiftUI.Button("Print", systemImage: "printer") {} }
                        }
                        SwiftUI.ToolbarItem(placement: .primaryAction) { SwiftUI.Button("Add", systemImage: "plus") {} }
                    }
            }
        }
    }

    struct NSearch: SwiftUI.View {
        @SwiftUI.State private var text = ""
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List(0..<20, id: \.self) { SwiftUI.Text("Row \($0)") }
                    .navigationTitle("Mail")
                    .searchable(text: $text)
                    .toolbar { SwiftUI.Button("Add", systemImage: "plus") {} }
            }
        }
    }

    struct NSearchTabs: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.TabView {
                SwiftUI.Tab("Watch", systemImage: "play") { NSearch() }
                SwiftUI.Tab("Listen", systemImage: "music.note") { SwiftUI.Text("Two") }
            }.tabViewStyle(.sidebarAdaptable).defaultAdaptableTabBarPlacement(.tabBar)
        }
    }

    struct NEdge: SwiftUI.View {
        let hard: Bool
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                NStripes()
                .scrollEdgeEffectStyle(hard ? .hard : .soft, for: .top)
                .navigationTitle("Edge").navigationBarTitleDisplayMode(.inline)
                .toolbar { SwiftUI.Button("Add", systemImage: "plus") {} }
            }
        }
    }

    struct NStripes: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.ScrollViewReader { proxy in
                SwiftUI.List(0..<40, id: \.self) { i in
                    SwiftUI.Text("Stripe \(i) of the page under the bar").foregroundStyle(.white).padding(.leading, 16)
                        .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44, alignment: .leading)
                        .listRowInsets(SwiftUI.EdgeInsets()).listRowSeparator(.hidden)
                        .listRowBackground(i % 2 == 0 ? SwiftUI.Color.red : SwiftUI.Color.blue)
                }
                .listStyle(.plain)
                .task { try? await Task.sleep(for: .seconds(0.7)); proxy.scrollTo(5, anchor: .top) }
            }
        }
    }

    struct NNoBackground: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List(0..<5, id: \.self) { SwiftUI.Text("Row \($0)") }
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        SwiftUI.ToolbarItem(placement: .principal) { SwiftUI.Text("Own title view").foregroundStyle(.red) }
                        SwiftUI.ToolbarItem(placement: .topBarTrailing) { SwiftUI.Button("Flag", systemImage: "flag") {} }.sharedBackgroundVisibility(.hidden)
                        SwiftUI.ToolbarItem(placement: .topBarTrailing) { SwiftUI.Button("Add", systemImage: "plus") {} }
                        SwiftUI.ToolbarItem(placement: .topBarTrailing) { SwiftUI.Button("Pin", systemImage: "pin") {} }
                        SwiftUI.ToolbarItem(placement: .topBarLeading) { SwiftUI.Text("Plain") }.sharedBackgroundVisibility(.hidden)
                    }
            }
        }
    }

    struct NSafeBar: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                NStripes()
                .safeAreaBar(edge: .top) { SwiftUI.Text("Top safe bar").frame(maxWidth: .infinity).frame(height: 44) }
                .safeAreaBar(edge: .bottom) { SwiftUI.Text("Bottom safe bar").frame(maxWidth: .infinity).frame(height: 44) }
                .navigationTitle("Bars").navigationBarTitleDisplayMode(.inline)
            }
        }
    }
}
#endif
