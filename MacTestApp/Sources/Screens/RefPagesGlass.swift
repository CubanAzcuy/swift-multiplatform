import MetalCompose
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
                Box(Modifier.weight(1).fillMaxHeight().background(MetalCompose.Color(g.0, g.1, g.2)), contentAlignment: .topCenter) {
                    Column(Modifier.empty.padding(top: 100), spacing: 30, horizontalAlignment: .center) {
                        Box(Modifier.empty.size(140, 60).glassEffect(.regular)) { }
                        Box(Modifier.empty.size(140, 60).glassEffect(.clear)) { }
                        Box(Modifier.empty.size(140, 60).glassEffect(.regular.tint(LocalColorScheme.current.blue))) { }
                        Box(Modifier.empty.size(140, 60).glassEffect(.regular.interactive())) { }
                        MetalCompose.Button(action: { }, style: .glass) { Spacer(Modifier.empty.size(100, 40)) }
                        MetalCompose.Button(action: { }, style: .glassProminent) { Spacer(Modifier.empty.size(100, 40)) }
                        Box(Modifier.empty.size(160, 160).glassEffect(.regular, in: .rect(cornerRadius: 30))) { }
                    }
                }
            }
        }
    }
    static func OurSizes() {
        Box(Modifier.fillMaxSize().background(MetalCompose.Color(0, 0, 0))) {
            Column(Modifier.empty.padding(start: 5, top: 40), spacing: 10) {
                for h in [30, 44, 64, 65, 90, 150] {
                    Row(spacing: 10) { for w in [30, 60, 90, 120, 200, 240] { Box(Modifier.empty.size(CGFloat(w), CGFloat(h)).glassEffect(.regular, in: .rect(cornerRadius: 12)), contentAlignment: .center) { MetalCompose.Text("A") } } }
                }
                Row { for i in 0..<13 { let l = Float(i) * 0.04 + 0.12; Box(Modifier.empty.size(62, 100).background(MetalCompose.Color(l, l, l)), contentAlignment: .center) { Box(Modifier.empty.size(44, 44).glassEffect(), contentAlignment: .center) { MetalCompose.Text("A") } } } }
                Box(Modifier.empty.padding(20)) { GlassEffectContainer(spacing: 20) { Row(spacing: 10) {
                    for i in 0..<4 { Box(Modifier.empty.size(60).glassEffect(i == 2 ? .regular.tint(LocalColorScheme.current.pink) : .regular), contentAlignment: .center) { Icon(systemName: "star.fill", contentDescription: nil) } }
                } } }
                for row in 0..<2 { Row(Modifier.empty.background(row == 0 ? MetalCompose.Color(1, 1, 1) : MetalCompose.Color(0.4, 0.4, 0.4)).padding(10), spacing: 10) { for i in 0..<11 { let c = tints[i]; Box(Modifier.empty.size(60, 50).glassEffect(.regular.tint(MetalCompose.Color(c.0, c.1, c.2))), contentAlignment: .center) { MetalCompose.Text("A") } } } }
            }
        }
    }
}
#endif
