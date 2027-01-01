#if DEBUG
@testable import SwiftMultiplatform          // `ours-extpure` makes a safe area of its own
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
#else
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
#endif
import SwiftUI
import UIKit

// iPad sheets, popover edges, many tabs, button shapes, background extension: Apple's and ours.

#if os(iOS) && !targetEnvironment(macCatalyst)
@available(iOS 26, *)
extension IPadPages {
    static func pageB(_ page: String) -> UIViewController? {
        switch page {
        case "native-sheet": UIHostingController(rootView: NSheet(kind: "plain"))
        case "native-sheetnav": UIHostingController(rootView: NSheet(kind: "nav"))
        case "native-detents": UIHostingController(rootView: NSheet(kind: "detents"))
        case "native-sheetform": UIHostingController(rootView: NSheet(kind: "form"))
        case "native-sheetpage": UIHostingController(rootView: NSheet(kind: "page"))
        case "native-sheetfitted": UIHostingController(rootView: NSheet(kind: "fitted"))
        case "native-popleading": UIHostingController(rootView: NPopEdge(edge: .leading, x: 500, y: 300))
        case "native-poptrailing": UIHostingController(rootView: NPopEdge(edge: .trailing, x: 260, y: 300))
        case "native-popmiddle": UIHostingController(rootView: NPopEdge(edge: nil, x: 100, y: 390))
        case "native-popright": UIHostingController(rootView: NPopEdge(edge: nil, x: 700, y: 390, tall: true))
        case "native-popleft": UIHostingController(rootView: NPopEdge(edge: nil, x: 40, y: 390, tall: true))
        case "native-many": UIHostingController(rootView: NMany())
        case "native-shapes": UIHostingController(rootView: NShapes())
        case "native-popbg": UIHostingController(rootView: NPopEdge(edge: nil, x: 500, y: 400, fill: .yellow))
        case "native-extend": UIHostingController(rootView: NExtend())
        case "native-extpure": UIHostingController(rootView: NExtPure())
        case "native-extsplit": UIHostingController(rootView: NExtSplit())
        case "ours-sheet": oursB { OurSheet(kind: "plain") }
        case "ours-sheetnav": oursB { OurSheet(kind: "nav") }
        case "ours-detents": oursB { OurSheet(kind: "detents") }
        case "ours-sheetpage": oursB { OurSheet(kind: "page") }
        case "ours-sheetfitted": oursB { OurSheet(kind: "fitted") }
        case "ours-popleading": oursB { OurPopEdge(edge: .leading, x: 500, y: 300) }
        case "ours-poptrailing": oursB { OurPopEdge(edge: .trailing, x: 260, y: 300) }
        case "ours-popright": oursB { OurPopEdge(edge: nil, x: 700, y: 390, tall: true) }
        case "ours-popbg": oursB { OurPopEdge(edge: nil, x: 500, y: 400, fill: SwiftMultiplatform.Color(1, 0.8, 0)) }
        case "ours-shapes": oursB { OurShapes() }
        case "ours-many": oursB { OurMany() }
        case "ours-extsplit": oursB { OurExtSplit() }
        case "ours-extpure": oursB { OurExtPure() }
        case "native-ddialog": UIHostingController(rootView: NPresent(kind: "dialog"))
        case "ours-ddialog": oursB { OurPresent(kind: "dialog") }
        case "native-dalert": UIHostingController(rootView: NPresent(kind: "alert"))
        case "ours-dalert": oursB { OurPresent(kind: "alert") }
        case "native-dfield": UIHostingController(rootView: NPresent(kind: "field"))
        case "ours-dfield": oursB { OurPresent(kind: "field") }
        case "native-dcover": UIHostingController(rootView: NPresent(kind: "cover"))
        case "ours-dcover": oursB { OurPresent(kind: "cover") }
        case "native-dpush": UIHostingController(rootView: NPresent(kind: "push"))
        case "ours-dpush": oursB { OurPresent(kind: "push") }
        case "native-dtabs": UIHostingController(rootView: NPresent(kind: "tabs"))
        case "ours-dtabs": oursB { OurPresent(kind: "tabs") }
        // An iPhone's sheet: closed by a button three times (as the films above), and left to the finger.
        case "native-psheet": UIHostingController(rootView: NPhoneSheet(film: true))
        case "native-pdrag": UIHostingController(rootView: NPhoneSheet(film: false))
        case "ours-psheet": oursB { OurPhoneSheet(film: true) }
        case "ours-pdrag": oursB { OurPhoneSheet(film: false) }
        // A red bar at the top of the content shows where the content starts.
        case "native-nbstack": UIHostingController(rootView: NNoBar(kind: "stack"))
        case "native-nbsplit": UIHostingController(rootView: NNoBar(kind: "split"))
        case "native-nbempty": UIHostingController(rootView: NNoBar(kind: "empty"))
        case "native-nblist": UIHostingController(rootView: NNoBar(kind: "list"))
        case "ours-nbstack": oursB { OurNoBar(kind: "stack") }
        case "ours-nbsplit": oursB { OurNoBar(kind: "split") }
        case "ours-nbempty": oursB { OurNoBar(kind: "empty") }
        case "ours-nblist": oursB { OurNoBar(kind: "list") }
        case "native-fsplit": UIHostingController(rootView: NForm(kind: "split"))
        case "native-fmedium": UIHostingController(rootView: NForm(kind: "medium"))
        case "native-fheight": UIHostingController(rootView: NForm(kind: "height"))
        case "native-ffraction": UIHostingController(rootView: NForm(kind: "fraction"))
        case "ours-fsplit": oursB { OurForm(kind: "split") }
        case "ours-fmedium": oursB { OurForm(kind: "medium") }
        case "ours-fheight": oursB { OurForm(kind: "height") }
        case "ours-ffraction": oursB { OurForm(kind: "fraction") }
        // Films: three times open at 1.5 s and closed 1.5 s later, then every 3 s.
        case "native-msheet": UIHostingController(rootView: NMotion(kind: "sheet"))
        case "native-mpopover": UIHostingController(rootView: NMotion(kind: "popover"))
        case "native-minspector": UIHostingController(rootView: NMotion(kind: "inspector"))
        case "native-msplit": UIHostingController(rootView: NMotion(kind: "split"))
        case "ours-msheet": oursB { OurMotion(kind: "sheet") }
        case "ours-mpopover": oursB { OurMotion(kind: "popover") }
        case "ours-minspector": oursB { OurMotion(kind: "inspector") }
        case "ours-msplit": oursB { OurMotion(kind: "split") }
        default: nil
        }
    }

    private static func oursB(_ content: @escaping () -> Void) -> UIViewController { ComposeUIViewController { content() } }

    private static func OurSheet(kind: String) {
        let on = remember { mutableStateOf(true) }
        Box(Modifier.fillMaxSize().background(SwiftMultiplatform.Color(1, 1, 1))) {}
        Sheet(isPresented: on, detents: kind == "detents" ? [.medium, .large] : [.large],
              presentationSizing: kind == "page" ? .page : kind == "fitted" ? .fitted : .automatic) {
            switch kind {
            case "nav": NavigationStack {
                NavigationTitle("Sheet", displayMode: .inline)
                ToolbarItems(leading: { ToolbarButton(systemImage: "xmark") { on.value = false } })
                List { Section { for i in 0..<6 { ListRow(title: "Row \(i)") } } }
            }
            case "fitted": Box(Modifier.size(300, 200), contentAlignment: .center) { Text("Sheet") }
            default: Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Sheet") }
            }
        }
    }

    private static func OurPopEdge(edge: SwiftMultiplatformCupertino.Edge?, x: CGFloat, y: CGFloat, tall: Bool = false, fill: SwiftMultiplatform.Color? = nil) {
        let open = remember { mutableStateOf(true) }
        Box(Modifier.fillMaxSize().background(LocalColorScheme.current.background)) {
            Box(Modifier.padding(start: x, top: y)) {
                Popover(isPresented: open, arrowEdge: edge, presentationBackground: fill, anchor: {
                    Box(Modifier.size(40, 20).background(SwiftMultiplatform.Color(0.9, 0.16, 0.18)).clickable { open.value = true }) {}
                }) {
                    Box(tall ? Modifier.empty.height(600) : .empty, contentAlignment: .centerStart) { Column(Modifier.empty.padding(20), spacing: 12) { Text("In the popover"); Text("A second, longer line of text") } }
                }
            }
        }
    }

    private static func OurShapes() {
        Box(Modifier.fillMaxSize().background(LocalColorScheme.current.background).padding(start: 40, top: 72)) {
            Column(spacing: 20) {
                for size in [SwiftMultiplatformCupertino.ControlSize.small, .regular, .large] {
                    Row(spacing: 20, verticalAlignment: .center) {
                        SwiftMultiplatformCupertino.Button("Capsule", style: .bordered, controlSize: size, borderShape: .capsule) {}
                        SwiftMultiplatformCupertino.Button("Rounded", style: .bordered, controlSize: size, borderShape: .roundedRectangle) {}
                        SwiftMultiplatformCupertino.Button("Radius 4", style: .bordered, controlSize: size, borderShape: .roundedRectangle(radius: 4)) {}
                        SwiftMultiplatformCupertino.Button("Go", systemImage: "play", style: .bordered, controlSize: size, borderShape: .circle) {}
                    }
                }
                Row(spacing: 20, verticalAlignment: .center) {
                    SwiftMultiplatformCupertino.Button("Capsule", style: .glass, borderShape: .capsule) {}
                    SwiftMultiplatformCupertino.Button("Rounded", style: .glass, borderShape: .roundedRectangle) {}
                    SwiftMultiplatformCupertino.Button("Radius 4", style: .glass, borderShape: .roundedRectangle(radius: 4)) {}
                    SwiftMultiplatformCupertino.Button("Go", systemImage: "play", style: .glass, borderShape: .circle) {}
                }
            }
        }
    }

    static func film(_ set: @escaping @MainActor (Bool) -> Void) {
        for i in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5 + Double(i) * 3) { set(true) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3 + Double(i) * 3) { set(false) }
        }
    }

    struct NMotion: SwiftUI.View {
        let kind: String
        @SwiftUI.State private var on = false
        var gray: SwiftUI.Color { SwiftUI.Color(.sRGB, red: 0.5, green: 0.5, blue: 0.5) }
        var body: some SwiftUI.View {
            content.onAppear { IPadPages.film { v in
                if kind == "split" || kind == "inspector" || kind == "sheet" || kind == "popover" { on = v }
            } }
        }
        @SwiftUI.ViewBuilder var content: some SwiftUI.View {
            switch kind {
            case "sheet": gray.ignoresSafeArea().sheet(isPresented: $on) { SwiftUI.Text("Sheet") }
            case "popover": SwiftUI.ZStack { gray.ignoresSafeArea()
                SwiftUI.Color.red.frame(width: 40, height: 20).popover(isPresented: $on) { SwiftUI.Text("In the popover").frame(width: 260, height: 200) } }
            case "inspector": gray.ignoresSafeArea().inspector(isPresented: $on) { SwiftUI.Text("Info") }
            default: SwiftUI.NavigationSplitView(columnVisibility: .constant(on ? .detailOnly : .all)) { SwiftUI.List { SwiftUI.Text("Folder") } } detail: { gray.ignoresSafeArea() }
            }
        }
    }

    private static func OurMotion(kind: String) {
        let on = remember { mutableStateOf(false) }, shown = remember { mutableStateOf(SwiftMultiplatformCupertino.NavigationSplitViewVisibility.all) }
        DisposableEffect(kind) { MainActor.assumeIsolated { IPadPages.film { v in on.value = v; shown.value = v ? .detailOnly : .all } }; return {} }
        let gray = SwiftMultiplatform.Color(0.5, 0.5, 0.5)
        Box(Modifier.fillMaxSize().background(gray), contentAlignment: .center) {
            switch kind {
            case "sheet": Sheet(isPresented: on) { Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Sheet") } }
            case "popover": Popover(isPresented: on, anchor: { Box(Modifier.size(40, 20).background(SwiftMultiplatform.Color(0.9, 0.16, 0.18))) {} }) {
                Box(Modifier.size(260, 200), contentAlignment: .center) { Text("In the popover") } }
            case "inspector": Inspector(isPresented: on, content: { Box(Modifier.fillMaxSize().background(gray)) {} }) { Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Info") } }
            default: NavigationSplitView(columnVisibility: shown, sidebar: { List { ListRow(title: "Folder") } }, detail: { Box(Modifier.fillMaxSize().background(gray)) {} })
            }
        }
    }

    struct NSizeClass: SwiftUI.View {
        @SwiftUI.Environment(\.horizontalSizeClass) private var width
        var body: some SwiftUI.View { SwiftUI.Text(width == .compact ? "compact" : "regular") }
    }
    struct NForm: SwiftUI.View {
        let kind: String
        @SwiftUI.State private var on = false
        var body: some SwiftUI.View {
            SwiftUI.Color(.sRGB, red: 0.5, green: 0.5, blue: 0.5).ignoresSafeArea().onAppear { on = true }.sheet(isPresented: $on) { content }
        }
        @SwiftUI.ViewBuilder var content: some SwiftUI.View {
            switch kind {
            case "medium": NSizeClass().presentationDetents([.medium])
            case "height": NSizeClass().presentationDetents([.height(300)])
            case "fraction": NSizeClass().presentationDetents([.fraction(0.7)])
            default: SwiftUI.TabView {
                SwiftUI.Tab("One", systemImage: "house") {
                    SwiftUI.NavigationSplitView { SwiftUI.List { NSizeClass() }.navigationTitle("Side") } detail: { SwiftUI.Text("Detail") }
                }
                SwiftUI.Tab("Two", systemImage: "gear") { SwiftUI.Text("Two") }
            }
            }
        }
    }

    private static func OurForm(kind: String) {
        let on = remember { mutableStateOf(true) }
        let detents: [SheetDetent] = kind == "medium" ? [.medium] : kind == "height" ? [.height(300)] : kind == "fraction" ? [.fraction(0.7)] : [.large]
        Box(Modifier.fillMaxSize().background(SwiftMultiplatform.Color(0.5, 0.5, 0.5))) {
            Sheet(isPresented: on, detents: detents) {
                if kind == "split" {
                    TabView {
                        Tab("One", systemImage: "house") { NavigationSplitView(sidebar: { NavigationTitle("Side"); List { ListRow(title: LocalConfiguration.current.horizontalSizeClass == .compact ? "compact" : "regular") } }, detail: { Text("Detail") }) }
                        Tab("Two", systemImage: "gear") { Text("Two") }
                    }
                } else {
                    Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text(LocalConfiguration.current.horizontalSizeClass == .compact ? "compact" : "regular") }
                }
            }
        }
    }

    struct NNoBar: SwiftUI.View {
        let kind: String
        var marker: some SwiftUI.View { SwiftUI.VStack(spacing: 0) { SwiftUI.Color.red.frame(height: 20); SwiftUI.Spacer() } }
        var body: some SwiftUI.View {
            switch kind {
            case "stack": SwiftUI.NavigationStack { marker }
            case "empty": SwiftUI.NavigationStack { marker.navigationTitle("") }
            case "list": SwiftUI.NavigationStack { SwiftUI.List { SwiftUI.Text("Row") } }
            default: SwiftUI.NavigationSplitView { SwiftUI.List { SwiftUI.Text("Row") }.navigationTitle("Side") } detail: { marker }
            }
        }
    }

    private static func OurNoBar(kind: String) {
        let marker: () -> Void = { Box(Modifier.fillMaxSize()) { Box(Modifier.fillMaxWidth().height(20).background(SwiftMultiplatform.Color(1, 0.22, 0.24))) {} } }
        switch kind {
        case "stack": NavigationStack { marker() }
        case "empty": NavigationStack { NavigationTitle(""); marker() }
        case "list": NavigationStack { List { ListRow(title: "Row") } }
        default: NavigationSplitView(sidebar: { NavigationTitle("Side"); List { ListRow(title: "Row") } }, detail: marker)
        }
    }

    struct NPhoneSheet: SwiftUI.View {
        let film: Bool
        @SwiftUI.State private var on = false
        var body: some SwiftUI.View {
            SwiftUI.Color(.sRGB, red: 0.5, green: 0.5, blue: 0.5).ignoresSafeArea()
                .onAppear { if film { IPadPages.film { on = $0 } } else { on = true } }
                .onChange(of: on) { if !film && !on { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { on = true } } }
                .sheet(isPresented: $on) { SwiftUI.Text("Sheet").presentationDetents(film ? [.medium] : [.medium, .large]) }
        }
    }

    private static func OurPhoneSheet(film: Bool) {
        let on = remember { mutableStateOf(false) }
        DisposableEffect(true) { MainActor.assumeIsolated { if film { IPadPages.film { on.value = $0 } } else { on.value = true } }; return {} }
        Box(Modifier.fillMaxSize().background(SwiftMultiplatform.Color(0.5, 0.5, 0.5))) {
            Sheet(isPresented: on, detents: film ? [.medium] : [.medium, .large],
                  onDismiss: { if !film { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { on.value = true } } }) {
                Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Sheet") }
            }
        }
    }

    // Presented and dismissed by itself, three times (`film`), for the films; the tabs are left to the finger.
    struct NPresent: SwiftUI.View {
        let kind: String
        @SwiftUI.State private var on = false
        @SwiftUI.State private var path: [Int] = []
        @SwiftUI.State private var text = ""
        var gray: SwiftUI.Color { SwiftUI.Color(.sRGB, red: 0.5, green: 0.5, blue: 0.5) }
        var body: some SwiftUI.View {
            content.onAppear { if kind != "tabs" { IPadPages.film { v in if kind == "push" { path = v ? [1] : [] } else { on = v } } } }
        }
        @SwiftUI.ViewBuilder var content: some SwiftUI.View {
            switch kind {
            case "dialog": SwiftUI.ZStack { gray.ignoresSafeArea()
                SwiftUI.Color.red.frame(width: 80, height: 40).confirmationDialog("Title", isPresented: $on, titleVisibility: .visible) {
                    SwiftUI.Button("One") {}; SwiftUI.Button("Delete", role: .destructive) {} } }
            case "alert", "field": gray.ignoresSafeArea().alert("Title", isPresented: $on) {
                    if kind == "field" { SwiftUI.TextField("Name", text: $text) }
                    SwiftUI.Button("Cancel", role: .cancel) {}; SwiftUI.Button("OK") {} } message: { SwiftUI.Text("Message") }
            case "cover": gray.ignoresSafeArea().fullScreenCover(isPresented: $on) { SwiftUI.Color.white.ignoresSafeArea() }
            case "push": SwiftUI.NavigationStack(path: $path) { gray.ignoresSafeArea().navigationTitle("Root").navigationBarTitleDisplayMode(.inline)
                    .navigationDestination(for: Int.self) { _ in SwiftUI.Color.white.ignoresSafeArea().navigationTitle("Next") } }
            default: SwiftUI.TabView {
                SwiftUI.Tab("One", systemImage: "house") { gray.ignoresSafeArea() }
                SwiftUI.Tab("Two", systemImage: "gear") { gray.ignoresSafeArea() }
                SwiftUI.Tab("Three", systemImage: "star") { gray.ignoresSafeArea() } }
            }
        }
    }

    private static func OurPresent(kind: String) {
        let on = remember { mutableStateOf(false) }, path = remember { mutableStateOf([Int]()) }, name = remember { mutableStateOf("") }
        DisposableEffect(kind) { MainActor.assumeIsolated { if kind != "tabs" { IPadPages.film { v in if kind == "push" { path.value = v ? [1] : [] } else { on.value = v } } } }; return {} }
        let gray = SwiftMultiplatform.Color(0.5, 0.5, 0.5), white = SwiftMultiplatform.Color(1, 1, 1)
        let page: () -> Void = { Box(Modifier.fillMaxSize().background(gray)) {} }
        switch kind {
        case "dialog": Box(Modifier.fillMaxSize().background(gray), contentAlignment: .center) {
            ConfirmationDialog("Title", isPresented: on, actions: [AlertAction("One"), .destructive("Delete") {}]) {
                Box(Modifier.size(80, 40).background(SwiftMultiplatform.Color(1, 0.22, 0.24))) {}
            } }
        case "alert", "field": page(); Alert("Title", isPresented: on, message: "Message", actions: [.cancel(), AlertAction("OK")],
                                             textFields: kind == "field" ? [AlertTextField("Name", text: name)] : [])
        case "cover": page(); FullScreenCover(isPresented: on) { Box(Modifier.fillMaxSize().background(white)) {} }
        case "push": NavigationStack(path: path, root: { NavigationTitle("Root", displayMode: .inline); page() },
                                     destination: { (_: Int) in NavigationTitle("Next"); Box(Modifier.fillMaxSize().background(white)) {} })
        default: TabView {
            Tab("One", systemImage: "house") { page() }
            Tab("Two", systemImage: "gear") { page() }
            Tab("Three", systemImage: "star") { page() } }
        }
    }

    private static func OurBars(_ m: Modifier) {
        SwiftMultiplatform.Canvas(m) { c in
            c.drawRect(SwiftMultiplatform.Color(1, 1, 1))
            let half = c.size.height / 2
            for i in stride(from: 0, to: Int(c.size.width / 40) + 1, by: 2) {
                c.drawRect(i == 0 ? SwiftMultiplatform.Color(1, 0.22, 0.24) : SwiftMultiplatform.Color(0, 0, 0), topLeft: CGPoint(x: CGFloat(i) * 40, y: 0), size: CGSize(width: min(40, c.size.width - CGFloat(i) * 40), height: half))
            }
            c.drawRect(SwiftMultiplatform.Color(0, 0, 0), topLeft: CGPoint(x: 0, y: half), size: CGSize(width: 100, height: half))
            c.drawRect(SwiftMultiplatform.Color(0, 0.53, 1), topLeft: CGPoint(x: c.size.width - 100, y: half), size: CGSize(width: 100, height: half))
        }
    }

    /// The content in a safe area 250 and 150 from the window's sides, as SwiftUI's page with `safeAreaPadding`.
    private static func OurExtPure() {
        #if DEBUG
        let safe = remember { NodeAnchor() }
        Box(Modifier.fillMaxSize().background(SwiftMultiplatform.Color(0.2, 0.8, 0.3)).padding(horizontal: 250, vertical: 150)) {
            CompositionLocalProvider(LocalSafeContainer.provides(safe)) {
                Box(Modifier.fillMaxSize().then(NodeAnchor.Element(anchor: safe))) { OurBars(Modifier.fillMaxSize().backgroundExtensionEffect()) }
            }
        }
        #endif
    }

    private static func OurExtSplit() {
        let on = remember { mutableStateOf(true) }
        NavigationSplitView(sidebar: { NavigationTitle("Folders"); List { ListRow(title: "Folder") } }, detail: {
            Inspector(isPresented: on, content: {
                Box(Modifier.fillMaxSize(), contentAlignment: .topCenter) {
                    OurBars(Modifier.fillMaxWidth().height(400).backgroundExtensionEffect())
                }
            }) { Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Info") } }
        })
    }

    private static func OurMany() {
        let tab = remember { mutableStateOf(0) }
        TabView(selection: tab, style: .sidebarAdaptable) {
            for i in 0..<9 { Tab(NMany.names[i], systemImage: NMany.icons[i]) { Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Page \(i)") } } }
        }
    }

    struct NShapes: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.VStack(alignment: .leading, spacing: 20) {
                ForEach([SwiftUI.ControlSize.small, .regular, .large], id: \.self) { size in
                    SwiftUI.HStack(spacing: 20) {
                        SwiftUI.Button("Capsule") {}.buttonBorderShape(.capsule)
                        SwiftUI.Button("Rounded") {}.buttonBorderShape(.roundedRectangle)
                        SwiftUI.Button("Radius 4") {}.buttonBorderShape(.roundedRectangle(radius: 4))
                        SwiftUI.Button("Go", systemImage: "play") {}.labelStyle(.iconOnly).buttonBorderShape(.circle)
                    }.buttonStyle(.bordered).controlSize(size)
                }
                SwiftUI.HStack(spacing: 20) {
                    SwiftUI.Button("Capsule") {}.buttonBorderShape(.capsule)
                    SwiftUI.Button("Rounded") {}.buttonBorderShape(.roundedRectangle)
                    SwiftUI.Button("Radius 4") {}.buttonBorderShape(.roundedRectangle(radius: 4))
                    SwiftUI.Button("Go", systemImage: "play") {}.labelStyle(.iconOnly).buttonBorderShape(.circle)
                }.buttonStyle(.glass)
                SwiftUI.Spacer()
            }.padding(40).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    /// Sharp stripes at known places: red, then black and white 40 wide, and below them one black-to-white step.
    struct NBars: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.Canvas { c, size in
                c.fill(SwiftUI.Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                for i in 0..<Int(size.width / 40) + 1 where i % 2 == 0 {
                    c.fill(SwiftUI.Path(CGRect(x: CGFloat(i) * 40, y: 0, width: 40, height: size.height / 2)), with: .color(i == 0 ? .red : .black))
                }
                c.fill(SwiftUI.Path(CGRect(x: 0, y: size.height / 2, width: 100, height: size.height / 2)), with: .color(.black))
                c.fill(SwiftUI.Path(CGRect(x: size.width - 100, y: size.height / 2, width: 100, height: size.height / 2)), with: .color(.blue))
            }
        }
    }

    struct NExtPure: SwiftUI.View {
        var body: some SwiftUI.View {
            NBars().backgroundExtensionEffect().safeAreaPadding(SwiftUI.EdgeInsets(top: 150, leading: 250, bottom: 150, trailing: 250))
                .ignoresSafeArea().background(SwiftUI.Color.green.ignoresSafeArea())
        }
    }

    struct NExtSplit: SwiftUI.View {
        @SwiftUI.State private var on = true
        var body: some SwiftUI.View {
            SwiftUI.NavigationSplitView {
                SwiftUI.List { SwiftUI.Text("Folder") }.navigationTitle("Folders")
            } detail: {
                NBars().frame(height: 400).backgroundExtensionEffect().frame(maxHeight: .infinity, alignment: .top)
                    .inspector(isPresented: $on) { SwiftUI.Text("Info") }
            }
        }
    }

    struct NExtend: SwiftUI.View {
        static let stripes = SwiftUI.LinearGradient(stops: (0..<12).flatMap { i -> [SwiftUI.Gradient.Stop] in
            let c: [SwiftUI.Color] = [.red, .green, .blue, .yellow]
            return [.init(color: c[i % 4], location: Double(i) / 12), .init(color: c[i % 4], location: Double(i + 1) / 12)]
        }, startPoint: .leading, endPoint: .trailing)
        var body: some SwiftUI.View {
            SwiftUI.NavigationSplitView {
                SwiftUI.List { SwiftUI.Text("Folder") }.navigationTitle("Folders")
            } detail: {
                SwiftUI.VStack(spacing: 0) {
                    SwiftUI.Rectangle().fill(Self.stripes).frame(height: 300).backgroundExtensionEffect()
                    SwiftUI.Spacer()
                }.ignoresSafeArea(edges: .top)
            }
        }
    }

    struct NSheet: SwiftUI.View {
        let kind: String
        @SwiftUI.State private var on = true
        var body: some SwiftUI.View {
            SwiftUI.Color.white.ignoresSafeArea().sheet(isPresented: $on) { content }
        }
        @SwiftUI.ViewBuilder var content: some SwiftUI.View {
            switch kind {
            case "nav": SwiftUI.NavigationStack {
                SwiftUI.List(0..<6, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle("Sheet").navigationBarTitleDisplayMode(.inline)
                    .toolbar { SwiftUI.ToolbarItem(placement: .cancellationAction) { SwiftUI.Button("Close", systemImage: "xmark") { on = false } } }
            }
            case "detents": SwiftUI.Text("Sheet").presentationDetents([.medium, .large])
            case "form": SwiftUI.Text("Sheet").presentationSizing(.form)
            case "page": SwiftUI.Text("Sheet").presentationSizing(.page)
            case "fitted": SwiftUI.Text("Sheet").frame(width: 300, height: 200).presentationSizing(.fitted)
            default: SwiftUI.Text("Sheet")
            }
        }
    }

    struct NPopEdge: SwiftUI.View {
        let edge: SwiftUI.Edge?, x: CGFloat, y: CGFloat
        var tall = false
        var fill: SwiftUI.Color?
        @SwiftUI.State private var a = true
        var body: some SwiftUI.View {
            SwiftUI.ZStack(alignment: .topLeading) {
                SwiftUI.Color(.systemBackground)
                button.offset(x: x, y: y)
            }.ignoresSafeArea()
        }
        @SwiftUI.ViewBuilder var button: some SwiftUI.View {
            let b = SwiftUI.Color.red.frame(width: 40, height: 20).onTapGesture { a = true }
            let card = SwiftUI.VStack(alignment: .leading, spacing: 12) { SwiftUI.Text("In the popover"); SwiftUI.Text("A second, longer line of text") }
                .padding(20).frame(height: tall ? 600 : nil)
            if let fill { b.popover(isPresented: $a) { card.presentationBackground(fill) } }
            else if let edge { b.popover(isPresented: $a, arrowEdge: edge) { card } }
            else { b.popover(isPresented: $a) { card } }
        }
    }

    struct NMany: SwiftUI.View {
        static let names = ["Home", "Watch Now", "Library", "Downloads", "Favorites", "Playlists", "Podcasts", "Audiobooks", "Settings"]
        static let icons = ["house", "play", "books.vertical", "arrow.down.circle", "star", "music.note.list", "mic", "headphones", "gear"]
        @SwiftUI.State private var tab = 0
        var body: some SwiftUI.View {
            SwiftUI.TabView(selection: $tab) {
                SwiftUI.ForEach(0..<9, id: \.self) { i in
                    SwiftUI.Tab(Self.names[i], systemImage: Self.icons[i], value: i) { SwiftUI.Text("Page \(i)") }
                }
            }.tabViewStyle(.sidebarAdaptable)
        }
    }
}
#endif
