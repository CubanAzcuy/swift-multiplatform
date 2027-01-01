#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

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
    __consuming func macToolGlass(_ shape: Shape, pressable: Bool = true, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        if LocalMacSheet.current { return self }        // straight on the window's sheet
        guard Mac.is27 else { return glassEffect(shape, interactive: false, tone: nil, bar: true) }
        let dark = LocalColorScheme.current.isDark
        guard pressable else { return macGlass(.regular, in: shape, dark: dark) }
        return macPressable(shape, file: file, line: line, column: column) { $0.macGlass(.regular, in: shape, dark: dark) }
    }
    /// Glass that grows a little when pressed, with the light under the pointer. AppKit does this in a toolbar only; ours do everywhere, as on iPhone and iPad.
    __consuming func macPressable(_ shape: Shape, spot: Bool = false, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, glass: (Modifier) -> Modifier) -> Modifier {
        let scope = rememberCoroutineScope(file: file, line: line, column: column)
        let state = remember(file: file, line: line, column: column) { InteractiveGlassState(config: MacToolPress.config) }
        state.scope = scope
        return glass(graphicsLayer { state.applyTransform(to: &$0) })
            .drawBehind { s in
                state.size = s.size
                let strength = state.pressAnim.asState.value, at = state.touch.value
                guard strength > 0.005 else { return }
                let r = MacToolPress.reach
                s.drawRoundRect(.radialGradient(colorStops: MacToolPress.stops(strength, spot: spot), center: at, radius: r),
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
/// `NavigationStack`, `TabView` and `NavigationSplitView` do this themselves. An app with a bar of its own calls it beside that bar: without it the title bar takes
/// every click there. Controls up to 50 points high get theirs; a press on anything else moves the window. The page has to begin at the window's top edge,
/// and the bar leaves `macWindowButtons` free at its start. Does nothing on an iPhone or iPad.
public func MacTitlebar(_ on: Bool = true, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    #if targetEnvironment(macCatalyst)
    guard let view = LocalView.current as? ComposeView else { return }
    DisposableEffect(on, ObjectIdentifier(view), file: file, line: line, column: column) { [weak view] in
        guard on else { return {} }
        MainActor.assumeIsolated { if let view { MacWindowChrome.of(view).claimTitlebar(1) } }
        return { MainActor.assumeIsolated { if let view { MacWindowChrome.of(view).claimTitlebar(-1) } } }
    }
    #endif
}
/// The room the window's three buttons take at the start of a toolbar that begins at the window's edge; 0 without `MacTitlebar` and in full screen, where
/// there are none. Read it in a composable.
public var macWindowButtons: CGFloat {
    #if targetEnvironment(macCatalyst)
    guard let view = LocalView.current as? ComposeView else { return 0 }
    return MainActor.assumeIsolated { MacWindowChrome.of(view).windowButtons.value }
    #else
    0
    #endif
}

#if targetEnvironment(macCatalyst)
/// The window's title bar while a page draws its own (`MacTitlebar`), and the see-through sheet behind the window. The view
/// gets one the first time a page asks.
@MainActor final class MacWindowChrome: ComposeWindowChrome {
    private unowned let view: ComposeView
    var titlebarClaims = 0, ownsTitlebar = false, keptTitle: UITitlebarTitleVisibility?, keptAutoHide = false
    let windowButtons = mutableStateOf(CGFloat(0))
    var sceneGeometry: NSKeyValueObservation?
    /// The window behind is a see-through sheet (`NavigationSplitViewStyle.window`): how many ask for it, and what it takes to undo it.
    var sheetClaims = 0, windowSheet: WindowSheet?, sheetRetry = false
    let seesThroughState = mutableStateOf(false)

    private init(_ view: ComposeView) { self.view = view }

    static func of(_ view: ComposeView) -> MacWindowChrome {
        if let chrome = view.windowChrome as? MacWindowChrome { return chrome }
        let chrome = MacWindowChrome(view)
        view.windowChrome = chrome
        if let window = view.window, !view.manualFrames { view.windowObservers += chrome.attached(to: window.windowScene) }
        return chrome
    }

    func claimTitlebar(_ n: Int) {
        let before = titlebarClaims
        titlebarClaims += n
        guard (before > 0) != (titlebarClaims > 0) else { return }
        _ = placeTitlebar(); view.updateSafeArea()
    }
    /// At the window's top the view takes the title bar's place; anywhere else it leaves it alone.
    func placeTitlebar() -> Bool {
        guard let window = view.window, let scene = window.windowScene, let bar = scene.titlebar else { return ownsTitlebar }
        let at = view.convert(view.bounds, to: nil), mine = titlebarClaims > 0 && at.minY < 1
        if mine, !ownsTitlebar {
            ownsTitlebar = true
            keptTitle = bar.titleVisibility
            bar.titleVisibility = .hidden
            MacTitlebarClicks.shared.add(view)
            bar.toolbarStyle = .unified
            // In full screen AppKit would keep the empty toolbar as a strip of its own over the page's bar.
            keptAutoHide = bar.autoHidesToolbarInFullScreen
            bar.autoHidesToolbarInFullScreen = true
            if bar.toolbar == nil { let t = NSToolbar(identifier: "SwiftMultiplatform"); t.displayMode = .iconOnly; bar.toolbar = t; bar.separatorStyle = .none }
            MacTitlebarClicks.shared.moves(bar.toolbar, itself: false)
        } else if !mine, ownsTitlebar {
            ownsTitlebar = false
            MacTitlebarClicks.shared.moves(bar.toolbar, itself: true)
            bar.titleVisibility = keptTitle ?? .visible
            bar.autoHidesToolbarInFullScreen = keptAutoHide
            if bar.toolbar?.identifier == "SwiftMultiplatform" { bar.toolbar = nil }
        }
        // A sidebar of the app's own may stand under them: the page begins beside it.
        // In full screen the buttons are gone.
        let start = at.minX + view.safeAreaInsets.left, room = mine && !scene.isFullScreen ? max(0, 84 - start) : 0
        if windowButtons.value != room { windowButtons.value = room }
        placeSheet()
        return ownsTitlebar
    }

    /// Full screen changes nothing that would place the title bar again. The scene's geometry (documented as observable) changes on the way in and out,
    /// but may do so before `isFullScreen` does; AppKit's notifications (not linked on Catalyst: by name) come when the window has arrived. Both, one turn
    /// later, so that the scene has taken in the whole change.
    func attached(to scene: UIWindowScene?) -> [NSObjectProtocol] {
        let place: @Sendable () -> Void = { [weak view = self.view] in DispatchQueue.main.async { view?.updateSafeArea() } }
        sceneGeometry = scene?.observe(\.effectiveGeometry) { _, _ in place() }
        return ["NSWindowDidEnterFullScreenNotification", "NSWindowDidExitFullScreenNotification"].map {
            NotificationCenter.default.addObserver(forName: Notification.Name($0), object: nil, queue: .main) { _ in place() }
        }
    }
    func detached() { sceneGeometry = nil }

    func claimSheet(_ n: Int) { sheetClaims += n; placeSheet() }
    /// Only a view that has the window's title bar has the window to itself.
    func placeSheet() {
        let on = sheetClaims > 0 && ownsTitlebar
        guard on != (windowSheet != nil) else { return }
        if on, let window = view.window, let sheet = WindowSheet(of: window, toolbar: window.windowScene?.titlebar?.toolbar, view: view) {
            windowSheet = sheet
            view.seesThrough = true; seesThroughState.value = true
        } else if !on {
            windowSheet?.remove()
            windowSheet = nil
            view.seesThrough = false; seesThroughState.value = false
        } else if on, !sheetRetry {
            // The window gets its toolbar a moment later. One look ahead at a time, however often this is called.
            sheetRetry = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.sheetRetry = false; self?.placeSheet() }
        }
    }
}

/// AppKit's material behind the whole window, blurring what is behind it. AppKit itself makes it solid with Reduce Transparency and duller in a window that isn't active.
@MainActor final class WindowSheet {
    private let window: NSObject, effect: NSObject, wasOpaque: Any?, wasColor: Any?
    private var cleared: [(UIView, UIColor?)] = []

    init?(of uiWindow: UIWindow, toolbar: NSToolbar?, view: UIView) {
        guard let toolbar, let app = NSClassFromString("NSApplication")?.value(forKey: "sharedApplication") as? NSObject,
              let w = (app.value(forKey: "windows") as? [NSObject] ?? []).first(where: { $0.value(forKey: "toolbar") as? NSObject === toolbar }),
              let content = w.value(forKey: "contentView") as? NSObject, let bounds = content.value(forKey: "bounds"),
              let color = NSClassFromString("NSColor") as? NSObject.Type, let kind = NSClassFromString("NSVisualEffectView") as? NSObject.Type else { return nil }
        window = w; effect = kind.init()
        wasOpaque = w.value(forKey: "opaque"); wasColor = w.value(forKey: "backgroundColor")
        w.setValue(false, forKey: "opaque")
        w.setValue(color.value(forKey: "clearColor"), forKey: "backgroundColor")
        effect.setValue(21, forKey: "material")          // underWindowBackground
        effect.setValue(0, forKey: "blendingMode")       // behindWindow
        effect.setValue(0, forKey: "state")              // followsWindowActiveState
        effect.setValue(bounds, forKey: "frame")
        effect.setValue(2 | 16, forKey: "autoresizingMask")
        let add = NSSelectorFromString("addSubview:positioned:relativeTo:")
        typealias Add = @convention(c) (AnyObject, Selector, AnyObject, Int, AnyObject?) -> Void
        unsafeBitCast(content.method(for: add), to: Add.self)(content, add, effect, -1, nil)      // below everything else
        var v: UIView? = view
        while let u = v { cleared.append((u, u.backgroundColor)); u.backgroundColor = .clear; v = u.superview }
    }
    func remove() {
        effect.perform(NSSelectorFromString("removeFromSuperview"))
        window.setValue(wasOpaque, forKey: "opaque")
        window.setValue(wasColor, forKey: "backgroundColor")
        for (v, c) in cleared { v.backgroundColor = c }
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
              views.allObjects.contains(where: { Self.owns($0) }) else { return }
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
        for view in views.allObjects where Self.owns(view) && view.traitCollection.activeAppearance == .active {
            guard let own = view.window else { continue }
            let k = own.bounds.width / size.width       // an app in the iPad's scale counts in larger points
            guard abs(own.bounds.height - size.height * k) < 2 else { continue }
            if view.takesTitlebarClick(at: view.convert(CGPoint(x: p.x * k, y: (size.height - p.y) * k), from: nil)) { return self.hit(content, p) }
        }
        return nil
    }
    private static func owns(_ view: ComposeView) -> Bool { (view.windowChrome as? MacWindowChrome)?.ownsTitlebar == true }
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
            let p = m.measure(Constraints(minW: c.maxW, maxW: c.maxW, minH: max(0, c.maxH - top), maxH: max(0, c.maxH - top)))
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
    /// The columns lie on the window's see-through sheet (`NavigationSplitViewStyle.window`).
    var onSheet = false
    var visibility: Binding<NavigationSplitViewVisibility>       // the caller's latest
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
    let glass = !split.onSheet && (!split.isSidebar || Mac.is27), dark = LocalColorScheme.current.isDark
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
    left.visibility = b; right.visibility = b
    let rtl = LocalLayoutDirection.current == .rtl
    let p = animateValueAsState(Float(visible ? 1 : 0), converter: .float, animationSpec: tween(durationMillis: 230, easing: EaseInOut), file: file, line: line, column: column)
    let panel = dark ? Color(25 / 255, 25 / 255, 25 / 255) : Color(250 / 255, 250 / 255, 250 / 255)
    Box(modifier.fillMaxSize().background(Mac.ground(dark))) {
        Box(Modifier.fillMaxSize().layout { m, c in
            let x = width * CGFloat(p.value), q = m.measure(Constraints(minW: max(0, c.maxW - x), maxW: max(0, c.maxW - x), minH: c.maxH, maxH: c.maxH))
            return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in q.placeRelative(x: x, y: 0) }
        }) {
            CompositionLocalProvider(LocalMacSplit.provides(right)) { ColumnStack(root: detail) }
        }
        // Beside the window while hidden, with its shadow.
        let slide = Modifier.graphicsLayer { $0.translationX = (rtl ? 1 : -1) * (width + 30) * CGFloat(1 - p.value) }
        let side = flat
            ? Modifier.fillMaxHeight().width(width).then(slide).background(panel)
                .drawWithContent { s in s.drawContent(); s.drawRect(edge, topLeft: CGPoint(x: rtl ? 0 : s.size.width - 0.5, y: 0), size: CGSize(width: 0.5, height: s.size.height)) }
                .windowInsetsPadding(WindowInsets.systemBars)
            : Modifier.fillMaxHeight().windowInsetsPadding(WindowInsets.systemBars).padding(start: 8, top: 8, bottom: 8).width(width - 8).then(slide)
                .shadow(14, shape: shape, color: Color(0, 0, 0, 0.42)).background(panel, shape: shape).clip(shape)
                .border(0.5, dark ? Color(1, 1, 1, 0.14) : Color(1, 1, 1), shape: shape)
        // Once it is fully out it isn't placed, so that keys and VoiceOver can't reach it.
        Box(Modifier.layout { m, c in
            let q = m.measure(c)
            return SwiftMultiplatform.layout(q.width, q.height) { _ in if p.value > 0 { q.placeRelative(x: 0, y: 0) } }
        }.then(side)) {
            CompositionLocalProvider(LocalMacSplit.provides(left), LocalMacPageGround.provides(panel), LocalStatusBarCleared.provides(true), LocalSheetBarInset.provides(0)) {
                ColumnStack(root: sidebar)
                Box(Modifier.fillMaxWidth().padding(top: flat ? 8 : 0, end: flat ? 8 : 5), contentAlignment: .topEnd) { MacSidebarButton(left) }
            }
        }
    }
}

/// Of `NavigationSplitViewStyle.window`, measured on such a window (dark, macOS 27, 2 pixels per point).
enum MacWindowSheet {
    /// Between the panel and the window's edges; the panel's corners share the window's centre.
    static let margin: CGFloat = 8, radius: CGFloat = 10
    /// The least width beside the sidebar; in a narrower window there is one column.
    static let detail: CGFloat = 320
    /// Over AppKit's material, which is lighter than the panel in the dark.
    static func tint(_ dark: Bool) -> Color { dark ? Color(0, 0, 0, 0.35) : Color(1, 1, 1, 0.2) }
    /// Where the window doesn't show through.
    static func solid(_ dark: Bool) -> Color { dark ? Color(24 / 255, 24 / 255, 26 / 255) : Color(236 / 255, 236 / 255, 238 / 255) }
    /// The selected row: a capsule with a thin light edge.
    static func selection(_ s: DrawScope, _ box: CGRect, _ dark: Bool) {
        s.drawRoundRect(Mac.ink(dark, dark ? 0.09 : 0.08), topLeft: box.origin, size: box.size, cornerRadius: box.height / 2)
        let edge = box.insetBy(dx: 0.25, dy: 0.25)
        s.drawInnerStroke(dark ? Color(1, 1, 1, 0.14) : Color(0, 0, 0, 0.05), topLeft: edge.origin, size: edge.size, cornerRadius: edge.height / 2, width: 0.5)
    }
    /// The panel: a dark line around it, a light one just inside, brightest above.
    static func panel(_ s: ContentDrawScope, _ box: CGRect, _ ground: Color, _ dark: Bool) {
        let line = box.insetBy(dx: -0.5, dy: -0.5)
        s.drawInnerStroke(Color(0, 0, 0, dark ? 0.6 : 0.1), topLeft: line.origin, size: line.size, cornerRadius: radius + 0.5, width: 1)
        s.drawRoundRect(ground, topLeft: box.origin, size: box.size, cornerRadius: radius)
        s.drawContent()
        let light = box.insetBy(dx: 0.25, dy: 0.25)
        s.drawInnerStroke(.verticalGradient([Color(1, 1, 1, dark ? 0.15 : 0.9), Color(1, 1, 1, dark ? 0.07 : 0.6)], startY: box.minY, endY: box.minY + 24),
                        topLeft: light.origin, size: light.size, cornerRadius: radius, width: 0.5)
    }
}
/// The page under this lies on the window's sheet.
let LocalMacSheet = staticCompositionLocalOf { false }

/// `NavigationSplitViewStyle.window`: the window is one see-through sheet with the sidebar straight on it, and the detail is a rounded panel 8 pt in from the
/// window's edges. Without the sidebar the panel fills the window, the title bar's buttons on it.
func MacSheetSplitView(visibility b: Binding<NavigationSplitViewVisibility>, width: CGFloat, modifier: Modifier, file: StaticString, line: UInt, column: UInt,
                       sidebar: @escaping () -> Void, detail: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, visible = b.wrappedValue != .detailOnly, ground = Mac.ground(dark)
    let left = remember(file: file, line: line, column: column) { MacSplit(isSidebar: true, visibility: b) }
    let right = remember(file: file, line: line, column: column) { MacSplit(isSidebar: false, visibility: b) }
    left.onSheet = true; right.onSheet = true
    left.visibility = b; right.visibility = b
    let p = animateValueAsState(Float(visible ? 1 : 0), converter: .float, animationSpec: tween(durationMillis: 230, easing: EaseInOut), file: file, line: line, column: column)
    #if targetEnvironment(macCatalyst)
    let view = LocalView.current as? ComposeView, through = MainActor.assumeIsolated { view.map { MacWindowChrome.of($0).seesThroughState.value } == true }
    DisposableEffect(view.map { ObjectIdentifier($0) }, file: file, line: line, column: column) { [weak view] in
        MainActor.assumeIsolated { if let view { MacWindowChrome.of(view).claimSheet(1) } }
        return { MainActor.assumeIsolated { if let view { MacWindowChrome.of(view).claimSheet(-1) } } }
    }
    #else
    let through = false
    #endif
    MacTitlebar(true)
    let sheet = through ? MacWindowSheet.tint(dark) : MacWindowSheet.solid(dark)
    Layout(modifier.fillMaxSize().background(sheet), content: {
        Box(Modifier.fillMaxSize().clipToBounds().graphicsLayer { $0.alpha = CGFloat(p.value); $0.compositingStrategy = .modulateAlpha }) {
            CompositionLocalProvider(LocalMacSplit.provides(left), LocalMacSheet.provides(true), LocalMacPageGround.provides(Color(0, 0, 0, 0))) {
                ColumnStack(root: sidebar)
            }
        }
        // The page begins at the window's edge, above the panel, so that its bar stands in the title bar's row.
        Box(Modifier.fillMaxSize().drawWithContent { s in MacWindowSheet.panel(s, CGRect(origin: .zero, size: s.size), ground, dark) }.clip(.rounded(MacWindowSheet.radius))
                .layout { m, c in
                    let up = MacWindowSheet.margin, q = m.measure(.fixed(width: c.maxW, height: c.maxH + up))
                    return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in q.placeRelative(x: 0, y: -up) }
                }) {
            CompositionLocalProvider(LocalMacSplit.provides(right)) { ColumnStack(root: detail) }
        }
    }) { m, c in
        let one = c.maxW < width + MacWindowSheet.detail, k = CGFloat(p.value), gap = MacWindowSheet.margin, h = c.maxH
        let side = one ? c.maxW : width, x = gap + (side - gap) * k
        // One column: the panel goes out at the side as it is, instead of getting narrow.
        let w = max(0, one ? c.maxW - 2 * gap : c.maxW - gap - x)
        let l = m[0].measure(.fixed(width: side, height: h)), r = m[1].measure(.fixed(width: w, height: max(0, h - 2 * gap)))
        return layout(c.maxW, h) { _ in
            if k > 0 { l.placeRelative(x: (k - 1) * 30, y: 0) }
            if !one || k < 1 { r.placeRelative(x: x, y: gap) }
        }
    }
}
#endif
