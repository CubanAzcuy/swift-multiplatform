#if canImport(UIKit)
import UIKit

// Tabs and toolbar on the Mac (Tools/MacNative/Chrome.swift and LiveWindow.swift, macOS 26.5). `TabView`, `NavigationSplitView` and the bar of `NavigationStack` use these where
// `LocalControlLook` is `.mac`.

/// A unified toolbar: its height and that of the glass items in it.
enum MacToolbar {
    static let height: CGFloat = 52, item: CGFloat = 36
    /// Where the sidebar's page begins, below the edge of its panel.
    static let sidebarTop: CGFloat = 31
    /// The search field at its end; chosen by eye, not measured yet.
    static let search: CGFloat = 180
    /// The line below it.
    static func rule(_ s: DrawScope, _ dark: Bool) {
        s.drawRect(Mac.ink(dark, 0.1), topLeft: CGPoint(x: 0, y: s.size.height - 1), size: CGSize(width: s.size.width, height: 1))
    }
}

/// What a page without a background of its own stands on: a sidebar's panel.
let LocalMacPageGround = staticCompositionLocalOf { Optional<Color>.none }

/// Text on a Mac's page is 13 pt unless it says otherwise.
func MacPageText(_ content: () -> Void) {
    guard Mac.isOn else { return content() }
    CompositionLocalProvider(LocalTextStyle.provides(Mac.text()), LocalContentColor.provides(Mac.label(LocalColorScheme.current.isDark)), content: content)
}

/// Tells the tabs whether the page has a toolbar of its own: they stand in the middle of it. Otherwise they bring one along.
/// Every page has its own answer, as the pages of the other tabs stay alive.
final class MacTabs {
    private var bars: [Int: MutableState<Bool>] = [:]
    func page(_ i: Int) -> MutableState<Bool> {
        if let b = bars[i] { return b }
        let b = mutableStateOf(false); bars[i] = b; return b
    }
}
let LocalMacTabs = staticCompositionLocalOf { Optional<MacTabs>.none }
let LocalMacPageBar = staticCompositionLocalOf { Optional<MutableState<Bool>>.none }

/// The tabs are a glass capsule in the middle of the window's toolbar. (Outside a window's toolbar AppKit draws them on the edge of a box; a page here always is the window.)
func MacTabFrame(titles: [String], selection: Binding<Int>, modifier: Modifier, file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark
    let tabs = remember(file: file, line: line, column: column) { MacTabs() }, hasBar = tabs.page(selection.wrappedValue)
    Box(modifier.fillMaxSize().background(Mac.ground(dark)), contentAlignment: .topCenter) {
        Box(Modifier.fillMaxSize().layout { m, c in
            // Read here, after the page has said whether it has a bar: no frame without it.
            let top = hasBar.value ? 0 : MacToolbar.height
            let p = m.measure(Constraints(minW: c.maxW, maxW: c.maxW, minH: c.maxH - top, maxH: c.maxH - top))
            return MetalCompose.layout(c.maxW, c.maxH) { _ in p.placeRelative(x: 0, y: top) }
        }) { CompositionLocalProvider(LocalMacTabs.provides(tabs)) { MacPageText(content) } }
        Box(Modifier.fillMaxWidth().zIndex(2).windowInsetsPadding(WindowInsets.systemBars.only(.top)).height(MacToolbar.height)
                .drawBehind { s in if !hasBar.value { MacToolbar.rule(s, dark) } }, contentAlignment: .center) {
            MacToolbarTabs(selection: selection, titles: titles, file: file, line: line, column: column)
        }
    }
}

private func MacToolbarTabs(selection: Binding<Int>, titles: [String], file: StaticString, line: UInt, column: UInt) {
    let selected = selection.wrappedValue, dark = LocalColorScheme.current.isDark
    Row(Modifier.empty.glassEffect(.rounded(percent: 50), interactive: false, tone: nil, bar: true).padding(4)
            .semantics { $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: titles.count) }, verticalAlignment: .center) {
        for (i, title) in titles.enumerated() {
            key(i) {
                let on = i == selected, ruled = i > 0 && !on && i - 1 != selected
                let press = rememberCallback(file: file, line: line, column: column) { selection.wrappedValue = i }
                Box(Modifier.height(MacToolbar.item - 8).drawBehind { s in
                        if on || press.isPressed { s.drawRoundRect(Mac.ink(dark, dark ? 0.165 : 0.1), topLeft: .zero, size: s.size, cornerRadius: s.size.height / 2) }
                        if ruled { s.drawRect(Mac.ink(dark, 0.08), topLeft: CGPoint(x: -0.5, y: 4), size: CGSize(width: 1, height: s.size.height - 8)) }
                    }
                    .clickable(press, role: .tab).semantics { $0.selected = on; $0.contentDescription = title }.padding(horizontal: 17), contentAlignment: .center) {
                    Text(title, style: Mac.text(), color: Mac.label(dark), maxLines: 1)
                }
            }
        }
    }
}

/// What a bar inside a `NavigationSplitView` has to know.
final class MacSplit {
    let isSidebar: Bool, isThree: Bool
    private let visibility: Binding<NavigationSplitViewVisibility>
    /// A sidebar without room of its own lies over the other two columns while this is set.
    let lies: MutableState<Bool>
    var isOver = false
    init(isSidebar: Bool, visibility: Binding<NavigationSplitViewVisibility>, isThree: Bool = false, lies: MutableState<Bool>? = nil) {
        self.isSidebar = isSidebar; self.visibility = visibility; self.isThree = isThree; self.lies = lies ?? mutableStateOf(false)
    }
    var isHidden: Bool {
        if isOver { return !lies.value }
        let v = visibility.wrappedValue
        return v == .detailOnly || isThree && v == .doubleColumn
    }
    func toggle() {
        if isOver { lies.value.toggle() } else { visibility.wrappedValue = isHidden ? .all : isThree ? .doubleColumn : .detailOnly }
    }
}
let LocalMacSplit = staticCompositionLocalOf { Optional<MacSplit>.none }

func MacSidebarButton(_ split: MacSplit) {
    guard Mac.isOn else { return PadSidebarButton(split) }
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
    let p = animateValueAsState(Float(visible ? 1 : 0), converter: .float, animationSpec: tween(durationMillis: 230, easing: EaseInOut), file: file, line: line, column: column)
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
