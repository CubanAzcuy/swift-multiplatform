import SwiftUI
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// `glassEffect` and `GlassEffectContainer` next to SwiftUI's, over the same backdrop. The gap slider moves the shapes
/// together until they flow into one; the plus button lets a shape split off.
@Composable
func GlassScreen() {
    @Remembered var gap = 12.0
    @Remembered var open = false
    @Remembered var blur = 4.0
    let colors = LocalColorScheme.current
    SwiftMultiplatform.Column(SwiftMultiplatform.Modifier.fillMaxSize().background(colors.groupedBackground).verticalScroll(rememberScrollState())
            .windowInsetsPadding(WindowInsets.safeDrawing.only(.horizontal)).padding(horizontal: 12, vertical: 12), spacing: 10) {
        // Off at first: SwiftUI's glass drops frames of its own on fast throws (24 in 2072 on an A14 iPad, ours none).
        SwiftMultiplatformCupertino.Toggle("Show Apple's glass next to ours", isOn: Binding(get: { showsNative.value }, set: { showsNative.value = $0 }))
        if showsNative.value { SwiftMultiplatformCupertino.Text("Left: SwiftMultiplatform. Right: SwiftUI.", size: 13, color: colors.secondaryLabel) }
        if ProcessInfo.processInfo.environment["MC_SHADES"] != nil { ShadeButtons() }      // first, for the UI test
        GlassPair("glassEffect()") {
            SwiftMultiplatformCupertino.Text("Hello, World!", modifier: Modifier.glassEffect().padding(16), size: 20, color: colors.label)
        } native: { SwiftUI.Text("Hello, World!").font(.system(size: 20)).padding(16).nativeGlass() }
        GlassPair("in: .rect(cornerRadius: 16)") {
            SwiftMultiplatformCupertino.Text("Hello, World!", modifier: Modifier.glassEffect(in: .rect(cornerRadius: 16)).padding(16), size: 20, color: colors.label)
        } native: { SwiftUI.Text("Hello, World!").font(.system(size: 20)).padding(16).nativeGlass(corner: 16) }
        GlassPair(".regular.tint(.orange).interactive()") {
            SwiftMultiplatformCupertino.Text("Hello, World!", modifier: Modifier.glassEffect(.regular.tint(colors.orange).interactive()).padding(16), size: 20, color: colors.label)
        } native: { SwiftUI.Text("Hello, World!").font(.system(size: 20)).padding(16).nativeGlass(tint: .orange, interactive: true) }
        GlassPair(".clear") {
            SwiftMultiplatformCupertino.Text("Hello, World!", modifier: Modifier.glassEffect(.clear).padding(16), size: 20, color: colors.label)
        } native: { SwiftUI.Text("Hello, World!").font(.system(size: 20)).padding(16).nativeGlass(clear: true) }
        GlassPair(".regular.blur(\(Int(blur.rounded()))), ours only") {
            SwiftMultiplatformCupertino.Text("Hello, World!", modifier: Modifier.glassEffect(.regular.blur(blur)).padding(16), size: 20, color: colors.label)
        } native: { SwiftUI.Text("Hello, World!").font(.system(size: 20)).padding(16).nativeGlass() }
        SwiftMultiplatformCupertino.Slider(value: $blur, in: 0...25)
        if #available(iOS 26, *) {
            GlassPair("in: .rect(corner: .containerConcentric)") {
                SwiftMultiplatform.Box(Modifier.size(150, 84).containerShape(.rect(cornerRadius: 32)).background(colors.background, in: .rect(cornerRadius: 32))
                    .padding(8)) {
                    SwiftMultiplatform.Box(Modifier.fillMaxSize().glassEffect(.regular.tint(colors.orange), in: .rect(corner: .containerConcentric)))
                }
            } native: {
                SwiftUI.Color.clear.glassEffect(.regular.tint(.orange), in: ConcentricRectangle(corners: .concentric, isUniform: false))
                    .padding(8).frame(width: 150, height: 84)
                    .background(SwiftUI.Color(.systemBackground), in: SwiftUI.RoundedRectangle(cornerRadius: 32, style: .continuous))
                    .containerShape(SwiftUI.RoundedRectangle(cornerRadius: 32, style: .continuous))
            }
        }
        SwiftMultiplatformCupertino.Slider(value: $gap, in: 0...40)
        GlassPair("GlassEffectContainer(spacing: 24)") {
            GlassEffectContainer(spacing: 24) {
                SwiftMultiplatform.Row(spacing: gap) {
                    SwiftMultiplatform.Box(.size(64).glassEffect(.regular.tint(colors.pink).interactive()), contentAlignment: .center) { Icon(systemName: "scribble.variable", contentDescription: nil, pointSize: 26, tint: colors.label) }
                    SwiftMultiplatform.Box(.size(64).glassEffect(.regular.interactive()), contentAlignment: .center) { Icon(systemName: "eraser.fill", contentDescription: nil, pointSize: 26, tint: colors.label) }
                }
            }
        } native: { NativeGlassPairView(gap: gap) }
        // Apple's sample (spacing 40) at fixed distances: far apart, bulging, just joined, touching.
        for d in [36.0, 24, 16, 8, 0] {
            key(d) {
                GlassPair("spacing: 40, \(Int(d)) pt apart") {
                    GlassEffectContainer(spacing: 40) {
                        SwiftMultiplatform.Row(spacing: d) {
                            SwiftMultiplatform.Box(.size(64).glassEffect(.regular.tint(colors.pink)), contentAlignment: .center) { Icon(systemName: "scribble.variable", contentDescription: nil, pointSize: 26, tint: colors.label) }
                            SwiftMultiplatform.Box(.size(64).glassEffect(), contentAlignment: .center) { Icon(systemName: "eraser.fill", contentDescription: nil, pointSize: 26, tint: colors.label) }
                        }
                    }
                } native: { NativeGlassPairView(gap: d, spacing: 40, interactive: false) }
            }
        }
        GlassPair("glassEffectUnion") {
            GlassEffectContainer(spacing: 8) {
                SwiftMultiplatform.Row(spacing: 14) {
                    for (i, name) in ["cloud.bolt.rain.fill", "sun.rain.fill", "moon.stars.fill", "moon.fill"].enumerated() {
                        SwiftMultiplatform.Box(.size(30, 56).glassEffect().glassEffectUnion(id: i / 2, namespace: "weather"), contentAlignment: .center) {
                            Icon(systemName: name, contentDescription: nil, pointSize: 17, tint: colors.label)
                        }
                    }
                }
            }
        } native: { NativeGlassUnionView() }
        GlassPair("glassEffectID: tap plus") {
            GlassEffectContainer(spacing: 24) {
                SwiftMultiplatform.Row(spacing: 12, verticalAlignment: .center) {
                    SwiftMultiplatform.Box(.size(52).glassEffect(.regular.interactive()).glassEffectID("plus", in: "menu").clickable { open.toggle() }.testTag("ours:plus"), contentAlignment: .center) {
                        BlurReplace(open) { Icon(systemName: $0 ? "xmark" : "plus", contentDescription: "ours plus", pointSize: 20, tint: colors.label) }
                    }
                    if open {
                        for name in ["pencil", "trash"] {
                            key(name) {
                                SwiftMultiplatform.Box(.size(44).glassEffect().glassEffectID(name, in: "menu"), contentAlignment: .center) { Icon(systemName: name, contentDescription: nil, pointSize: 17, tint: colors.label) }
                            }
                        }
                    }
                }
            }
        } native: { NativeGlassMenuView() }
        ShadeButtons()
        SwiftMultiplatform.Box(.height(60)) {}
    }
}

/// Glass buttons over one shade after another (ours above, UIKit's below): where they turn light or dark.
@Composable
func ShadeButtons() {
    let greys = stride(from: Float(0), through: 1, by: 0.1).map { SwiftMultiplatform.Color($0, $0, $0) }
    let hues: [SwiftMultiplatform.Color] = [.init(1, 0, 0), .init(0.6, 0, 0), .init(1, 0.6, 0), .init(1, 1, 0), .init(0, 0.8, 0), .init(0, 0.5, 0),
                                      .init(0, 0.8, 1), .init(0, 0, 1), .init(0.4, 0.4, 1), .init(1, 0.4, 0.8), .init(0.6, 0.6, 0)]
    SwiftMultiplatformCupertino.Text("Buttons over shades: ours above, UIKit below", size: 12, color: LocalColorScheme.current.secondaryLabel)
    let rows = [greys[0..<6], greys[6...], hues[0..<6], hues[6...]].map(Array.init)
    for (r, row) in rows.enumerated() {
        key(r) {
            SwiftMultiplatform.Row(.fillMaxWidth()) {
                for (i, c) in row.enumerated() {
                    key(i) {
                        SwiftMultiplatform.Column(.width(58).background(c).padding(horizontal: 6, vertical: 12), spacing: 20) {
                            if glassHalf != "native" { SwiftMultiplatformCupertino.Button("A", style: .glass) {} }
                            if showsNative.value { UIKitView(factory: { () -> UIButton in
                                if #available(iOS 26.0, *) { return UIButton(configuration: .glass(), primaryAction: UIAction(title: "A") { _ in }) }
                                return UIButton(configuration: .gray(), primaryAction: UIAction(title: "A") { _ in })
                            }) }
                        }
                    }
                }
            }
        }
    }
}

/// MC_GLASS_HALF=ours or native: only that half, to measure what each costs; both: the comparison is on from the start.
private let glassHalf = ProcessInfo.processInfo.environment["MC_GLASS_HALF"]
private let showsNative = mutableStateOf(glassHalf == "both" || glassHalf == "native")

/// Both halves over the same picture: stripes and text show refraction, blur and saturation at a glance.
@Composable
func GlassPair(_ title: String, content: @escaping () -> Void, native: @escaping () -> some View) {
    let colors = LocalColorScheme.current
    SwiftMultiplatform.Column(.fillMaxWidth(), spacing: 4) {
        SwiftMultiplatformCupertino.Text(title, size: 12, color: colors.secondaryLabel)
        SwiftMultiplatform.Row(.fillMaxWidth().height(100)) {
            for side in 0..<(showsNative.value ? 2 : 1) {
                key(side) {
                    SwiftMultiplatform.Box(.weight(1).fillMaxHeight().clipToBounds().drawBehind { s in
                        s.drawRect(.linearGradient([SwiftMultiplatform.Color(0.98, 0.45, 0.3), SwiftMultiplatform.Color(0.25, 0.55, 0.95)]))
                        for i in 0..<14 where i % 2 == 0 {
                            s.drawRect(SwiftMultiplatform.Color(0.05, 0.1, 0.2, 0.75), topLeft: CGPoint(x: CGFloat(i) * 14, y: 0), size: CGSize(width: 14, height: s.size.height / 2))
                            s.drawRect(SwiftMultiplatform.Color(1, 1, 1, 0.8), topLeft: CGPoint(x: 0, y: 50 + CGFloat(i) * 7), size: CGSize(width: s.size.width, height: 7))
                        }
                    }, contentAlignment: .center) {
                        if side == 0 { if glassHalf != "native" { content() } } else {
                            UIKitView(factory: { () -> UIView in
                                let host = UIHostingController(rootView: AnyView(native()))
                                host.view.backgroundColor = .clear
                                host.safeAreaRegions = []
                                objc_setAssociatedObject(host.view!, &hostKey, host, .OBJC_ASSOCIATION_RETAIN)
                                return host.view
                            }, modifier: .fillMaxSize(), update: { v in
                                (objc_getAssociatedObject(v, &hostKey) as? UIHostingController<AnyView>)?.rootView = AnyView(native())
                            }, onRelease: { v in
                                objc_setAssociatedObject(v, &hostKey, nil, .OBJC_ASSOCIATION_RETAIN)     // view and controller hold each other
                            })
                        }
                    }
                }
            }
        }
    }
}
nonisolated(unsafe) private var hostKey: UInt8 = 0

private extension View {
    @ViewBuilder func nativeGlass(corner: CGFloat? = nil, tint: SwiftUI.Color? = nil, interactive: Bool = false, clear: Bool = false) -> some View {
        if #available(iOS 26, *) {
            let g = (clear ? SwiftUI.Glass.clear : .regular).tint(tint).interactive(interactive)
            if let corner { glassEffect(g, in: .rect(cornerRadius: corner)) } else { glassEffect(g) }
        } else { background(.thinMaterial, in: Capsule()) }
    }
}

private struct NativeGlassPairView: View {
    var gap: Double
    var spacing: CGFloat = 24
    var interactive = true
    var body: some View {
        if #available(iOS 26, *) {
            SwiftUI.GlassEffectContainer(spacing: spacing) {
                HStack(spacing: gap) {
                    Image(systemName: "scribble.variable").font(.system(size: 26)).frame(width: 64, height: 64).glassEffect(.regular.tint(.pink).interactive(interactive))
                    Image(systemName: "eraser.fill").font(.system(size: 26)).frame(width: 64, height: 64).glassEffect(.regular.interactive(interactive))
                }
            }
        }
    }
}

private struct NativeGlassUnionView: View {
    @Namespace var ns
    var body: some View {
        if #available(iOS 26, *) {
            SwiftUI.GlassEffectContainer(spacing: 8) {
                HStack(spacing: 14) {
                    ForEach(Array(["cloud.bolt.rain.fill", "sun.rain.fill", "moon.stars.fill", "moon.fill"].enumerated()), id: \.offset) { i, name in
                        Image(systemName: name).font(.system(size: 17)).frame(width: 30, height: 56).glassEffect().glassEffectUnion(id: i / 2, namespace: ns)
                    }
                }
            }
        }
    }
}

private struct NativeGlassMenuView: View {
    @Namespace var ns
    @State var open = false
    var body: some View {
        if #available(iOS 26, *) {
            SwiftUI.GlassEffectContainer(spacing: 24) {
                HStack(spacing: 12) {
                    SwiftUI.Button { withAnimation { open.toggle() } } label: {
                        Image(systemName: open ? "xmark" : "plus").font(.system(size: 20)).frame(width: 52, height: 52)
                    }.buttonStyle(.plain).glassEffect(.regular.interactive()).glassEffectID("plus", in: ns).accessibilityLabel("native plus")
                    if open {
                        ForEach(["pencil", "trash"], id: \.self) { name in
                            Image(systemName: name).font(.system(size: 17)).frame(width: 44, height: 44).glassEffect().glassEffectID(name, in: ns)
                        }
                    }
                }
            }
        }
    }
}
