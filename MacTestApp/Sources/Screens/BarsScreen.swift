import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// The iOS 26 bars: a tab bar that shrinks while you scroll, with an accessory and a search tab, and pages with toolbar
/// groups and sliders. `NativeReference` (MC_NATIVE) is the same thing in SwiftUI. `MC_BARS_TAB=<n>` opens a tab.
@Composable
func BarsScreen() {
    if let page = ProcessInfo.processInfo.environment["MC_BARS_PAGE"] {
        // One page alone, as `NativeReference` shows it.
        if page.hasPrefix("sheet-") { return SheetPage(kind: String(page.dropFirst(6))) }
        if page.hasPrefix("menu-") { return MenuPage(kind: String(page.dropFirst(5))) }
        if page == "nav-tabsearch" { return TabSearchPage() }
        if page.hasPrefix("nav-") { return NavigationBarPage(kind: String(page.dropFirst(4))) }
        if page == "materials" { MaterialsPage() } else { NavigationStack(swipeToGoBack: false) { SectionsPage(style: page == "plain" ? .plain : .insetGrouped) } }
        return
    }
    let tab = remember { mutableStateOf(Int(ProcessInfo.processInfo.environment["MC_BARS_TAB"] ?? "0") ?? 0) }
    TabView(selection: tab, tabBarMinimizeBehavior: .onScrollDown, tabViewBottomAccessory: { MusicBar() }) {
        Tab("Home", systemImage: "house") { NavigationStack(swipeToGoBack: false, onBack: LabActions.back) { RowsPage(title: "Home") } }
        Tab("Library", systemImage: "books.vertical") { NavigationStack { InboxPage() } }
        Tab("Radio", systemImage: "radio") { NavigationStack { SlidersPage() } }
        Tab(role: .search) { NavigationStack { SearchPage() } }
    }
}

/// `NativeSheet` in ours.
@Composable
private func SheetPage(kind: String) {
    let shown = remember { mutableStateOf(true) }
    NavigationStack { NavigationTitle("Inbox"); Rows(0..<40) }
    let sizes: [String: [SheetDetent]] = ["both": [.medium, .large], "navmedium": [.medium, .large], "large": [.large], "nav": [.large], "small": [.height(240)]]
    Sheet(isPresented: shown, detents: sizes[kind] ?? [.medium]) {
        if kind.hasPrefix("nav") {
            NavigationStack {
                NavigationTitle("Options", displayMode: .inline)
                ToolbarItem(placement: .topBarLeading) { ToolbarButton("Close", systemImage: "xmark") {} }
                ToolbarItem(placement: .topBarTrailing, prominent: true) { ToolbarButton("Done", systemImage: "checkmark") {} }
                Rows(0..<40)
            }
        } else {
            Column(Modifier.fillMaxSize().padding(top: 30), horizontalAlignment: .center) {
                Text("Top of the sheet", size: 17, color: LocalColorScheme.current.label)
            }
        }
    }
}

/// `NativeMenu` in ours.
@Composable
private func MenuPage(kind: String) {
    let flavor = remember { mutableStateOf("Vanilla") }
    let flavors = ["Vanilla", "Chocolate", "Strawberry"]
    let actions = [MenuItem("Copy", systemImage: "doc.on.doc") {}, MenuItem("Share", systemImage: "square.and.arrow.up") {}, .divider,
                   MenuItem("Delete", systemImage: "trash", role: .destructive) {}]
    let plain = [MenuItem("One") {}, MenuItem("Two") {}, MenuItem("Three", isDisabled: true) {}]
    Box(Modifier.fillMaxSize()) {
        NavigationStack {
            NavigationTitle("Inbox")
            if kind == "bar" { ToolbarItem(placement: .topBarTrailing) { Menu("More", items: actions) } }
            List {
                if kind.hasPrefix("picker") {
                    Section { Picker("Flavor", selection: flavor, options: flavors) { $0 } }
                    Section { Picker("Flavor", selection: flavor, options: flavors, style: .inline) { $0 } }
                } else { Section { for i in 0..<30 { key(i) { ListRow(title: "Row \(i)") } } } }
            }
        }
        if kind == "actions" { Menu("Actions", items: actions, modifier: Modifier.align(.center)) }
        if kind == "low" { Menu("Actions", items: actions, modifier: Modifier.align(.bottomCenter).padding(bottom: 34)) }
        if kind == "plain" { Menu("Actions", items: plain, modifier: Modifier.align(.center)) }
    }
}

/// `NativeNavigationBar`'s tab bar with a search field, in ours.
@Composable
private func TabSearchPage() {
    let tab = remember { mutableStateOf(0) }, text = remember { mutableStateOf("") }
    TabView(selection: tab) {
        Tab("Home", systemImage: "house") { NavigationStack { NavigationTitle("Inbox"); Searchable(text: text); Rows(0..<60) } }
        Tab("Library", systemImage: "books.vertical") { Text("Library") }
    }
}

/// `NativeNavigationBar` in ours.
@Composable
private func NavigationBarPage(kind: String) {
    let path = remember { mutableStateOf(kind == "pushed" || kind == "long" ? [1] : []) }
    NavigationStack(path: path, root: {
        if !["inline", "header", "plainlist"].contains(kind) { NavigationTitle("Inbox") }
        ToolbarItem(placement: .topBarLeading) { ToolbarButton("Edit") {} }
        ToolbarItemGroup(placement: .topBarTrailing) {
            ToolbarButton("Mark", systemImage: "flag") {}
            ToolbarButton("New", systemImage: "plus") {}
        }
        if kind == "search" || kind == "barsearch" { Searchable(text: remember { mutableStateOf("") }) }
        if kind == "drawer" { Searchable(text: remember { mutableStateOf("") }, placement: .navigationBarDrawer) }
        if kind == "barsearch" { ToolbarItem(placement: .bottomBar) { ToolbarButton("New", systemImage: "square.and.pencil") {} } }
        if ["inline", "header", "plainlist"].contains(kind) { NavigationTitle("Inbox", displayMode: .inline) }
        if kind == "header" { return List { Section("Header") { for i in 0..<30 { key(i) { ListRow(title: "Row \(i)") } } } } }
        if kind.hasPrefix("plain") { return List(style: .plain) { Section { for i in 0..<60 { key(i) { ListRow(title: "Row \(i)") } } } } }
        let scroll = rememberScrollState()
        if kind == "scrolled" { LaunchedEffect(true) { _ in try? await Task.sleep(nanoseconds: 1_000_000_000); scroll.scrollBy(300) } }
        Rows(0..<60, state: scroll)
    }, destination: { (_: Int) in
        NavigationTitle(kind == "long" ? "A rather long title that has no room" : "Message", displayMode: .inline)
        ToolbarItem(placement: .topBarTrailing) { ToolbarButton("Share", systemImage: "square.and.arrow.up") {} }
        Rows(0..<60)
    })
}

@Composable
private func MusicBar() {
    let colors = LocalColorScheme.current
    Row(Modifier.fillMaxWidth().padding(horizontal: 16), spacing: 8, verticalAlignment: .center) {
        Icon(systemName: "music.note", contentDescription: nil, pointSize: 17, tint: colors.label)
        Text(LocalTabViewBottomAccessoryPlacement.current == .inline ? "Inline" : "Now playing: Song", modifier: .weight(1), size: 17, color: colors.label, maxLines: 1)
        Icon(systemName: "play.fill", contentDescription: "Play", pointSize: 17, tint: colors.label)
    }
}

@Composable
private func RowsPage(title: String) {
    NavigationTitle(title)
    Rows(0..<60)
}

@Composable
private func Rows(_ range: Range<Int>, state: ScrollState? = nil) {
    List(state: state) { Section { for i in range { key(i) { ListRow(content: { Text("Row \(i)", size: 17, color: LocalColorScheme.current.label) }) } } } }
}

/// Toolbar groups: two items share a capsule, Done has its own, the bottom bar holds the search field.
@Composable
private func InboxPage() {
    @Remembered var query = ""
    NavigationTitle("Inbox")
    Searchable(text: $query)
    ToolbarItemGroup(placement: .topBarTrailing) {
        ToolbarButton("Share", systemImage: "square.and.arrow.up") {}
        ToolbarButton("Mark", systemImage: "flag") {}
    }
    ToolbarSpacer(.fixed, placement: .topBarTrailing)
    ToolbarItem(placement: .topBarTrailing, prominent: true) { ToolbarButton("Done", systemImage: "checkmark") {} }
    ToolbarItemGroup(placement: .bottomBar) {
        ToolbarButton("Trash", systemImage: "trash") {}
        ToolbarButton("Folder", systemImage: "folder") {}
    }
    ToolbarSpacer(.flexible, placement: .bottomBar)
    DefaultToolbarItem(kind: .search, placement: .bottomBar)
    ToolbarSpacer(.flexible, placement: .bottomBar)
    ToolbarItem(placement: .bottomBar) { ToolbarButton("New", systemImage: "square.and.pencil") {} }
    Rows(0..<60)
}

@Composable
private func SearchPage() {
    @Remembered var query = ""
    NavigationTitle("Search")
    Searchable(text: $query)
    Rows(100..<160)
}

/// Sections with headers, footers, icons and controls, inset grouped or plain.
@Composable
private func SectionsPage(style: ListStyle) {
    NavigationTitle("Lists")
    List(style: style) {
        for s in 0..<8 {
            key(s) {
                Section(s == 2 || s == 3 ? nil : "Header \(s)", footer: s == 0 ? "Footer text" : nil) {
                    ListRow(title: "Text row")
                    ListRow(title: "Label row", systemImage: "wifi")
                    Toggle("Toggle row", isOn: Binding(get: { true }, set: { _ in }))
                    ListRow(title: "Link row", showsChevron: true)
                    if s == 1 { ListRow(title: "Two\nlines") }
                }
            }
        }
    }
}

/// The materials over four colors, with vibrant bars and text on them.
@Composable
private func MaterialsPage() {
    Box(Modifier.fillMaxSize()) {
        Row(Modifier.fillMaxSize()) {
            for (i, c) in [Color(1, 0, 0), Color(0, 0.5, 1), Color(0, 0, 0), Color(1, 1, 1)].enumerated() { key(i) { Box(Modifier.weight(1).fillMaxHeight().background(c)) {} } }
        }
        Column(Modifier.fillMaxWidth().padding(top: 137), spacing: 20) {
            for (i, m) in [Material.ultraThin, .thin, .regular, .thick, .ultraThick, .bar].enumerated() {
                key(i) {
                    Column(Modifier.fillMaxWidth().background(m).padding(vertical: 14), spacing: 4) {
                        for (n, s) in [HierarchicalShapeStyle.primary, .secondary, .tertiary, .quaternary].enumerated() {
                            key(n) { Box(Modifier.fillMaxWidth().height(12).foregroundStyle(s).background(Color(1, 1, 1))) {} }
                        }
                    }
                }
            }
            Row(Modifier.fillMaxWidth().background(Material.regular).padding(14), spacing: 12) {
                Text("Primary", modifier: Modifier.foregroundStyle(.primary), size: 17, fontWeight: .semiBold)
                Text("Secondary", modifier: Modifier.foregroundStyle(.secondary), size: 17, fontWeight: .semiBold)
                Text("Tertiary", modifier: Modifier.foregroundStyle(.tertiary), size: 17, fontWeight: .semiBold)
            }
        }
    }
}

@Composable
private func SlidersPage() {
    @Remembered var v = 0.6
    @Remembered var w = 0.5
    let colors = LocalColorScheme.current
    let nav = LocalNavigationController.current
    NavigationTitle("Sliders", displayMode: .inline)
    Column(Modifier.fillMaxSize().padding(30), spacing: 40) {
        Slider(value: $v, step: 0.2, minimumValueLabel: { Icon(systemName: "minus.magnifyingglass", contentDescription: nil, pointSize: 17, tint: colors.label) },
               maximumValueLabel: { Icon(systemName: "plus.magnifyingglass", contentDescription: nil, pointSize: 17, tint: colors.label) })
        Slider(value: $w, neutralValue: 0.25, minimumValueLabel: { Icon(systemName: "tortoise", contentDescription: nil, pointSize: 17, tint: colors.label) },
               maximumValueLabel: { Icon(systemName: "hare", contentDescription: nil, pointSize: 17, tint: colors.label) })
        Row(spacing: 8) {
            Button("Glass", style: .glass) {}
            Button("Prominent", style: .glassProminent) {}
            Button("Clear", style: .glass(.clear)) {}
        }
        Row(spacing: 8) {
            Button("Sections", style: .glass) { MainActor.assumeIsolated { nav?.push { SectionsPage(style: .insetGrouped) } } }
            Button("Plain list", style: .glass) { MainActor.assumeIsolated { nav?.push { SectionsPage(style: .plain) } } }
            Button("Materials", style: .glass) { MainActor.assumeIsolated { nav?.push { MaterialsPage() } } }
        }
    }
}
