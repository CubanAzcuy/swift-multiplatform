#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// SwiftUI's `Table` (measured on iPadOS 26.5): a list of rows with columns whose titles sort it. In a narrow window only the first column is left.

/// SwiftUI's `TableColumn.width(_:)`.
public enum TableColumnWidth: Equatable {
    case fixed(CGFloat)
    /// Shares what the fixed ones leave, between `min` and `max`.
    case flexible(min: CGFloat = 10, max: CGFloat = .infinity)
}

/// SwiftUI's `TableColumn(_:value:content:)`. A column with a `value` sorts the table when its title is tapped.
public struct TableColumn<Row> {
    let title: String, width: TableColumnWidth, comparator: KeyPathComparator<Row>?, content: (Row) -> Void

    public init(_ title: String, width: TableColumnWidth = .flexible(), content: @escaping (Row) -> Void) {
        self.title = title; self.width = width; comparator = nil; self.content = content
    }
    public init(_ title: String, value: KeyPath<Row, String>, width: TableColumnWidth = .flexible()) {
        self.title = title; self.width = width; comparator = KeyPathComparator(value)
        content = { Text($0[keyPath: value], maxLines: 1) }
    }
    public init<V: Comparable>(_ title: String, value: KeyPath<Row, V>, width: TableColumnWidth = .flexible(), content: @escaping (Row) -> Void) {
        self.title = title; self.width = width; comparator = KeyPathComparator(value); self.content = content
    }
}

@resultBuilder public enum TableColumnBuilder<Row> {
    public static func buildExpression(_ c: TableColumn<Row>) -> [TableColumn<Row>] { [c] }
    public static func buildBlock(_ c: [TableColumn<Row>]...) -> [TableColumn<Row>] { c.flatMap { $0 } }
    public static func buildOptional(_ c: [TableColumn<Row>]?) -> [TableColumn<Row>] { c ?? [] }
    public static func buildEither(first c: [TableColumn<Row>]) -> [TableColumn<Row>] { c }
    public static func buildEither(second c: [TableColumn<Row>]) -> [TableColumn<Row>] { c }
}

enum TableLook {
    static let margin: CGFloat = 20, inset: CGFloat = 4, gap: CGFloat = 8, header: CGFloat = 40, row: CGFloat = 52
    /// Cells stand 4 pt further in than the titles, at both ends.
    static let lead: CGFloat = 4

    /// The columns' widths in `total` points. Flexible ones share evenly; what one can't take goes to the others.
    static func widths(_ columns: [TableColumnWidth], total: CGFloat) -> [CGFloat] {
        var out = [CGFloat](repeating: 0, count: columns.count), open: [Int] = [], left = total - gap * CGFloat(max(0, columns.count - 1))
        for (i, c) in columns.enumerated() { if case .fixed(let w) = c { out[i] = w; left -= w } else { open.append(i) } }
        while !open.isEmpty {
            let share = max(0, left) / CGFloat(open.count)
            func held(_ i: Int) -> CGFloat { if case .flexible(let lo, let hi) = columns[i] { return max(lo, min(hi, share)) }; return share }
            // As in a CSS flexbox: if the limits ask for more than there is, the ones at their minimum are settled, else the ones at their
            // maximum; the rest shares again.
            let over = open.reduce(0) { $0 + held($1) - share }
            let now = over > 0.001 ? open.filter { held($0) > share } : over < -0.001 ? open.filter { held($0) < share } : open
            for i in now { out[i] = held(i); left -= out[i] }
            open.removeAll { now.contains($0) }
        }
        return out
    }

    /// Which way a key moves the choice; nil for keys that don't, and with Command, Control or Option.
    static func step(_ e: KeyEvent) -> Int? {
        if e.isMetaPressed || e.isCtrlPressed || e.isAltPressed { return nil }
        return e.key == .DirectionDown ? 1 : e.key == .DirectionUp ? -1 : nil
    }
    /// The row next to the chosen ones, the first or last without any; nil without rows.
    static func next(_ chosen: [Bool], by: Int) -> Int? {
        guard !chosen.isEmpty else { return nil }
        guard let at = by > 0 ? chosen.lastIndex(of: true) : chosen.firstIndex(of: true) else { return by > 0 ? 0 : chosen.count - 1 }
        return min(chosen.count - 1, max(0, at + by))
    }
    /// How far to scroll so that a row at `top` stands between `from` and `to`.
    static func hidden(top: CGFloat, from: CGFloat, to: CGFloat) -> CGFloat {
        top < from ? top - from : top + row > to ? min(top - from, top + row - to) : 0
    }

    /// Tapping a title: this column first, turned around if it already was; the others keep their order behind it.
    static func sorted<Row>(_ order: [KeyPathComparator<Row>], by c: KeyPathComparator<Row>) -> [KeyPathComparator<Row>] {
        var c = c
        if let f = order.first, f.keyPath == c.keyPath { c.order = f.order == .forward ? .reverse : .forward }
        return [c] + order.filter { $0.keyPath != c.keyPath }
    }
}

/// SwiftUI's `Table(_:selection:sortOrder:columns:)`. Sorting is up to you, as there: sort the data when `sortOrder` changes.
public func Table<Row: Identifiable>(_ data: [Row], selection: Binding<Set<Row.ID>>? = nil, sortOrder: Binding<[KeyPathComparator<Row>]>? = nil,
                                     modifier: Modifier = .empty, state: LazyListState? = nil,
                                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                     @TableColumnBuilder<Row> columns: () -> [TableColumn<Row>]) {
    let columns = columns(), colors = LocalColorScheme.current, wide = Pad.isWide
    let list = state ?? rememberLazyListState(file: file, line: line, column: column)
    if Mac.isOn { return MacTable(data, selection: selection, sortOrder: sortOrder, columns: columns, state: list, modifier: modifier, file: file, line: line, column: column) }
    let page = LocalNavigationPage.current, ground = colors.background
    if let page { SideEffect { if page.background.value != ground { page.background.value = ground } } }
    let picked = selection?.wrappedValue ?? []
    // As in SwiftUI, a table one can choose from takes the keyboard: with Tab or a tap on a row, then the arrows move the choice.
    let keys = remember(file: file, line: line, column: column) { FocusRequester() }, chooses = selection != nil && !TV.isOn
    let taking: Modifier = !chooses ? .empty : Modifier.focusRequester(keys).onKeyEvent { e in
        guard let s = selection, let by = TableLook.step(e) else { return false }
        if e.type == .keyDown, let i = TableLook.next(data.map { s.wrappedValue.contains($0.id) }, by: by) {
            s.wrappedValue = [data[i].id]
            showTableRow(i, wide: wide, list: list)
        }
        return true
    }.focusable()
    ScrollUnderBar(modifier.sheetBackground(ground, LocalSheet.current), position: {
        let i = list.firstVisibleItemIndex       // a wide table's item 0 is the row of titles, lower than the others
        return (wide && i > 0 ? TableLook.header + CGFloat(i - 1) * TableLook.row : CGFloat(i) * TableLook.row) + list.firstVisibleItemScrollOffset
    }, by: { _ = list.dispatchRawDelta($0) },
                   file: file, line: line, column: column) { frame, insets in
        list.headersBelowPadding = true
        LazyColumn(taking.then(frame), state: list, contentPadding: insets, file: file, line: line, column: column) { scope in
            if wide { scope.stickyHeader(key: "titles") { TableTitles(columns: columns, sortOrder: sortOrder, ground: ground) } }
            scope.items(count: data.count, key: { AnyHashable(data[$0].id) }) { i in
                let row = data[i], on = picked.contains(row.id)
                TableRow(columns: wide ? columns : Array(columns.prefix(1)), row: row, selected: on, wide: wide,
                         ruled: i + 1 < data.count + (wide ? 1 : 0) && !on && !(i + 1 < data.count && picked.contains(data[i + 1].id)),
                         action: selection.map { s in { s.wrappedValue = [row.id]; if chooses { keys.requestFocus() } } })
            }
        }
    }
}

/// Scrolls just as far as the row is hidden, under the titles or below the end.
private func showTableRow(_ i: Int, wide: Bool, list: LazyListState) {
    let info = list.layoutInfo, first = list.firstVisibleItemIndex, titles = wide ? TableLook.header : 0
    let scrolled = (wide && first > 0 ? titles + CGFloat(first - 1) * TableLook.row : CGFloat(first) * TableLook.row) + list.firstVisibleItemScrollOffset
    let by = TableLook.hidden(top: titles + CGFloat(i) * TableLook.row - scrolled, from: titles, to: info.viewportEndOffset - info.afterContentPadding)
    if by != 0 { _ = list.dispatchRawDelta(by) }
}

private func TableTitles<Item>(columns: [TableColumn<Item>], sortOrder: Binding<[KeyPathComparator<Item>]>?, ground: Color) {
    let first = sortOrder?.wrappedValue.first, tint = currentTint, secondary = LocalColorScheme.current.secondaryLabel
    Box(Modifier.fillMaxWidth().height(TableLook.header).background(ground).semantics { $0.heading() }) {
        TableCells(widths: columns.map(\.width), edge: TableLook.margin + TableLook.inset) {
            for c in columns {
                let sorts = c.comparator != nil && sortOrder != nil, on = sorts && first?.keyPath == c.comparator?.keyPath
                Row(Modifier.fillMaxSize()
                        .then(sorts ? .clickable(interactionSource: nil, indication: nil, role: .button) {
                            if let s = sortOrder, let k = c.comparator { s.wrappedValue = TableLook.sorted(s.wrappedValue, by: k) }
                        } : .empty)
                        .semantics(mergeDescendants: true) { if on { $0.stateDescription = first?.order == .reverse ? "Descending" : "Ascending" } },
                    spacing: 7, verticalAlignment: .center) {
                    Text(c.title, size: 15, fontWeight: .semiBold, color: sorts ? tint : secondary, maxLines: 1)
                    if on { Icon(systemName: first?.order == .reverse ? "chevron.down" : "chevron.up", contentDescription: nil, pointSize: 12, weight: .semibold, tint: tint) }
                }
            }
        }
    }
}

private func TableRow<Row>(columns: [TableColumn<Row>], row: Row, selected: Bool, wide: Bool, ruled: Bool, action: (() -> Void)?) {
    let colors = LocalColorScheme.current, tint = currentTint, press = rememberCallback { action?() }
    let margin = wide ? TableLook.margin : 0, text = wide ? TableLook.inset + TableLook.lead : 16
    Box(Modifier.fillMaxWidth().height(TableLook.row).padding(horizontal: margin)
            .drawBehind { s in
                if selected { s.drawRoundRect(tint, topLeft: .zero, size: s.size, cornerRadius: wide ? s.size.height / 2 : 0) }
                else if press.isPressed { s.drawRoundRect(colors.isDark ? Color(0.23, 0.23, 0.24) : Color(0.82, 0.82, 0.84), topLeft: .zero, size: s.size, cornerRadius: wide ? s.size.height / 2 : 0) }
                if ruled { s.drawRect(colors.separator, topLeft: CGPoint(x: text, y: s.size.height - 1), size: CGSize(width: s.size.width - 2 * text, height: 1)) }
            }
            .then(action == nil ? .empty : .clickable(press, role: .button))
            .semantics(mergeDescendants: true) { if action != nil { $0.selected = selected } }) {
        // The first column is what the row is about; the others say more about it.
        func cell(_ i: Int) {
            CompositionLocalProvider(LocalContentColor.provides(selected ? Color(1, 1, 1, i == 0 ? 1 : 0.6) : i == 0 ? colors.label : colors.secondaryLabel)) {
                Box(Modifier.fillMaxSize(), contentAlignment: .centerStart) { columns[i].content(row) }
            }
        }
        if wide { TableCells(widths: columns.map(\.width), edge: text) { for i in columns.indices { cell(i) } } }
        else if !columns.isEmpty { Box(Modifier.fillMaxSize().padding(horizontal: 16)) { cell(0) } }
    }
}

/// One child per column, side by side. Fixed columns keep their width, so a row's last cell ends where its line does.
private func TableCells(widths: [TableColumnWidth], edge: CGFloat, content: @escaping () -> Void) {
    Layout(Modifier.fillMaxSize(), content: content) { m, c in
        let w = TableLook.widths(widths, total: c.maxW - 2 * edge)
        let p = m.enumerated().map { i, x in x.measure(.fixed(width: max(0, i < w.count ? w[i] : 0), height: c.maxH)) }
        return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in
            var x = edge
            for (i, q) in p.enumerated() { q.placeRelative(x: x, y: 0); x += (i < w.count ? w[i] : 0) + TableLook.gap }
        }
    }
}

#endif
