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
}
#endif
