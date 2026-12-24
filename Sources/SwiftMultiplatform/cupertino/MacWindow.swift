#if canImport(UIKit)
import UIKit

// Tabs and toolbar on the Mac (Tools/MacNative/Chrome.swift and LiveWindow.swift, macOS 26.5). `TabView`, `NavigationSplitView` and the bar of `NavigationStack` use these where
// `LocalControlLook` is `.mac`.

/// A unified toolbar: its height and that of the glass items in it.
enum MacToolbar {
    static let height: CGFloat = 52, item: CGFloat = 36
    /// Where the sidebar's page begins, below the edge of its panel (which since macOS 27 is the window's).
    static var sidebarTop: CGFloat { Mac.is27 ? 39 : 31 }
    /// The search field at its end; chosen by eye, not measured yet.
    static let search: CGFloat = 180
    /// The line below it.
    static func rule(_ s: DrawScope, _ dark: Bool) {
        s.drawRect(Mac.ink(dark, 0.1), topLeft: CGPoint(x: 0, y: s.size.height - 1), size: CGSize(width: s.size.width, height: 1))
    }
}

/// The press of a toolbar's glass since macOS 27 (Tools/MacNative/LivePress.swift, 60 frames a second): the whole piece, with everything on it, grows by
/// 3 pt within 0.1 s, and a light goes on under the pointer. It adds 11 % white there and 3.5 % far away, follows the pointer and takes half a second to go out.
/// The veil of the pressed button itself comes and goes at once, on top of this.
enum MacToolPress {
    static let config: InteractiveGlassConfig = {
        var c = InteractiveGlassConfig(pressGrowth: 3, maxReach: 0)
        c.pressInSpec = .spring(dampingRatio: 1, stiffness: 1800, visibilityThreshold: 0.001)
        c.settleSpec = .spring(dampingRatio: 1, stiffness: 600, visibilityThreshold: 0.0005)
        c.pressOutSpec = .spring(dampingRatio: 1, stiffness: 90, visibilityThreshold: 0.001)
        return c
    }()
    static let reach: CGFloat = 100
    /// White added `d` points from the pointer.
    static func light(at d: CGFloat) -> Float { 0.035 + 0.075 * Float(exp(-d * d / (2 * 30 * 30))) }
    /// The same on a button of the page, where AppKit has none: a brighter, smaller spot, as on iPhone. By eye, on top of the pressed button's veil.
    static func spot(at d: CGFloat) -> Float { 0.02 + 0.2 * Float(exp(-d * d / (2 * 20 * 20))) }
    static func stops(_ strength: Float, spot: Bool) -> [ColorStop] {
        (0...20).map { i in
            let d = reach * CGFloat(i) / 20
            return ColorStop(Float(i) / 20, Color(1, 1, 1, (spot ? self.spot(at: d) : light(at: d)) * strength))
        }
    }
}
extension Modifier {
    /// The glass of a Mac's toolbar; `pressable`: it answers a press as `MacToolPress` says (macOS 27).
    func macToolGlass(_ shape: Shape, pressable: Bool = true, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        guard Mac.is27 else { return glassEffect(shape, interactive: false, tone: nil, bar: true) }
        let dark = LocalColorScheme.current.isDark
        guard pressable else { return macGlass(.regular, in: shape, dark: dark) }
        return macPressable(shape, file: file, line: line, column: column) { $0.macGlass(.regular, in: shape, dark: dark) }
    }
    /// Glass that grows a little when pressed, with the light under the pointer. AppKit does this in a toolbar only; ours do everywhere, as on iPhone and iPad.
    func macPressable(_ shape: Shape, spot: Bool = false, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, glass: (Modifier) -> Modifier) -> Modifier {
        let scope = rememberCoroutineScope(file: file, line: line, column: column)
        let state = remember(file: file, line: line, column: column) { InteractiveGlassState(config: MacToolPress.config) }
        state.scope = scope
        return glass(graphicsLayer { state.applyTransform(to: &$0) })
            .drawBehind { s in
                state.size = s.size
                let strength = state.pressAnim.asState.value, at = state.touch.value
                guard strength > 0.005 else { return }
                let r = MacToolPress.reach
                s.drawRoundRect(.radialGradient(colorStops: MacToolPress.stops(strength, spot: spot), center: CGPoint(x: at.x / max(1, s.size.width), y: at.y / max(1, s.size.height)), radius: r),
                                topLeft: .zero, size: s.size, cornerRadius: s.resolved(shape).radii(for: s.size).x.asCG, blendMode: .plus)
            }
            .glassTouch(state)
    }
}
private extension Float { var asCG: CGFloat { CGFloat(self) } }

/// Neighbouring items of a toolbar share one capsule of glass.
func MacToolbarGroup(content: @escaping () -> Void) {
    Row(Modifier.height(MacToolbar.item).macToolGlass(.capsule), verticalAlignment: .center) {
        CompositionLocalProvider(LocalToolbarButtonLook.provides(.shared), content: content)
    }
}

/// While something on the page draws a toolbar at the window's top, the window has none of its own: its title goes, and its buttons stand in ours.
func MacTitlebar(_ on: Bool, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    #if targetEnvironment(macCatalyst)
    guard Mac.isOn, let view = LocalView.current as? ComposeView else { return }
    DisposableEffect(on, ObjectIdentifier(view), file: file, line: line, column: column) { [weak view] in
        guard on else { return {} }
        MainActor.assumeIsolated { view?.claimTitlebar(1) }
        return { MainActor.assumeIsolated { view?.claimTitlebar(-1) } }
    }
    #endif
}
/// The room the window's three buttons take at the start of a toolbar that begins at the window's edge.
var macWindowButtons: CGFloat {
    #if targetEnvironment(macCatalyst)
    (LocalView.current as? ComposeView)?.windowButtons.value ?? 0
    #else
    0
    #endif
}

#if targetEnvironment(macCatalyst)
extension ComposeView {
    @MainActor func claimTitlebar(_ n: Int) {
        let before = titlebarClaims
        titlebarClaims += n
        guard (before > 0) != (titlebarClaims > 0) else { return }
        placeTitlebar(); updateSafeArea()
    }
    /// At the window's top the view takes the title bar's place; anywhere else it leaves it alone.
    @MainActor func placeTitlebar() {
        guard let window, let bar = window.windowScene?.titlebar else { return }
        let at = convert(bounds, to: nil), mine = titlebarClaims > 0 && at.minY < 1
        if mine, !ownsTitlebar {
            ownsTitlebar = true
            keptTitle = bar.titleVisibility
            bar.titleVisibility = .hidden
            MacTitlebarClicks.shared.add(self)
            bar.toolbarStyle = .unified
            if bar.toolbar == nil { let t = NSToolbar(identifier: "SwiftMultiplatform"); t.displayMode = .iconOnly; bar.toolbar = t; bar.separatorStyle = .none }
            MacTitlebarClicks.shared.moves(bar.toolbar, itself: false)
        } else if !mine, ownsTitlebar {
            ownsTitlebar = false
            MacTitlebarClicks.shared.moves(bar.toolbar, itself: true)
            bar.titleVisibility = keptTitle ?? .visible
            if bar.toolbar?.identifier == "SwiftMultiplatform" { bar.toolbar = nil }
        }
        // A sidebar of the app's own may stand under them: the page begins beside it.
        let start = at.minX + safeAreaInsets.left, room = mine ? max(0, 84 - start) : 0
        if windowButtons.value != room { windowButtons.value = room }
    }
}

/// The title bar lies over the window's content and takes every click for moving the window, also where our tabs and buttons show through it. AppKit is asked for each press
/// before it goes there; one on a control of ours is given to the content instead, with the drag and the release that follow. The system moves a window by its title bar
/// without asking the app, also for such a press: so the window doesn't move by itself, and a press on empty toolbar starts the move here.
/// (AppKit isn't linked on Catalyst: found by name.)
@MainActor final class MacTitlebarClicks {
    static let shared = MacTitlebarClicks()
    private let views = NSHashTable<ComposeView>.weakObjects()
    private var monitor: Any?, target: NSObject?
    private enum Kind { static let down = 1, up = 2, dragged = 6 }      // NSEvent.EventType

    func add(_ view: ComposeView) {
        views.add(view)
        guard monitor == nil, let events = NSClassFromString("NSEvent") as? NSObject.Type else { return }
        let add = NSSelectorFromString("addLocalMonitorForEventsMatchingMask:handler:")
        guard events.responds(to: add) else { return }
        typealias Add = @convention(c) (AnyObject, Selector, UInt64, @escaping @convention(block) (NSObject) -> NSObject?) -> Unmanaged<AnyObject>?
        monitor = unsafeBitCast(events.method(for: add), to: Add.self)(events, add, 1 << Kind.down | 1 << Kind.up | 1 << Kind.dragged) { e in
            MainActor.assumeIsolated { MacTitlebarClicks.shared.takes(e) } ? nil : e
        }?.takeUnretainedValue()
    }

    /// Whether the system may move the window with this toolbar by its title bar.
    func moves(_ toolbar: NSToolbar?, itself: Bool) {
        guard let toolbar, let app = NSClassFromString("NSApplication")?.value(forKey: "sharedApplication") as? NSObject else { return }
        func set() {
            for w in app.value(forKey: "windows") as? [NSObject] ?? [] where w.value(forKey: "toolbar") as? NSObject === toolbar { w.setValue(itself, forKey: "movable") }
        }
        set()
        if !itself { DispatchQueue.main.async(execute: set) }       // the window may get the toolbar a moment later
    }

    private func takes(_ event: NSObject) -> Bool {
        guard let kind = event.value(forKey: "type") as? Int else { return false }
        if kind == Kind.down {
            target = content(under: event)
            if target == nil { moveWindow(event) }
        }
        guard let target else { return false }
        target.perform(NSSelectorFromString(kind == Kind.down ? "mouseDown:" : kind == Kind.up ? "mouseUp:" : "mouseDragged:"), with: event)
        if kind == Kind.up { self.target = nil }
        return true
    }

    /// A press on the title bar that nothing takes moves the window. The event goes on to AppKit, which zooms at a double click.
    private func moveWindow(_ event: NSObject) {
        guard event.value(forKey: "clickCount") as? Int == 1, let window = event.value(forKey: "window") as? NSObject, window.value(forKey: "movable") as? Bool == false,
              let content = window.value(forKey: "contentView") as? NSObject, let frame = content.value(forKey: "superview") as? NSObject,
              let p = (event.value(forKey: "locationInWindow") as? NSValue)?.cgPointValue, let hit = hit(frame, p), let control = NSClassFromString("NSControl"), !hit.isKind(of: control),
              views.allObjects.contains(where: { $0.ownsTitlebar }) else { return }
        var v: NSObject? = hit
        while let u = v { if u === content { return }; v = u.value(forKey: "superview") as? NSObject }
        let edge: CGFloat = 4, size = (frame.value(forKey: "bounds") as? NSValue)?.cgRectValue.size ?? .zero       // there the pointer resizes
        guard p.x > edge, p.x < size.width - edge, p.y < size.height - edge else { return }
        window.perform(NSSelectorFromString("performWindowDragWithEvent:"), with: event)
    }

    /// The content's view, if the title bar would get this press though one of our controls is there. A window that isn't active is only activated, as everywhere on the Mac.
    private func content(under event: NSObject) -> NSObject? {
        guard let window = event.value(forKey: "window") as? NSObject, window.value(forKey: "isKeyWindow") as? Bool == true,
              let content = window.value(forKey: "contentView") as? NSObject, let frame = content.value(forKey: "superview") as? NSObject,
              let p = (event.value(forKey: "locationInWindow") as? NSValue)?.cgPointValue, let size = (content.value(forKey: "bounds") as? NSValue)?.cgRectValue.size, size.width > 0,
              let hit = hit(frame, p), let control = NSClassFromString("NSControl"), !hit.isKind(of: control) else { return nil }
        var v: NSObject? = hit
        while let u = v { if u === content { return nil }; v = u.value(forKey: "superview") as? NSObject }
        for view in views.allObjects where view.ownsTitlebar && view.traitCollection.activeAppearance == .active {
            guard let own = view.window else { continue }
            let k = own.bounds.width / size.width       // an app in the iPad's scale counts in larger points
            guard abs(own.bounds.height - size.height * k) < 2 else { continue }
            if view.takesTitlebarClick(at: view.convert(CGPoint(x: p.x * k, y: (size.height - p.y) * k), from: nil)) { return self.hit(content, p) }
        }
        return nil
    }
    private func hit(_ view: NSObject, _ p: CGPoint) -> NSObject? {
        let test = NSSelectorFromString("hitTest:")
        typealias Test = @convention(c) (AnyObject, Selector, CGPoint) -> Unmanaged<NSObject>?
        return unsafeBitCast(view.method(for: test), to: Test.self)(view, test, p)?.takeUnretainedValue()
    }
}
#endif

extension ComposeView {
    /// Is there a control of a toolbar's size at `p`, or something open that a press beside it closes? Empty toolbar moves the window; so do gestures of the whole page.
    @MainActor func takesTitlebarClick(at p: CGPoint) -> Bool {
        guard bounds.contains(p) else { return false }
        if !overlayNodes.isEmpty { return true }
        return rootNode.pointerHitPath(p).contains { t in t.layoutNode.map { $0.elementRect(t.index).height <= MacToolbar.height - 2 } ?? false }
    }
}

/// What a page without a background of its own stands on: a sidebar's panel.
let LocalMacPageGround = staticCompositionLocalOf { Optional<Color>.none }

/// Text on a Mac's page is 13 pt unless it says otherwise.
func MacPageText(_ on: Bool = true, _ content: () -> Void) {
    guard Mac.isOn else { return content() }
    CompositionLocalProvider(LocalTextStyle.provides(on ? Mac.text() : LocalTextStyle.current),
                             LocalContentColor.provides(on ? Mac.label(LocalColorScheme.current.isDark) : LocalContentColor.current), content: content)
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
    MacTitlebar(true)
    let tabs = remember(file: file, line: line, column: column) { MacTabs() }, hasBar = tabs.page(selection.wrappedValue)
    Box(modifier.fillMaxSize().background(Mac.ground(dark)), contentAlignment: .topCenter) {
        Box(Modifier.fillMaxSize().layout { m, c in
            // Read here, after the page has said whether it has a bar: no frame without it.
            let top = hasBar.value ? 0 : MacToolbar.height
            let p = m.measure(Constraints(minW: c.maxW, maxW: c.maxW, minH: c.maxH - top, maxH: c.maxH - top))
            return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in p.placeRelative(x: 0, y: top) }
        }) { CompositionLocalProvider(LocalMacTabs.provides(tabs)) { MacPageText(true, content) } }
        Box(Modifier.fillMaxWidth().zIndex(2).windowInsetsPadding(WindowInsets.systemBars.only(.top)).height(MacToolbar.height)
                .drawBehind { s in if !hasBar.value { MacToolbar.rule(s, dark) } }, contentAlignment: .center) {
            MacToolbarTabs(selection: selection, titles: titles, file: file, line: line, column: column)
        }
    }
}

private func MacToolbarTabs(selection: Binding<Int>, titles: [String], file: StaticString, line: UInt, column: UInt) {
    let selected = selection.wrappedValue, dark = LocalColorScheme.current.isDark
    Row(Modifier.empty.macToolGlass(.rounded(percent: 50)).padding(4)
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
    let glass = !split.isSidebar || Mac.is27, dark = LocalColorScheme.current.isDark
    let press = rememberCallback { split.toggle() }
    Box(Modifier.size(MacToolbar.item).then(glass ? Modifier.empty.macToolGlass(.circle) : .empty)
            .drawBehind { s in if press.isPressed { s.drawRoundRect(Mac.pressed(dark), topLeft: .zero, size: s.size, cornerRadius: s.size.height / 2) } }
            .clickable(press, role: .button).semantics { $0.contentDescription = split.isHidden ? "Show Sidebar" : "Hide Sidebar" }, contentAlignment: .center) {
        Icon(systemName: "sidebar.leading", contentDescription: nil, pointSize: 15, weight: .medium, tint: Mac.label(dark))
    }
}

/// The sidebar is a panel, 8 pt in from the window's edges, that floats over the detail's background. Since macOS 27 it fills
/// the window's side up to the edges, with a line beside it.
func MacSplitView(visibility b: Binding<NavigationSplitViewVisibility>, width: CGFloat, modifier: Modifier, file: StaticString, line: UInt, column: UInt,
                  sidebar: @escaping () -> Void, detail: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, visible = b.wrappedValue != .detailOnly, shape = Shape.continuous(18), flat = Mac.is27, edge = Mac.rule(dark)
    let left = remember(file: file, line: line, column: column) { MacSplit(isSidebar: true, visibility: b) }
    let right = remember(file: file, line: line, column: column) { MacSplit(isSidebar: false, visibility: b) }
    let p = animateValueAsState(Float(visible ? 1 : 0), converter: .float, animationSpec: tween(durationMillis: 230, easing: EaseInOut), file: file, line: line, column: column)
    let panel = dark ? Color(25 / 255, 25 / 255, 25 / 255) : Color(250 / 255, 250 / 255, 250 / 255)
    Box(modifier.fillMaxSize().background(Mac.ground(dark))) {
        Box(Modifier.fillMaxSize().layout { m, c in
            let x = width * CGFloat(p.value), q = m.measure(Constraints(minW: max(0, c.maxW - x), maxW: max(0, c.maxW - x), minH: c.maxH, maxH: c.maxH))
            return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in q.placeRelative(x: x, y: 0) }
        }) {
            CompositionLocalProvider(LocalMacSplit.provides(right)) { NavigationStack(root: detail) }
        }
        // Beside the window while hidden, with its shadow.
        let slide = Modifier.graphicsLayer { $0.translationX = -(width + 30) * CGFloat(1 - p.value) }
        let side = flat
            ? Modifier.fillMaxHeight().width(width).then(slide).background(panel)
                .drawWithContent { s in s.drawContent(); s.drawRect(edge, topLeft: CGPoint(x: s.size.width - 0.5, y: 0), size: CGSize(width: 0.5, height: s.size.height)) }
                .windowInsetsPadding(WindowInsets.systemBars)
            : Modifier.fillMaxHeight().windowInsetsPadding(WindowInsets.systemBars).padding(start: 8, top: 8, bottom: 8).width(width - 8).then(slide)
                .shadow(14, shape: shape, color: Color(0, 0, 0, 0.42)).background(panel, shape: shape).clip(shape)
                .border(0.5, dark ? Color(1, 1, 1, 0.14) : Color(1, 1, 1), shape: shape)
        Box(side) {
            CompositionLocalProvider(LocalMacSplit.provides(left), LocalMacPageGround.provides(panel), LocalStatusBarCleared.provides(true), LocalSheetBarInset.provides(0)) {
                NavigationStack(root: sidebar)
                Box(Modifier.fillMaxWidth().padding(top: flat ? 8 : 0, end: flat ? 8 : 5), contentAlignment: .topEnd) { MacSidebarButton(left) }
            }
        }
    }
}
#endif
