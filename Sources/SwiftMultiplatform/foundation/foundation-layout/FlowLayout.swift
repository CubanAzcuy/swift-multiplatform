/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.foundation.layout.FlowLayout: FlowRow / FlowColumn.
// Items are laid out along the main axis and wrap to a new line when the next one does not fit,
// when `maxItemsInEachRow` is reached, or never past `maxLines`.

/// Compose's `FlowRowOverflow` / `FlowColumnOverflow` (Clip and Visible; the expand/collapse
/// indicators are not supported yet).
public enum FlowLayoutOverflow: Equatable {
    /// Items past `maxLines` are not placed (Compose's default).
    case clip
    /// Items past `maxLines` are placed on extra lines anyway.
    case visible
    public static let Clip = FlowLayoutOverflow.clip
    public static let Visible = FlowLayoutOverflow.visible
}
public typealias FlowRowOverflow = FlowLayoutOverflow
public typealias FlowColumnOverflow = FlowLayoutOverflow

/// Lays out items in rows, wrapping to a new row when the row is full.
/// Defaults match Compose: `Arrangement.start`, `Arrangement.top`, `itemVerticalAlignment: .top`.
public func FlowRow(_ modifier: Modifier = .empty,
                    horizontalArrangement: Arrangement = .start,
                    verticalArrangement: Arrangement = .top,
                    itemVerticalAlignment: VAlign = .top,
                    maxItemsInEachRow: Int = .max,
                    maxLines: Int = .max,
                    overflow: FlowRowOverflow = .clip,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    content: @escaping () -> Void) {
    Layout(modifier, file: file, line: line, column: column, content: content) { scope, measurables, constraints in
        flowMeasure(scope, measurables, constraints, horizontal: true,
                    mainArrangement: horizontalArrangement, crossArrangement: verticalArrangement,
                    crossAlign: itemVerticalAlignment.offset, maxItems: maxItemsInEachRow,
                    maxLines: maxLines, overflow: overflow)
    }
}

/// Lays out items in columns, wrapping to a new column when the column is full.
public func FlowColumn(_ modifier: Modifier = .empty,
                       verticalArrangement: Arrangement = .top,
                       horizontalArrangement: Arrangement = .start,
                       itemHorizontalAlignment: HAlign = .start,
                       maxItemsInEachColumn: Int = .max,
                       maxLines: Int = .max,
                       overflow: FlowColumnOverflow = .clip,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                       content: @escaping () -> Void) {
    Layout(modifier, file: file, line: line, column: column, content: content) { scope, measurables, constraints in
        flowMeasure(scope, measurables, constraints, horizontal: false,
                    mainArrangement: verticalArrangement, crossArrangement: horizontalArrangement,
                    crossAlign: itemHorizontalAlignment.offset, maxItems: maxItemsInEachColumn,
                    maxLines: maxLines, overflow: overflow)
    }
}

/// FlowRowScope / FlowColumnScope: `Modifier.fillMaxRowHeight(fraction)` / `fillMaxColumnWidth(fraction)`.
/// The item is re-measured to fill that fraction of its line's cross size (Compose's FlowLayoutData).
struct FlowFillElement: ModifierNodeElement {
    let fraction: CGFloat
    func create() -> FlowFillNode { let n = FlowFillNode(); n.fraction = fraction; return n }
    func update(_ node: FlowFillNode) { if node.fraction != fraction { node.fraction = fraction; node.owner?.parent?.requestLayout() } }
}
final class FlowFillNode: ModifierNode, ParentDataModifierNode {
    var fraction: CGFloat = 1
    func modifyParentData(_ parentData: Any?) -> Any? { FlowLayoutData(fillCrossAxisFraction: fraction) }
}
struct FlowLayoutData { let fillCrossAxisFraction: CGFloat }

public extension Modifier {
    /// Compose's `FlowRowScope.fillMaxRowHeight(fraction)`.
    func fillMaxRowHeight(_ fraction: CGFloat = 1) -> Modifier { then(FlowFillElement(fraction: fraction)) }
    /// Compose's `FlowColumnScope.fillMaxColumnWidth(fraction)`.
    func fillMaxColumnWidth(_ fraction: CGFloat = 1) -> Modifier { then(FlowFillElement(fraction: fraction)) }
}

// MARK: - ContextualFlowRow / ContextualFlowColumn

/// Compose's ContextualFlowRowItemScope: where the item is about to be placed, so it can adapt.
public struct ContextualFlowItemScope {
    public let lineIndex: Int
    public let indexInLine: Int
    /// Main-axis space left on the current line (Compose's maxWidthInLine / maxHeightInLine).
    public let maxMainAxisSizeInLine: CGFloat
    /// Cross-axis constraint (Compose's maxHeight / maxWidth).
    public let maxCrossAxisSize: CGFloat
    public var maxWidthInLine: CGFloat { maxMainAxisSizeInLine }
    public var maxHeightInLine: CGFloat { maxMainAxisSizeInLine }
    public var maxHeight: CGFloat { maxCrossAxisSize }
    public var maxWidth: CGFloat { maxCrossAxisSize }
}

/// Compose's ContextualFlowRow: items are composed one at a time with their line context, so an item
/// can change itself (or not compose at all) depending on the space left. Items not needed past
/// `maxLines` are never composed.
public func ContextualFlowRow(itemCount: Int, _ modifier: Modifier = .empty,
                              horizontalArrangement: Arrangement = .start, verticalArrangement: Arrangement = .top,
                              itemVerticalAlignment: VAlign = .top, maxItemsInEachRow: Int = .max, maxLines: Int = .max,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                              content: @escaping (ContextualFlowItemScope, Int) -> Void) {
    SubcomposeLayout(modifier, file: file, line: line, column: column) { scope, c in
        contextualFlowMeasure(scope, c, horizontal: true, itemCount: itemCount, main: horizontalArrangement,
                              cross: verticalArrangement, crossAlign: itemVerticalAlignment.offset,
                              maxItems: maxItemsInEachRow, maxLines: maxLines, content: content)
    }
}

/// Compose's ContextualFlowColumn.
public func ContextualFlowColumn(itemCount: Int, _ modifier: Modifier = .empty,
                                 verticalArrangement: Arrangement = .top, horizontalArrangement: Arrangement = .start,
                                 itemHorizontalAlignment: HAlign = .start, maxItemsInEachColumn: Int = .max,
                                 maxLines: Int = .max,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                 content: @escaping (ContextualFlowItemScope, Int) -> Void) {
    SubcomposeLayout(modifier, file: file, line: line, column: column) { scope, c in
        contextualFlowMeasure(scope, c, horizontal: false, itemCount: itemCount, main: verticalArrangement,
                              cross: horizontalArrangement, crossAlign: itemHorizontalAlignment.offset,
                              maxItems: maxItemsInEachColumn, maxLines: maxLines, content: content)
    }
}

func contextualFlowMeasure(_ scope: SubcomposeMeasureScope, _ c: Constraints, horizontal: Bool, itemCount: Int,
                           main: Arrangement, cross: Arrangement, crossAlign: @escaping (CGFloat) -> CGFloat,
                           maxItems: Int, maxLines: Int,
                           content: @escaping (ContextualFlowItemScope, Int) -> Void) -> MeasureResult {
    let mainMax = horizontal ? c.maxW : c.maxH, crossMax = horizontal ? c.maxH : c.maxW
    // Compose gives nothing its own size in these cases.
    if itemCount <= 0 || maxLines == 0 || maxItems == 0 || c.maxH == 0 { return scope.layout(0, 0) { _ in } }
    let gap = main.spacing
    let childConstraints = horizontal ? Constraints(maxW: mainMax, maxH: crossMax) : Constraints(maxW: crossMax, maxH: mainMax)
    var lines: [[FlowItem]] = [[]]
    var used: CGFloat = 0
    var index = 0
    items: while index < itemCount {
        let lineIdx = lines.count - 1
        let inLine = lines[lineIdx].count
        let left = inLine == 0 ? mainMax : max(0, mainMax - used - gap)
        let ctxScope = ContextualFlowItemScope(lineIndex: lineIdx, indexInLine: inLine, maxMainAxisSizeInLine: left,
                                               maxCrossAxisSize: crossMax)
        let i = index
        let slot = ContextualSlot(index: i, line: lineIdx, inLine: inLine)
        let ms = scope.subcompose(slot) { content(ctxScope, i) }
        // Every composable an index emits is an item of its own.
        for (j, m) in ms.enumerated() {
            let item = flowItem(m, childConstraints, horizontal: horizontal)
            var line = lines.count - 1
            if !lines[line].isEmpty && (used + gap + item.main > mainMax + 0.001 || lines[line].count >= maxItems) {
                if j == 0 {
                    // Doesn't fit: drop this attempt, start a new line and compose the item again with the new context.
                    scope.unuse(slot)
                    if lines.count >= maxLines { break items }
                    lines.append([]); used = 0
                    continue items
                }
                if lines.count >= maxLines { break items }
                lines.append([]); line += 1
            }
            used = lines[line].isEmpty ? item.main : used + gap + item.main
            lines[line].append(item)
        }
        index += 1
    }
    flowResize(&lines, horizontal: horizontal, gap: gap, mainMax: mainMax, crossMax: crossMax)
    lines.removeAll { $0.isEmpty }
    let lineCross = lines.map { $0.map(\.cross).max() ?? 0 }
    let lineMain = lines.map { l in l.reduce(0) { $0 + $1.main } + gap * CGFloat(max(0, l.count - 1)) }
    let mainSize = min(max(lineMain.max() ?? 0, horizontal ? c.minW : c.minH), mainMax)
    let crossSize = min(max(lineCross.reduce(0, +) + cross.spacing * CGFloat(max(0, lines.count - 1)),
                            horizontal ? c.minH : c.minW), crossMax)
    let crossOffsets = cross.arrange(crossSize, lineCross)
    return scope.layout(horizontal ? mainSize : crossSize, horizontal ? crossSize : mainSize) { _ in
        for (li, line) in lines.enumerated() {
            let offs = main.arrange(mainSize, line.map(\.main))
            for (i, it) in line.enumerated() {
                let cp = crossOffsets[li] + it.crossOffset(lineCross[li] - it.cross, horizontal, crossAlign)
                if horizontal { it.p.placeRelative(x: offs[i], y: cp) } else { it.p.placeRelative(x: cp, y: offs[i]) }
            }
        }
    }
}

struct FlowItem {
    var p: Placeable
    var main, cross: CGFloat
    let m: Measurable
    let weight: CGFloat
    let fill: Bool
    let crossFill: CGFloat?
    /// The child's own `align`, as in RowScope.
    let align: Alignment?

    func crossOffset(_ space: CGFloat, _ horizontal: Bool, _ fallback: (CGFloat) -> CGFloat) -> CGFloat {
        guard let align else { return fallback(space) }
        return horizontal ? align.v.offset(space) : align.h.offset(space)
    }
}

/// A child measured for wrapping. A weighted one counts by its min intrinsic size, as in Compose.
func flowItem(_ m: Measurable, _ constraints: Constraints, horizontal: Bool) -> FlowItem {
    let p = m.measure(constraints)
    let modifier = (((m as? IntrinsicStandIn)?.of ?? m) as? NodeMeasurable)?.node.modifier
    let weight = modifier?.weight ?? 0
    let fill = modifier?.elements.contains { if case .weight(_, let f) = $0 { return f } else { return false } } ?? false
    var main = horizontal ? p.width : p.height, cross = horizontal ? p.height : p.width
    let mainMax = horizontal ? constraints.maxW : constraints.maxH, crossMax = horizontal ? constraints.maxH : constraints.maxW
    if weight > 0 && mainMax.isFinite {
        main = min(mainMax, horizontal ? m.minIntrinsicWidth(crossMax) : m.minIntrinsicHeight(crossMax))
        cross = min(crossMax, horizontal ? m.minIntrinsicHeight(main) : m.minIntrinsicWidth(main))
    }
    return FlowItem(p: p, main: main, cross: cross, m: m, weight: weight, fill: fill,
                    crossFill: (m.parentData as? FlowLayoutData)?.fillCrossAxisFraction, align: modifier?.parentAlignment)
}

/// Shares each line's free space between its weighted items, then applies fillMaxRowHeight / fillMaxColumnWidth.
func flowResize(_ lines: inout [[FlowItem]], horizontal: Bool, gap: CGFloat, mainMax: CGFloat, crossMax: CGFloat) {
    // Weights: Compose gives weighted items of a line the space left over, split by weight; `fill = false` lets an item
    // be smaller than its share.
    for li in lines.indices {
        let total = lines[li].reduce(0) { $0 + $1.weight }
        guard total > 0, mainMax.isFinite else { continue }
        let fixed = lines[li].filter { $0.weight == 0 }.reduce(0) { $0 + $1.main } + gap * CGFloat(max(0, lines[li].count - 1))
        let remaining = max(0, mainMax - fixed)
        for i in lines[li].indices where lines[li][i].weight > 0 {
            let share = PixelGrid.floor(remaining * lines[li][i].weight / total)
            let it = lines[li][i]
            let c = horizontal ? Constraints(minW: it.fill ? share : 0, maxW: share, minH: 0, maxH: crossMax)
                               : Constraints(minW: 0, maxW: crossMax, minH: it.fill ? share : 0, maxH: share)
            let p = it.m.measure(c)
            lines[li][i].p = p; lines[li][i].main = horizontal ? p.width : p.height; lines[li][i].cross = horizontal ? p.height : p.width
        }
    }
    // fillMaxRowHeight / fillMaxColumnWidth: re-measure to a fraction of the line's cross size.
    for li in lines.indices {
        let lineCrossSize = lines[li].map(\.cross).max() ?? 0
        for i in lines[li].indices {
            guard let f = lines[li][i].crossFill else { continue }
            let it = lines[li][i]
            let target = PixelGrid.round(lineCrossSize * f)
            let c = horizontal ? Constraints(minW: it.main, maxW: it.main, minH: target, maxH: target)
                               : Constraints(minW: target, maxW: target, minH: it.main, maxH: it.main)
            let p = it.m.measure(c)
            lines[li][i].p = p; lines[li][i].cross = horizontal ? p.height : p.width
        }
    }
}

/// Slot id: an item is recomposed when its line context changes.
struct ContextualSlot: Hashable { let index: Int; let line: Int; let inLine: Int }

/// Shared measure for both orientations; "main" is the wrapping axis.
func flowMeasure(_ scope: MeasureScope, _ measurables: [Measurable], _ constraints: Constraints,
                 horizontal: Bool, mainArrangement: Arrangement, crossArrangement: Arrangement,
                 crossAlign: @escaping (CGFloat) -> CGFloat, maxItems: Int, maxLines: Int,
                 overflow: FlowLayoutOverflow) -> MeasureResult {
    let mainMax = horizontal ? constraints.maxW : constraints.maxH
    let crossMax = horizontal ? constraints.maxH : constraints.maxW
    // Children get the full main extent and unbounded cross extent, as in Compose.
    let childConstraints = horizontal ? Constraints(maxW: mainMax, maxH: crossMax)
                                      : Constraints(maxW: crossMax, maxH: mainMax)
    let gap = mainArrangement.spacing
    // Compose gives nothing its own size in these cases.
    if maxLines == 0 || maxItems == 0 || measurables.isEmpty || (constraints.maxH == 0 && overflow != .visible) {
        return scope.layout(0, 0) { _ in }
    }
    let lineLimit = overflow == .visible ? Int.max : max(0, maxLines)

    var lines: [[FlowItem]] = []  // mutated by the weight and cross-fill passes
    var current: [FlowItem] = []
    var used: CGFloat = 0
    var crossLeft = crossMax, lineCrossMax: CGFloat = 0, full = false      // FlowLayoutBuildingBlocks.getWrapInfo
    for m in measurables {
        if full { break }
        let item = flowItem(m, childConstraints, horizontal: horizontal)
        let needed = current.isEmpty ? item.main : used + gap + item.main
        if !current.isEmpty && (needed > mainMax + 0.001 || current.count >= maxItems) {
            lines.append(current)
            current = []
            used = 0
            crossLeft -= crossArrangement.spacing + lineCrossMax
            lineCrossMax = 0
            if lines.count >= lineLimit { full = true; break }
        }
        // What doesn't fit the other way ends it all, unless it may be seen outside.
        if overflow != .visible, item.cross > crossLeft + 0.001 { full = true; break }
        lineCrossMax = max(lineCrossMax, item.cross)
        used = current.isEmpty ? item.main : used + gap + item.main
        current.append(item)
    }
    if !current.isEmpty && lines.count < lineLimit { lines.append(current) }
    flowResize(&lines, horizontal: horizontal, gap: gap, mainMax: mainMax, crossMax: crossMax)

    let lineMains = lines.map { l in l.reduce(0) { $0 + $1.main } + gap * CGFloat(max(0, l.count - 1)) }
    let lineCross = lines.map { l in l.map(\.cross).max() ?? 0 }
    let crossGap = crossArrangement.spacing
    let contentMain = lineMains.max() ?? 0
    let contentCross = lineCross.reduce(0, +) + crossGap * CGFloat(max(0, lines.count - 1))

    // As in Compose: the widest line, at least the min constraint (fillMaxWidth makes arrangements spread).
    let mainSize = min(max(contentMain, horizontal ? constraints.minW : constraints.minH), mainMax)
    let crossSize = min(max(contentCross, horizontal ? constraints.minH : constraints.minW), crossMax)
    let lineOffsets = crossArrangement.arrange(crossSize, lineCross)

    let width = horizontal ? mainSize : crossSize
    let height = horizontal ? crossSize : mainSize
    return scope.layout(width, height) { _ in
        for (li, line) in lines.enumerated() {
            let offsets = mainArrangement.arrange(mainSize, line.map(\.main))
            for (i, item) in line.enumerated() {
                let crossPos = lineOffsets[li] + item.crossOffset(lineCross[li] - item.cross, horizontal, crossAlign)
                if horizontal {
                    item.p.placeRelative(x: offsets[i], y: crossPos)
                } else {
                    item.p.placeRelative(x: crossPos, y: offsets[i])
                }
            }
        }
    }
}
#endif
