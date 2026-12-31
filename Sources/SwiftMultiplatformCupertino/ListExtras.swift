#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// Smaller parts of SwiftUI's lists: badges, the letters at the side, outlines. Measured on iOS 26.5.

/// SwiftUI's `Prominence`, for a section's header (`headerProminence`).
public enum Prominence: Equatable { case standard, increased }
/// SwiftUI's `BadgeProminence`.
public enum BadgeProminence: Equatable { case standard, increased, decreased }
/// SwiftUI's `ListSectionSpacing`.
public enum ListSectionSpacing: Hashable { case `default`, compact, custom(CGFloat) }

public extension Modifier {
    /// SwiftUI's `.badge(_:)` on a row of a list: a number at its end, none for 0. (A `ListRow` has `value:`.)
    __consuming func badge(_ count: Int, prominence: BadgeProminence = .standard) -> Modifier { badge(count == 0 ? nil : count.formatted(), prominence: prominence) }
    /// SwiftUI's `.badge(_:)` with a text.
    __consuming func badge(_ text: String?, prominence: BadgeProminence = .standard) -> Modifier {
        guard let text, !TV.isOn else { return self }
        let colors = LocalColorScheme.current, filled = prominence == .increased, typography = LocalTypography.current
        let style = Mac.isOn ? Mac.text() : filled ? typography.subheadline : typography.body
        let label = TextMeasurer().measure(text, style: style, maxLines: 1)
        // A red circle, a capsule for more than one figure.
        let height = filled ? max(24, label.size.height + 6) : label.size.height, width = filled ? max(height, label.size.width + 14) : label.size.width
        let red = colors.red, ink = filled ? Color(1, 1, 1) : colors.label.copy(alpha: 0.5), rtl = LocalLayoutDirection.current == .rtl
        return semantics { $0.stateDescription = text }.drawWithContent { s in
            s.drawContent()
            let box = CGRect(x: rtl ? 0 : s.size.width - width, y: (s.size.height - height) / 2, width: width, height: height)
            if filled { s.drawRoundRect(red, topLeft: box.origin, size: box.size, cornerRadius: height / 2) }
            s.drawText(label, color: ink, topLeft: CGPoint(x: box.midX - label.size.width / 2, y: box.midY - label.size.height / 2))
        }.layout { m, c in
            let full = c.maxW.isFinite ? c.maxW : nil
            let p = m.measure(Constraints(minW: 0, maxW: full.map { max(0, $0 - width - 8) } ?? .infinity, minH: 0, maxH: c.maxH))
            let w = full ?? p.width + 8 + width, h = max(p.height, filled ? height + 9 : height)
            return SwiftMultiplatform.layout(w, h) { _ in p.placeRelative(x: 0, y: (h - p.height) / 2) }
        }
    }
}

// MARK: - The letters at the side

/// What the sections of a list are called at its side (`Section(indexLabel:)`).
final class ListIndex {
    struct Entry: Equatable { let label: String, anchor: NodeAnchor; static func == (a: Entry, b: Entry) -> Bool { a.label == b.label && a.anchor === b.anchor } }
    let entries = mutableStateOf([Entry]())
    /// From top to bottom, whatever order the sections came in.
    var sorted: [Entry] { entries.value.sorted { ($0.anchor.frame?.minY ?? 0) < ($1.anchor.frame?.minY ?? 0) } }
}

/// The letters, 13.77 apart in the middle of the list's visible part; a finger on them takes the list along.
func ListIndexColumn(_ list: ListViewport, insets: EdgeInsets) {
    let entries = list.index.entries.value
    guard !entries.isEmpty, !Mac.isOn, !TV.isOn else { return }
    let tint = currentTint, rtl = LocalLayoutDirection.current == .rtl, step: CGFloat = 13.77, top = max(insets.top, WindowInsets.systemBars.top)
    let labels = list.index.sorted.map { TextMeasurer().measure($0.label, style: TextStyle(size: 11, role: FontRole(weight: .semiBold)), maxLines: 1) }
    func jump(_ y: CGFloat, last: Int?) -> Int {
        let sorted = list.index.sorted, i = max(0, min(sorted.count - 1, Int(y / step)))
        guard i != last, let to = sorted[i].anchor.frame, let from = list.anchor.frame else { return i }
        list.scroll.scrollTo(max(0, min(list.scroll.maxValue, CGFloat(list.scroll.value) + to.minY - from.minY - top)))
        CupertinoHaptics.selection()
        return i
    }
    Box(Modifier.fillMaxSize().padding(top: top, bottom: max(insets.bottom, 34)), contentAlignment: .centerEnd) {
        Box(Modifier.empty.size(30, step * CGFloat(entries.count)).pointerInput("list-index", entries.map(\.label), top) { s in
            try await s.awaitEachGesture { g in
                let down = try await g.awaitFirstDown()
                down.consume()
                var at = jump(down.position.y, last: nil)
                _ = try await g.drag(down.id) { c in at = jump(c.position.y, last: at); c.consume() }
            }
        }.semantics {
            $0.contentDescription = "Section index"
            $0.customActions = list.index.sorted.enumerated().map { i, e in CustomAccessibilityAction(label: e.label) { _ = jump((CGFloat(i) + 0.5) * step, last: nil); return true } }
        }.drawBehind { s in
            let x = rtl ? 7.33 : s.size.width - 7.33
            for (i, l) in labels.enumerated() {
                s.drawText(l, color: tint, topLeft: CGPoint(x: x - l.size.width / 2, y: (CGFloat(i) + 0.5) * step - l.size.height / 2))
            }
        }) {}
    }
}

// MARK: - Outlines

/// SwiftUI's `OutlineGroup(_:children:)` in a list: every element is a row, and those with children open and close them, 20 pt in.
public func OutlineGroup<T>(_ data: [T], id: @escaping (T) -> AnyHashable, children: @escaping (T) -> [T]?, content: @escaping (T) -> Void) {
    OutlineRows(data, id: id, children: children, level: 0, visible: true, content: content)
}

/// `entering`: the branch is being opened for the first time, so its rows start hidden and fold out.
private func OutlineRows<T>(_ data: [T], id: @escaping (T) -> AnyHashable, children: @escaping (T) -> [T]?, level: Int, visible: Bool, entering: Bool = false, content: @escaping (T) -> Void) {
    let pad = CupertinoMetrics.listPadding, colors = LocalColorScheme.current
    for item in data {
        key(id(item)) {
            let below = children(item), open = remember { mutableStateOf(false) }
            let turn = animateValueAsState(Float(open.value ? 90 : 0), converter: .float, animationSpec: CupertinoMotion.snappy)
            let side: CGFloat = LocalLayoutDirection.current == .rtl ? -1 : 1
            let inset = pad + 20 * CGFloat(level)
            func row() {
                ListRow(modifier: Modifier.semantics { s in
                    guard below != nil else { return }
                    s.stateDescription = open.value ? "expanded" : "collapsed"
                    if open.value { s.collapse { open.value = false; return true } } else { s.expand { open.value = true; return true } }
                }, onClick: below == nil ? nil : { open.value.toggle() }, trailing: below == nil ? nil : {
                    RowChevron(tint: colors.label, modifier: Modifier.graphicsLayer { $0.rotationZ = side * CGFloat(turn.value) })
                }) { Box(Modifier.padding(start: 20 * CGFloat(level))) { content(item) } }
            }
            // Rows of the list themselves, so that every line starts at its own text.
            if level == 0 { Box(Modifier.layoutId(ListRowInfo(fullBleed: true, separatorInset: inset)).fillMaxWidth()) { row() } }
            else {
                let shown = remember { MutableTransitionState(visible && !entering) }
                shown.targetState = visible
                AnimatedVisibility(visibleState: shown, modifier: Modifier.layoutId(ListRowInfo(fullBleed: true, separatorInset: inset)).fillMaxWidth(),
                                   enter: fadeIn(animationSpec: CupertinoMotion.snappy) + expandVertically(animationSpec: CupertinoMotion.snappy, expandFrom: .top),
                                   exit: shrinkVertically(animationSpec: CupertinoMotion.snappy, shrinkTowards: .top) + fadeOut(animationSpec: CupertinoMotion.snappy)) { _ in row() }
            }
            // A branch that was never opened is not composed: a big tree costs what of it has been seen.
            let opened = remember { Ref(false) }
            let first = open.value && !opened.value
            if open.value { opened.value = true }
            if let below, opened.value { OutlineRows(below, id: id, children: children, level: level + 1, visible: visible && open.value, entering: first, content: content) }
        }
    }
}
public func OutlineGroup<T: Identifiable>(_ data: [T], children: @escaping (T) -> [T]?, content: @escaping (T) -> Void) {
    OutlineGroup(data, id: { AnyHashable($0.id) }, children: children, content: content)
}
#endif
