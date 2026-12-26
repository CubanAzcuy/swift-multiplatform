#if canImport(UIKit)
import UIKit

// Parts a Mac app has beside the controls: table, split views, inspector, date field and calendar, combo box, token field, path, level indicator,
// help button and tooltips. Measured with AppKit and SwiftUI on macOS 26.5 (`Tools/MacNative/Extras.swift`). They work on an iPad too.

// MARK: Tooltip

struct HelpElement: ModifierNodeElement {
    let text: String
    func create() -> HelpNode { HelpNode(text) }
    func update(_ node: HelpNode) { node.text = text }
}
final class HelpNode: ModifierNode { var text: String; init(_ t: String) { text = t } }

public extension Modifier {
    /// SwiftUI's `.help(_:)`: a tooltip after the pointer has rested here (Mac), and what VoiceOver says after a pause.
    __consuming func help(_ text: String) -> Modifier { then(HelpElement(text: text)).semantics { $0.hint = text } }
}

extension LayoutNode {
    /// The innermost tooltip at `p` and its place.
    func help(at p: CGPoint) -> (text: String, rect: CGRect)? {
        if transformLayer?.props.clip == true, !frame.contains(p) { return nil }
        let inner = mapThroughLayers(p, upTo: modifier.elements.count)
        for ch in drawOrder.reversed() { if let r = ch.help(at: inner) { return r } }
        for k in modifier.elements.indices.reversed() where elementRect(k).contains(mapThroughLayers(p, upTo: k)) {
            for m in slots[k]?.custom?.flattened ?? [] { if let h = m as? HelpNode { return (h.text, elementRect(k)) } }
        }
        return nil
    }
}

#if targetEnvironment(macCatalyst)
final class ToolTipBridge: NSObject, UIToolTipInteractionDelegate {
    private weak var view: ComposeView?
    init(_ v: ComposeView) { view = v; super.init(); let i = UIToolTipInteraction(); i.delegate = self; v.addInteraction(i) }
    func toolTipInteraction(_ interaction: UIToolTipInteraction, configurationAt point: CGPoint) -> UIToolTipConfiguration? {
        guard let view else { return nil }
        for n in view.overlayNodes.reversed() + [view.rootNode] { if let h = n.help(at: point) { return UIToolTipConfiguration(toolTip: h.text, in: h.rect) } }
        return nil
    }
}
#endif

// MARK: Table

enum TableRows {
    /// What a click makes of the selection: alone it replaces, with ⌘ it adds or takes away, with ⇧ it reaches from the last one.
    static func selection<ID: Hashable>(_ now: Set<ID>, click id: ID, anchor: ID?, order: [ID], command: Bool, shift: Bool) -> Set<ID> {
        if command { return now.symmetricDifference([id]) }
        if shift, let anchor, let a = order.firstIndex(of: anchor), let b = order.firstIndex(of: id) { return Set(order[min(a, b)...max(a, b)]) }
        return [id]
    }
}

/// `Table` on a Mac: a click on a title sorts, its right edge resizes, ⌘ and ⇧ choose several rows, arrow keys move the choice.
func MacTable<Item: Identifiable>(_ rows: [Item], selection: Binding<Set<Item.ID>>?, sortOrder: Binding<[KeyPathComparator<Item>]>?, columns: [TableColumn<Item>], state: LazyListState,
                                  modifier: Modifier, file: StaticString, line: UInt, column: UInt) {
    typealias ID = Item.ID
    let dark = LocalColorScheme.current.isDark, keys = rememberMacListKeys(file: file, line: line, column: column), active = Mac.isActive && keys?.isHere != false, tint = currentTint
    let row: CGFloat = 24, head: CGFloat = 28, body = TextStyle(size: 13)
    let now = sortOrder?.wrappedValue.first
    let widths = remember(file: file, line: line, column: column) { mutableStateOf([Int: CGFloat]()) }, seen = remember(file: file, line: line, column: column) { Ref([Int: CGFloat]()) }
    let anchor = remember(file: file, line: line, column: column) { Ref(Optional<ID>.none) }
    let order = rows.map(\.id), picked = selection?.wrappedValue ?? []
    let stripe = Mac.ink(dark, dark ? 0.05 : 0.043)
    func across(_ i: Int) -> Modifier {
        if let w = widths.value[i] { return .width(w) }
        switch columns[i].width {
        case .fixed(let w): return .width(w)
        case .flexible(let lo, let hi): return Modifier.weight(1).widthIn(min: lo, max: hi)
        }
    }
    func pick(_ i: ID) {
        guard let selection else { return }
        let keys = ComposeView.heldKeys
        selection.wrappedValue = TableRows.selection(selection.wrappedValue, click: i, anchor: anchor.value, order: order, command: keys.contains(.command), shift: keys.contains(.shift))
        if !keys.contains(.shift) { anchor.value = i }
    }
    func step(_ d: Int) -> Bool {
        guard let selection, !order.isEmpty else { return false }
        let at = anchor.value.flatMap { order.firstIndex(of: $0) }, to = max(0, min(order.count - 1, at.map { $0 + d } ?? (d > 0 ? 0 : order.count - 1)))
        anchor.value = order[to]; selection.wrappedValue = [order[to]]
        let shown = state.layoutInfo.visibleItemsInfo.map(\.index)
        if let a = shown.first, let b = shown.last, to <= a || to >= b { state.scrollToItem(max(0, to <= a ? to : a + to - b + 1)) }
        return true
    }
    Column(modifier.macListKeys(keys).background(Mac.ground(dark))
            .onKeyEvent { e in
                guard e.type == .keyDown else { return false }
                return e.key == .DirectionDown ? step(1) : e.key == .DirectionUp ? step(-1) : false
            }.semantics { $0.collectionInfo = CollectionInfo(rowCount: rows.count, columnCount: columns.count) }) {
        Row(Modifier.fillMaxWidth().height(head).padding(horizontal: 9.5).drawBehind { s in
                s.drawRect(Mac.ink(dark, 0.12), topLeft: CGPoint(x: -9.5, y: s.size.height - 1), size: CGSize(width: s.size.width + 19, height: 1))
            }, verticalAlignment: .center) {
            for (i, c) in columns.enumerated() {
                key(i) {
                    let sorted = now != nil && c.comparator != nil && now?.keyPath == c.comparator?.keyPath, up = now?.order != .reverse
                    let press = rememberCallback {
                        if let s = sortOrder, let k = c.comparator { s.wrappedValue = TableLook.sorted(s.wrappedValue, by: k) }
                    }
                    let rtl = LocalLayoutDirection.current == .rtl      // the columns run from the right
                    let drag = rememberDraggableState { d in
                        let w = widths.value[i] ?? seen.value[i] ?? 100
                        widths.value[i] = max(40, w + d)
                    }
                    Box(across(i).fillMaxHeight().onSizeChanged { seen.value[i] = $0.width }.drawBehind { s in
                            s.drawRect(Mac.ink(dark, 0.12), topLeft: CGPoint(x: 0, y: (s.size.height - 16) / 2), size: CGSize(width: 1, height: 16))
                            if press.isPressed { s.drawRect(Mac.ink(dark, 0.05), topLeft: .zero, size: s.size) }
                        }) {
                        let title = Modifier.fillMaxSize().padding(start: 9, end: 8)
                        Row((c.comparator == nil || sortOrder == nil ? title : Modifier.fillMaxSize().clickable(press, role: .button).padding(start: 9, end: 8)).semantics { $0.heading() }, verticalAlignment: .center) {
                            Text(c.title, modifier: .weight(1), style: TextStyle(size: 11), fontWeight: sorted ? .bold : .normal, color: Mac.label(dark), overflow: .ellipsis, maxLines: 1)
                            if sorted { Icon(systemName: up ? "chevron.up" : "chevron.down", contentDescription: up ? "Ascending" : "Descending", pointSize: 8, weight: .semibold, tint: Mac.ink(dark, 0.5)) }
                        }
                        // The edge between two columns.
                        if i < columns.count - 1 { Box(Modifier.align(.centerEnd).width(8).fillMaxHeight().draggable(drag, orientation: .horizontal, startDragImmediately: true, reverseDirection: rtl)) {} }
                    }
                }
            }
        }
        Box(Modifier.weight(1).fillMaxWidth().clipToBounds().drawBehind { s in
                // Stripes go on below the last row.
                var y = 5.5 + row * CGFloat(rows.count), i = rows.count
                while y < s.size.height {
                    if i % 2 == 1 { s.drawContinuousRect(stripe, topLeft: CGPoint(x: 10, y: y), size: CGSize(width: s.size.width - 20, height: row), cornerRadius: 6) }
                    y += row; i += 1
                }
            }) {
            LazyColumn(Modifier.fillMaxSize(), state: state, contentPadding: EdgeInsets(left: 0, top: 5.5, right: 0, bottom: 5.5)) { scope in
                scope.items(count: rows.count, key: { AnyHashable(order[$0]) }) { i in
                    let on = picked.contains(order[i]), fill: Color? = on ? Mac.accent(tint, dark: dark, enabled: true, active: active) : i % 2 == 1 ? stripe : nil
                    let click = rememberCallback { keys?.take(); pick(order[i]) }
                    let ink = on && active ? Color(1, 1, 1) : Mac.label(dark)
                    let m = Modifier.fillMaxWidth().height(row).drawBehind { s in
                        if let fill { s.drawContinuousRect(fill, topLeft: CGPoint(x: 10, y: 0), size: CGSize(width: s.size.width - 20, height: s.size.height), cornerRadius: 6) }
                    }
                    Row((selection == nil ? m : m.clickable(click)).semantics(mergeDescendants: true) { $0.selected = on }.padding(horizontal: 9.5), verticalAlignment: .center) {
                        CompositionLocalProvider(LocalContentColor.provides(ink), LocalTextStyle.provides(body)) {
                            for (k, c) in columns.enumerated() { key(k) { Box(across(k).padding(start: 7, end: 6), contentAlignment: .centerStart) { c.content(rows[i]) } } }
                        }
                    }
                }
            }
        }
    }
}
// MARK: Split views

/// One part of an `HSplitView` or `VSplitView`; `ideal` is its share at first.
public struct SplitPane {
    let minimum: CGFloat, ideal: CGFloat, content: () -> Void
    public init(minimum: CGFloat = 80, ideal: CGFloat = 1, content: @escaping () -> Void) { self.minimum = minimum; self.ideal = ideal; self.content = content }

    /// Moves the divider after pane `i` by `d`: what one side gains the nearest panes of the other give up, down to their minimum.
    static func move(_ sizes: [CGFloat], minimum: [CGFloat], divider i: Int, by d: CGFloat) -> [CGFloat] {
        var out = sizes
        let giving = d > 0 ? Array((i + 1)..<sizes.count) : Array((0...i).reversed())
        var left = abs(d)
        for k in giving where left > 0 { let g = min(left, max(0, out[k] - minimum[k])); out[k] -= g; left -= g }
        out[d > 0 ? i : i + 1] += abs(d) - left
        return out
    }
    /// `total` shared out by weight, nobody below the minimum if it fits.
    static func fit(_ weights: [CGFloat], minimum: [CGFloat], total: CGFloat) -> [CGFloat] {
        var out = weights.map { _ in CGFloat(0) }, open = Set(weights.indices), rest = total
        while !open.isEmpty {
            let sum = max(0.0001, open.reduce(0) { $0 + weights[$1] })
            guard let low = open.first(where: { rest * weights[$0] / sum < minimum[$0] }), minimum.reduce(0, +) <= total else {
                for k in open { out[k] = rest * weights[k] / sum }
                break
            }
            out[low] = minimum[low]; rest -= minimum[low]; open.remove(low)
        }
        return out
    }
}

/// SwiftUI's `HSplitView`: parts side by side with dividers to drag.
public func HSplitView(_ panes: [SplitPane], modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    SplitPanes(panes, vertical: false, modifier: modifier, file: file, line: line, column: column)
}
/// SwiftUI's `VSplitView`.
public func VSplitView(_ panes: [SplitPane], modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    SplitPanes(panes, vertical: true, modifier: modifier, file: file, line: line, column: column)
}
private func SplitPanes(_ panes: [SplitPane], vertical: Bool, modifier: Modifier, file: StaticString, line: UInt, column: UInt) {
    let dark = LocalColorScheme.current.isDark, minimum = panes.map(\.minimum)
    let weights = remember(panes.count, file: file, line: line, column: column) { mutableStateOf(panes.map(\.ideal)) }, total = remember(file: file, line: line, column: column) { Ref(CGFloat(0)) }
    let rtl = LocalLayoutDirection.current == .rtl
    // Read while measuring: dragging lays out again but composes nothing.
    Layout(modifier.fillMaxSize(), file: file, line: line, column: column, content: {
        for (i, p) in panes.enumerated() { key(i) { Box(Modifier.clipToBounds(), content: p.content) } }
        for i in 0..<max(0, panes.count - 1) {
            key(1000 + i) {
                let drag = rememberDraggableState { d in weights.value = SplitPane.move(SplitPane.fit(weights.value, minimum: minimum, total: total.value), minimum: minimum, divider: i, by: d) }
                Box(Modifier.draggable(drag, orientation: vertical ? .vertical : .horizontal, startDragImmediately: true, reverseDirection: rtl && !vertical).semantics { $0.contentDescription = "Divider" }
                        .drawBehind { s in
                            if vertical { s.drawRect((dark ? Color(0, 0, 0) : Mac.ink(false, 0.12)), topLeft: CGPoint(x: 0, y: 4), size: CGSize(width: s.size.width, height: 1)) }
                            else { s.drawRect((dark ? Color(0, 0, 0) : Mac.ink(false, 0.12)), topLeft: CGPoint(x: 4, y: 0), size: CGSize(width: 1, height: s.size.height)) }
                        }) {}
            }
        }
    }) { m, c in
        let n = panes.count, across = vertical ? c.maxW : c.maxH, all = (vertical ? c.maxH : c.maxW) - CGFloat(max(0, n - 1))
        total.value = all
        let sizes = SplitPane.fit(weights.value, minimum: minimum, total: all)
        let parts = (0..<n).map { m[$0].measure(vertical ? .fixed(width: across, height: sizes[$0]) : .fixed(width: sizes[$0], height: across)) }
        let bars = (n..<m.count).map { m[$0].measure(vertical ? .fixed(width: across, height: 9) : .fixed(width: 9, height: across)) }
        return layout(c.maxW, c.maxH) { _ in
            var at: CGFloat = 0
            for i in 0..<n {
                if vertical { parts[i].placeRelative(x: 0, y: at) } else { parts[i].placeRelative(x: at, y: 0) }
                at += sizes[i]
                if i < bars.count { if vertical { bars[i].placeRelative(x: 0, y: at - 4) } else { bars[i].placeRelative(x: at - 4, y: 0) } }
                at += 1
            }
        }
    }
}

// MARK: Date field and calendar

/// The parts of a date in the order and with the signs of the user's region.
struct DateFieldParts {
    enum Part: Equatable { case field(Calendar.Component, digits: Int), half, sign(String) }
    let parts: [Part]
    init(date: Bool, time: Bool, locale: Locale = .current) {
        var all: [Part] = []
        func read(_ template: String) {
            let f = DateFormatter.dateFormat(fromTemplate: template, options: 0, locale: locale) ?? template
            var i = f.startIndex, quoted = false
            while i < f.endIndex {
                let ch = f[i]
                if ch == "'" { quoted.toggle(); i = f.index(after: i); continue }
                var j = f.index(after: i)
                if !quoted, ch.isLetter { while j < f.endIndex, f[j] == ch { j = f.index(after: j) } }
                switch quoted ? " " : ch {
                case "y", "u": all.append(.field(.year, digits: 4))
                case "M", "L": all.append(.field(.month, digits: f.distance(from: i, to: j)))
                case "d": all.append(.field(.day, digits: f.distance(from: i, to: j)))
                case "h", "H", "k", "K": all.append(.field(.hour, digits: f.distance(from: i, to: j)))
                case "m": all.append(.field(.minute, digits: 2))
                case "a", "b", "B": all.append(.half)
                default: if case .sign(let s)? = all.last { all[all.count - 1] = .sign(s + String(ch)) } else { all.append(.sign(String(ch))) }
                }
                i = j
            }
        }
        if date { read("yMd") }
        if date, time { all.append(.sign(", ")) }
        if time { read("jmm") }
        parts = all
    }
    var isTwelve: Bool { parts.contains(.half) }
    /// What VoiceOver calls a part, which shows only a number.
    func name(_ p: Part) -> String {
        guard case .field(let c, _) = p else { return "AM/PM" }
        switch c { case .year: return "Year"; case .month: return "Month"; case .day: return "Day"; case .hour: return "Hour"; default: return "Minute" }
    }

    func text(_ p: Part, _ d: Date, _ calendar: Calendar) -> String {
        switch p {
        case .sign(let s): return s
        case .half: return calendar.component(.hour, from: d) < 12 ? calendar.amSymbol : calendar.pmSymbol
        case .field(let c, let digits):
            var v = calendar.component(c, from: d)
            if c == .hour, isTwelve { v = (v + 11) % 12 + 1 }
            return String(repeating: "0", count: max(0, min(digits, 2) - String(v).count)) + String(v)
        }
    }
    /// One more or less of a part; the others stay, as in AppKit's field.
    func step(_ p: Part, _ d: Date, by n: Int, _ calendar: Calendar) -> Date {
        switch p {
        case .sign: return d
        case .half: return calendar.date(byAdding: .hour, value: calendar.component(.hour, from: d) < 12 ? 12 : -12, to: d) ?? d
        case .field(let c, _):
            guard c != .year, let range = calendar.range(of: c, in: c == .day ? .month : c == .month ? .year : c == .hour ? .day : .hour, for: d) else { return calendar.date(byAdding: c, value: n, to: d) ?? d }
            let v = calendar.component(c, from: d), to = range.lowerBound + ((v - range.lowerBound + n) % range.count + range.count) % range.count
            return calendar.date(byAdding: c, value: to - v, to: d) ?? d
        }
    }
    /// A part set to a typed number; nil when it isn't one of its values.
    func set(_ p: Part, _ d: Date, to v: Int, _ calendar: Calendar) -> Date? {
        guard case .field(let c, _) = p else { return nil }
        var v = v
        if c == .hour, isTwelve { guard (1...12).contains(v) else { return nil }; v = v % 12 + (calendar.component(.hour, from: d) >= 12 ? 12 : 0) }
        if c != .year { guard let r = calendar.range(of: c, in: c == .day ? .month : c == .month ? .year : c == .hour ? .day : .hour, for: d), r.contains(v) else { return nil } }
        else if v < 1 { return nil }
        return calendar.date(byAdding: c, value: v - calendar.component(c, from: d), to: d)
    }
}

enum MonthGrid {
    /// The days a calendar shows for the month of `d`: whole weeks, six of them.
    static func days(_ d: Date, _ calendar: Calendar) -> [Date] {
        guard let month = calendar.dateInterval(of: .month, for: d)?.start else { return [] }
        let lead = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0 - lead, to: month) }
    }
}

/// `DatePicker` on a Mac: `.compact` is AppKit's field with a stepper, `.graphical` its calendar (with the field for the time below).
func MacDatePicker(_ title: String, selection b: Binding<Date>, in range: ClosedRange<Date>?, date: Bool, time: Bool, graphical: Bool, modifier: Modifier,
                   file: StaticString, line: UInt, column: UInt) {
    func set(_ d: Date) { b.wrappedValue = range.map { min($0.upperBound, max($0.lowerBound, d)) } ?? d }
    if graphical, date {
        return Column(modifier, spacing: 8) {
            if !title.isEmpty { MacLabel { Text(title) } }
            MacCalendar(b.wrappedValue, range: range, onPick: set, file: file, line: line, column: column)
            if time { MacDateField(b.wrappedValue, date: false, time: true, onChange: set, file: file, line: line, column: column) }
        }
    }
    MacLabeled(title, modifier: modifier) { MacDateField(b.wrappedValue, date: date, time: time, onChange: set, file: file, line: line, column: column) }
}

private func MacDateField(_ value: Date, date: Bool, time: Bool, onChange: @escaping (Date) -> Void, file: StaticString, line: UInt, column: UInt) {
    let dark = LocalColorScheme.current.isDark, calendar = Calendar.current, model = remember([date, time], file: file, line: line, column: column) { DateFieldParts(date: date, time: time) }
    let at = remember(file: file, line: line, column: column) { mutableStateOf(-1) }, typed = remember(file: file, line: line, column: column) { Ref("") }
    let focus = remember(file: file, line: line, column: column) { FocusRequester() }, focused = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let stops = model.parts.indices.filter { if case .sign = model.parts[$0] { false } else { true } }, first = stops.first ?? 0
    let now = rememberUpdatedState(value, file: file, line: line, column: column)
    func step(_ n: Int) { let i = at.value >= 0 ? at.value : first; at.value = i; typed.value = ""; onChange(model.step(model.parts[i], now.value, by: n, calendar)) }
    func key(_ e: KeyEvent) -> Bool {
        guard e.type == .keyDown, let k = stops.firstIndex(of: at.value) else { return false }
        switch e.key {
        case .DirectionUp: step(1)
        case .DirectionDown: step(-1)
        case .DirectionRight: typed.value = ""; at.value = stops[min(stops.count - 1, k + 1)]
        case .DirectionLeft: typed.value = ""; at.value = stops[max(0, k - 1)]
        default:
            guard let c = e.characters.first, c.isNumber, case .field(let part, _) = model.parts[at.value] else { return false }
            typed.value = String((typed.value + String(c)).suffix(part == .year ? 4 : 2))
            // A year once it is whole: its first digits are years of their own, and a range would move the day for them.
            if part == .year, typed.value.count < 4 { return true }
            if let v = Int(typed.value), let d = model.set(model.parts[at.value], now.value, to: v, calendar) { onChange(d) } else if typed.value.count > 1 { typed.value = String(c) }
        }
        return true
    }
    Row(spacing: 7, verticalAlignment: .center) {
        Row(Modifier.focusRequester(focus).onFocusChanged { f in focused.value = f.isFocused; if !f.isFocused { at.value = -1; typed.value = "" } else if at.value < 0 { at.value = first } }
                .onKeyEvent { key($0) }.focusable(true)
                .macField(.continuous(7), dark: dark, minHeight: 22).macFocusRing(.continuous(7), focused: focused.value, dark: dark).padding(horizontal: 3), verticalAlignment: .center) {
            for (i, p) in model.parts.enumerated() {
                SwiftMultiplatform.key(i) {
                    let on = at.value == i && focused.value, text = model.text(p, value, calendar)
                    if case .sign = p { Text(text, style: Mac.text(.regular), color: Mac.label(dark), maxLines: 1) } else {
                        let press = rememberCallback { focus.requestFocus(); at.value = i; typed.value = "" }
                        Box(Modifier.clickable(press).semantics { $0.contentDescription = "\(model.name(p)) \(text)" }.background(on ? Mac.accent(currentTint, dark: dark, enabled: true, active: true) : Color(0, 0, 0, 0), shape: .continuous(3)).padding(horizontal: 1, vertical: 1)) {
                            Text(text, style: Mac.text(.regular), color: on ? Color(1, 1, 1) : Mac.label(dark), maxLines: 1)
                        }
                    }
                }
            }
        }
        MacStepper(modifier: .empty, enabled: true, accessibilityLabel: nil, accessibilityValue: nil, canIncrement: true, canDecrement: true,
                   onIncrement: { step(1) }, onDecrement: { step(-1) }, small: true, file: file, line: line, column: column &+ 1)
    }
}

private func MacCalendar(_ value: Date, range: ClosedRange<Date>?, onPick: @escaping (Date) -> Void, file: StaticString, line: UInt, column: UInt) {
    let dark = LocalColorScheme.current.isDark, calendar = Calendar.current
    let month = remember(value, file: file, line: line, column: column) { mutableStateOf(value) }, days = MonthGrid.days(month.value, calendar)
    let names = calendar.shortWeekdaySymbols, short = (0..<7).map { String(names[($0 + calendar.firstWeekday - 1) % 7].prefix(2)) }
    func turn(_ n: Int) { month.value = calendar.date(byAdding: .month, value: n, to: month.value) ?? month.value }
    let rtl = LocalLayoutDirection.current == .rtl      // the arrows point the way their side lies
    Column(Modifier.width(137).background(Mac.ink(dark, dark ? 0.05 : 0)).border(0.5, Mac.ink(dark, 0.12), shape: .rectangle).padding(horizontal: 2, vertical: 1)) {
        Row(Modifier.fillMaxWidth().height(18), spacing: 5, verticalAlignment: .center) {
            Text(month.value.formatted(.dateTime.month(.abbreviated).year()), modifier: .weight(1), style: TextStyle(size: 13), fontWeight: .bold, color: Mac.label(dark), maxLines: 1)
            let back = rtl ? "arrowtriangle.right.fill" : "arrowtriangle.left.fill", forth = rtl ? "arrowtriangle.left.fill" : "arrowtriangle.right.fill"
            for (s, what, n) in [(back, "Previous month", -1), ("circle.fill", "Today", 0), (forth, "Next month", 1)] {
                key(n) { Box(Modifier.size(11, 16).clickable { if n == 0 { month.value = Date() } else { turn(n) } }.semantics { $0.contentDescription = what }, contentAlignment: .center) {
                    Icon(systemName: s, contentDescription: nil, pointSize: 7, tint: Mac.ink(dark, 0.5))
                } }
            }
        }
        Row(Modifier.fillMaxWidth().height(19), verticalAlignment: .center) {
            for (i, n) in short.enumerated() { key(i) { Box(.weight(1), contentAlignment: .centerEnd) { Text(n, modifier: .padding(end: 2), style: TextStyle(size: 9.5), fontWeight: .bold, color: Mac.ink(dark, 0.5), maxLines: 1) } } }
        }
        Box(Modifier.fillMaxWidth().height(1).background(Mac.ink(dark, 0.12))) {}
        for w in 0..<6 {
            key(w) {
                Row(Modifier.fillMaxWidth().height(18), verticalAlignment: .center) {
                    for (i, d) in days.dropFirst(w * 7).prefix(7).enumerated() {
                        key(i) {
                            let on = calendar.isDate(d, inSameDayAs: value), same = calendar.isDate(d, equalTo: month.value, toGranularity: .month)
                            let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: d)) ?? d
                            let can = range.map { end > $0.lowerBound && calendar.startOfDay(for: d) <= $0.upperBound } ?? true
                            let m = Modifier.weight(1).height(16).background(on ? Mac.ink(dark, 0.137) : Color(0, 0, 0, 0), shape: .continuous(3))
                            Box((can ? m.clickable {
                                    let t = calendar.dateComponents([.hour, .minute, .second], from: value)
                                    onPick(calendar.date(bySettingHour: t.hour ?? 0, minute: t.minute ?? 0, second: t.second ?? 0, of: d) ?? d)
                                } : m).semantics(mergeDescendants: true) { $0.selected = on; $0.contentDescription = d.formatted(date: .long, time: .omitted) }, contentAlignment: .centerEnd) {
                                Text("\(calendar.component(.day, from: d))", modifier: Modifier.padding(end: 2).clearAndSetSemantics { _ in }, style: TextStyle(size: 10.5), color: Mac.ink(dark, !can || !same ? 0.25 : 0.847), maxLines: 1)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: Small controls

/// AppKit's `NSComboBox`: a field to type in with a list of usual values.
public func ComboBox(text: some BindingConvertible<String>, options: [String], placeholder: String = "", modifier: Modifier = .empty,
                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = text.binding, dark = LocalColorScheme.current.isDark
    Box(modifier.width(140), contentAlignment: .centerEnd) {
        TextField(placeholder, text: b, style: .roundedBorder, modifier: .fillMaxWidth(), file: file, line: line, column: column)
        Menu(items: options.map { o in MenuItem(o, isChecked: o == b.wrappedValue) { b.wrappedValue = o } }, modifier: .padding(end: 3), file: file, line: line, column: column) {
            Box(Modifier.size(24, 18).background(Mac.fill(dark), shape: .continuous(5)).semantics { $0.contentDescription = "Show values" }, contentAlignment: .center) {
                Icon(systemName: "chevron.down", contentDescription: nil, pointSize: 9, weight: .bold, tint: Mac.label(dark))
            }
        }
    }
}

/// AppKit's `NSTokenField`: what is typed before a comma or Return becomes a token, Delete at the start takes the last one away.
public func TokenField(tokens: some BindingConvertible<[String]>, placeholder: String = "", modifier: Modifier = .empty,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = tokens.binding, dark = LocalColorScheme.current.isDark, text = remember(file: file, line: line, column: column) { mutableStateOf("") }, tint = currentTint
    func take() { let t = text.value.trimmingCharacters(in: .whitespaces); if !t.isEmpty { b.wrappedValue.append(t) }; text.value = "" }
    FlowRow(modifier.fillMaxWidth().macField(.continuous(7), dark: dark, minHeight: 24).padding(horizontal: 10.5, vertical: 4), horizontalArrangement: .exactly(6.5), verticalArrangement: .spacedBy(3), itemVerticalAlignment: .center) {
        for (i, t) in b.wrappedValue.enumerated() {
            key(i) { Box(Modifier.background(tint.copy(alpha: dark ? 0.4 : 0.3), shape: .continuous(3)).padding(horizontal: 16)) { Text(t, style: Mac.text(.regular), color: Mac.label(dark), maxLines: 1) } }
        }
        // As wide as what is typed: a field that filled the line would go under the tokens.
        let shown = text.value.isEmpty && b.wrappedValue.isEmpty ? placeholder : text.value
        let size = Mac.isOn ? 13 : LocalTypography.current.body.size      // the size the field draws with
        let wide = max(16, (shown as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: size)]).width.rounded(.up) + 12)
        TextField(b.wrappedValue.isEmpty ? placeholder : "", text: Binding(get: { text.value }, set: { v in
            if v.contains(",") { text.value = v.replacingOccurrences(of: ",", with: ""); take() } else { text.value = v }
        }), style: .plain, modifier: Modifier.width(wide).onPreviewKeyEvent { e in
            guard e.type == .keyDown, e.key == .Backspace, text.value.isEmpty, !b.wrappedValue.isEmpty else { return false }
            b.wrappedValue.removeLast(); return true
        }, keyboardActions: KeyboardActions(onDone: { take() }), file: file, line: line, column: column)
    }
}

/// AppKit's `NSPathControl`: the folders of a file, one after the other; a click tells which.
public func PathControl(_ url: URL, modifier: Modifier = .empty, onClick: ((URL) -> Void)? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let dark = LocalColorScheme.current.isDark, steps = PathSteps.of(url), rtl = LocalLayoutDirection.current == .rtl
    Row(modifier.height(22), spacing: 4, verticalAlignment: .center) {
        for (i, u) in steps.enumerated() {
            key(i) {
                if i > 0 { Icon(systemName: rtl ? "chevron.left" : "chevron.right", contentDescription: nil, pointSize: 7, weight: .bold, tint: Mac.ink(dark, 0.5)) }
                let m = Modifier.semantics(mergeDescendants: true) { _ in }
                Row(onClick.map { f in m.clickable { f(u) } } ?? m, spacing: 4, verticalAlignment: .center) {
                    Icon(systemName: i == 0 ? "internaldrive.fill" : i < steps.count - 1 || u.hasDirectoryPath ? "folder.fill" : "doc", contentDescription: nil, pointSize: 12, tint: i == 0 ? Mac.ink(dark, 0.5) : currentTint)
                    Text(i == 0 ? "/" : u.lastPathComponent, style: Mac.text(.regular), color: Mac.ink(dark, 0.5), overflow: .ellipsis, maxLines: 1)
                }
            }
        }
    }
}
enum PathSteps {
    /// The disk, every folder on the way and the file itself.
    static func of(_ url: URL) -> [URL] {
        var out = [url.standardizedFileURL]
        while let u = out.first, u.path != "/", out.count < 64 { out.insert(u.deletingLastPathComponent().standardizedFileURL, at: 0) }
        return out
    }
}

/// AppKit's `NSLevelIndicator`.
public enum LevelIndicatorStyle { case continuousCapacity, discreteCapacity, rating }
public func LevelIndicator(value: Double, in range: ClosedRange<Double> = 0...1, style: LevelIndicatorStyle = .continuousCapacity, warning: Double? = nil, critical: Double? = nil,
                           modifier: Modifier = .empty, onRate: ((Double) -> Void)? = nil) {
    let colors = LocalColorScheme.current, dark = colors.isDark, span = max(0.0001, range.upperBound - range.lowerBound), part = min(1, max(0, (value - range.lowerBound) / span))
    let fill = critical.map { value >= $0 } == true ? colors.red : warning.map { value >= $0 } == true ? colors.yellow : colors.green, count = max(1, Int(range.upperBound.rounded()))
    let base = modifier.semantics { $0.progressBarRangeInfo = ProgressBarRangeInfo(Float(value), Float(range.lowerBound)...Float(range.upperBound)) }
    if style == .rating {
        return Row(base, spacing: 0, verticalAlignment: .center) {
            for i in 0..<count { key(i) {
                Box(onRate.map { f in Modifier.clickable { f(Double(i + 1)) }.semantics { $0.contentDescription = "\(i + 1) of \(count)"; $0.selected = Double(i) < value } } ?? .empty) { Icon(systemName: "star.fill", contentDescription: nil, pointSize: 10, tint: Mac.ink(dark, Double(i) < value ? 0.5 : 0.1)) }
            } }
        }
    }
    Box(base.defaultMinSize(minWidth: 60, minHeight: 16).height(16).drawBehind { s in
        let n = style == .discreteCapacity ? max(1, Int((range.upperBound - range.lowerBound).rounded())) : 1, w = s.size.width / CGFloat(n)
        for i in 0..<n {
            let r = CGRect(x: CGFloat(i) * w, y: 0, width: w - (n > 1 ? 0.5 : 0), height: s.size.height)
            s.drawContinuousRect(Mac.ink(dark, 0.075), topLeft: r.origin, size: r.size, cornerRadius: 2)
            s.drawContinuousRing(Mac.ink(dark, 0.12), topLeft: r.origin, size: r.size, radii: SIMD4(repeating: 2), width: 0.5)
            let full = n > 1 ? (Double(i) < value - range.lowerBound ? 1 : 0) : part
            if full > 0 { s.drawContinuousRect(fill, topLeft: r.origin, size: CGSize(width: r.width * full, height: r.height), cornerRadius: 2) }
        }
    }) {}
}

/// SwiftUI's `HelpLink`: the round question mark.
public func HelpLink(modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, action: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, press = rememberCallback(file: file, line: line, column: column, action)
    Box(modifier.size(24).background(Mac.fill(dark), shape: .circle).drawBehind { s in if press.isPressed { s.drawRoundRect(Mac.pressed(dark), size: s.size, cornerRadius: 12) } }
            .clickable(press, role: .button).semantics { $0.contentDescription = "Help" }, contentAlignment: .center) {
        Icon(systemName: "questionmark", contentDescription: nil, pointSize: 13, weight: .medium, tint: Mac.label(dark))
    }
}

// MARK: Menu bar

/// The keys of a menu item, SwiftUI's `KeyboardShortcut`.
public struct KeyboardShortcut {
    public let key: String, modifiers: UIKeyModifierFlags
    public init(_ key: String, modifiers: UIKeyModifierFlags = .command) { self.key = key; self.modifiers = modifiers }
}

/// The app's menus in the menu bar (Mac) or behind ⌘ (iPad). The app delegate hands its builder over:
/// `override func buildMenu(with builder: UIMenuBuilder) { super.buildMenu(with: builder); MenuBar.build(with: builder) }`.
public enum MenuBar {
    struct Entry { let id: Int, title: String; var items: [MenuItem] }
    static var entries: [Entry] = []
    private static var next = 0
    static func take() -> Int { next += 1; return next }
    static func set(_ id: Int, _ title: String, _ items: [MenuItem]) {
        let shape = entries.first { $0.id == id }.map { describe($0.items) + $0.title }
        if let i = entries.firstIndex(where: { $0.id == id }) { entries[i] = Entry(id: id, title: title, items: items) } else { entries.append(Entry(id: id, title: title, items: items)) }
        // The actions are looked up when chosen: only what shows builds the bar again.
        if shape != describe(items) + title { MainActor.assumeIsolated { rebuild() } }
    }
    static func remove(_ id: Int) { entries.removeAll { $0.id == id }; MainActor.assumeIsolated { rebuild() } }
    private static func describe(_ items: [MenuItem]) -> String {
        items.map { "\($0.kind)|\($0.title)|\($0.systemImage ?? "")|\($0.isChecked)|\($0.isDisabled)|\($0.isDivider)|\($0.shortcut.map { "\($0.key)\($0.modifiers.rawValue)" } ?? "")(\(describe($0.children)))" }.joined(separator: ",")
    }
    @MainActor private static func rebuild() {
        #if !os(tvOS)
        UIMenuSystem.main.setNeedsRebuild()
        #endif
    }
    static func item(_ path: [Int]) -> MenuItem? {
        guard let id = path.first, var items = entries.first(where: { $0.id == id })?.items else { return nil }
        for (k, i) in path.dropFirst().enumerated() { guard items.indices.contains(i) else { return nil }; if k == path.count - 2 { return items[i] }; items = items[i].children }
        return nil
    }
    #if !os(tvOS)
    /// One menu as UIKit's, groups between dividers.
    @MainActor static func elements(_ items: [MenuItem], path: [Int]) -> [UIMenuElement] {
        var groups: [[UIMenuElement]] = [[]]
        for (i, m) in items.enumerated() {
            let at = path + [i], image = m.systemImage.flatMap { UIImage(systemName: $0) }
            if m.isDivider { groups.append([]); continue }
            switch m.kind {
            case .submenu: groups[groups.count - 1].append(UIMenu(title: m.title, image: image, children: elements(m.children, path: at)))
            case .section, .controlGroup, .palette: groups[groups.count - 1].append(UIMenu(title: m.title, options: .displayInline, children: elements(m.children, path: at)))
            default:
                var flags: UIMenuElement.Attributes = []
                if m.isDisabled { flags.insert(.disabled) }
                if m.role == .destructive { flags.insert(.destructive) }
                let run = #selector(UIApplication.composeMenuCommand(_:)), state: UIMenuElement.State = m.isChecked ? .on : .off
                groups[groups.count - 1].append(m.shortcut.map { UIKeyCommand(title: m.title, image: image, action: run, input: $0.key, modifierFlags: $0.modifiers, propertyList: at, attributes: flags, state: state) }
                    ?? UICommand(title: m.title, image: image, action: run, propertyList: at, attributes: flags, state: state))
            }
        }
        let filled = groups.filter { !$0.isEmpty }
        return filled.count < 2 ? filled.first ?? [] : filled.map { UIMenu(options: .displayInline, children: $0) }
    }
    @MainActor public static func build(with builder: UIMenuBuilder) {
        guard builder.system == .main else { return }
        // One menu a title: two windows showing the same screen each add theirs. The latest wins.
        var seen = Set<String>()
        for e in entries.reversed().filter({ seen.insert($0.title).inserted }).reversed() { builder.insertSibling(UIMenu(title: e.title, identifier: .init("compose.\(e.id)"), children: elements(e.items, path: [e.id])), beforeMenu: .window) }
    }
    #endif
}
#if !os(tvOS)
extension UIApplication {
    @objc func composeMenuCommand(_ c: UICommand) { if let p = c.propertyList as? [Int] { MenuBar.item(p)?.action() } }
}
#endif

/// SwiftUI's `CommandMenu(_:content:)`: a menu of the app in the menu bar while this is on screen (see `MenuBar`).
public func CommandMenu(_ title: String, items: [MenuItem], file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let id = remember(file: file, line: line, column: column) { MenuBar.take() }
    SideEffect { MenuBar.set(id, title, items) }
    DisposableEffect(id, file: file, line: line, column: column) { { MenuBar.remove(id) } }
}
#endif
