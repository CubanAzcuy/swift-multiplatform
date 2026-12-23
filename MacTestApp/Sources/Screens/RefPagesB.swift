import MetalCompose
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
        case "ours-sheet": oursB { OurSheet(kind: "plain") }
        case "ours-sheetnav": oursB { OurSheet(kind: "nav") }
        case "ours-detents": oursB { OurSheet(kind: "detents") }
        case "ours-sheetpage": oursB { OurSheet(kind: "page") }
        case "ours-sheetfitted": oursB { OurSheet(kind: "fitted") }
        case "ours-popleading": oursB { OurPopEdge(edge: .leading, x: 500, y: 300) }
        case "ours-poptrailing": oursB { OurPopEdge(edge: .trailing, x: 260, y: 300) }
        case "ours-popright": oursB { OurPopEdge(edge: nil, x: 700, y: 390, tall: true) }
        case "ours-popbg": oursB { OurPopEdge(edge: nil, x: 500, y: 400, fill: MetalCompose.Color(1, 0.8, 0)) }
        case "ours-shapes": oursB { OurShapes() }
        case "ours-many": oursB { OurMany() }
        default: nil
        }
    }

    private static func oursB(_ content: @escaping () -> Void) -> UIViewController { ComposeUIViewController { content() } }

    private static func OurSheet(kind: String) {
        let on = remember { mutableStateOf(true) }
        Box(Modifier.fillMaxSize().background(MetalCompose.Color(1, 1, 1))) {}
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

    private static func OurPopEdge(edge: MetalCompose.Edge?, x: CGFloat, y: CGFloat, tall: Bool = false, fill: MetalCompose.Color? = nil) {
        let open = remember { mutableStateOf(true) }
        Box(Modifier.fillMaxSize().background(LocalColorScheme.current.background)) {
            Box(Modifier.padding(start: x, top: y)) {
                Popover(isPresented: open, arrowEdge: edge, presentationBackground: fill, anchor: {
                    Box(Modifier.size(40, 20).background(MetalCompose.Color(0.9, 0.16, 0.18)).clickable { open.value = true }) {}
                }) {
                    Box(tall ? Modifier.empty.height(600) : .empty, contentAlignment: .centerStart) { Column(Modifier.empty.padding(20), spacing: 12) { Text("In the popover"); Text("A second, longer line of text") } }
                }
            }
        }
    }

    private static func OurShapes() {
        Box(Modifier.fillMaxSize().background(LocalColorScheme.current.background).padding(start: 40, top: 72)) {
            Column(spacing: 20) {
                for size in [MetalCompose.ControlSize.small, .regular, .large] {
                    Row(spacing: 20, verticalAlignment: .center) {
                        MetalCompose.Button("Capsule", style: .bordered, controlSize: size, borderShape: .capsule) {}
                        MetalCompose.Button("Rounded", style: .bordered, controlSize: size, borderShape: .roundedRectangle) {}
                        MetalCompose.Button("Radius 4", style: .bordered, controlSize: size, borderShape: .roundedRectangle(radius: 4)) {}
                        MetalCompose.Button("Go", systemImage: "play", style: .bordered, controlSize: size, borderShape: .circle) {}
                    }
                }
                Row(spacing: 20, verticalAlignment: .center) {
                    MetalCompose.Button("Capsule", style: .glass, borderShape: .capsule) {}
                    MetalCompose.Button("Rounded", style: .glass, borderShape: .roundedRectangle) {}
                    MetalCompose.Button("Radius 4", style: .glass, borderShape: .roundedRectangle(radius: 4)) {}
                    MetalCompose.Button("Go", systemImage: "play", style: .glass, borderShape: .circle) {}
                }
            }
        }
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
