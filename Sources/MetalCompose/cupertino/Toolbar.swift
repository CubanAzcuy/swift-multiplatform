#if canImport(UIKit)
import UIKit

// SwiftUI's toolbar content for iOS 26: `ToolbarItem`, `ToolbarItemGroup`, `ToolbarSpacer`, `DefaultToolbarItem`, called
// from inside a page. Items next to each other share one glass capsule; a spacer starts a new one.

/// SwiftUI's `ToolbarItemPlacement` (the placements this port lays out).
public enum ToolbarPlacement: Hashable { case topBarLeading, topBarTrailing, bottomBar, keyboard }

/// SwiftUI's `SpacerSizing`.
public enum SpacerSizing { case fixed, flexible }

/// SwiftUI's `ToolbarDefaultItemKind`: `.search` is the page's `Searchable` field.
public enum ToolbarDefaultItemKind { case search }

struct ToolbarEntry {
    enum Kind { case items(() -> Void), prominent(() -> Void), search, spacer(SpacerSizing) }
    let key: Int
    var kind: Kind

    /// Runs of items that share a capsule, with the spacers between them.
    enum Part { case group([() -> Void]), prominent(() -> Void), search, spacer(SpacerSizing) }
    static func parts(_ entries: [ToolbarEntry]) -> [Part] {
        var out: [Part] = []
        for e in entries {
            switch e.kind {
            case let .items(c):
                if case let .group(g)? = out.last { out[out.count - 1] = .group(g + [c]) } else { out.append(.group([c])) }
            case let .prominent(c): out.append(.prominent(c))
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
    func upsert(_ e: ToolbarEntry) {
        if let i = list.firstIndex(where: { $0.key == e.key }) { list[i] = e } else { list.append(e) }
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
    guard let page = LocalNavigationPage.current else { return }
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
    DisposableEffect(key, file: file, line: line, column: column) { { entries.remove(key) } }
}

/// SwiftUI's `ToolbarItem(placement:) { … }`. `prominent`: tinted glass of its own (`.buttonStyle(.glassProminent)`, Done).
public func ToolbarItem(placement: ToolbarPlacement, prominent: Bool = false,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ content: @escaping () -> Void) {
    if placement == .keyboard { return KeyboardToolbar(content) }
    register(placement, prominent ? .prominent(content) : .items(content), file, line, column)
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
    guard placement == .bottomBar, let page = LocalNavigationPage.current else { return }
    SideEffect { if !page.searchInToolbar.value { page.searchInToolbar.value = true } }
    register(placement, .search, file, line, column)
}

/// How `ToolbarButton` draws: on its own glass, or flat inside a capsule it shares.
enum ToolbarButtonLook { case own, shared, prominent }
let LocalToolbarButtonLook = staticCompositionLocalOf { ToolbarButtonLook.own }

/// The glass parts of one bar (measured on SwiftUI, iOS 26.5): capsules 44 pt high at the top and 48 pt at the bottom,
/// 12 and 8 pt apart, an item every 55 pt.
func ToolbarParts(_ page: NavigationPage, _ placement: ToolbarPlacement) {
    let glass = CupertinoMetrics.isGlass, bottom = placement == .bottomBar
    let h: CGFloat = bottom ? 48 : 44
    let tint = currentTint
    let parts = ToolbarEntry.parts(page.toolbar(placement).list)
    // A bottom bar without a flexible part has its items in the middle.
    let centered = bottom && glass && !parts.contains { switch $0 { case .search, .spacer(.flexible): return true; default: return false } }
    if centered { Box(Modifier.weight(1)) {} }
    for (i, part) in parts.enumerated() {
        key(i) {
            switch part {
            case let .group(items):
                Row((glass ? Modifier.height(h).glassEffect(.capsule, interactive: true, tone: nil, bar: true).toolbarGroupEnds(bottom ? 2 : 4, min: h) : Modifier.height(h)),
                    spacing: glass ? 0 : 16, verticalAlignment: .center) {
                    CompositionLocalProvider(LocalToolbarButtonLook.provides(glass ? .shared : .own)) {
                        for (n, item) in items.enumerated() { key(n) { item() } }
                    }
                }
            case let .prominent(item):
                Box(glass ? Modifier.height(h).glassEffect(.capsule, tint: tint, prominent: true, interactive: true) : .height(h), contentAlignment: .center) {
                    CompositionLocalProvider(LocalToolbarButtonLook.provides(glass ? .prominent : .own)) { item() }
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
}

/// The page's search field in a bottom bar, as wide as there is room.
func ToolbarSearchField(_ page: NavigationPage, height: CGFloat, glass: Bool) {
    Box(Modifier.weight(1).height(height).then(glass ? Modifier.empty.glassEffect(.capsule, interactive: true, tone: nil, bar: true) : .empty), contentAlignment: .centerStart) {
        CompositionLocalProvider(LocalSearchOnGlass.provides(glass)) {
            PageSlot(page.search, [LocalColorScheme.current]) { search in search() }
        }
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

private extension Modifier {
    /// Trims `cut` off both ends of a group, whose items bring their own padding; one symbol alone makes a circle.
    func toolbarGroupEnds(_ cut: CGFloat, min least: CGFloat) -> Modifier {
        layout { measurable, constraints in
            let p = measurable.measure(Constraints(maxW: constraints.maxW, minH: constraints.minH, maxH: constraints.maxH))
            let trimmed = p.width - 2 * cut
            let w = trimmed < least + 8 ? least : trimmed
            return MetalCompose.layout(w, p.height) { _ in p.placeRelative(x: (w - p.width) / 2, y: 0) }
        }
    }
}
#endif
