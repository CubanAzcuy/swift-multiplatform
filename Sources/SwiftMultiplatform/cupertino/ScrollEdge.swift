#if canImport(UIKit)
import UIKit

// Lists scroll under the navigation bar, as UIKit's do with `contentInsetAdjustmentBehavior`: the viewport reaches up
// behind the bar and the content starts below it. Other content is laid out in the free area under the bar.

/// Heights the scroll indicator's track leaves free at the start and end of a scroll container.
let LocalScrollIndicatorInsets = compositionLocalOf { EdgeInsets() }

/// The live position of an element, read outside composition.
final class NodeAnchor {
    final class Node: ModifierNode {}
    fileprivate weak var node: Node?
    /// The bounds of its whole element in the root, with the padding around it.
    var frame: CGRect? { node.flatMap { n in n.owner.map { $0.coordinates(upTo: $0.chainIndex(of: n)).layoutRect } } }
    var layoutNode: LayoutNode? { node?.owner }
    struct Element: ModifierNodeElement {
        let anchor: NodeAnchor
        static func == (a: Self, b: Self) -> Bool { a.anchor === b.anchor }
        func create() -> Node { let n = Node(); anchor.node = n; return n }
        func update(_ node: Node) { anchor.node = node }
    }
}

private final class ListPositionNode: ModifierNode, GlobalPositionAwareModifierNode {
    struct Element: ModifierNodeElement {
        let page: NavigationPage?, atTop: MutableState<Bool>
        static func == (a: Self, b: Self) -> Bool { a.page === b.page && a.atTop === b.atTop }
        func create() -> ListPositionNode { ListPositionNode(self) }
        func update(_ node: ListPositionNode) { node.element = self }
    }
    var element: Element
    init(_ e: Element) { element = e }
    func onGloballyPositioned(_ c: LayoutCoordinates) {
        // The page's frame includes the padding under the bar.
        guard let own = element.page else {
            let on = c.layoutRect.minY < 1
            if on != element.atTop.value { element.atTop.value = on }
            return
        }
        guard let page = own.contentAnchor.frame else { return }
        let on = abs(page.minY + own.barHeight.value - c.layoutRect.minY) < 1 && abs(page.minX - c.layoutRect.minX) < 1
        if on != element.atTop.value { element.atTop.value = on }
    }
}

/// The top bar's scroll edge, for the glass of the buttons on it.
let LocalBarEdgeTone = staticCompositionLocalOf { Optional<ScrollEdgeTone>.none }

/// Whether an ancestor already keeps its content clear of the status bar (a page, a sheet).
let LocalStatusBarCleared = staticCompositionLocalOf { false }
/// The background of the page shown in a tab, for the fade behind the tab bar.
let LocalTabPageBackground = staticCompositionLocalOf { Optional<MutableState<Color?>>.none }

/// What lies under a soft scroll edge. iOS 26 does not only wash it out: over strong colours in light mode it dims the content
/// and writes the bar in white, and in dark mode it dims mid and bright content less. Swept over grays and system colours (iOS 26.5).
final class ScrollEdgeTone {
    /// Light mode: 0 washes out, 1 dims. Dark mode: 0 keeps 15 % of the content's light, 1 40 %, 2 69 %.
    let level = mutableStateOf(0)
    let probe = GlassProbe()
    var dark = false
    /// An iPad's page: only there does bright content keep most of its light in dark mode.
    var wide = false
    init() { probe.onLuminance = { [weak self] l in MainActor.assumeIsolated { self?.update(l) } } }
    /// `luminance` is linear. Light mode: sRGB grays up to 0.6, red, blue, green (0.42) and orange dim; grays from 0.7 wash out.
    /// Dark mode: grays up to 0.3 are deep, 0.4 to 0.8 and the colours middle, 0.9 and white bright. A level holds a little past its edge.
    static func level(_ luminance: Float, dark: Bool, now: Int) -> Int {
        if !dark { return luminance < (now == 1 ? 0.445 : 0.43) ? 1 : 0 }
        if luminance > (now == 2 ? 0.69 : 0.7) { return 2 }
        return luminance > (now >= 1 ? 0.095 : 0.105) ? 1 : 0
    }
    @MainActor func update(_ luminance: Float) {
        let next = LiquidGlass.reduced.value ? 0 : Self.level(luminance, dark: dark, now: level.value)
        let kept = next == 2 && !wide ? 0 : next          // an iPhone's bar keeps 15 % of white too (iOS 26.5)
        if kept != level.value { level.value = kept }
    }
    /// The veil over the content.
    func tint(_ background: Color) -> Color {
        switch (dark, level.value) {
        case (_, 0): background.copy(alpha: 0.85)
        case (false, _): Color(0, 0, 0, 0.26)
        case (true, 1): background.copy(alpha: 0.6)
        default: background.copy(alpha: 0.31)
        }
    }
}

/// How far the fade behind a stuck header reaches around its words (`side`) and its 40 pt (`rise` above, `drop` below), its softness and
/// its strength beside the bar's. Measured on lines scrolling below headers of two widths (`native-stuckfill`, iOS 26.5).
enum HeaderFade {
    static let side: CGFloat = 30, rise: CGFloat = 4.5, height: CGFloat = 45, soft: CGFloat = 14, strength: Float = 0.48
}

extension DrawScope {
    /// SwiftUI's `.hard` edge (iOS 26.5): 90 % of the background over blurred content, ending sharply.
    func drawHardScrollEdge(_ background: Color, rect: CGRect, dark: Bool, alpha: CGFloat) {
        guard rect.height > 0, alpha > 0.001 else { return }
        if LiquidGlass.reduced.value { return drawRect(background.copy(alpha: background.alpha * Float(alpha)), topLeft: rect.origin, size: rect.size) }
        drawGlass(GlassSpec(rect: .zero, radii: SIMD4(repeating: 0), cornerStyle: 0, blur: 8, refraction: 0, bezel: 1,
                            tint: background.copy(alpha: 0.9), saturation: 1, highlight: 0, dispersion: 0, dark: dark, alpha: Float(alpha)),
                  topLeft: rect.origin, size: rect.size)
    }

    /// The fade behind the words of a stuck list header, which stand from `x` on.
    func drawStuckFade(_ background: Color, x: CGFloat, width: CGFloat, dark: Bool, tone: ScrollEdgeTone) {
        if LiquidGlass.reduced.value { return drawRect(background, topLeft: .zero, size: size) }
        tone.dark = dark
        let out = 2.2 * HeaderFade.soft, tint = tone.tint(background)
        var g = GlassSpec(rect: .zero, radii: SIMD4(repeating: 0), cornerStyle: 0, blur: 1.2, refraction: 0, bezel: 1,
                          tint: tint.copy(alpha: tint.alpha * HeaderFade.strength), saturation: 1, highlight: 0, dispersion: 0, dark: dark)
        g.feather = HeaderFade.soft; g.probe = tone.probe
        drawGlass(g, topLeft: CGPoint(x: x - HeaderFade.side - out, y: -HeaderFade.rise - out),
                  size: CGSize(width: width + 2 * (HeaderFade.side + out), height: HeaderFade.height + 2 * out))
    }

    /// iOS 26's soft scroll edge: content fades into the page's background and blurs a little toward the edge. The fade
    /// runs from `solid` (still at full strength) to the far end of `rect` (SwiftUI, iOS 26.5: 85 %, a smoothstep).
    func drawScrollEdge(_ background: Color, rect: CGRect, solid: CGFloat, top: Bool, dark: Bool, alpha: CGFloat, past: CGFloat = 35,
                        tone: ScrollEdgeTone? = nil) {
        guard rect.height > 0, alpha > 0.001 else { return }
        if LiquidGlass.reduced.value {                         // Reduce Transparency: no fade, the content ends at the bar
            let h = max(0, rect.height - past)      // without the fade beyond the bar
            return drawRect(background.copy(alpha: background.alpha * Float(alpha)), topLeft: CGPoint(x: rect.minX, y: top ? rect.minY : rect.maxY - h),
                            size: CGSize(width: rect.width, height: h))
        }
        let start = Float(min(0.99, max(0, solid / rect.height)))
        tone?.dark = dark
        let tint = tone?.tint(background) ?? background.copy(alpha: 0.85)
        var glass = GlassSpec(rect: .zero, radii: SIMD4(repeating: 0), cornerStyle: 0, blur: top ? 1 : 0, refraction: 0, bezel: 1,
                              tint: tint, saturation: 1, highlight: 0, dispersion: 0, dark: dark,
                              alpha: Float(alpha), edgeFade: top ? 10 + start : -(10 + start))
        glass.probe = tone?.probe
        drawGlass(glass, topLeft: rect.origin, size: rect.size)
    }
}

/// SwiftUI's `ScrollView`: scrolls under the page's bars, as a `List` does, with the scroll edge effect.
public func ScrollView(modifier: Modifier = .empty, state: ScrollState? = nil,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let scroll = state ?? rememberScrollState(file: file, line: line, column: column)
    ScrollUnderBar(modifier, position: { scroll.value }, by: { _ = scroll.dispatchRawDelta($0) }, file: file, line: line, column: column) { frame, insets in
        Column(frame.verticalScroll(scroll).padding(top: insets.top, bottom: insets.bottom), content: content)
    }
}

/// The frame of a list: `content(modifier, insets)` gets the modifier for the scroll container and the padding for its
/// content. At the top of a page the container covers the bar's area and moves up with the collapsing large title.
func ScrollUnderBar(_ modifier: Modifier, position: @escaping () -> CGFloat, by: @escaping (CGFloat) -> Void, file: StaticString, line: UInt, column: UInt,
                    _ content: (Modifier, EdgeInsets) -> Void) {
    let page = LocalNavigationPage.current
    let bottom = 34 + LocalBottomBarInset.current + (page.map { $0.searchDocked ? 56 : $0.bottomToolbarHeight.value + $0.safeBottomHeight.value } ?? 0)
    let atTop = remember(file: file, line: line, column: column) { mutableStateOf(true) }
    let on = atTop.value
    guard let page else {
        // Without a bar the list begins below the status bar, if it reaches up there.
        let status = LocalStatusBarCleared.current || TV.isOn ? 0 : max(0, WindowInsets.systemBars.top - LocalTabsSafeArea.current)
        guard status > 0 else { return content(modifier.fillMaxSize(), EdgeInsets(bottom: bottom)) }
        return content(modifier.fillMaxSize().then(ListPositionNode.Element(page: nil, atTop: atTop)), EdgeInsets(top: on ? status : 0, bottom: bottom))
    }
    let top = on ? page.barHeight.value : 0, collapse = page.titleCollapse
    let title = on && page.titleCollapse.enabled ? page.titleCollapse.height : 0
    // The bar's title and edge follow this list.
    let latest = rememberUpdatedState(position, file: file, line: line, column: column)
    let scroll = rememberUpdatedState(by, file: file, line: line, column: column &+ 2)     // another ScrollState moves its own list
    if on {
        DisposableEffect(ObjectIdentifier(collapse), file: file, line: line, column: column) {
            let mine: () -> CGFloat = { latest.value() }
            collapse.position = mine
            page.barSlide.scrollBy = { scroll.value($0) }
            return { collapse.position = nil; page.barSlide.scrollBy = nil }
        }
    }
    Box(modifier.fillMaxSize().then(ListPositionNode.Element(page: page, atTop: atTop)), file: file, line: line, column: column &+ 1) {
        CompositionLocalProvider(LocalScrollIndicatorInsets.provides(EdgeInsets(top: top, bottom: bottom - 34)),
                                 LocalScrollIndicatorTitle.provides(title > 0 ? { [weak collapse] in (title, collapse?.value ?? 0) } : nil)) {
            content(Modifier.layout(file: file, line: line, column: column) { m, c in
                let p = m.measure(.fixed(width: c.maxW, height: c.maxH + top + title + (page.barSlide.on.value ? BarSlideConnection.content : 0)))
                return layout(c.maxW, c.maxH) { _ in p.place(x: 0, y: -top - (title > 0 ? collapse.value : 0)) }
            }, EdgeInsets(top: top, bottom: bottom))
        }
    }
}
#endif
