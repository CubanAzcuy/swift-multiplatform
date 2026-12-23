#if canImport(UIKit)
import UIKit

// Tabs and toolbar on the Mac (Tools/MacNative/Chrome.swift and LiveWindow.swift, macOS 26.5). `TabView`, `NavigationSplitView` and the bar of `NavigationStack` use these where
// `LocalControlLook` is `.mac`.

/// A unified toolbar: its height and that of the glass items in it.
enum MacToolbar {
    static let height: CGFloat = 52, item: CGFloat = 36
    /// Where the sidebar's page begins, below the edge of its panel.
    static let sidebarTop: CGFloat = 31
}

/// What a page without a background of its own stands on: the box of a `TabView`.
let LocalMacPageGround = staticCompositionLocalOf { Optional<Color>.none }

/// Text on a Mac's page is 13 pt unless it says otherwise.
func MacPageText(_ content: () -> Void) {
    guard Mac.isOn else { return content() }
    CompositionLocalProvider(LocalTextStyle.provides(Mac.text()), LocalContentColor.provides(Mac.label(LocalColorScheme.current.isDark)), content: content)
}

/// The tabs are a segmented control on the top edge of a box that holds the page.
func MacTabFrame(titles: [String], selection: Binding<Int>, modifier: Modifier, file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, ground = Mac.ground(dark), box = dark ? Color(37 / 255, 37 / 255, 37 / 255) : Color(247 / 255, 247 / 255, 247 / 255), edge = Color(dark ? 1 : 0, dark ? 1 : 0, dark ? 1 : 0, dark ? 0.15 : 0.075)
    Box(modifier.fillMaxSize().windowInsetsPadding(WindowInsets.systemBars), contentAlignment: .topCenter) {
        Box(Modifier.fillMaxSize().padding(top: 11).background(box, shape: .continuous(6)).border(0.5, edge, shape: .continuous(6))
                .clip(.continuous(6)).padding(top: 13)) { CompositionLocalProvider(LocalMacPageGround.provides(box), content: content) }
        // Its own ground: the box's edge doesn't shine through.
        MacSegments(selection: selection, segments: titles, modifier: .background(ground, shape: Mac.shape(.regular)), enabled: true, file: file, line: line, column: column)
    }
}

/// What a bar inside a `NavigationSplitView` has to know.
final class MacSplit {
    let isSidebar: Bool
    private let visibility: Binding<NavigationSplitViewVisibility>
    init(isSidebar: Bool, visibility: Binding<NavigationSplitViewVisibility>) { self.isSidebar = isSidebar; self.visibility = visibility }
    var isHidden: Bool { visibility.wrappedValue == .detailOnly }
    func toggle() { visibility.wrappedValue = isHidden ? .all : .detailOnly }
}
let LocalMacSplit = staticCompositionLocalOf { Optional<MacSplit>.none }

func MacSidebarButton(_ split: MacSplit) {
    let glass = !split.isSidebar, dark = LocalColorScheme.current.isDark
    let press = rememberCallback { split.toggle() }
    Box(Modifier.size(MacToolbar.item).then(glass ? Modifier.empty.glassEffect(.circle, interactive: false, tone: nil, bar: true) : .empty)
            .drawBehind { s in if press.isPressed { s.drawRoundRect(Mac.pressed(dark), topLeft: .zero, size: s.size, cornerRadius: s.size.height / 2) } }
            .clickable(press, role: .button).semantics { $0.contentDescription = split.isHidden ? "Show Sidebar" : "Hide Sidebar" }, contentAlignment: .center) {
        Icon(systemName: "sidebar.leading", contentDescription: nil, pointSize: 15, weight: .medium, tint: Mac.label(dark))
    }
}

/// The sidebar is a panel, 8 pt in from the window's edges, that floats over the detail's background.
func MacSplitView(visibility b: Binding<NavigationSplitViewVisibility>, width: CGFloat, modifier: Modifier, file: StaticString, line: UInt, column: UInt,
                  sidebar: @escaping () -> Void, detail: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, visible = b.wrappedValue != .detailOnly, shape = Shape.continuous(18)
    let left = remember(file: file, line: line, column: column) { MacSplit(isSidebar: true, visibility: b) }
    let right = remember(file: file, line: line, column: column) { MacSplit(isSidebar: false, visibility: b) }
    let p = animateValueAsState(Float(visible ? 1 : 0), converter: .float, animationSpec: CupertinoMotion.navigation, file: file, line: line, column: column)
    let panel = dark ? Color(25 / 255, 25 / 255, 25 / 255) : Color(250 / 255, 250 / 255, 250 / 255)
    Box(modifier.fillMaxSize().background(Mac.ground(dark))) {
        Box(Modifier.fillMaxSize().layout { m, c in
            let x = width * CGFloat(p.value), q = m.measure(Constraints(minW: max(0, c.maxW - x), maxW: max(0, c.maxW - x), minH: c.maxH, maxH: c.maxH))
            return MetalCompose.layout(c.maxW, c.maxH) { _ in q.placeRelative(x: x, y: 0) }
        }) {
            CompositionLocalProvider(LocalMacSplit.provides(right)) { NavigationStack(root: detail) }
        }
        Box(Modifier.fillMaxHeight().windowInsetsPadding(WindowInsets.systemBars).padding(start: 8, top: 8, bottom: 8).width(width - 8)
                // Beside the window while hidden, with its shadow.
                .graphicsLayer { $0.translationX = -(width + 30) * CGFloat(1 - p.value) }
                .shadow(14, shape: shape, color: Color(0, 0, 0, 0.42)).background(panel, shape: shape).clip(shape)
                .border(0.5, dark ? Color(1, 1, 1, 0.14) : Color(1, 1, 1), shape: shape)) {
            CompositionLocalProvider(LocalMacSplit.provides(left), LocalMacPageGround.provides(panel), LocalStatusBarCleared.provides(true), LocalSheetBarInset.provides(0)) {
                NavigationStack(root: sidebar)
                Box(Modifier.fillMaxWidth().padding(end: 5), contentAlignment: .topEnd) { MacSidebarButton(left) }
            }
        }
    }
}
#endif
