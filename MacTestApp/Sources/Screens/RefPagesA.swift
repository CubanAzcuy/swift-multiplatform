import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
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
        case "native-barmenu": UIHostingController(rootView: NBarMenu())
        case "ours-barmenu": ComposeUIViewController { OurBarMenu() }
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
        case let n where n.hasPrefix("native-edge-"): UIHostingController(rootView: NEdgeColor(name: String(n.dropFirst(12))))
        case let n where n.hasPrefix("ours-edge-"): ComposeUIViewController { OurEdgeColor(String(n.dropFirst(10))) }
        case "native-tabsafe": UIHostingController(rootView: NTabSafe())
        case "ours-tabsafe": ComposeUIViewController { OurTabSafe() }
        case "native-searchtext": UIHostingController(rootView: NSearchMore(kind: 1))
        case "native-searchscope": UIHostingController(rootView: NSearchMore(kind: 2))
        case "native-searchsidebar": UIHostingController(rootView: NSearchSplit(place: 0))
        case "native-searchcontent": UIHostingController(rootView: NSearchSplit(place: 1))
        case "native-searchdetail": UIHostingController(rootView: NSearchSplit(place: 2))
        case "ours-searchtext": ComposeUIViewController { OurSearchMore(1) }
        case "ours-searchscope": ComposeUIViewController { OurSearchMore(2) }
        case "ours-searchsidebar": ComposeUIViewController { OurSearchSplit(0) }
        case "ours-searchcontent": ComposeUIViewController { OurSearchSplit(1) }
        case "ours-searchdetail": ComposeUIViewController { OurSearchSplit(2) }
        case "native-plain": UIHostingController(rootView: NPlain())
        case "ours-plain": ComposeUIViewController { OurPlain() }
        case "native-scopetext": UIHostingController(rootView: NScopeText())
        case "native-tabsearch": UIHostingController(rootView: NTabSearch())
        case "ours-tabsearch": ComposeUIViewController { OurTabSearch() }
        case "native-bottomsearch": UIHostingController(rootView: NBottomSearch())
        case "ours-bottomsearch": ComposeUIViewController { OurBottomSearch() }
        default: nil
        }
        if compact { c?.traitOverrides.horizontalSizeClass = .compact }
        return c
    }

    private static func rows(_ n: Int) { List { for i in 0..<n { ListRow(title: "Row \(i)") } } }

    static func OurBarMenu() {
        NavigationStack {
            NavigationTitle("Page", displayMode: .inline)
            ToolbarItem(placement: .primaryAction) { ToolbarButton("Add", systemImage: "plus") {} }
            ToolbarItem(placement: .primaryAction) {
                Menu("Sort", systemImage: "arrow.up.arrow.down", items: [MenuItem("Name", systemImage: "textformat") {}, MenuItem("Date", systemImage: "calendar") {}, MenuItem("Size", systemImage: "ruler") {}])
            }
            rows(5)
        }
    }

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

    static func stripe(_ i: Int) -> SwiftMultiplatform.Color { i % 2 == 0 ? SwiftMultiplatform.Color(1, 0.22, 0.235) : SwiftMultiplatform.Color(0, 0.533, 1) }
    private static func stripes(_ n: Int) {
        let state = rememberScrollState()
        LaunchedEffect(true) { _ in for _ in 0..<60 { _ = await withFrameNanos() }; state.scrollTo(220) }
        List(style: .plain, state: state) {
            for i in 0..<n {
                key(i) {
                    Box(Modifier.listRowInsets(EdgeInsets()).listRowSeparator(.hidden).fillMaxWidth().height(44).background(stripe(i)), contentAlignment: .centerStart) {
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
            ToolbarItem(placement: .topBarLeading, sharedBackgroundVisibility: .hidden) { Text("Plain") }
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

    struct NBarMenu: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List(0..<5, id: \.self) { SwiftUI.Text("Row \($0)") }
                    .navigationTitle("Page").navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        SwiftUI.ToolbarItem(placement: .primaryAction) { SwiftUI.Button("Add", systemImage: "plus") {} }
                        SwiftUI.ToolbarItem(placement: .primaryAction) {
                            SwiftUI.Menu("Sort", systemImage: "arrow.up.arrow.down") {
                                SwiftUI.Button("Name", systemImage: "textformat") {}
                                SwiftUI.Button("Date", systemImage: "calendar") {}
                                SwiftUI.Button("Size", systemImage: "ruler") {}
                            }
                        }
                    }
            }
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
                        .listRowBackground(i % 2 == 0 ? SwiftUI.Color(.sRGB, red: 1, green: 0.22, blue: 0.235) : SwiftUI.Color(.sRGB, red: 0, green: 0.533, blue: 1))
                }
                .listStyle(.plain)
                .task { try? await Task.sleep(for: .seconds(0.7)); proxy.scrollTo(5, anchor: .top) }
            }
        }
    }

    /// "g0" ... "g100" (sRGB gray), a system colour, or "text": what is under the bar.
    static func edgeRGB(_ name: String) -> (Double, Double, Double)? {
        if name.hasPrefix("g"), let v = Double(name.dropFirst()) { return (v / 100, v / 100, v / 100) }
        switch name {
        case "red": return (1, 0.22, 0.235)
        case "blue": return (0, 0.533, 1)
        case "green": return (0.204, 0.78, 0.349)
        case "orange": return (1, 0.553, 0.157)
        default: return nil
        }
    }

    static func OurEdgeColor(_ name: String) {
        let rgb = edgeRGB(name)
        let state = rememberScrollState()
        LaunchedEffect(true) { _ in for _ in 0..<60 { _ = await withFrameNanos() }; state.scrollTo(rgb == nil ? 52 : 260) }
        NavigationStack {
            NavigationTitle("Edge", displayMode: .inline)
            ToolbarItem(placement: .topBarLeading) { ToolbarButton("Done") {} }
            ToolbarItem(placement: .primaryAction) { ToolbarButton("Add", systemImage: "plus") {} }
            List(style: .plain, state: state) {
                if let (r, g, b) = rgb { for i in 0..<40 { key(i) { Box(Modifier.listRowInsets(EdgeInsets()).listRowSeparator(.hidden).fillMaxWidth().height(52).background(SwiftMultiplatform.Color(Float(r), Float(g), Float(b)))) {} } } }
                else { for i in 0..<40 { key(i) { ListRow(title: "Row \(i) with some words to read through the bar") } } }
            }
        }
    }

    struct NEdgeColor: SwiftUI.View {
        let name: String
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.ScrollViewReader { proxy in
                    SwiftUI.List(0..<40, id: \.self) { i in
                        if let (r, g, b) = IPadPages.edgeRGB(name) {
                            SwiftUI.Color(.sRGB, red: r, green: g, blue: b).frame(height: 52)
                                .listRowInsets(SwiftUI.EdgeInsets()).listRowSeparator(.hidden)
                        } else { SwiftUI.Text("Row \(i) with some words to read through the bar") }
                    }
                    .listStyle(.plain)
                    .navigationTitle("Edge").navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        SwiftUI.ToolbarItem(placement: .topBarLeading) { SwiftUI.Button("Done") {} }
                        SwiftUI.ToolbarItem(placement: .primaryAction) { SwiftUI.Button("Add", systemImage: "plus") {} }
                    }
                    .task {
                        try? await Task.sleep(for: .seconds(0.7))
                        if IPadPages.edgeRGB(name) != nil { proxy.scrollTo(5, anchor: .top) } else { proxy.scrollTo(1, anchor: .top) }
                    }
                }
            }
        }
    }

    static func OurTabSafe() {
        let tab = remember { mutableStateOf(0) }
        TabView(selection: tab, style: .sidebarAdaptable, defaultPlacement: .tabBar) {
            Tab("Watch", systemImage: "play") {
                let i = WindowInsets.systemBars
                Box(Modifier.fillMaxSize().background(SwiftMultiplatform.Color(0.8, 0.9, 1)).systemBarsPadding(), contentAlignment: .center) {
                    Text("top \(Int(i.top)) bottom \(Int(i.bottom))")
                }
            }
            Tab("Listen", systemImage: "music.note") { Text("Two") }
        }
    }

    struct NTabSafe: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.TabView {
                SwiftUI.Tab("Watch", systemImage: "play") {
                    SwiftUI.GeometryReader { g in
                        SwiftUI.Text("top \(Int(g.safeAreaInsets.top)) bottom \(Int(g.safeAreaInsets.bottom))")
                            .frame(maxWidth: .infinity, maxHeight: .infinity).background(SwiftUI.Color(.sRGB, red: 0.8, green: 0.9, blue: 1))
                    }
                }
                SwiftUI.Tab("Listen", systemImage: "music.note") { SwiftUI.Text("Two") }
            }.tabViewStyle(.sidebarAdaptable).defaultAdaptableTabBarPlacement(.tabBar)
        }
    }

    static func OurSearchMore(_ kind: Int) {
        let text = remember { mutableStateOf(kind == 1 ? "Row 1" : "") }, scope = remember { mutableStateOf(0) }
        NavigationStack {
            NavigationTitle("Mail")
            if kind == 2 { Searchable(text: Binding(text), scopes: (["All", "Unread"], Binding(scope))) } else { Searchable(text: Binding(text)) }
            rows(20)
        }
    }

    static func OurSearchSplit(_ place: Int) {
        let text = remember { mutableStateOf("") }
        func search(_ i: Int) { if place == i { Searchable(text: Binding(text)) } }
        NavigationSplitView(sidebar: { NavigationTitle("Folders"); search(0); rows(8) },
                            content: { NavigationTitle("Mail"); search(1); rows(20) },
                            detail: { NavigationTitle("Detail"); search(2); Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Detail") } })
    }

    struct NSearchMore: SwiftUI.View {
        let kind: Int
        @SwiftUI.State private var text = ""
        @SwiftUI.State private var scope = 0
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                if kind == 2 {
                    list.searchScopes($scope) { SwiftUI.Text("All").tag(0); SwiftUI.Text("Unread").tag(1) }.searchable(text: $text)
                } else {
                    list.searchable(text: $text).onAppear { text = "Row 1" }
                }
            }
        }
        private var list: some SwiftUI.View { SwiftUI.List(0..<20, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle("Mail") }
    }

    struct NSearchSplit: SwiftUI.View {
        let place: Int
        @SwiftUI.State private var text = ""
        var body: some SwiftUI.View {
            SwiftUI.NavigationSplitView {
                searched(SwiftUI.List(0..<8, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle("Folders"), 0)
            } content: {
                searched(SwiftUI.List(0..<20, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle("Mail"), 1)
            } detail: {
                searched(SwiftUI.Text("Detail").navigationTitle("Detail"), 2)
            }
        }
        @SwiftUI.ViewBuilder private func searched(_ v: some SwiftUI.View, _ i: Int) -> some SwiftUI.View {
            if place == i { v.searchable(text: $text) } else { v }
        }
    }

    static func OurPlain() {
        let red = SwiftMultiplatform.Color(1, 0.22, 0.235), blue = SwiftMultiplatform.Color(0, 0.533, 1)
        NavigationStack {
            NavigationTitle("Plain", displayMode: .inline)
            List(style: .plain) {
                Box(Modifier.fillMaxWidth().height(60).background(red)) {}
                Box(Modifier.fillMaxWidth().height(20).background(blue)) {}
                Row(Modifier.fillMaxWidth(), spacing: 8, verticalAlignment: .center) { Text("Leading"); Spacer(Modifier.weight(1)); Text("Trailing") }
                Box(Modifier.listRowInsets(EdgeInsets()).fillMaxWidth().height(60).background(red)) {}
                Box(Modifier.listRowInsets(EdgeInsets()).fillMaxWidth().height(20).background(blue)) {}
                Box(Modifier.listRowInsets(EdgeInsets()).listRowSeparator(.hidden).fillMaxWidth().height(60).background(red)) {}
                Box(Modifier.listRowBackground(SwiftMultiplatform.Color(1, 0.8, 0)).fillMaxWidth().height(30).background(blue)) {}
                Text("Last")
            }
        }
    }

    struct NPlain: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List {
                    SwiftUI.Color.red.frame(height: 60)
                    SwiftUI.Color.blue.frame(height: 20)
                    SwiftUI.HStack { SwiftUI.Text("Leading"); SwiftUI.Spacer(); SwiftUI.Text("Trailing") }
                    SwiftUI.Color.red.frame(height: 60).listRowInsets(SwiftUI.EdgeInsets())
                    SwiftUI.Color.blue.frame(height: 20).listRowInsets(SwiftUI.EdgeInsets())
                    SwiftUI.Color.red.frame(height: 60).listRowInsets(SwiftUI.EdgeInsets()).listRowSeparator(.hidden)
                    SwiftUI.Color.blue.frame(height: 30).listRowBackground(SwiftUI.Color.yellow)
                    SwiftUI.Text("Last")
                }
                .listStyle(.plain).navigationTitle("Plain").navigationBarTitleDisplayMode(.inline)
            }
        }
    }

    struct NScopeText: SwiftUI.View {
        @SwiftUI.State private var text = ""
        @SwiftUI.State private var scope = 0
        @SwiftUI.State private var presented = false
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List(0..<20, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle("Mail")
                    .searchable(text: $text, isPresented: $presented)
                    .searchScopes($scope, activation: .onSearchPresentation) { SwiftUI.Text("All").tag(0); SwiftUI.Text("Unread").tag(1) }
                    .task { try? await Task.sleep(for: .seconds(0.3)); presented = true; try? await Task.sleep(for: .seconds(0.3)); text = "Row 1" }
            }
        }
    }

    static func OurTabSearch() {
        let tab = remember { mutableStateOf(0) }, text = remember { mutableStateOf("") }
        TabView(selection: tab) {
            Tab("Watch", systemImage: "play") { NavigationStack { NavigationTitle("Watch"); rows(20) } }
            Tab("Listen", systemImage: "music.note") { Text("Two") }
            Tab(role: .search) { NavigationStack { NavigationTitle("Search"); Searchable(text: Binding(text)); rows(20) } }
        }
    }

    struct NTabSearch: SwiftUI.View {
        @SwiftUI.State private var text = ""
        var body: some SwiftUI.View {
            SwiftUI.TabView {
                SwiftUI.Tab("Watch", systemImage: "play") { SwiftUI.NavigationStack { SwiftUI.List(0..<20, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle("Watch") } }
                SwiftUI.Tab("Listen", systemImage: "music.note") { SwiftUI.Text("Two") }
                SwiftUI.Tab(role: .search) { SwiftUI.NavigationStack { SwiftUI.List(0..<20, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle("Search").searchable(text: $text) } }
            }
        }
    }

    static func OurBottomSearch() {
        let text = remember { mutableStateOf("") }
        NavigationStack {
            NavigationTitle("Mail")
            Searchable(text: Binding(text))
            SwiftMultiplatformCupertino.DefaultToolbarItem(kind: .search, placement: .bottomBar)
            SwiftMultiplatformCupertino.ToolbarSpacer(.fixed, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) { ToolbarButton("Add", systemImage: "square.and.pencil") {} }
            rows(20)
        }
    }

    struct NBottomSearch: SwiftUI.View {
        @SwiftUI.State private var text = ""
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List(0..<20, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle("Mail")
                    .searchable(text: $text)
                    .toolbar {
                        SwiftUI.DefaultToolbarItem(kind: .search, placement: .bottomBar)
                        SwiftUI.ToolbarSpacer(.fixed, placement: .bottomBar)
                        SwiftUI.ToolbarItem(placement: .bottomBar) { SwiftUI.Button("Add", systemImage: "square.and.pencil") {} }
                    }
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
