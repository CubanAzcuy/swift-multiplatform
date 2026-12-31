#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// SwiftUI's toolbar content for iOS 26: `ToolbarItem`, `ToolbarItemGroup`, `ToolbarSpacer`, `DefaultToolbarItem`, called
// from inside a page. Items next to each other share one glass capsule; a spacer starts a new one.

/// SwiftUI's `ToolbarItemPlacement` (the placements this port lays out).
/// `.primaryAction` is the trailing side; `.secondaryAction` items wait in a menu behind an ellipsis there; `.principal` stands
/// in the title's place.
public enum ToolbarPlacement: Hashable { case topBarLeading, topBarTrailing, bottomBar, keyboard, primaryAction, secondaryAction, principal }

/// SwiftUI's `Visibility`.
public enum Visibility { case automatic, visible, hidden }

/// SwiftUI's `SpacerSizing`.
public enum SpacerSizing { case fixed, flexible }

/// SwiftUI's `ToolbarDefaultItemKind`: `.search` is the page's `Searchable` field.
public enum ToolbarDefaultItemKind { case search }

struct ToolbarEntry {
    enum Kind { case items(() -> Void), bare(() -> Void), prominent(() -> Void), search, spacer(SpacerSizing) }
    let key: Int
    var kind: Kind

    /// Runs of items that share a capsule, with the spacers between them.
    /// `prominent` is an item on its own: tinted glass, or none (`bare`).
    enum Part { case group([() -> Void]), prominent(() -> Void, bare: Bool), search, spacer(SpacerSizing) }
    static func parts(_ entries: [ToolbarEntry]) -> [Part] {
        var out: [Part] = []
        for e in entries {
            switch e.kind {
            case let .items(c):
                if case let .group(g)? = out.last { out[out.count - 1] = .group(g + [c]) } else { out.append(.group([c])) }
            case let .prominent(c): out.append(.prominent(c, bare: false))
            case let .bare(c): out.append(.prominent(c, bare: true))
            case .search: out.append(.search)
            case let .spacer(s): out.append(.spacer(s))
            }
        }
        return out
    }
}

/// The toolbar entries of one page and placement, in the order they were composed.
final class ToolbarEntries {
    let version = mutableStateOf(0)
    private(set) var list: [ToolbarEntry] = []
    /// Items that are new in this pass of the composition: they go before the next known one composed after them.
    private var fresh: [Int] = []
    func upsert(_ e: ToolbarEntry) {
        if let i = list.firstIndex(where: { $0.key == e.key }) {
            list[i] = e
            if !fresh.isEmpty, !fresh.contains(e.key) {
                let moved = list.filter { fresh.contains($0.key) }
                list.removeAll { fresh.contains($0.key) }
                list.insert(contentsOf: moved, at: list.firstIndex { $0.key == e.key } ?? list.count)
            }
            fresh = []
        } else {
            list.append(e)
            // The side effects of one pass run together, before this.
            if fresh.isEmpty { DispatchQueue.main.async { [weak self] in self?.fresh = [] } }
            fresh.append(e.key)
        }
        changed()
    }
    func remove(_ key: Int) { list.removeAll { $0.key == key }; changed() }
    var onChange: (() -> Void)?
    /// Changes only between none and some, unlike `version`: the page reads it.
    let hasItems = mutableStateOf(false)
    private func changed() {
        version.value += 1
        if hasItems.value == list.isEmpty { hasItems.value = !list.isEmpty }
        onChange?()
    }
}

private func register(_ placement: ToolbarPlacement, _ kind: ToolbarEntry.Kind, _ file: StaticString, _ line: UInt, _ column: UInt) {
    guard let page = declaringPage else { return }
    let entries = page.toolbar(placement)
    if placement == .bottomBar, entries.onChange == nil {
        // Lists keep their last rows above the toolbar.
        entries.onChange = { [weak page, unowned entries] in
            let h: CGFloat = entries.list.isEmpty ? 0 : 56
            if let page, page.bottomToolbarHeight.value != h { page.bottomToolbarHeight.value = h }
        }
    }
    // The compound key tells items of a loop apart.
    let key = Composer.current.map { siteKey(file, line, column) ^ Int(truncatingIfNeeded: $0.currentCompositeKeyHash) } ?? siteKey(file, line, column)
    SideEffect { entries.upsert(ToolbarEntry(key: key, kind: kind)) }
    // An item that changes its placement leaves the old one.
    DisposableEffect(key, placement, file: file, line: line, column: column) { { entries.remove(key) } }
}

/// SwiftUI's `ToolbarItem(placement:) { … }`. `prominent`: tinted glass of its own (`.buttonStyle(.glassProminent)`, Done).
/// `sharedBackgroundVisibility: .hidden`: no glass behind the item.
public func ToolbarItem(placement: ToolbarPlacement, prominent: Bool = false, sharedBackgroundVisibility: Visibility = .automatic,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ content: @escaping () -> Void) {
    if placement == .keyboard { return KeyboardToolbar(content) }
    register(placement == .primaryAction ? .topBarTrailing : placement,
             prominent ? .prominent(content) : sharedBackgroundVisibility == .hidden ? .bare(content) : .items(content), file, line, column)
}

/// SwiftUI's `ToolbarItemGroup(placement:) { … }`.
public func ToolbarItemGroup(placement: ToolbarPlacement, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             _ content: @escaping () -> Void) {
    ToolbarItem(placement: placement, file: file, line: line, column: column, content)
}

/// SwiftUI's `ToolbarSpacer(_:placement:)`: splits the glass; `.flexible` pushes the sides apart.
public func ToolbarSpacer(_ sizing: SpacerSizing = .flexible, placement: ToolbarPlacement,
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    register(placement, .spacer(sizing), file, line, column)
}

/// SwiftUI's `DefaultToolbarItem(kind: .search, placement: .bottomBar)`: moves the page's search field into the bottom bar.
public func DefaultToolbarItem(kind: ToolbarDefaultItemKind, placement: ToolbarPlacement,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    guard placement == .bottomBar, let page = declaringPage else { return }
    SideEffect { if !page.searchInToolbar.value { page.searchInToolbar.value = true } }
    register(placement, .search, file, line, column)
}

/// How `ToolbarButton` draws: on its own glass, or flat inside a capsule it shares.
enum ToolbarButtonLook { case own, shared, prominent }
/// A bar's glass capsule, which a menu inside it turns into its own glass.
final class BarMenuHost {
    let anchor = NodeAnchor()
    let motion = mutableStateOf(Optional<MenuMotion>.none)
    /// The capsule is gone while its menu is there, and is back as the menu's glass reaches its shape.
    var alpha: CGFloat {
        guard let m = motion.value, m.composed.value else { return 1 }
        return m.closing.value ? max(0, 1 - 5 * CGFloat(m.size.asState.value)) : 0
    }
}
let LocalBarMenuHost = staticCompositionLocalOf { Optional<BarMenuHost>.none }

private func BarGroup(_ items: [() -> Void], height h: CGFloat, ends: CGFloat) {
    if Mac.isOn { return MacToolbarGroup { for (n, item) in items.enumerated() { key(n) { item() } } } }
    let host = remember { BarMenuHost() }
    Row(Modifier.height(h).then(NodeAnchor.Element(anchor: host.anchor))
            // A layer of its own would cut the glass's shadow to a rectangle.
            .graphicsLayer { $0.alpha = host.alpha; $0.compositingStrategy = .modulateAlpha }
            .glassEffect(.capsule, interactive: true, tone: nil, bar: true).toolbarGroupEnds(ends, min: h),
        spacing: 0, verticalAlignment: .center) {
        CompositionLocalProvider(LocalToolbarButtonLook.provides(.shared), LocalBarMenuHost.provides(host)) {
            for (n, item) in items.enumerated() { key(n) { item() } }
        }
    }
}

let LocalToolbarButtonLook = staticCompositionLocalOf { ToolbarButtonLook.own }

/// The glass parts of one bar (measured on SwiftUI, iOS 26.5): capsules 44 pt high at the top and 48 pt at the bottom,
/// 12 and 8 pt apart, an item every 55 pt.
func ToolbarParts(_ page: NavigationPage, _ placement: ToolbarPlacement) {
    let glass = CupertinoMetrics.isGlass, bottom = placement == .bottomBar
    let h: CGFloat = Mac.isOn ? MacToolbar.item : bottom ? 48 : 44
    let tint = currentTint
    var list = page.toolbar(placement).list
    // The ellipsis of the secondary actions shares the trailing items' glass.
    if placement == .topBarTrailing, !page.toolbar(.secondaryAction).list.isEmpty {
        list.append(ToolbarEntry(key: 0, kind: .items({ SecondaryActions(page) })))
    }
    let parts = ToolbarEntry.parts(list)
    // A bottom bar without a flexible part has its items in the middle.
    let centered = bottom && glass && !parts.contains { switch $0 { case .search, .spacer(.flexible): return true; default: return false } }
    if centered { Box(Modifier.weight(1)) {} }
    // A phone's bottom bar with its search field in use: the field and an X, the other items gone (SwiftUI, iOS 26.5).
    let inSearch = bottom && !Pad.isWide && page.searchInToolbar.value && page.searching.value
    for (i, part) in parts.enumerated() {
        if inSearch, case .search = part {} else if inSearch { continue }
        key(i) {
            switch part {
            case let .group(items):
                if glass {
                    BarGroup(items, height: h, ends: bottom ? 2 : 4)
                } else {
                    Row(Modifier.height(h), spacing: 16, verticalAlignment: .center) {
                        CompositionLocalProvider(LocalToolbarButtonLook.provides(.own)) {
                            for (n, item) in items.enumerated() { key(n) { item() } }
                        }
                    }
                }
            case let .prominent(item, false):
                Box(glass ? Modifier.height(h).glassEffect(.capsule, tint: tint, prominent: true, interactive: true) : .height(h), contentAlignment: .center) {
                    CompositionLocalProvider(LocalToolbarButtonLook.provides(glass ? .prominent : .own)) { item() }
                }
            case let .prominent(item, true):
                // Measured: the symbol's frame is 36.5 wide and 44 high, with no glass.
                Row(Modifier.padding(end: glass ? 4 : 0).height(h).toolbarGroupEnds(12, min: 36), verticalAlignment: .center) {
                    CompositionLocalProvider(LocalToolbarButtonLook.provides(glass ? .shared : .own)) { item() }
                }
            case .search:
                ToolbarSearchField(page, height: h, glass: glass)
            case let .spacer(size):
                // Next to the search field, which takes the free width itself, a flexible spacer is only the gap.
                let searchHere = parts.contains { if case .search = $0 { return true } else { return false } }
                if size == .flexible, !searchHere { Box(Modifier.weight(1)) {} }
            }
        }
    }
    if centered { Box(Modifier.weight(1)) {} }
    if bottom, !Pad.isWide, page.searchInToolbar.value { SearchCloseButton(page) }
}

/// The page's search field in a bottom bar, as wide as there is room.
func ToolbarSearchField(_ page: NavigationPage, height: CGFloat, glass: Bool) {
    Box(Modifier.weight(1).height(height).then(glass ? Modifier.empty.glassEffect(.capsule, interactive: true, tone: nil, bar: true) : .empty), contentAlignment: .centerStart) {
        CompositionLocalProvider(LocalSearchOnGlass.provides(glass)) {
            PageSlot(page.search, [LocalColorScheme.current]) { search in search() }
        }
    }
}

/// The `ToolbarButton`s of the secondary actions, as menu entries. They register instead of drawing.
final class ToolbarMenuCollector {
    struct Entry: Equatable { let key: Int; var title: String, systemImage: String?, role: ButtonRole?, enabled: Bool }
    let entries = mutableStateOf([Entry]())
    private var actions: [Int: () -> Void] = [:]
    func upsert(_ e: Entry, _ action: @escaping () -> Void) {
        actions[e.key] = action
        var all = entries.value
        if let i = all.firstIndex(where: { $0.key == e.key }) { if all[i] == e { return }; all[i] = e } else { all.append(e) }
        entries.value = all
    }
    func remove(_ key: Int) { actions[key] = nil; entries.value.removeAll { $0.key == key } }
    var items: [MenuItem] {
        entries.value.map { e in MenuItem(e.title, systemImage: e.systemImage, role: e.role, isDisabled: !e.enabled) { [weak self] in self?.actions[e.key]?() } }
    }
}
let LocalToolbarMenu = staticCompositionLocalOf { Optional<ToolbarMenuCollector>.none }

/// The round ellipsis button and its menu.
private func SecondaryActions(_ page: NavigationPage) {
    let collector = remember { ToolbarMenuCollector() }
    let look = LocalToolbarButtonLook.current
    CompositionLocalProvider(LocalToolbarMenu.provides(collector)) { SecondaryActionContents(page) }
    SecondaryActionMenu(collector, look: look)
}

private func SecondaryActionContents(_ page: NavigationPage) {
    restartable(siteKey(#fileID, #line, #column), [ObjectIdentifier(page) as Any]) {
        let entries = page.toolbar(.secondaryAction)
        _ = entries.version.value
        Box(Modifier.layout { _, _ in layout(0, 0) { _ in } }) {
            for (i, e) in entries.list.enumerated() {
                key(i) { if case let .items(c) = e.kind { c() } else if case let .bare(c) = e.kind { c() } }
            }
        }
    }
}

private func SecondaryActionMenu(_ collector: ToolbarMenuCollector, look: ToolbarButtonLook) {
    restartable(siteKey(#fileID, #line, #column), [ObjectIdentifier(collector) as Any, look, LocalColorScheme.current.isDark]) {
        let shared = look == .shared, up = ToolbarGroupMetrics.capCentering("ellipsis")
        Menu(items: collector.items, modifier: shared ? Modifier.fillMaxHeight() : .empty) {
            Box(shared ? Modifier.fillMaxHeight().padding(horizontal: ToolbarGroupMetrics.itemPadding) : Modifier.padding(vertical: 8), contentAlignment: .center) {
                Icon(systemName: "ellipsis", contentDescription: "More", modifier: Modifier.offset(y: up), pointSize: 17, weight: .medium, scale: .large,
                     tint: shared ? GlassInk.label(LocalColorScheme.current.isDark, symbol: true) : currentTint)
            }
        }
    }
}

/// SwiftUI's `.toolbarTitleMenu { Button … }`: a chevron beside the inline title, which opens the menu.
public func ToolbarTitleMenu(items: [MenuItem]) {
    guard let page = declaringPage else { return }
    SideEffect {
        page.titleMenu.value = items
        if page.hasTitleMenu.value == items.isEmpty { page.hasTitleMenu.value = !items.isEmpty }
    }
    DisposableEffect(page.id) { { page.titleMenu.value = []; page.hasTitleMenu.value = false } }
}

/// Measured on iOS 26.5: a 17.5 pt circle 7.5 pt after the title, secondary fill and secondary label.
func TitleMenuButton(_ page: NavigationPage, title: String) {
    restartable(siteKey(#fileID, #line, #column), [ObjectIdentifier(page) as Any, title, LocalColorScheme.current.isDark]) {
        let colors = LocalColorScheme.current
        // The button is only as high as its title, so the menu opens there.
        Menu(items: page.titleMenu.value, modifier: .empty, enabled: true, buttonPadding: -11.5, inBar: true, file: #fileID, line: #line, column: #column) {
            Row(Modifier.height(44).semantics(mergeDescendants: true) { $0.contentDescription = "\(title), Actions Menu" }, horizontalArrangement: .exactly(7.5), verticalAlignment: .center) {
                Text(title, modifier: Modifier.widthIn(max: 240), style: TextStyle(size: BarText.size), fontWeight: .semiBold, color: colors.label, overflow: .ellipsis, maxLines: 1)
                Box(Modifier.size(17.5).background(colors.secondaryFill, shape: .circle), contentAlignment: .center) {
                    Icon(systemName: "chevron.down", contentDescription: nil, modifier: Modifier.offset(y: 0.5), pointSize: 9, weight: .bold, tint: colors.secondaryLabel)
                }
            }
        }
    }
}

/// The `.principal` items, in the title's place.
func PrincipalItems(_ page: NavigationPage) {
    let entries = page.toolbar(.principal)
    restartable(siteKey(#fileID, #line, #column), [ObjectIdentifier(page) as Any, LocalColorScheme.current.isDark]) {
        _ = entries.version.value
        Row(spacing: 8, verticalAlignment: .center) {
            for (i, e) in entries.list.enumerated() {
                key(i) { switch e.kind { case let .items(c), let .bare(c), let .prominent(c): c(); default: break } }
            }
        }
    }
}

/// SwiftUI's `ScrollEdgeEffectStyle`: how content fades out under a bar.
public enum ScrollEdgeEffectStyle: Hashable { case automatic, soft, hard }
/// SwiftUI's `VerticalEdge`.
public enum VerticalEdge: Hashable { case top, bottom }

/// SwiftUI's `.scrollEdgeEffectStyle(_:for:)`, called inside the page.
public func ScrollEdgeEffect(_ style: ScrollEdgeEffectStyle, for edge: VerticalEdge = .top) {
    guard let page = declaringPage else { return }
    let slot = edge == .top ? page.topEdge : page.bottomEdge
    SideEffect { if slot.value != style { slot.value = style } }
    DisposableEffect(page.id, edge) { { slot.value = .automatic } }
}

/// SwiftUI's `.safeAreaBar(edge:content:)`, called inside the page: a bar that lists scroll under, with the scroll edge effect.
public func SafeAreaBar(edge: VerticalEdge, content: @escaping () -> Void) {
    guard let page = declaringPage else { return }
    let slot = edge == .top ? page.safeTop : page.safeBottom
    SideEffect { slot.value = content }
    DisposableEffect(page.id, edge) {
        { slot.value = nil; if edge == .top { page.safeTopHeight.value = 0 } else { page.safeBottomHeight.value = 0 } }
    }
}

/// Measured on iOS 26.5: 30 pt between the frames of two symbols of a group, all of it tappable; the capsule's ends are closer.
enum ToolbarGroupMetrics {
    static let itemPadding: CGFloat = 15, textPadding: CGFloat = 20
    /// Symbols are 17 pt, medium, in the large scale.
    static let symbol = UIImage.SymbolConfiguration(pointSize: 17, weight: .medium, scale: .large)

    /// How far a symbol moves down (negative: up) so that its cap height is centered, as SwiftUI does, and not its box.
    static func capCentering(_ name: String, _ symbol: UIImage.SymbolConfiguration = symbol, capHeight: CGFloat = UIFont.systemFont(ofSize: 17).capHeight) -> CGFloat {
        guard let i = UIImage(systemName: name, withConfiguration: symbol),
              let baseline = i.baselineOffsetFromBottom else { return 0 }
        return baseline + capHeight / 2 - i.size.height / 2
    }
}

extension Modifier {
    /// Trims `cut` off both ends of a group, whose items bring their own padding; one symbol alone makes a circle.
    __consuming func toolbarGroupEnds(_ cut: CGFloat, min least: CGFloat) -> Modifier {
        layout { measurable, constraints in
            let p = measurable.measure(Constraints(maxW: constraints.maxW, minH: constraints.minH, maxH: constraints.maxH))
            let trimmed = p.width - 2 * cut
            let w = trimmed < least + 10 ? least : trimmed
            return SwiftMultiplatform.layout(w, p.height) { _ in p.placeRelative(x: (w - p.width) / 2, y: 0) }
        }
    }
}
#endif
