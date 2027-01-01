import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftUI
import UIKit

// Views that show their full form only on an iPad, Apple's and ours with the same content: `MC_IPAD=native-tabs`, `ours-tabs`, …
// `IPadPagesUITests` turns the screen and takes the pictures. A probe, not a page of the menu.

@MainActor func ipadReferenceController() -> UIViewController? {
    #if os(iOS) && !targetEnvironment(macCatalyst)
    guard #available(iOS 26, *), let page = ProcessInfo.processInfo.environment["MC_IPAD"] else { return nil }
    return IPadPages.native(page)
    #elseif targetEnvironment(macCatalyst)
    guard ProcessInfo.processInfo.environment["MC_WINDOW"] != nil else { return nil }
    let c = UIViewController(); c.view = SwiftMultiplatform.ComposeView { WindowStylePage() }; return c
    #else
    return nil
    #endif
}

/// `NavigationSplitViewStyle.window` with the window to itself: `MC_WINDOW=1`, `MC_WINDOW=hidden`.
func WindowStylePage() {
    let env = ProcessInfo.processInfo.environment["MC_WINDOW"], folder = remember { mutableStateOf(1) }
    let shown = remember { mutableStateOf(env == "hidden" ? SwiftMultiplatformCupertino.NavigationSplitViewVisibility.detailOnly : .all) }
    NavigationSplitView(columnVisibility: shown, sidebarWidth: 260, style: .window, sidebar: {
        NavigationTitle("Folders")
        ToolbarItems(trailing: { ToolbarButton(systemImage: "ellipsis") {} })
        List(style: .sidebar) {
            for i in 0..<8 { ListRow(title: "Folder \(i)", systemImage: "folder", selected: folder.value == i, onClick: { folder.value = i }) }
            NavigationLink("Deeper") { NavigationTitle("Deeper"); Text("A page in the sidebar", modifier: .padding(20)) }
        }
    }, detail: {
        NavigationTitle("Folder \(folder.value)")
        List { for i in 0..<40 { ListRow(title: "Mail \(i)") } }
    })
}

#if os(iOS) && !targetEnvironment(macCatalyst)
@available(iOS 26, *)
@MainActor enum IPadPages {
    static func native(_ page: String) -> UIViewController? {
        switch page {
        case "native-tabs": UIHostingController(rootView: NTabs(placement: .tabBar))
        case "native-sidebar": UIHostingController(rootView: NTabs(placement: .sidebar))
        case "native-two": UIHostingController(rootView: NTwo())
        case "native-columns": UIHostingController(rootView: NColumns(visibility: .all))
        case "native-double": UIHostingController(rootView: NColumns(visibility: .doubleColumn))
        case "native-popover": UIHostingController(rootView: NPopover())
        case "native-inspector": UIHostingController(rootView: NInspector())
        case "native-table": UIHostingController(rootView: NTable())
        case "ours-tabs": ours { OurTabs(.tabBar) }
        case "ours-sidebar": ours { OurTabs(.sidebar) }
        case "ours-two": ours { OurColumns(three: false) }
        case "ours-columns": ours { OurColumns(three: true) }
        case "ours-double": ours { OurColumns(three: true, .doubleColumn) }
        case "ours-popover": ours { OurPopover() }
        case "ours-inspector": ours { OurInspector() }
        case "ours-table": ours { OurTable() }
        case "native-ime": NativeIme()
        case "native-zoomband-max": ZoomBandPage(start: 3)
        case "native-zoomband-min": ZoomBandPage(start: 1)
        case "native-focus": UIHostingController(rootView: FocusPages.Native())
        case "ours-focus": ours { FocusPages.Ours() }
        case "native-glass": UIHostingController(rootView: GlassPages.Native())
        case "native-glasssizes": UIHostingController(rootView: GlassPages.Sizes())
        case "ours-glasssizes": ours { GlassPages.OurSizes() }
        case "native-glassjoins": UIHostingController(rootView: GlassPages.Joins())
        case "ours-glassjoins": ours { GlassPages.OurJoins() }
        case "native-sheettext": UIHostingController(rootView: GlassPages.SheetText())
        case "ours-sheettext": ours { GlassPages.OurSheetText() }
        case "native-scopes": UIHostingController(rootView: GlassPages.Scopes())
        case "ours-scopes": ours { GlassPages.OurScopes() }
        case "ours-glass": ours { GlassPages.Ours() }
        case "glass-press": GlassPressPage()
        case "ours-ime": ours { OurIme() }
        default: barExtras(page) ?? pageB(page) ?? pageC(page) ?? pageD(page) ?? pageF(page)
        }
    }

    private static func OurColumns(three: Bool, _ first: SwiftMultiplatformCupertino.NavigationSplitViewVisibility = .all) {
        let shown = remember { mutableStateOf(first) }, folder = remember { mutableStateOf(1) }, mail = remember { mutableStateOf(2) }
        func sidebar() { NavigationTitle("Folders"); List { for i in 0..<8 { ListRow(title: "Folder \(i)", selected: folder.value == i, onClick: { folder.value = i }) } } }
        func detail() { NavigationTitle("Detail"); Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Detail") } }
        if three {
            NavigationSplitView(columnVisibility: shown, sidebar: sidebar, content: {
                NavigationTitle("Mail"); List { for i in 0..<20 { ListRow(title: "Mail \(i)", selected: mail.value == i, onClick: { mail.value = i }) } }
            }, detail: detail)
        } else { NavigationSplitView(columnVisibility: shown, sidebar: sidebar, detail: detail) }
    }

    /// Typing with an input method (Japanese, Chinese): what stands in the text while it is being composed.
    static var imeSize: CGFloat { ProcessInfo.processInfo.environment["MC_SIZE"].flatMap(Double.init).map { CGFloat($0) } ?? 28 }
    static var imeLanguage: String { ProcessInfo.processInfo.environment["MC_LANG"] ?? "ja" }
    final class LanguageView: UITextView {
        override var textInputMode: UITextInputMode? {
            NSLog("IMEMODES %@", UITextInputMode.activeInputModes.map { $0.primaryLanguage ?? "?" }.joined(separator: " "))
            return UITextInputMode.activeInputModes.first { $0.primaryLanguage?.hasPrefix(imeLanguage) == true } ?? super.textInputMode
        }
    }
    final class NativeIme: UIViewController {
        override func viewDidLoad() {
            view.backgroundColor = .systemBackground
            let v = LanguageView(frame: CGRect(x: 20, y: 100, width: 340, height: 120))
            v.font = .systemFont(ofSize: imeSize); v.textContainerInset = .zero; v.textContainer.lineFragmentPadding = 0; v.accessibilityIdentifier = "field"
            view.addSubview(v)
            guard ProcessInfo.processInfo.environment["MC_LANG"] == "field" else { return }
            struct Field: SwiftUI.View { @SwiftUI.State var t = ""; var body: some SwiftUI.View { SwiftUI.TextField("Name", text: $t).font(.system(size: 28)) } }
            v.isHidden = true
            let h = UIHostingController(rootView: Field()); addChild(h); h.view.frame = v.frame; view.addSubview(h.view)
        }
        override func viewDidAppear(_ animated: Bool) { view.subviews.first?.becomeFirstResponder() }
    }

    private static func OurIme() {
        let text = rememberTextFieldState()
        Box(Modifier.fillMaxSize().background(LocalColorScheme.current.background)) {
            BasicTextField(state: text, modifier: Modifier.offset(x: 20, y: 100).size(340, 120).testTag("field"),
                           textStyle: TextStyle(color: LocalColorScheme.current.label, fontSize: .sp(imeSize)),
                           keyboardOptions: KeyboardOptions(hintLocales: LocaleList(imeLanguage)))
        }
    }

    private static func OurInspector() {
        let on = remember { mutableStateOf(true) }
        NavigationStack {
            NavigationTitle("Page")
            ToolbarItems(trailing: { ToolbarButton(systemImage: "sidebar.trailing") { on.value.toggle() } })
            Inspector(isPresented: on, content: { List { for i in 0..<20 { ListRow(title: "Row \(i)") } } }) {
                List { Section("Info") { LabeledContent("Size", value: "12 MB"); LabeledContent("Kind", value: "Image") } }
            }
        }
    }

    private static func OurTable() {
        let order = remember { mutableStateOf([KeyPathComparator(\NTable.Person.name)]) }, picked = remember { mutableStateOf(Set([2])) }
        let people = remember { (0..<12).map { NTable.Person(id: $0, name: "Person \($0)", city: ["Berlin", "Oslo", "Rome"][$0 % 3], age: 20 + $0) } }
        NavigationStack {
            NavigationTitle("People")
            SwiftMultiplatformCupertino.Table(people.sorted(using: order.value), selection: Binding(picked), sortOrder: Binding(order)) {
                SwiftMultiplatformCupertino.TableColumn("Name", value: \.name)
                SwiftMultiplatformCupertino.TableColumn("City", value: \.city)
                SwiftMultiplatformCupertino.TableColumn("Age", value: \.age, width: .fixed(100)) { Text("\($0.age)") }
            }
        }
    }

    private static func OurPopover() {
        let open = remember { mutableStateOf(true) }
        Box(Modifier.fillMaxSize().background(LocalColorScheme.current.background).padding(top: 232), contentAlignment: .topCenter) {
            Popover(isPresented: open, anchor: { Text("Open", modifier: Modifier.empty.onTap { _ in open.value = true }, color: LocalColorScheme.current.tint) }) {
                Column(Modifier.empty.padding(20), spacing: 12) { Text("In the popover"); Text("A second, longer line of text") }
            }
        }
    }

    static func ours(_ content: @escaping () -> Void) -> UIViewController {
        ComposeUIViewController { content() }
    }

    private static func OurTabs(_ placement: SwiftMultiplatformCupertino.AdaptableTabBarPlacement) {
        let tab = remember { mutableStateOf(0) }
        TabView(selection: tab, style: .sidebarAdaptable, defaultPlacement: placement) {
            Tab("Watch", systemImage: "play") {
                NavigationStack { NavigationTitle("Watch"); List { for i in 0..<30 { ListRow(title: "Row \(i)") } } }
            }
            Tab("Listen", systemImage: "music.note", badge: "3") {
                NavigationStack {
                    NavigationTitle("Listen now", displayMode: .inline)
                    ToolbarItems(trailing: { ToolbarButton(systemImage: "plus") {} })
                    List { NavigationLink("Next") { NavigationTitle("Next", displayMode: .inline); Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Pushed") } } }
                }
            }
            TabSection("Library") {
                Tab("Albums", systemImage: "square.stack") { Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Three") } }
                Tab("Artists", systemImage: "person") { Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Four") } }
            }
            Tab(role: .search) { Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Search") } }
        }
    }

    struct NTabs: SwiftUI.View {
        let placement: SwiftUI.AdaptableTabBarPlacement
        @SwiftUI.State private var tab = 0
        var body: some SwiftUI.View {
            SwiftUI.TabView(selection: $tab) {
                SwiftUI.Tab("Watch", systemImage: "play", value: 0) {
                    SwiftUI.NavigationStack { SwiftUI.List(0..<30, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle("Watch") }
                }
                SwiftUI.Tab("Listen", systemImage: "music.note", value: 1) {
                    SwiftUI.NavigationStack {
                        SwiftUI.List { SwiftUI.NavigationLink("Next") { SwiftUI.Text("Pushed").navigationTitle("Next").navigationBarTitleDisplayMode(.inline) } }
                            .navigationTitle("Listen now").navigationBarTitleDisplayMode(.inline)
                            .toolbar { SwiftUI.Button("Add", systemImage: "plus") {} }
                    }
                }.badge(3)
                TabSection("Library") {
                    SwiftUI.Tab("Albums", systemImage: "square.stack", value: 2) { SwiftUI.Text("Three") }
                    SwiftUI.Tab("Artists", systemImage: "person", value: 3) { SwiftUI.Text("Four") }
                }
                SwiftUI.Tab("Search", systemImage: "magnifyingglass", value: 4, role: .search) { SwiftUI.Text("Search") }
            }
            .tabViewStyle(.sidebarAdaptable).defaultAdaptableTabBarPlacement(placement)
        }
    }

    struct NTwo: SwiftUI.View {
        @SwiftUI.State private var picked: Int? = 1
        var body: some SwiftUI.View {
            SwiftUI.NavigationSplitView {
                SwiftUI.List(0..<8, id: \.self, selection: $picked) { SwiftUI.Text("Folder \($0)") }.navigationTitle("Folders")
            } detail: { SwiftUI.Text("Detail").navigationTitle("Detail") }
        }
    }

    struct NColumns: SwiftUI.View {
        @SwiftUI.State var visibility: SwiftUI.NavigationSplitViewVisibility
        @SwiftUI.State private var folder: Int? = 1
        @SwiftUI.State private var mail: Int? = 2
        var body: some SwiftUI.View {
            SwiftUI.NavigationSplitView(columnVisibility: $visibility) {
                SwiftUI.List(0..<8, id: \.self, selection: $folder) { SwiftUI.Text("Folder \($0)") }.navigationTitle("Folders")
            } content: {
                SwiftUI.List(0..<20, id: \.self, selection: $mail) { SwiftUI.Text("Mail \($0)") }.navigationTitle("Mail")
            } detail: { SwiftUI.Text("Detail").navigationTitle("Detail") }
        }
    }

    struct NPopover: SwiftUI.View {
        @SwiftUI.State private var a = true
        var body: some SwiftUI.View {
            SwiftUI.VStack {
                SwiftUI.Button("Open") { a = true }.popover(isPresented: $a) {
                    SwiftUI.VStack(alignment: .leading, spacing: 12) { SwiftUI.Text("In the popover"); SwiftUI.Text("A second, longer line of text") }.padding(20)
                }
                SwiftUI.Spacer()
            }.padding(.top, 200).frame(maxWidth: .infinity, maxHeight: .infinity).background(SwiftUI.Color(.systemBackground))
        }
    }

    struct NInspector: SwiftUI.View {
        @SwiftUI.State private var on = true
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List(0..<20, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle("Page")
                    .inspector(isPresented: $on) { SwiftUI.Form { SwiftUI.Section("Info") { SwiftUI.LabeledContent("Size", value: "12 MB"); SwiftUI.LabeledContent("Kind", value: "Image") } } }
                    .toolbar { SwiftUI.Button("Info", systemImage: "sidebar.trailing") { on.toggle() } }
            }
        }
    }

    struct NTable: SwiftUI.View {
        struct Person: Identifiable { let id: Int; let name: String, city: String, age: Int }
        @SwiftUI.State private var people = (0..<12).map { Person(id: $0, name: "Person \($0)", city: ["Berlin", "Oslo", "Rome"][$0 % 3], age: 20 + $0) }
        @SwiftUI.State private var order = [KeyPathComparator(\Person.name)]
        @SwiftUI.State private var picked: Set<Int> = [2]
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                Table(people, selection: $picked, sortOrder: $order) {
                    TableColumn("Name", value: \.name)
                    TableColumn("City", value: \.city)
                    TableColumn("Age", value: \.age) { SwiftUI.Text("\($0.age)") }.width(100)
                }.navigationTitle("People")
            }
        }
    }
}

/// `MC_IPAD=glass-press`: SwiftUI's glass buttons in the left half, ours in the right half, on one gray, so both can be pressed and filmed together
/// (`CompareGlassUITests.testGlassPress`, Tools/glass-press-ipad.sh). Each half is five equal rows; the buttons are in the middle three.
@available(iOS 26, *)
final class GlassPressPage: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let halves: [UIViewController] = [UIHostingController(rootView: NativeGlassPress()), ComposeUIViewController { OurGlassPress() }]
        for (i, half) in halves.enumerated() {
            addChild(half)
            half.view.frame = CGRect(x: view.bounds.width / 2 * CGFloat(i), y: 0, width: view.bounds.width / 2, height: view.bounds.height)
            half.view.autoresizingMask = [.flexibleWidth, .flexibleHeight, i == 0 ? .flexibleRightMargin : .flexibleLeftMargin]
            view.addSubview(half.view)
            half.didMove(toParent: self)
        }
    }
}

@available(iOS 26, *)
private struct NativeGlassPress: SwiftUI.View {
    @SwiftUI.Environment(\.colorScheme) private var scheme
    var body: some SwiftUI.View {
        SwiftUI.VStack(spacing: 0) {
            SwiftUI.Color.clear
            SwiftUI.Button("Glass") {}.buttonStyle(.glass).frame(maxWidth: .infinity, maxHeight: .infinity)
            SwiftUI.Button("Prominent") {}.buttonStyle(.glassProminent).frame(maxWidth: .infinity, maxHeight: .infinity)
            SwiftUI.Color.clear.frame(width: 200, height: 60).glassEffect(.regular.interactive()).frame(maxWidth: .infinity, maxHeight: .infinity)
            SwiftUI.Color.clear
        }
        .background(SwiftUI.Color(white: scheme == .dark ? 0.15 : 0.8))
        .ignoresSafeArea()
    }
}

private func OurGlassPress() {
    let gray: Float = LocalColorScheme.current.isDark ? 0.15 : 0.8
    Column(Modifier.fillMaxSize().background(SwiftMultiplatform.Color(gray, gray, gray))) {
        Box(Modifier.weight(1).fillMaxWidth()) { }
        Box(Modifier.weight(1).fillMaxWidth(), contentAlignment: .center) { SwiftMultiplatformCupertino.Button("Glass", style: .glass) {} }
        Box(Modifier.weight(1).fillMaxWidth(), contentAlignment: .center) { SwiftMultiplatformCupertino.Button("Prominent", style: .glassProminent) {} }
        Box(Modifier.weight(1).fillMaxWidth(), contentAlignment: .center) { Box(Modifier.empty.size(200, 60).glassEffect(.regular.interactive())) { } }
        Box(Modifier.weight(1).fillMaxWidth()) { }
    }
}
#endif
