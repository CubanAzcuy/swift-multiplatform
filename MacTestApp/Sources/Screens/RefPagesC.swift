import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftUI
import UIKit

// Menus, context menu previews, inline pickers, stuck headers and materials, Apple's and ours. `MenuUITests` takes the pictures.

#if os(iOS) && !targetEnvironment(macCatalyst)
@available(iOS 26, *)
extension IPadPages {
    static let flavors = ["Vanilla", "Chocolate", "Mint"]
    static let backdrops: [(Double, Double, Double)] = [(1, 1, 1), (0, 0, 0), (0.5, 0.5, 0.5), (1, 0, 0), (0, 1, 0), (0, 0, 1)]

    struct NPicker: SwiftUI.View {
        let which: String
        @SwiftUI.State private var f = 1
        var picker: some SwiftUI.View {
            SwiftUI.Picker("Flavor", selection: $f) { ForEach(0..<3, id: \.self) { SwiftUI.Text(flavors[$0]).tag($0) } }.pickerStyle(.inline)
        }
        var body: some SwiftUI.View {
            SwiftUI.List {
                SwiftUI.Section { SwiftUI.Text("Above") }
                switch which {
                case "top": picker
                case "section": SwiftUI.Section { picker }
                case "hidden": picker.labelsHidden()
                default: SwiftUI.Section("Head") { SwiftUI.Text("Before"); picker; SwiftUI.Text("After") }
                }
                SwiftUI.Section { SwiftUI.Text("Below") }
            }
        }
    }

    static func OurPicker(_ which: String) {
        let f = remember { mutableStateOf(1) }
        func picker(_ title: String = "Flavor") { SwiftMultiplatformCupertino.Picker(title, selection: f, options: [0, 1, 2], style: .inline) { flavors[$0] } }
        SwiftMultiplatformCupertino.List {
            SwiftMultiplatformCupertino.Section { SwiftMultiplatformCupertino.Text("Above") }
            switch which {
            case "top": picker()
            case "section": SwiftMultiplatformCupertino.Section { picker() }
            case "hidden": picker("")
            default: SwiftMultiplatformCupertino.Section("Head") { SwiftMultiplatformCupertino.Text("Before"); picker(); SwiftMultiplatformCupertino.Text("After") }
            }
            SwiftMultiplatformCupertino.Section { SwiftMultiplatformCupertino.Text("Below") }
        }
    }

    struct NMenu: SwiftUI.View {
        let which: Int
        @SwiftUI.State private var on = true
        @SwiftUI.State private var f = 1
        var body: some SwiftUI.View {
            SwiftUI.VStack {
                SwiftUI.Menu("Open menu") {
                    if which == 3 {
                        SwiftUI.Section("Section title") { SwiftUI.Button("Share", systemImage: "square.and.arrow.up") {}; SwiftUI.Button("Move") {} }
                        SwiftUI.Button("Last", systemImage: "folder") {}
                    } else if which == 1 {
                        SwiftUI.Button {} label: { SwiftUI.Text("Rename"); SwiftUI.Text("Change the name"); SwiftUI.Image(systemName: "pencil") }
                        SwiftUI.Button("Share", systemImage: "square.and.arrow.up") {}
                        SwiftUI.Toggle("Pinned", isOn: $on)
                        SwiftUI.Button("Locked", systemImage: "lock") {}.disabled(true)
                        SwiftUI.Menu("More", systemImage: "folder") { SwiftUI.Button("Copy", systemImage: "doc.on.doc") {}; SwiftUI.Button("Move") {} }
                        SwiftUI.Divider()
                        SwiftUI.Button("Delete", systemImage: "trash", role: .destructive) {}
                    } else {
                        SwiftUI.ControlGroup {
                            SwiftUI.Button("Cut", systemImage: "scissors") {}
                            SwiftUI.Button("Copy", systemImage: "doc.on.doc") {}
                            SwiftUI.Button("Paste", systemImage: "doc.on.clipboard") {}
                        }
                        SwiftUI.Section("Sort by") {
                            SwiftUI.Picker("Flavor", selection: $f) { ForEach(0..<3, id: \.self) { SwiftUI.Text(flavors[$0]).tag($0) } }.pickerStyle(.inline)
                        }
                        SwiftUI.Section { SwiftUI.Button {} label: { SwiftUI.Text("Two lines"); SwiftUI.Text("Without a symbol") } }
                    }
                }
                .menuOrder(.fixed).padding(.top, 120)
                SwiftUI.Spacer()
            }.frame(maxWidth: .infinity, maxHeight: .infinity).background(SwiftUI.Color(.systemBackground))
        }
    }

    struct NContext: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.VStack(spacing: 0) {
                HStack(spacing: 0) { ForEach(0..<6, id: \.self) { i in let c = backdrops[i]; SwiftUI.Color(red: c.0, green: c.1, blue: c.2) } }.frame(height: 100)
                SwiftUI.Text("Hold me").frame(width: 200, height: 80).background(SwiftUI.Color.orange)
                    .contextMenu {
                        SwiftUI.Button("Share", systemImage: "square.and.arrow.up") {}
                        SwiftUI.Button("Delete", systemImage: "trash", role: .destructive) {}
                    } preview: { SwiftUI.Color.green.frame(width: 300, height: 200) }
                    .padding(.top, 60)
                SwiftUI.Spacer()
            }.frame(maxWidth: .infinity, maxHeight: .infinity).background(SwiftUI.Color(.systemBackground)).ignoresSafeArea()
        }
    }

    static func OurContext() {
        Column(Modifier.fillMaxSize().background(LocalColorScheme.current.background), horizontalAlignment: .center) {
            Row(Modifier.fillMaxWidth().height(100)) { for c in backdrops { Box(Modifier.weight(1).fillMaxHeight().background(SwiftMultiplatform.Color(Float(c.0), Float(c.1), Float(c.2)))) {} } }
            Box(Modifier.height(60)) {}
            ContextMenu(items: [MenuItem("Share", systemImage: "square.and.arrow.up") {}, MenuItem("Delete", systemImage: "trash", role: .destructive) {}],
                        preview: { Box(Modifier.size(300, 200).background(LocalColorScheme.current.green)) {} }) {
                Box(Modifier.size(200, 80).background(LocalColorScheme.current.orange), contentAlignment: .center) { SwiftMultiplatformCupertino.Text("Hold me") }
            }
        }
    }

    /// `MC_OFFSET`: how far the list of the "stuck" page is scrolled, in points.
    static var listOffset: CGFloat { CGFloat(Double(ProcessInfo.processInfo.environment["MC_OFFSET"] ?? "") ?? 0) }

    final class NativeScrolled<V: SwiftUI.View>: UIHostingController<V> {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            func find(_ v: UIView) -> UIScrollView? { v as? UIScrollView ?? v.subviews.lazy.compactMap { find($0) }.first }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [view] in
                guard let s = view.flatMap(find) else { return }
                s.contentOffset.y = listOffset - s.adjustedContentInset.top
            }
        }
    }

    /// Apple's six materials over 81 plain colours in light and dark: Documents/materials.txt gets the middle of each, in 8-bit sRGB.
    final class MaterialSweep: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            let host = UIHostingController(rootView: SwiftUI.VStack(spacing: 0) {
                ForEach(0..<6, id: \.self) { SwiftUI.Rectangle().fill([SwiftUI.Material.ultraThinMaterial, .thinMaterial, .regularMaterial, .thickMaterial, .ultraThickMaterial, .bar][$0]) }
            }.ignoresSafeArea())
            addChild(host); host.view.frame = view.bounds; host.view.backgroundColor = .clear; view.addSubview(host.view)
            var colors = (0...16).map { (Double($0) / 16, Double($0) / 16, Double($0) / 16) }
            for r in 0..<4 { for g in 0..<4 { for b in 0..<4 { colors.append((Double(r) / 3, Double(g) / 3, Double(b) / 3)) } } }
            Task { @MainActor in
                var out = ""
                for dark in [false, true] {
                    overrideUserInterfaceStyle = dark ? .dark : .light
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    for c in colors {
                        view.backgroundColor = UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
                        try? await Task.sleep(nanoseconds: 120_000_000)
                        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.preferredRange = .standard
                        let image = UIGraphicsImageRenderer(size: view.bounds.size, format: format).image { _ in view.drawHierarchy(in: view.bounds, afterScreenUpdates: false) }
                        var px = [UInt8](repeating: 0, count: 4)
                        for m in 0..<6 {
                            let y = (Int(view.bounds.height) * (2 * m + 1)) / 12
                            guard let one = image.cgImage?.cropping(to: CGRect(x: 200, y: y, width: 1, height: 1)),
                                  let g = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { continue }
                            g.draw(one, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                            out += "\(dark ? 1 : 0) \(m) \(c.0) \(c.1) \(c.2) \(px[0]) \(px[1]) \(px[2])\n"
                        }
                    }
                }
                try? out.write(to: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("materials.txt"), atomically: true, encoding: .utf8)
                NSLog("MCSWEEP done")
            }
        }
    }

    /// Black lines, 2 of every 14 points, below stuck headers of three widths: shows how far the fade around a header reaches.
    struct NStuckFill: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List {
                    ForEach(["Section 0", "I", "A header with a long title"], id: \.self) { h in
                        SwiftUI.Section(h) { ForEach(0..<8, id: \.self) { _ in SwiftUI.Color.clear.frame(height: 30).listRowBackground(SwiftUI.HStack(spacing: 12) { ForEach(0..<30, id: \.self) { _ in SwiftUI.Color.black.frame(width: 2) } }.frame(maxWidth: .infinity, alignment: .leading)).listRowSeparator(.hidden) } }
                    }
                }.listStyle(.plain).navigationTitle("Plain").navigationBarTitleDisplayMode(.inline)
            }
        }
    }

    struct NStuck: SwiftUI.View {
        var large = false
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List {
                    ForEach(0..<4, id: \.self) { s in
                        SwiftUI.Section("Section \(s)") { ForEach(0..<8, id: \.self) { SwiftUI.Text("Row \(s).\($0) with a longer line of text in it") } }
                    }
                }.listStyle(.plain).navigationTitle("Plain").navigationBarTitleDisplayMode(large ? .large : .inline)
            }
        }
    }

    static func OurStuckFill() {
        NavigationStack {
            NavigationTitle("Plain", displayMode: .inline)
            let scroll = rememberScrollState()
            LaunchedEffect(0) { _ in try? await Task.sleep(nanoseconds: 500_000_000); scroll.scrollTo(listOffset) }
            SwiftMultiplatformCupertino.List(style: .plain, state: scroll) {
                for h in ["Section 0", "I", "A header with a long title"] {
                    key(h) { SwiftMultiplatformCupertino.Section(h) { for r in 0..<8 { key(r) { Box(Modifier.fillMaxWidth().height(52).listRowInsets(EdgeInsets()).listRowSeparator(.hidden).drawBehind { s in
                        for i in 0..<30 { s.drawRect(SwiftMultiplatform.Color(0, 0, 0), topLeft: CGPoint(x: CGFloat(i) * 14, y: 0), size: CGSize(width: 2, height: s.size.height)) }
                    }) {} } } } }
                }
            }
        }
    }

    static func OurStuck(large: Bool = false) {
        NavigationStack {
            NavigationTitle("Plain", displayMode: large ? .large : .inline)
            let scroll = rememberScrollState()
            LaunchedEffect(0) { _ in try? await Task.sleep(nanoseconds: 500_000_000); scroll.scrollTo(listOffset) }
            SwiftMultiplatformCupertino.List(style: .plain, state: scroll) {
                for s in 0..<4 { SwiftMultiplatformCupertino.Section("Section \(s)") { for r in 0..<8 { SwiftMultiplatformCupertino.Text("Row \(s).\(r) with a longer line of text in it") } } }
            }
        }
    }

    /// Six materials (rows 80 high from y 100) over six backdrops (columns a sixth wide); the sample is each square's middle.
    struct NMaterial: SwiftUI.View {
        var edge = false
        var body: some SwiftUI.View {
            let materials: [SwiftUI.Material] = [.ultraThinMaterial, .thinMaterial, .regularMaterial, .thickMaterial, .ultraThickMaterial, .bar]
            SwiftUI.ZStack(alignment: .topLeading) {
                if edge { HStack(spacing: 0) { SwiftUI.Color.black; SwiftUI.Color.white } } else { HStack(spacing: 0) { ForEach(0..<6, id: \.self) { i in let c = backdrops[i]; SwiftUI.Color(.sRGB, red: c.0, green: c.1, blue: c.2) } } }
                SwiftUI.VStack(spacing: 20) {
                    ForEach(0..<6, id: \.self) { SwiftUI.Rectangle().fill(materials[$0]).frame(height: 80) }
                }.padding(.top, 100)
            }.ignoresSafeArea()
        }
    }

    static func OurMaterial(edge: Bool = false) {
        Box(Modifier.fillMaxSize()) {
            Row(Modifier.fillMaxSize()) { for c in edge ? [(0, 0, 0), (1, 1, 1)] : backdrops { Box(Modifier.weight(1).fillMaxHeight().background(SwiftMultiplatform.Color(Float(c.0), Float(c.1), Float(c.2)))) {} } }
            Column(Modifier.fillMaxWidth().padding(top: 100), spacing: 20) {
                for m in [SwiftMultiplatformCupertino.Material.ultraThin, .thin, .regular, .thick, .ultraThick, .bar] { Box(Modifier.fillMaxWidth().height(80).background(m)) {} }
            }
        }
    }

    static func pageC(_ page: String) -> UIViewController? {
        let parts = page.split(separator: "-").map(String.init)
        guard parts.count > 1 else { return nil }
        let native = parts[0] == "native", which = parts.count > 2 ? parts[2] : ""
        switch parts[1] {
        case "picker": return native ? UIHostingController(rootView: NPicker(which: which)) : ours { OurPicker(which) }
        case "menu": return native ? UIHostingController(rootView: NMenu(which: Int(which) ?? 1)) : ours { OurMenu(Int(which) ?? 1) }
        case "context": return native ? UIHostingController(rootView: NContext()) : ours { OurContext() }
        case "stuck": return native ? NativeScrolled(rootView: NStuck()) : ours { OurStuck() }
        case "searchx": return native ? UIHostingController(rootView: NSearchX(which: which)) : ours { OurSearchX(which) }
        case "zoom": return native ? UIHostingController(rootView: NZoom(plain: which == "plain")) : ours { OurZoom(plain: which == "plain") }
        case "fields": return native ? UIHostingController(rootView: NFields()) : ours { OurFields() }
        case "bshapes": return native ? UIHostingController(rootView: NButtonShapes()) : ours { OurButtonShapes() }
        case "stuckfill": return native ? NativeScrolled(rootView: NStuckFill()) : ours { OurStuckFill() }
        case "stucklarge": return native ? NativeScrolled(rootView: NStuck(large: true)) : ours { OurStuck(large: true) }
        case "matsweep": return MaterialSweep()
        case "matedge": return native ? UIHostingController(rootView: NMaterial(edge: true)) : ours { OurMaterial(edge: true) }
        case "material": return native ? UIHostingController(rootView: NMaterial()) : ours { OurMaterial() }
        default: return nil
        }
    }

    /// What Button Shapes and On/Off Labels draw around: a stepper, switches, text buttons and a bar button.
    struct NButtonShapes: SwiftUI.View {
        @SwiftUI.State private var on = true
        @SwiftUI.State private var off = false
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List {
                    SwiftUI.Stepper("Stepper", value: .constant(1), in: 0...5)
                    SwiftUI.Toggle("On", isOn: $on)
                    SwiftUI.Toggle("Off", isOn: $off)
                    SwiftUI.Button("Button in a list") {}
                    SwiftUI.HStack {
                        SwiftUI.Button("Plain") {}.buttonStyle(.plain)
                        SwiftUI.Spacer()
                        SwiftUI.Button("Borderless") {}.buttonStyle(.borderless)
                        SwiftUI.Spacer()
                        SwiftUI.Button("Bordered") {}.buttonStyle(.bordered)
                    }
                }
                .navigationTitle("Shapes").navigationBarTitleDisplayMode(.inline)
                .toolbar { SwiftUI.ToolbarItem(placement: .topBarTrailing) { SwiftUI.Button("Edit") {} } }
            }
        }
    }

    static func OurButtonShapes() {
        let on = remember { mutableStateOf(true) }, off = remember { mutableStateOf(false) }, n = remember { mutableStateOf(1) }
        SwiftMultiplatformCupertino.NavigationStack {
        NavigationTitle("Shapes", displayMode: .inline)
        ToolbarItem(placement: .topBarTrailing) { SwiftMultiplatformCupertino.Button("Edit") {} }
        SwiftMultiplatformCupertino.List {
            SwiftMultiplatformCupertino.Section {
            SwiftMultiplatformCupertino.Stepper("Stepper", value: n.binding, in: 0...5)
            SwiftMultiplatformCupertino.Toggle("On", isOn: on.binding)
            SwiftMultiplatformCupertino.Toggle("Off", isOn: off.binding)
            SwiftMultiplatformCupertino.Button("Button in a list") {}
            Row(Modifier.fillMaxWidth().padding(vertical: 11), horizontalArrangement: .spaceBetween) {
                SwiftMultiplatformCupertino.Button("Plain", style: .plain) {}
                SwiftMultiplatformCupertino.Button("Borderless", style: .borderless) {}
                SwiftMultiplatformCupertino.Button("Bordered", style: .bordered) {}
            }
            }
        }
        }
    }

    /// The fields XCUITest and VoiceOver meet: what each element says, and typing into it.
    struct NFields: SwiftUI.View {
        @SwiftUI.State private var name = ""
        @SwiftUI.State private var secret = ""
        @SwiftUI.State private var filled = "Hello"
        @SwiftUI.State private var notes = ""
        @SwiftUI.State private var query = ""
        var body: some SwiftUI.View {
            SwiftUI.VStack(spacing: 20) {
                SwiftUI.TextField("Name", text: $name).textFieldStyle(.roundedBorder)
                SwiftUI.SecureField("Password", text: $secret).textFieldStyle(.roundedBorder)
                SwiftUI.TextField("Greeting", text: $filled).textFieldStyle(.roundedBorder)
                SwiftUI.TextEditor(text: $notes).frame(height: 60).border(SwiftUI.Color.gray)
                SwiftUI.NavigationStack { SwiftUI.Color.clear.searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always)) }.frame(height: 200)
                SwiftUI.Spacer()
            }.autocorrectionDisabled().textInputAutocapitalization(.never).padding(20)
        }
    }

    static func OurFields() {
        let name = remember { mutableStateOf("") }, secret = remember { mutableStateOf("") }, filled = remember { mutableStateOf("Hello") }
        let notes = remember { mutableStateOf("") }, query = remember { mutableStateOf("") }
        let plain = KeyboardOptions(capitalization: .none, autoCorrectEnabled: false)
        Column(Modifier.fillMaxSize().padding(horizontal: 20).padding(top: 82), spacing: 20) {
            TextField("Name", text: name.binding, style: .roundedBorder, keyboardOptions: plain)
            SecureField("Password", text: secret.binding, style: .roundedBorder)
            TextField("Greeting", text: filled.binding, style: .roundedBorder, keyboardOptions: plain)
            BasicTextField(value: notes.value, onValueChange: { notes.value = $0 }, modifier: Modifier.fillMaxWidth().height(60).border(1, Color(0.5, 0.5, 0.5)), keyboardOptions: plain)
            SearchField(text: query.binding)
        }
    }

    /// A phone's search with a scope bar ("scopes") or suggestions ("sugg").
    struct NSearchX: SwiftUI.View {
        let which: String
        @SwiftUI.State private var text = ""
        @SwiftUI.State private var scope = 0
        private var list: some SwiftUI.View { SwiftUI.List(0..<20, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle("Mail") }
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                if which == "scopes" {
                    list.searchable(text: $text).searchScopes($scope) { SwiftUI.Text("All").tag(0); SwiftUI.Text("Unread").tag(1) }
                } else {
                    list.searchable(text: $text).searchSuggestions {
                        SwiftUI.Label("Invoices", systemImage: "doc").searchCompletion("Invoices")
                        SwiftUI.Text("Photos").searchCompletion("Photos")
                    }
                }
            }
        }
    }

    static func OurSearchX(_ which: String) {
        let text = remember { mutableStateOf("") }, scope = remember { mutableStateOf(0) }
        NavigationStack {
            NavigationTitle("Mail")
            if which == "scopes" {
                Searchable(text: text.binding, scopes: (["All", "Unread"], scope.binding))
            } else {
                Searchable(text: text.binding, suggestions: {
                    Label("Invoices", systemImage: "doc", modifier: Modifier.fillMaxWidth().clickable { text.value = "Invoices" })
                    Text("Photos", modifier: Modifier.fillMaxWidth().clickable { text.value = "Photos" })
                })
            }
            List { for i in 0..<20 { ListRow(title: "Row \(i)") } }
        }
    }

    /// A grid whose cells zoom into their page.
    static let zoomColors: [(Double, Double, Double)] = [(0.9, 0.2, 0.2), (0.2, 0.7, 0.3), (0.2, 0.4, 0.9), (0.95, 0.6, 0.1), (0.6, 0.3, 0.8), (0.1, 0.7, 0.7)]
    static func zoomColor(_ i: Int) -> SwiftUI.Color { let c = zoomColors[i % 6]; return SwiftUI.Color(.sRGB, red: c.0, green: c.1, blue: c.2) }

    struct NZoom: SwiftUI.View {
        var plain = false       // a flat yellow page, to read the zoom's frame from a film
        @SwiftUI.Namespace private var ns
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.ScrollView {
                    SwiftUI.LazyVGrid(columns: [.init(.flexible(), spacing: 12), .init(.flexible())], spacing: 12) {
                        ForEach(0..<24, id: \.self) { i in
                            SwiftUI.NavigationLink {
                                if plain { SwiftUI.Color(.sRGB, red: 1, green: 1, blue: 0).ignoresSafeArea().navigationTransition(.zoom(sourceID: i, in: ns)) }
                                else { SwiftUI.ScrollView {
                                    SwiftUI.VStack(alignment: .leading, spacing: 16) {
                                        zoomColor(i).frame(height: 300)
                                        SwiftUI.Text("Picture \(i). A page with a picture and some text under it.").padding(.horizontal, 16)
                                    }
                                }
                                .background(SwiftUI.Color(.sRGB, red: 1, green: 1, blue: 0).ignoresSafeArea())
                                .navigationTitle("Picture").navigationBarTitleDisplayMode(.inline)
                                .navigationTransition(.zoom(sourceID: i, in: ns)) }
                            } label: {
                                SwiftUI.RoundedRectangle(cornerRadius: 16).fill(zoomColor(i)).frame(height: 120)
                            }
                            .matchedTransitionSource(id: i, in: ns)
                        }
                    }.padding(16)
                }
                .navigationTitle("Grid").navigationBarTitleDisplayMode(.inline)
            }
        }
    }

    static func OurZoom(plain: Bool) { ZoomGrid(yellow: true, plain: plain) }

    static func OurMenu(_ which: Int) {
        let on = remember { mutableStateOf(true) }, f = remember { mutableStateOf(1) }
        var items: [MenuItem]
        if which == 3 {
            items = [.section("Section title", items: [MenuItem("Share", systemImage: "square.and.arrow.up") {}, MenuItem("Move") {}]), MenuItem("Last", systemImage: "folder") {}]
        } else if which == 1 {
            items = [MenuItem("Rename", subtitle: "Change the name", systemImage: "pencil") {}, MenuItem("Share", systemImage: "square.and.arrow.up") {},
                     MenuItem("Pinned", isChecked: on.value) { on.value.toggle() }, MenuItem("Locked", systemImage: "lock", isDisabled: true) {},
                     .menu("More", systemImage: "folder", items: [MenuItem("Copy", systemImage: "doc.on.doc") {}, MenuItem("Move") {}]),
                     .divider, MenuItem("Delete", systemImage: "trash", role: .destructive) {}]
        } else {
            items = [.controlGroup([MenuItem("Cut", systemImage: "scissors") {}, MenuItem("Copy", systemImage: "doc.on.doc") {}, MenuItem("Paste", systemImage: "doc.on.clipboard") {}]),
                     .section("Sort by", items: (0..<3).map { i in MenuItem(flavors[i], isChecked: f.value == i) { f.value = i } }),
                     .section(items: [MenuItem("Two lines", subtitle: "Without a symbol") {}])]
        }
        Column(Modifier.fillMaxSize().background(LocalColorScheme.current.background).padding(top: 182), horizontalAlignment: .center) {
            SwiftMultiplatformCupertino.Menu("Open menu", items: items, menuOrder: .fixed)
        }
    }
}
#endif
