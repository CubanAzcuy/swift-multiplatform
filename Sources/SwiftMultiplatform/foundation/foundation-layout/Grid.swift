/*
 * Copyright 2025 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. Sizes are points, so shares are not rounded to whole pixels; `Modifier.gridItem` is not
// limited to a GridScope, and Kotlin's `column(percentage)` is `column(fraction:)`.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's `Grid`: rows and columns of fixed, fraction, fr, min-content, max-content, auto and minmax tracks, with items placed by
/// index, range, named area or automatically.
public func Grid(_ modifier: Modifier = .empty, config: @escaping (GridConfigurationScope) -> Void,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
    Layout(modifier, measurePolicy: GridMeasurePolicy(config: config), file: file, line: line, column: column, content: content)
}

public enum GridScope {
    public static let MaxGridIndex = 1000
    public static let GridIndexUnspecified = 0
}

public extension Modifier {
    /// Rows and columns count from 1, negative ones from the end; 0 leaves it to the grid.
    __consuming func gridItem(row: Int = 0, column: Int = 0, rowSpan: Int = 1, columnSpan: Int = 1, alignment: Alignment = .topStart) -> Modifier {
        let limit = -GridScope.MaxGridIndex...GridScope.MaxGridIndex
        precondition(limit.contains(row) && limit.contains(column), "row and column must be between -1000 and 1000")
        precondition(rowSpan > 0 && columnSpan > 0, "rowSpan and columnSpan must be > 0")
        return then(GridItemElement(areaId: nil, row: row, column: column, rowSpan: rowSpan, columnSpan: columnSpan, alignment: alignment))
    }
    __consuming func gridItem(rows: ClosedRange<Int>, columns: ClosedRange<Int>, alignment: Alignment = .topStart) -> Modifier {
        gridItem(row: rows.lowerBound, column: columns.lowerBound, rowSpan: rows.count, columnSpan: columns.count, alignment: alignment)
    }
    __consuming func gridItem(areaId: AnyHashable, alignment: Alignment = .topStart) -> Modifier {
        then(GridItemElement(areaId: areaId, row: 0, column: 0, rowSpan: 1, columnSpan: 1, alignment: alignment))
    }
}

public enum GridFlow: Equatable {
    case row, column
    public static let Row = GridFlow.row, Column = GridFlow.column
}

/// A share of the space left over.
public struct Fr: Equatable {
    public var value: CGFloat
    public init(_ value: CGFloat) { self.value = value }
}
public extension Int { var fr: Fr { Fr(CGFloat(self)) } }
public extension Double { var fr: Fr { Fr(CGFloat(self)) } }
#if canImport(UIKit)         // elsewhere CGFloat is Double
public extension CGFloat { var fr: Fr { Fr(self) } }
#endif

/// The size of a row or column.
public enum GridTrackSize: Equatable {
    case fixed(CGFloat)
    case percentage(CGFloat)
    case flex(CGFloat)
    case minContent, maxContent, auto
    /// At least the points, then a share like `flex`.
    case minMax(CGFloat, CGFloat)

    public static let MinContent = GridTrackSize.minContent, MaxContent = GridTrackSize.maxContent, Auto = GridTrackSize.auto
    public static func Fixed(_ size: CGFloat) -> GridTrackSize {
        precondition(size >= 0, "Fixed size must be non-negative and specified (was \(size))")
        return .fixed(size)
    }
    public static func Percentage(_ value: CGFloat) -> GridTrackSize {
        precondition(value >= 0, "Percentage cannot be negative")
        return .percentage(value)
    }
    public static func Flex(_ weight: Fr) -> GridTrackSize {
        precondition(weight.value >= 0, "Flex weight must be non-negative")
        return .flex(weight.value)
    }
    public static func MinMax(_ min: CGFloat, _ max: Fr) -> GridTrackSize {
        precondition(min >= 0 && max.value >= 0, "minmax values must be non-negative")
        return .minMax(min, max.value)
    }
    fileprivate var isDefinite: Bool {
        switch self {
        case .fixed, .percentage: return true
        default: return false
        }
    }
    fileprivate var weight: CGFloat {
        switch self {
        case .flex(let w), .minMax(_, let w): return w
        default: return 0
        }
    }
}
public typealias GridTrackSpec = GridTrackSize

/// What Grid's config sets.
public final class GridConfigurationScope {
    public let constraints: Constraints
    public let density: CGFloat
    public var flow = GridFlow.row
    var columnSpecs: [GridTrackSize] = [], rowSpecs: [GridTrackSize] = []
    var namedAreas: [AnyHashable: (row: Int, column: Int, rowSpan: Int, columnSpan: Int)] = [:]
    var columnGapSize: CGFloat = 0, rowGapSize: CGFloat = 0

    init(constraints: Constraints, density: CGFloat) { self.constraints = constraints; self.density = density }

    public func column(_ size: CGFloat) { column(GridTrackSize.Fixed(size)) }
    public func column(_ weight: Fr) { column(GridTrackSize.Flex(weight)) }
    public func column(fraction: CGFloat) { column(GridTrackSize.Percentage(fraction)) }
    public func column(_ size: GridTrackSize) { columnSpecs.append(size) }
    public func row(_ size: CGFloat) { row(GridTrackSize.Fixed(size)) }
    public func row(_ weight: Fr) { row(GridTrackSize.Flex(weight)) }
    public func row(fraction: CGFloat) { row(GridTrackSize.Percentage(fraction)) }
    public func row(_ size: GridTrackSize) { rowSpecs.append(size) }
    public func columns(_ specs: GridTrackSpec...) { specs.forEach { column($0) } }
    public func rows(_ specs: GridTrackSpec...) { specs.forEach { row($0) } }
    public func minmax(_ min: CGFloat, _ max: Fr) -> GridTrackSize { .MinMax(min, max) }

    public func area(_ areaId: AnyHashable, row: Int = 0, column: Int = 0, rowSpan: Int = 1, columnSpan: Int = 1) {
        let limit = -GridScope.MaxGridIndex...GridScope.MaxGridIndex
        precondition(row != 0 || column != 0, "An area must specify at least a row or a column.")
        precondition(limit.contains(row) && limit.contains(column), "row and column must be between -1000 and 1000")
        precondition((1...GridScope.MaxGridIndex).contains(rowSpan) && (1...GridScope.MaxGridIndex).contains(columnSpan), "spans must be between 1 and 1000")
        namedAreas[areaId] = (row, column, rowSpan, columnSpan)
    }
    public func area(_ areaId: AnyHashable, rows: ClosedRange<Int>, columns: ClosedRange<Int>) {
        area(areaId, row: rows.lowerBound, column: columns.lowerBound, rowSpan: rows.count, columnSpan: columns.count)
    }
    public func gap(_ all: CGFloat) { rowGap(all); columnGap(all) }
    public func gap(row: CGFloat, column: CGFloat) { rowGap(row); columnGap(column) }
    public func columnGap(_ gap: CGFloat) { precondition(gap >= 0, "Column gap must be non-negative"); columnGapSize = gap }
    public func rowGap(_ gap: CGFloat) { precondition(gap >= 0, "Row gap must be non-negative"); rowGapSize = gap }
}

struct GridItemElement: ModifierNodeElement {
    let areaId: AnyHashable?
    let row, column, rowSpan, columnSpan: Int
    let alignment: Alignment
    func create() -> GridItemNode { let n = GridItemNode(); n.element = self; return n }
    func update(_ node: GridItemNode) { if node.element != self { node.element = self; node.owner?.parent?.requestLayout() } }
}
final class GridItemNode: ModifierNode, ParentDataModifierNode {
    var element: GridItemElement?
    func modifyParentData(_ parentData: Any?) -> Any? { self }
}

// MARK: - Placing items in cells

final class GridItem {
    let measurable: Measurable?
    let row, column, rowSpan, columnSpan: Int
    let alignment: Alignment
    var placeable: Placeable?
    var offset = CGPoint.zero
    var spannedWidth: CGFloat = 0
    init(_ measurable: Measurable?, _ row: Int, _ column: Int, _ rowSpan: Int, _ columnSpan: Int, _ alignment: Alignment) {
        self.measurable = measurable; self.row = row; self.column = column
        self.rowSpan = rowSpan; self.columnSpan = columnSpan; self.alignment = alignment
    }
}

private func resolveToZeroBasedIndex(_ index: Int, _ count: Int) -> Int? {
    if index == 0 { return nil }
    if index > 0 { return index - 1 }
    return count + index >= 0 ? count + index : nil
}

/// Where every child goes, and how many columns and rows there are.
func resolveGridItemIndices(_ measurables: [Measurable], _ config: GridConfigurationScope) -> (items: [GridItem], columns: Int, rows: Int) {
    let maxIndex = GridScope.MaxGridIndex, flow = config.flow
    let explicitColumns = config.columnSpecs.count, explicitRows = config.rowSpecs.count
    var items: [GridItem] = []
    var occupied = Set<Int>()
    var maxRow = explicitRows, maxColumn = explicitColumns
    var cursorRow = 0, cursorColumn = 0
    func isOccupied(_ row: Int, _ column: Int, _ rowSpan: Int, _ columnSpan: Int) -> Bool {
        if row + rowSpan > maxIndex || column + columnSpan > maxIndex { return true }
        for r in row..<row + rowSpan { for c in column..<column + columnSpan where occupied.contains(r << 16 | c) { return true } }
        return false
    }
    for measurable in measurables {
        var rowSpan = 1, columnSpan = 1, requestedRow: Int?, requestedColumn: Int?
        var alignment = Alignment.topStart
        if let data = (measurable.parentData as? GridItemNode)?.element {
            alignment = data.alignment
            var row = data.row, column = data.column
            if let id = data.areaId {
                if let area = config.namedAreas[id] { (row, column, rowSpan, columnSpan) = area }
            } else {
                rowSpan = data.rowSpan; columnSpan = data.columnSpan
            }
            if row == 0 && explicitRows > 0 && flow == .column { rowSpan = min(rowSpan, explicitRows) }
            if column == 0 && explicitColumns > 0 && flow == .row { columnSpan = min(columnSpan, explicitColumns) }
            requestedRow = resolveToZeroBasedIndex(row, explicitRows)
            requestedColumn = resolveToZeroBasedIndex(column, explicitColumns)
        }
        var finalRow = 0, finalColumn = 0
        if let r = requestedRow, let c = requestedColumn {
            finalRow = r; finalColumn = c
        } else if let r = requestedRow {
            finalRow = r
            var candidate = flow == .row && r == cursorRow ? cursorColumn : 0
            while candidate < maxIndex {
                if !isOccupied(r, candidate, rowSpan, columnSpan) { finalColumn = candidate; break }
                candidate += 1
            }
        } else if let c = requestedColumn {
            finalColumn = c
            var candidate = flow == .column && c == cursorColumn ? cursorRow : 0
            while candidate < maxIndex {
                if !isOccupied(candidate, c, rowSpan, columnSpan) { finalRow = candidate; break }
                candidate += 1
            }
        } else {
            var row = cursorRow, column = cursorColumn
            while row < maxIndex && column < maxIndex {
                if flow == .row {
                    if explicitColumns > 0 && column + columnSpan > explicitColumns && column > 0 { column = 0; row += 1; continue }
                } else {
                    if explicitRows > 0 && row + rowSpan > explicitRows && row > 0 { row = 0; column += 1; continue }
                }
                if !isOccupied(row, column, rowSpan, columnSpan) { finalRow = row; finalColumn = column; break }
                if flow == .row {
                    column += 1
                    if column > maxIndex { column = 0; row += 1 }
                } else {
                    row += 1
                    if row > maxIndex { row = 0; column += 1 }
                }
            }
        }
        for r in finalRow..<finalRow + rowSpan { for c in finalColumn..<finalColumn + columnSpan { occupied.insert(r << 16 | c) } }
        items.append(GridItem(measurable, finalRow, finalColumn, rowSpan, columnSpan, alignment))
        maxRow = max(maxRow, finalRow + rowSpan)
        maxColumn = max(maxColumn, finalColumn + columnSpan)
        if requestedRow == nil && requestedColumn == nil {
            if flow == .row { cursorRow = finalRow; cursorColumn = finalColumn + columnSpan }
            else { cursorRow = finalRow + rowSpan; cursorColumn = finalColumn }
        }
    }
    let sorted = items.enumerated().sorted { ($0.element.row, $0.element.column, $0.offset) < ($1.element.row, $1.element.column, $1.offset) }
    return (sorted.map(\.element), maxColumn, maxRow)
}

// MARK: - Track sizes

/// The sizes of the tracks of one axis. `minSize` and `maxSize` are an item's intrinsic sizes along it, `spanSize` what a spanning item needs.
private func gridTrackSizes(_ specs: [GridTrackSize], _ count: Int, _ available: CGFloat, _ gap: CGFloat, _ items: [GridItem], rows: Bool,
                            _ minSize: (GridItem) -> CGFloat, _ maxSize: (GridItem) -> CGFloat, _ spanSize: (GridItem) -> CGFloat) -> [CGFloat] {
    if count == 0 { return [] }
    let space = available == .infinity ? .infinity : max(0, available - gap * CGFloat(count - 1))
    func spec(_ i: Int) -> GridTrackSize { i < specs.count ? specs[i] : .auto }
    var single = [[GridItem]](repeating: [], count: count)
    for item in items where (rows ? item.rowSpan : item.columnSpan) == 1 { single[rows ? item.row : item.column].append(item) }
    var sizes = [CGFloat](repeating: 0, count: count)
    var autoTracks: [(index: Int, max: CGFloat)] = []
    var totalFlex: CGFloat = 0
    for i in 0..<count {
        func smallest() -> CGFloat { single[i].reduce(0) { max($0, minSize($1)) } }     // no array for the maximum
        func largest() -> CGFloat { single[i].reduce(0) { max($0, maxSize($1)) } }
        totalFlex += spec(i).weight
        switch spec(i) {
        case .fixed(let v): sizes[i] = v
        case .percentage(let f): sizes[i] = space == .infinity ? largest() : f * space
        case .flex, .minContent: sizes[i] = smallest()
        case .maxContent: sizes[i] = largest()
        case .auto:
            if space == .infinity { sizes[i] = largest() } else { autoTracks.append((i, largest())); sizes[i] = smallest() }
        case .minMax(let low, _): sizes[i] = low
        }
    }
    // Items over several tracks: what is missing is shared by those that may grow.
    for item in items {
        let start = rows ? item.row : item.column, span = rows ? item.rowSpan : item.columnSpan
        if span <= 1 { continue }
        let tracks = start..<min(start + span, count)
        let growing = tracks.filter { !spec($0).isDefinite }
        let current = tracks.reduce(CGFloat(span - 1) * gap) { $0 + sizes[$1] }
        let missing = spanSize(item) - current
        if missing > 0 && !growing.isEmpty { growing.forEach { sizes[$0] += missing / CGFloat(growing.count) } }
    }
    // Auto tracks grow toward their max-content size.
    if space != .infinity && !autoTracks.isEmpty {
        let remaining = space - sizes.reduce(0, +)
        let potentials = autoTracks.map { max(0, $0.max - sizes[$0.index]) }
        let total = potentials.reduce(0, +)
        if remaining > 0 && total > 0 {
            for (n, track) in autoTracks.enumerated() {
                sizes[track.index] += remaining >= total ? potentials[n] : potentials[n] / total * remaining
            }
        }
    }
    // fr tracks share what is left.
    let remaining = space == .infinity ? 0 : max(0, space - sizes.reduce(0, +))
    if totalFlex > 0 && remaining > 0 {
        for i in 0..<count where spec(i).weight > 0 { sizes[i] += spec(i).weight / totalFlex * remaining }
    }
    return sizes
}

/// The size of `span` tracks from `start`, with the gaps between them.
private func spannedSize(_ sizes: [CGFloat], _ start: Int, _ span: Int, _ gap: CGFloat) -> CGFloat {
    let tracks = start..<min(start + span, sizes.count)
    return tracks.reduce(CGFloat(max(0, tracks.count - 1)) * gap) { $0 + sizes[$1] }
}

struct GridMeasurePolicy: MeasurePolicy {
    let config: (GridConfigurationScope) -> Void

    func measure(_ scope: MeasureScope, _ measurables: [Measurable], _ constraints: Constraints) -> MeasureResult {
        let grid = GridConfigurationScope(constraints: constraints, density: scope.density)
        config(grid)
        let (items, columnCount, rowCount) = resolveGridItemIndices(measurables, grid)
        let columnGap = grid.columnGapSize, rowGap = grid.rowGapSize
        let widths = gridTrackSizes(grid.columnSpecs, columnCount, constraints.maxW, columnGap, items, rows: false,
                                    { $0.measurable?.minIntrinsicWidth(.infinity) ?? 0 }, { $0.measurable?.maxIntrinsicWidth(.infinity) ?? 0 },
                                    { $0.measurable?.maxIntrinsicWidth(.infinity) ?? 0 })
        func width(_ item: GridItem) -> CGFloat { spannedSize(widths, item.column, item.columnSpan, columnGap) }
        let heights = gridTrackSizes(grid.rowSpecs, rowCount, constraints.maxH, rowGap, items, rows: true,
                                     { $0.measurable?.minIntrinsicHeight(width($0)) ?? 0 }, { $0.measurable?.maxIntrinsicHeight(width($0)) ?? 0 },
                                     { $0.measurable?.maxIntrinsicHeight(width($0)) ?? 0 })
        for item in items {
            let cell = CGSize(width: width(item), height: spannedSize(heights, item.row, item.rowSpan, rowGap))
            guard let placeable = item.measurable?.measure(Constraints(maxW: cell.width, maxH: cell.height)) else { continue }
            item.placeable = placeable
            item.spannedWidth = cell.width
            item.offset = item.alignment.align(placeable.size, cell, scope.layoutDirection)
        }
        func offsets(_ sizes: [CGFloat], _ gap: CGFloat) -> [CGFloat] {
            var at: CGFloat = 0
            return sizes.map { size in defer { at += size + gap }; return at }
        }
        let totalWidth = widths.reduce(CGFloat(max(0, columnCount - 1)) * columnGap, +)
        let totalHeight = heights.reduce(CGFloat(max(0, rowCount - 1)) * rowGap, +)
        let layoutWidth = constraints.constrainWidth(totalWidth), rtl = scope.layoutDirection == .rtl
        return scope.layout(layoutWidth, constraints.constrainHeight(totalHeight)) { _ in
            let x = offsets(widths, columnGap), y = offsets(heights, rowGap)
            for item in items {
                let column = rtl ? layoutWidth - x[item.column] - item.spannedWidth : x[item.column]
                item.placeable?.place(x: column + item.offset.x, y: y[item.row] + item.offset.y)
            }
        }
    }
}
#endif
