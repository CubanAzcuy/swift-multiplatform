import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftUI

#if os(iOS) && !targetEnvironment(macCatalyst)
/// The same glass on four grounds, for the accessibility settings that change it.
@available(iOS 26, *)
@MainActor enum GlassPages {
    static let grounds: [(Float, Float, Float)] = [(1, 1, 1), (0.5, 0.5, 0.5), (0, 0, 0), (1, 0.55, 0.1)]
    struct Native: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.HStack(spacing: 0) {
                ForEach(0..<4) { i in
                    SwiftUI.ZStack(alignment: .top) {
                        SwiftUI.Color(red: Double(grounds[i].0), green: Double(grounds[i].1), blue: Double(grounds[i].2))
                        SwiftUI.VStack(spacing: 30) {
                            SwiftUI.Color.clear.frame(width: 140, height: 60).glassEffect(.regular)
                            SwiftUI.Color.clear.frame(width: 140, height: 60).glassEffect(.clear)
                            SwiftUI.Color.clear.frame(width: 140, height: 60).glassEffect(.regular.tint(.blue))
                            SwiftUI.Color.clear.frame(width: 140, height: 60).glassEffect(.regular.interactive())
                            SwiftUI.Button { } label: { SwiftUI.Color.clear.frame(width: 100, height: 40) }.buttonStyle(.glass)
                            SwiftUI.Button { } label: { SwiftUI.Color.clear.frame(width: 100, height: 40) }.buttonStyle(.glassProminent)
                            SwiftUI.Color.clear.frame(width: 160, height: 160).glassEffect(.regular, in: .rect(cornerRadius: 30))
                        }.padding(.top, 100)
                    }
                }
            }.ignoresSafeArea()
        }
    }
    static let tints: [(Float, Float, Float)] = [(1, 0.18, 0.33), (1, 0.8, 0), (0, 0.53, 1), (0.2, 0.78, 0.35), (0, 0.78, 0.75), (1, 1, 1), (0.8, 0.8, 0.8), (0.6, 0.6, 0.6), (0.4, 0.4, 0.4), (0, 0, 0), (1, 0.55, 0.16)]
    /// Which sizes turn dark over black (light mode), and over which grays.
    struct Sizes: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.ZStack(alignment: .topLeading) {
                SwiftUI.Color.black
                SwiftUI.VStack(alignment: .leading, spacing: 10) {
                    ForEach([30, 44, 64, 65, 90, 150], id: \.self) { h in
                        SwiftUI.HStack(spacing: 10) { ForEach([30, 60, 90, 120, 200, 240], id: \.self) { w in SwiftUI.Text("A").foregroundStyle(.primary).frame(width: CGFloat(w), height: CGFloat(h)).glassEffect(.regular, in: .rect(cornerRadius: 12)) } }
                    }
                    SwiftUI.HStack(spacing: 0) { ForEach(0..<13) { i in SwiftUI.ZStack { SwiftUI.Color(white: Double(i) * 0.04 + 0.12); SwiftUI.Text("A").frame(width: 44, height: 44).glassEffect() }.frame(width: 62, height: 100) } }
                    SwiftUI.GlassEffectContainer(spacing: 20) { SwiftUI.HStack(spacing: 10) {
                        ForEach(0..<4) { i in SwiftUI.Image(systemName: "star.fill").font(.system(size: 20)).frame(width: 60, height: 60).glassEffect(i == 2 ? .regular.tint(.pink) : .regular) }
                    } }.padding(20)
                    ForEach(0..<2) { row in SwiftUI.HStack(spacing: 10) { ForEach(0..<11) { i in let c = tints[i]; SwiftUI.Text("A").frame(width: 60, height: 50).glassEffect(.regular.tint(SwiftUI.Color(red: Double(c.0), green: Double(c.1), blue: Double(c.2)))) } }.padding(10).background(SwiftUI.Color(white: row == 0 ? 1 : 0.4)) }
                }.padding(.top, 40).padding(.leading, 5)
            }.ignoresSafeArea()
        }
    }
    static func Ours() {
        Row(Modifier.fillMaxSize()) {
            for g in grounds {
                Box(Modifier.weight(1).fillMaxHeight().background(SwiftMultiplatform.Color(g.0, g.1, g.2)), contentAlignment: .topCenter) {
                    Column(Modifier.empty.padding(top: 100), spacing: 30, horizontalAlignment: .center) {
                        Box(Modifier.empty.size(140, 60).glassEffect(.regular)) { }
                        Box(Modifier.empty.size(140, 60).glassEffect(.clear)) { }
                        Box(Modifier.empty.size(140, 60).glassEffect(.regular.tint(LocalColorScheme.current.blue))) { }
                        Box(Modifier.empty.size(140, 60).glassEffect(.regular.interactive())) { }
                        SwiftMultiplatformCupertino.Button(action: { }, style: .glass) { Spacer(Modifier.empty.size(100, 40)) }
                        SwiftMultiplatformCupertino.Button(action: { }, style: .glassProminent) { Spacer(Modifier.empty.size(100, 40)) }
                        Box(Modifier.empty.size(160, 160).glassEffect(.regular, in: .rect(cornerRadius: 30))) { }
                    }
                }
            }
        }
    }
    static func OurSizes() {
        Box(Modifier.fillMaxSize().background(SwiftMultiplatform.Color(0, 0, 0))) {
            Column(Modifier.empty.padding(start: 5, top: 40), spacing: 10) {
                for h in [30, 44, 64, 65, 90, 150] {
                    Row(spacing: 10) { for w in [30, 60, 90, 120, 200, 240] { Box(Modifier.empty.size(CGFloat(w), CGFloat(h)).glassEffect(.regular, in: .rect(cornerRadius: 12)), contentAlignment: .center) { SwiftMultiplatformCupertino.Text("A") } } }
                }
                Row { for i in 0..<13 { let l = Float(i) * 0.04 + 0.12; Box(Modifier.empty.size(62, 100).background(SwiftMultiplatform.Color(l, l, l)), contentAlignment: .center) { Box(Modifier.empty.size(44, 44).glassEffect(), contentAlignment: .center) { SwiftMultiplatformCupertino.Text("A") } } } }
                Box(Modifier.empty.padding(20)) { GlassEffectContainer(spacing: 20) { Row(spacing: 10) {
                    for i in 0..<4 { Box(Modifier.empty.size(60).glassEffect(i == 2 ? .regular.tint(LocalColorScheme.current.pink) : .regular), contentAlignment: .center) { Icon(systemName: "star.fill", contentDescription: nil) } }
                } } }
                for row in 0..<2 { Row(Modifier.empty.background(row == 0 ? SwiftMultiplatform.Color(1, 1, 1) : SwiftMultiplatform.Color(0.4, 0.4, 0.4)).padding(10), spacing: 10) { for i in 0..<11 { let c = tints[i]; Box(Modifier.empty.size(60, 50).glassEffect(.regular.tint(SwiftMultiplatform.Color(c.0, c.1, c.2))), contentAlignment: .center) { SwiftMultiplatformCupertino.Text("A") } } } }
            }
        }
    }
    /// Text and lines behind round ends, and shapes that meet in a container.
    static let words = "The quick brown fox jumps over the lazy dog 0123456789"
    struct Joins: SwiftUI.View {
        var body: some SwiftUI.View {
            SwiftUI.ZStack(alignment: .topLeading) {
                SwiftUI.Color.white
                SwiftUI.VStack(alignment: .leading, spacing: 0) { ForEach(0..<34) { _ in SwiftUI.Text(words).font(.system(size: 17)).foregroundStyle(.black).lineLimit(1).fixedSize().frame(height: 24) } }.frame(width: 402, alignment: .leading)
                SwiftUI.VStack(alignment: .leading, spacing: 20) {
                    SwiftUI.Color.clear.frame(width: 260, height: 64).glassEffect(.regular)
                    SwiftUI.Color.clear.frame(width: 260, height: 64).glassEffect(.clear)
                    SwiftUI.Color.clear.frame(width: 64, height: 64).glassEffect(.clear)
                    ForEach([16, 4, 0, -10], id: \.self) { d in
                        SwiftUI.GlassEffectContainer(spacing: 40) { SwiftUI.HStack(spacing: CGFloat(d)) { ForEach(0..<3) { _ in SwiftUI.Color.clear.frame(width: 64, height: 64).glassEffect(.clear) } } }
                    }
                }.padding(.leading, 40).padding(.top, 90)
            }.ignoresSafeArea()
        }
    }
    static func OurJoins() {
        Box(Modifier.fillMaxSize().background(SwiftMultiplatform.Color(1, 1, 1))) {
            Column { for i in 0..<34 { key(i) { Box(Modifier.empty.height(24), contentAlignment: .centerStart) { SwiftMultiplatformCupertino.Text(words, size: 17, color: SwiftMultiplatform.Color(0, 0, 0), softWrap: false, maxLines: 1) } } } }
            Column(Modifier.empty.padding(start: 40, top: 90), spacing: 20) {
                Box(Modifier.empty.size(260, 64).glassEffect(.regular)) { }
                Box(Modifier.empty.size(260, 64).glassEffect(.clear)) { }
                Box(Modifier.empty.size(64, 64).glassEffect(.clear)) { }
                for d in [16, 4, 0, -10] { key(d) {
                    GlassEffectContainer(spacing: 40) { Row(spacing: CGFloat(d)) { for _ in 0..<3 { Box(Modifier.empty.size(64, 64).glassEffect(.clear)) { } } } }
                } }
            }
        }
    }
    /// Text behind a half open sheet, and the scopes of a search in use.
    struct TextLines: SwiftUI.View { var body: some SwiftUI.View { SwiftUI.VStack(alignment: .leading, spacing: 0) { ForEach(0..<34) { _ in SwiftUI.Text(words).font(.system(size: 17)).foregroundStyle(.black).lineLimit(1).fixedSize().frame(height: 24) } }.frame(width: 402, alignment: .leading) } }
    struct SheetText: SwiftUI.View {
        @SwiftUI.State var on = true
        var body: some SwiftUI.View { SwiftUI.ZStack(alignment: .topLeading) { SwiftUI.Color.white; TextLines() }.ignoresSafeArea().sheet(isPresented: $on) { SwiftUI.Color.clear.presentationDetents([.medium]) } }
    }
    static func OurSheetText() {
        let on = remember { mutableStateOf(true) }
        Box(Modifier.fillMaxSize().background(SwiftMultiplatform.Color(1, 1, 1))) {
            Column { for i in 0..<34 { key(i) { Box(Modifier.empty.height(24), contentAlignment: .centerStart) { SwiftMultiplatformCupertino.Text(words, size: 17, color: SwiftMultiplatform.Color(0, 0, 0), softWrap: false, maxLines: 1) } } } }
            Sheet(isPresented: on, detents: [.medium]) { Box(Modifier.fillMaxSize()) { } }
        }
    }
    struct Scopes: SwiftUI.View {
        @SwiftUI.State var text = "a"
        @SwiftUI.State var on = ProcessInfo.processInfo.environment["MC_LATE"] == nil
        @SwiftUI.State var scope = 0
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List(0..<30, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle("Mail")
                    .searchable(text: $text, isPresented: $on).searchScopes($scope) { SwiftUI.Text("All").tag(0); SwiftUI.Text("Inbox").tag(1); SwiftUI.Text("Sent").tag(2) }
            }.task { try? await Task.sleep(nanoseconds: 1_500_000_000); on = true }
        }
    }
    static func OurScopes() {
        let text = remember { mutableStateOf("a") }, scope = remember { mutableStateOf(0) }, view = LocalView.current as? ComposeView
        LaunchedEffect(true) { _ in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            if let view { view.performClick(at: CGPoint(x: 180, y: view.bounds.height - 50)) }
        }
        SwiftMultiplatformCupertino.NavigationStack {
            SwiftMultiplatformCupertino.NavigationTitle("Mail")
            Searchable(text: text, scopes: (["All", "Inbox", "Sent"], scope))
            SwiftMultiplatformCupertino.List { for i in 0..<30 { key(i) { SwiftMultiplatformCupertino.Text("Row \(i)") } } }
        }
    }
}
#endif
