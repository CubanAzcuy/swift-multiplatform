import SwiftUI
import UIKit

/// SwiftUI's own iOS 26 components, full screen, to film and measure next to ours. `MC_NATIVE=<name>` opens one.
@available(iOS 26.0, *)
struct NativeReference: SwiftUI.View {
    let name: String
    @SwiftUI.State private var v = 0.6
    @SwiftUI.State private var w = 0.5
    @SwiftUI.State private var query = ""

    private var rows: some SwiftUI.View {
        SwiftUI.List(0..<60, id: \.self) { i in SwiftUI.Text("Row \(i)") }
    }

    /// Flat bars in a hierarchical style: their colors show how it blends with the material.
    private func bars(_ s: some SwiftUI.ShapeStyle) -> some SwiftUI.View { SwiftUI.Rectangle().fill(s).frame(height: 12) }

    var body: some SwiftUI.View {
        switch name {
        case "tabs":
            SwiftUI.TabView {
                SwiftUI.Tab("Home", systemImage: "house") { NavigationStack { rows.navigationTitle("Home") } }
                SwiftUI.Tab("Library", systemImage: "books.vertical") { NavigationStack { rows.navigationTitle("Library") } }
                SwiftUI.Tab("Radio", systemImage: "radio") { SwiftUI.Text("Radio") }
                SwiftUI.Tab(role: .search) { NavigationStack { rows.navigationTitle("Search") }.searchable(text: $query) }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
            .tabViewBottomAccessory { MusicBar() }
        case _ where name.hasPrefix("sheet-"):
            NativeSheet(kind: String(name.dropFirst(6)))
        case _ where name.hasPrefix("menu-"):
            NativeMenu(kind: String(name.dropFirst(5)))
        case _ where name.hasPrefix("nav-"):
            NativeNavigationBar(kind: String(name.dropFirst(4)))
        case "toolbar":
            NavigationStack {
                rows.navigationTitle("Inbox")
                    .toolbar {
                        ToolbarItemGroup(placement: .topBarTrailing) {
                            SwiftUI.Button("Share", systemImage: "square.and.arrow.up") {}
                            SwiftUI.Button("Mark", systemImage: "flag") {}
                        }
                        ToolbarSpacer(.fixed, placement: .topBarTrailing)
                        SwiftUI.ToolbarItem(placement: .topBarTrailing) { SwiftUI.Button("Done", systemImage: "checkmark") {}.buttonStyle(.glassProminent) }
                        ToolbarItemGroup(placement: .bottomBar) {
                            SwiftUI.Button("Trash", systemImage: "trash") {}
                            SwiftUI.Button("Folder", systemImage: "folder") {}
                        }
                        ToolbarSpacer(.flexible, placement: .bottomBar)
                        DefaultToolbarItem(kind: .search, placement: .bottomBar)
                        ToolbarSpacer(.flexible, placement: .bottomBar)
                        SwiftUI.ToolbarItem(placement: .bottomBar) { SwiftUI.Button("New", systemImage: "square.and.pencil") {} }
                    }
                    .searchable(text: $query)
            }
        case "sections", "plain":
            NavigationStack {
                let list = SwiftUI.List {
                    ForEach(0..<8, id: \.self) { s in
                        SwiftUI.Section {
                            SwiftUI.Text("Text row")
                            SwiftUI.Label("Label row", systemImage: "wifi")
                            SwiftUI.Toggle("Toggle row", isOn: .constant(true))
                            NavigationLink("Link row") { SwiftUI.Text("x") }
                            if s == 1 { SwiftUI.Text("Two\nlines") }
                        } header: { if s != 2, s != 3 { SwiftUI.Text("Header \(s)") } } footer: { if s == 0 { SwiftUI.Text("Footer text") } }
                    }
                }.navigationTitle("Lists")
                if name == "plain" { list.listStyle(.plain) } else { list }
            }
        case "glassscroll":
            SwiftUI.ScrollView {
                SwiftUI.VStack(spacing: 30) {
                    SwiftUI.Button { } label: { SwiftUI.Text("Glass button").frame(width: 200, height: 60) }.buttonStyle(.glass)
                    SwiftUI.Text("Glass shape").frame(width: 240, height: 80).glassEffect(.regular.interactive())
                    ForEach(0..<40, id: \.self) { i in SwiftUI.Text("Row \(i)").frame(height: 40) }
                }.frame(maxWidth: .infinity).padding(.top, 260)
            }
        case "materials":
            SwiftUI.ZStack {
                SwiftUI.HStack(spacing: 0) {
                    ForEach([SwiftUI.Color(red: 1, green: 0, blue: 0), SwiftUI.Color(red: 0, green: 0.5, blue: 1), .black, .white], id: \.self) { $0 }
                }.ignoresSafeArea()
                SwiftUI.VStack(spacing: 20) {
                    ForEach(Array([SwiftUI.Material.ultraThin, .thin, .regular, .thick, .ultraThick, .bar].enumerated()), id: \.offset) { _, m in
                        SwiftUI.VStack(spacing: 4) {
                            bars(.primary); bars(.secondary); bars(.tertiary); bars(.quaternary)
                        }.frame(maxWidth: .infinity).padding(.vertical, 14).background(m)
                    }
                }
            }
        default:
            SwiftUI.VStack(spacing: 50) {
                SwiftUI.Slider(value: $v, in: 0...1, step: 0.2) { SwiftUI.Text("Zoom") }
                    minimumValueLabel: { SwiftUI.Image(systemName: "minus.magnifyingglass") }
                    maximumValueLabel: { SwiftUI.Image(systemName: "plus.magnifyingglass") }
                SwiftUI.Slider(value: $w, in: 0...1, neutralValue: 0.25) { SwiftUI.Text("Speed") } currentValueLabel: { SwiftUI.Text("x") }
                    minimumValueLabel: { SwiftUI.Image(systemName: "tortoise") } maximumValueLabel: { SwiftUI.Image(systemName: "hare") }
                SwiftUI.Slider(value: $v, in: 0...1, step: 0.2)
                SwiftUI.HStack {
                    SwiftUI.Button("Glass") {}.buttonStyle(.glass)
                    SwiftUI.Button("Prominent") {}.buttonStyle(.glassProminent)
                    SwiftUI.Button("Clear") {}.buttonStyle(.glass(.clear))
                }
                SwiftUI.ProgressView().controlSize(.regular)
                SwiftUI.ProgressView().controlSize(.large)
                SwiftUI.Text("Primary").foregroundStyle(.primary)
            }.padding(30)
        }
    }
}

@available(iOS 26.0, *)
private struct MusicBar: SwiftUI.View {
    @SwiftUI.Environment(\.tabViewBottomAccessoryPlacement) private var placement
    var body: some SwiftUI.View {
        SwiftUI.HStack {
            SwiftUI.Image(systemName: "music.note")
            SwiftUI.Text(placement == .inline ? "Inline" : "Now playing: Song")
            SwiftUI.Spacer()
            SwiftUI.Image(systemName: "play.fill")
        }.padding(.horizontal, 16)
    }
}

/// A sheet over a list: `medium`, `both` (two detents), `large`, `small` (240 pt), `nav` (a navigation stack with buttons, large) or
/// `navmedium`. `SheetPage` (MC_BARS_PAGE=sheet-<kind>) is the same in ours.
@available(iOS 26.0, *)
private struct NativeSheet: SwiftUI.View {
    let kind: String
    @SwiftUI.State private var shown = true

    private var rows: some SwiftUI.View { SwiftUI.List(0..<40, id: \.self) { i in SwiftUI.Text("Row \(i)") } }

    var body: some SwiftUI.View {
        SwiftUI.NavigationStack { rows.navigationTitle("Inbox") }.sheet(isPresented: $shown) {
            switch kind {
            case "both": text.presentationDetents([.medium, .large])
            case "large": text
            case "small": text.presentationDetents([.height(240)])
            case "nav": stack
            case "navmedium": stack.presentationDetents([.medium, .large])
            default: text.presentationDetents([.medium])
            }
        }
    }

    private var text: some SwiftUI.View {
        SwiftUI.VStack(spacing: 0) { SwiftUI.Text("Top of the sheet"); SwiftUI.Spacer() }.padding(.top, 30)
    }

    private var stack: some SwiftUI.View {
        SwiftUI.NavigationStack {
            rows.navigationTitle("Options").navigationBarTitleDisplayMode(.inline).toolbar {
                SwiftUI.ToolbarItem(placement: .topBarLeading) { SwiftUI.Button("Close", systemImage: "xmark") {} }
                SwiftUI.ToolbarItem(placement: .topBarTrailing) { SwiftUI.Button("Done", systemImage: "checkmark") {}.buttonStyle(.glassProminent) }
            }
        }
    }
}

/// One navigation bar in one state: `large`, `scrolled`, `pushed`, `long` (a title that doesn't fit) or `search`.
/// `NavigationBarPage` (MC_BARS_PAGE=nav-<kind>) is the same in ours.
@available(iOS 26.0, *)
private struct NativeNavigationBar: SwiftUI.View {
    let kind: String
    @SwiftUI.State private var path: [Int]
    @SwiftUI.State private var query = ""
    init(kind: String) { self.kind = kind; _path = SwiftUI.State(initialValue: kind == "pushed" || kind == "long" ? [1] : []) }

    private var rows: some SwiftUI.View { SwiftUI.List(0..<60, id: \.self) { i in SwiftUI.Text("Row \(i)") } }

    var body: some SwiftUI.View {
        if kind == "tabsearch" {
            SwiftUI.TabView {
                SwiftUI.Tab("Home", systemImage: "house") { SwiftUI.NavigationStack { rows.navigationTitle("Inbox").searchable(text: $query) } }
                SwiftUI.Tab("Library", systemImage: "books.vertical") { SwiftUI.Text("Library") }
            }
        } else { stack }
    }

    private var stack: some SwiftUI.View {
        SwiftUI.NavigationStack(path: $path) {
            root.navigationDestination(for: Int.self) { _ in
                rows.navigationTitle(kind == "long" ? "A rather long title that has no room" : "Message").navigationBarTitleDisplayMode(.inline)
                    .toolbar { SwiftUI.ToolbarItem(placement: .topBarTrailing) { SwiftUI.Button("Share", systemImage: "square.and.arrow.up") {} } }
            }
        }
        .task {
            guard kind == "scrolled" else { return }
            try? await Task.sleep(for: .seconds(1))
            func find(_ v: UIView) -> UIScrollView? { (v as? UICollectionView) ?? v.subviews.lazy.compactMap(find).first }
            guard let w = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first, let s = find(w) else { return }
            s.setContentOffset(CGPoint(x: 0, y: 300 - s.adjustedContentInset.top), animated: false)
        }
    }

    @SwiftUI.ViewBuilder private var root: some SwiftUI.View {
        let page = rows.navigationTitle("Inbox").toolbar {
            SwiftUI.ToolbarItem(placement: .topBarLeading) { SwiftUI.Button("Edit") {} }
            ToolbarItemGroup(placement: .topBarTrailing) {
                SwiftUI.Button("Mark", systemImage: "flag") {}
                SwiftUI.Button("New", systemImage: "plus") {}
            }
        }
        switch kind {
        case "search": page.searchable(text: $query)
        case "drawer": page.searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
        case "barsearch": page.searchable(text: $query).toolbar { SwiftUI.ToolbarItem(placement: .bottomBar) { SwiftUI.Button("New", systemImage: "square.and.pencil") {} } }
        case "inline": page.navigationBarTitleDisplayMode(.inline)
        case "header": SwiftUI.List { SwiftUI.Section("Header") { ForEach(0..<30, id: \.self) { SwiftUI.Text("Row \($0)") } } }.navigationTitle("Inbox").navigationBarTitleDisplayMode(.inline)
        case "plainlist": rows.listStyle(.plain).navigationTitle("Inbox").navigationBarTitleDisplayMode(.inline)
        case "plainlarge": rows.listStyle(.plain).navigationTitle("Inbox")
        default: page
        }
    }
}

/// Pickers and menus: `pickers` (closed, in a list), and open: `picker`, `actions` (icons, groups, a destructive item), `plain`
/// (no icons), `low` (near the bottom, opens upwards), `bar` (from a bar button). `MenuPage` (MC_BARS_PAGE=menu-<kind>) is the same in ours.
@available(iOS 26.0, *)
private struct NativeMenu: SwiftUI.View {
    let kind: String
    @SwiftUI.State private var flavor = "Vanilla"

    private func picker(_ style: some SwiftUI.PickerStyle) -> some SwiftUI.View {
        SwiftUI.Picker("Flavor", selection: $flavor) { ForEach(["Vanilla", "Chocolate", "Strawberry"], id: \.self) { SwiftUI.Text($0) } }.pickerStyle(style)
    }
    @SwiftUI.ViewBuilder private var actions: some SwiftUI.View {
        SwiftUI.Section {
            SwiftUI.Button("Copy", systemImage: "doc.on.doc") {}
            SwiftUI.Button("Share", systemImage: "square.and.arrow.up") {}
        }
        SwiftUI.Section { SwiftUI.Button("Delete", systemImage: "trash", role: .destructive) {} }
    }

    var body: some SwiftUI.View {
        SwiftUI.NavigationStack {
            SwiftUI.List {
                if kind == "pickers" || kind == "picker" {
                    SwiftUI.Section { picker(.menu) }
                    SwiftUI.Section { picker(.inline) }
                } else { ForEach(0..<30, id: \.self) { SwiftUI.Text("Row \($0)") } }
            }
            .navigationTitle("Inbox")
            .toolbar { if kind == "bar" { SwiftUI.ToolbarItem(placement: .topBarTrailing) { SwiftUI.Menu("More", systemImage: "ellipsis") { actions } } } }
            .overlay(alignment: kind == "low" ? .bottom : .center) {
                if kind == "actions" || kind == "low" { SwiftUI.Menu("Actions") { actions } }
                if kind == "plain" { SwiftUI.Menu("Actions") { SwiftUI.Button("One") {}; SwiftUI.Button("Two") {}; SwiftUI.Button("Three") {}.disabled(true) } }
            }
        }
        .task {
            guard kind != "pickers", ProcessInfo.processInfo.environment["MC_MENU_TAP"] == nil else { return }
            try? await Task.sleep(for: .seconds(1))
            func find(_ v: UIView) -> UIButton? { (v as? UIButton).flatMap { $0.menu != nil || $0.isContextMenuInteractionEnabled ? $0 : nil } ?? v.subviews.lazy.compactMap(find).first }
            guard let w = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return }
            guard let b = find(w) else { return print("no menu button") }
            b.performPrimaryAction()
            // `MC_MENU_CLOSE=1` closes it again a second later.
            guard ProcessInfo.processInfo.environment["MC_MENU_CLOSE"] != nil else { return }
            try? await Task.sleep(for: .seconds(1))
            b.contextMenuInteraction?.dismissMenu()
        }
    }
}

/// The controller for `MC_NATIVE`, if set.
func nativeReferenceController() -> UIViewController? {
    guard let name = ProcessInfo.processInfo.environment["MC_NATIVE"], name != "1", #available(iOS 26.0, *) else { return nil }
    if name == "scrollkinds" { return ScrollKindsController() }
    return UIHostingController(rootView: NativeReference(name: name))
}
