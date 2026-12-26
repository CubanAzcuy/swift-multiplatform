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
// when `maxItemsInEachRow` is reached, or never past `maxLines`. Modified for SwiftMultiplatform: translated to Swift.

/// Compose's `FlowRowOverflow` / `FlowColumnOverflow` (and the contextual ones): what happens to the items past `maxLines`.
public struct FlowLayoutOverflow: Equatable {
    enum OverflowType: Equatable { case visible, clip, expandIndicator, expandOrCollapseIndicator }
    let type: OverflowType
    var minLinesToShowCollapse = 0
    var minCrossAxisSizeToShowCollapse: CGFloat = 0
    var expand: ((FlowLayoutOverflowScope) -> Void)? = nil
    var collapse: ((FlowLayoutOverflowScope) -> Void)? = nil

    /// Items past `maxLines` are not placed (Compose's default).
    public static let clip = FlowLayoutOverflow(type: .clip)
    /// Items past `maxLines` are placed on extra lines anyway.
    public static let visible = FlowLayoutOverflow(type: .visible)
    public static let Clip = clip
    public static let Visible = visible

    /// `content` takes the place of the first item that doesn't fit, such as a "+3" button.
    public static func expandIndicator(_ content: @escaping (FlowLayoutOverflowScope) -> Void) -> FlowLayoutOverflow {
        FlowLayoutOverflow(type: .expandIndicator, expand: content)
    }
    /// As `expandIndicator`, and `collapseIndicator` follows the last item when all are shown in at least that many rows and that height.
    public static func expandOrCollapseIndicator(expandIndicator: @escaping (FlowLayoutOverflowScope) -> Void,
                                                 collapseIndicator: @escaping (FlowLayoutOverflowScope) -> Void,
                                                 minRowsToShowCollapse: Int = 1, minHeightToShowCollapse: Dp = 0) -> FlowLayoutOverflow {
        FlowLayoutOverflow(type: .expandOrCollapseIndicator, minLinesToShowCollapse: minRowsToShowCollapse,
                           minCrossAxisSizeToShowCollapse: minHeightToShowCollapse, expand: expandIndicator, collapse: collapseIndicator)
    }
    /// The same for columns.
    public static func expandOrCollapseIndicator(expandIndicator: @escaping (FlowLayoutOverflowScope) -> Void,
                                                 collapseIndicator: @escaping (FlowLayoutOverflowScope) -> Void,
                                                 minColumnsToShowCollapse: Int, minWidthToShowCollapse: Dp = 0) -> FlowLayoutOverflow {
        expandOrCollapseIndicator(expandIndicator: expandIndicator, collapseIndicator: collapseIndicator,
                                  minRowsToShowCollapse: minColumnsToShowCollapse, minHeightToShowCollapse: minWidthToShowCollapse)
    }

    var hasIndicator: Bool { type == .expandIndicator || type == .expandOrCollapseIndicator }

    public static func == (a: FlowLayoutOverflow, b: FlowLayoutOverflow) -> Bool {
        a.type == b.type && a.minLinesToShowCollapse == b.minLinesToShowCollapse && a.minCrossAxisSizeToShowCollapse == b.minCrossAxisSizeToShowCollapse
    }
}
public typealias FlowRowOverflow = FlowLayoutOverflow
public typealias FlowColumnOverflow = FlowLayoutOverflow
public typealias ContextualFlowRowOverflow = FlowLayoutOverflow
public typealias ContextualFlowColumnOverflow = FlowLayoutOverflow

/// What an overflow indicator knows. `shownItemCount` is set by the measure pass: read it when drawing or on a click,
/// except in the contextual layouts, which compose the indicator after counting.
public final class FlowLayoutOverflowScope {
    let state: FlowLayoutOverflowState
    init(_ state: FlowLayoutOverflowState) { self.state = state }
    public var totalItemCount: Int { state.itemCount }
    public var shownItemCount: Int {
        precondition(state.itemShown >= 0, "Accessing shownItemCount before it is set: read it in the draw phase, or use ContextualFlowRow/Column.")
        return state.itemShown
    }
}
public typealias FlowRowOverflowScope = FlowLayoutOverflowScope
public typealias FlowColumnOverflowScope = FlowLayoutOverflowScope
public typealias ContextualFlowRowOverflowScope = FlowLayoutOverflowScope
public typealias ContextualFlowColumnOverflowScope = FlowLayoutOverflowScope

final class FlowLayoutOverflowState {
    var type = FlowLayoutOverflow.OverflowType.clip
    var minLinesToShowCollapse = 0
    var minCrossAxisSizeToShowCollapse: CGFloat = 0
    var itemShown = -1
    var itemCount = 0
    var seeMore: FlowItem?
    var collapse: FlowItem?
    /// The contextual layouts compose the indicator again with the number of items shown.
    var overflowItem: ((_ isExpandable: Bool, _ shown: Int) -> FlowItem?)?

    func set(_ overflow: FlowLayoutOverflow) {
        type = overflow.type
        minLinesToShowCollapse = overflow.minLinesToShowCollapse
        minCrossAxisSizeToShowCollapse = overflow.minCrossAxisSizeToShowCollapse
    }

    private func collapses(_ lines: Int, _ totalCrossAxisSize: CGFloat) -> Bool {
        lines >= minLinesToShowCollapse && totalCrossAxisSize >= minCrossAxisSizeToShowCollapse
    }

    /// The indicator that would have to fit after the next item.
    func ellipsisSize(_ hasNext: Bool, _ lineIndex: Int, _ totalCrossAxisSize: CGFloat) -> FlowItem? {
        switch type {
        case .visible, .clip: return nil
        case .expandIndicator: return hasNext ? seeMore : nil
        case .expandOrCollapseIndicator: return hasNext ? seeMore : collapses(lineIndex + 1, totalCrossAxisSize) ? collapse : nil
        }
    }

    /// The indicator to place after the last item shown, and the size room is made with.
    func ellipsisInfo(_ hasNext: Bool, _ lineIndex: Int, _ totalCrossAxisSize: CGFloat) -> (item: FlowItem, size: FlowItem)? {
        if type == .visible || type == .clip { return nil }
        var item: FlowItem?
        let size = hasNext ? seeMore : collapse
        if hasNext {
            item = overflowItem.map { $0(true, itemShown) ?? seeMore } ?? seeMore
        } else if collapses(lineIndex + 1, totalCrossAxisSize) {
            item = overflowItem.map { $0(false, itemShown) ?? collapse } ?? collapse
        }
        guard let item, let size else { return nil }
        return (item, size)
    }
}

/// Compose's FlowLayoutBuildingBlocks: whether the next item still fits, with room for an indicator.
struct FlowLayoutBuildingBlocks {
    let maxItemsInMainAxis: Int
    let overflow: FlowLayoutOverflowState
    let mainAxisMax: CGFloat
    let maxLines: Int
    let mainAxisSpacing, crossAxisSpacing: CGFloat

    func getWrapInfo(nextItemHasNext: Bool, nextIndexInLine: Int, leftOver: (main: CGFloat, cross: CGFloat),
                     nextSize: (main: CGFloat, cross: CGFloat)?, lineIndex: Int, totalCrossAxisSize: CGFloat,
                     currentLineCrossAxisSize: CGFloat, isWrappingRound: Bool, isEllipsisWrap: Bool) -> (isLastItemInLine: Bool, isLastItemInContainer: Bool) {
        var totalContainerCrossAxisSize = totalCrossAxisSize + currentLineCrossAxisSize
        guard let nextSize else { return (true, true) }
        if overflow.type != .visible && (lineIndex >= maxLines || leftOver.cross - nextSize.cross < -0.001) { return (true, true) }
        if nextIndexInLine != 0 && (nextIndexInLine >= maxItemsInMainAxis || leftOver.main - nextSize.main < -0.001) {
            if isWrappingRound { return (true, true) }
            let wrap = getWrapInfo(nextItemHasNext: nextItemHasNext, nextIndexInLine: 0,
                                   leftOver: (mainAxisMax, leftOver.cross - crossAxisSpacing - currentLineCrossAxisSize),
                                   nextSize: (nextSize.main - mainAxisSpacing, nextSize.cross), lineIndex: lineIndex + 1,
                                   totalCrossAxisSize: totalContainerCrossAxisSize, currentLineCrossAxisSize: 0,
                                   isWrappingRound: true, isEllipsisWrap: false)
            return (true, wrap.isLastItemInContainer)
        }
        totalContainerCrossAxisSize = totalCrossAxisSize + max(currentLineCrossAxisSize, nextSize.cross)
        let ellipsis = isEllipsisWrap ? nil : overflow.ellipsisSize(nextItemHasNext, lineIndex, totalContainerCrossAxisSize)
        if let ellipsis, nextIndexInLine + 1 >= maxItemsInMainAxis || leftOver.main - nextSize.main - mainAxisSpacing - ellipsis.main < -0.001 {
            let wrap = getWrapInfo(nextItemHasNext: false, nextIndexInLine: 0,
                                   leftOver: (mainAxisMax, leftOver.cross - crossAxisSpacing - max(currentLineCrossAxisSize, nextSize.cross)),
                                   nextSize: (ellipsis.main, ellipsis.cross), lineIndex: lineIndex + 1,
                                   totalCrossAxisSize: totalContainerCrossAxisSize, currentLineCrossAxisSize: 0,
                                   isWrappingRound: true, isEllipsisWrap: true)
            return (wrap.isLastItemInContainer, wrap.isLastItemInContainer)
        }
        return (false, false)
    }

    func getWrapEllipsisInfo(_ hasNext: Bool, lastContentLineIndex: Int, totalCrossAxisSize: CGFloat,
                             leftOverMainAxis: CGFloat, nextIndexInLine: Int) -> (item: FlowItem, onLastLine: Bool)? {
        guard let info = overflow.ellipsisInfo(hasNext, lastContentLineIndex, totalCrossAxisSize) else { return nil }
        let canFitLine = lastContentLineIndex >= 0 &&
            (nextIndexInLine == 0 || !(leftOverMainAxis - info.size.main < -0.001 || nextIndexInLine >= maxItemsInMainAxis))
        return (info.item, canFitLine)
    }
}

/// The lines of a flow layout with an overflow indicator, as Compose's breakDownItems. `next` is given where the item will go.
func flowBreakWithIndicator(_ overflow: FlowLayoutOverflowState, mainMax: CGFloat, crossMax: CGFloat, spacing: CGFloat,
                            crossSpacing: CGFloat, maxItems: Int, maxLines: Int, hasNext: () -> Bool,
                            next: (ContextualFlowItemScope) -> FlowItem?) -> [[FlowItem]] {
    let blocks = FlowLayoutBuildingBlocks(maxItemsInMainAxis: maxItems, overflow: overflow, mainAxisMax: mainMax, maxLines: maxLines,
                                          mainAxisSpacing: spacing, crossAxisSpacing: crossSpacing)
    var lines: [[FlowItem]] = [], current: [FlowItem] = []
    var index = 0, lineIndex = 0
    var leftOver = mainMax, leftOverCross = crossMax, total: CGFloat = 0, lineCross: CGFloat = 0
    var item = hasNext() ? next(ContextualFlowItemScope(lineIndex: 0, indexInLine: 0, maxMainAxisSizeInLine: mainMax, maxCrossAxisSize: crossMax)) : nil
    var size: (main: CGFloat, cross: CGFloat)? = item.map { ($0.main, $0.cross) }
    var wrap = blocks.getWrapInfo(nextItemHasNext: hasNext(), nextIndexInLine: 0, leftOver: (leftOver, leftOverCross), nextSize: size,
                                  lineIndex: 0, totalCrossAxisSize: 0, currentLineCrossAxisSize: 0, isWrappingRound: false, isEllipsisWrap: false)
    var ellipsis = wrap.isLastItemInContainer
        ? blocks.getWrapEllipsisInfo(size != nil, lastContentLineIndex: -1, totalCrossAxisSize: 0, leftOverMainAxis: leftOver, nextIndexInLine: 0) : nil
    while !wrap.isLastItemInContainer, let placed = item, let placedSize = size {
        leftOver -= placedSize.main
        lineCross = max(lineCross, placedSize.cross)
        overflow.itemShown = index + 1
        current.append(placed)
        let inLine = current.count, fits = inLine < maxItems
        let info = ContextualFlowItemScope(
            lineIndex: fits ? lineIndex : lineIndex + 1, indexInLine: fits ? inLine : 0,
            maxMainAxisSizeInLine: fits ? max(leftOver - spacing, 0) : mainMax,
            maxCrossAxisSize: fits ? leftOverCross : max(leftOverCross - lineCross - crossSpacing, 0))
        item = hasNext() ? next(info) : nil
        size = item.map { ($0.main + spacing, $0.cross) }
        wrap = blocks.getWrapInfo(nextItemHasNext: hasNext(), nextIndexInLine: inLine, leftOver: (leftOver, leftOverCross), nextSize: size,
                                  lineIndex: lineIndex, totalCrossAxisSize: total, currentLineCrossAxisSize: lineCross,
                                  isWrappingRound: false, isEllipsisWrap: false)
        if wrap.isLastItemInLine {
            total += lineCross
            ellipsis = wrap.isLastItemInContainer
                ? blocks.getWrapEllipsisInfo(size != nil, lastContentLineIndex: lineIndex, totalCrossAxisSize: total,
                                             leftOverMainAxis: leftOver, nextIndexInLine: inLine) : nil
            lines.append(current)
            current = []
            leftOver = mainMax
            leftOverCross = crossMax - total - crossSpacing
            lineCross = 0
            if size != nil { size!.main -= spacing }
            lineIndex += 1
            total += crossSpacing
        }
        index += 1
    }
    if !current.isEmpty { lines.append(current) }
    if let ellipsis {
        if ellipsis.onLastLine && !lines.isEmpty { lines[lines.count - 1].append(ellipsis.item) } else { lines.append([ellipsis.item]) }
    }
    return lines
}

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
    let state = remember { FlowLayoutOverflowState() }
    state.set(overflow)
    var contents: [() -> Void] = [content]
    let scope = FlowLayoutOverflowScope(state)
    if let expand = overflow.expand { contents.append { expand(scope) } }
    if let collapse = overflow.collapse { contents.append { collapse(scope) } }
    Layout(modifier, contents: contents, measurePolicy: FlowMeasurePolicy(
        horizontal: true, main: horizontalArrangement, cross: verticalArrangement, crossAlign: itemVerticalAlignment.offset,
        maxItems: maxItemsInEachRow, maxLines: maxLines, overflow: overflow, state: state), file: file, line: line, column: column)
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
    let state = remember { FlowLayoutOverflowState() }
    state.set(overflow)
    var contents: [() -> Void] = [content]
    let scope = FlowLayoutOverflowScope(state)
    if let expand = overflow.expand { contents.append { expand(scope) } }
    if let collapse = overflow.collapse { contents.append { collapse(scope) } }
    Layout(modifier, contents: contents, measurePolicy: FlowMeasurePolicy(
        horizontal: false, main: verticalArrangement, cross: horizontalArrangement, crossAlign: itemHorizontalAlignment.offset,
        maxItems: maxItemsInEachColumn, maxLines: maxLines, overflow: overflow, state: state), file: file, line: line, column: column)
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
    __consuming func fillMaxRowHeight(_ fraction: CGFloat = 1) -> Modifier { then(FlowFillElement(fraction: fraction)) }
    /// Compose's `FlowColumnScope.fillMaxColumnWidth(fraction)`.
    __consuming func fillMaxColumnWidth(_ fraction: CGFloat = 1) -> Modifier { then(FlowFillElement(fraction: fraction)) }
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
                              overflow: ContextualFlowRowOverflow = .clip,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                              content: @escaping (ContextualFlowItemScope, Int) -> Void) {
    let state = remember { FlowLayoutOverflowState() }
    state.set(overflow)
    SubcomposeLayout(modifier, file: file, line: line, column: column) { scope, c in
        contextualFlowMeasure(scope, c, horizontal: true, itemCount: itemCount, main: horizontalArrangement,
                              cross: verticalArrangement, crossAlign: itemVerticalAlignment.offset,
                              maxItems: maxItemsInEachRow, maxLines: maxLines, overflow: overflow, state: state, content: content)
    }
}

/// Compose's ContextualFlowColumn.
public func ContextualFlowColumn(itemCount: Int, _ modifier: Modifier = .empty,
                                 verticalArrangement: Arrangement = .top, horizontalArrangement: Arrangement = .start,
                                 itemHorizontalAlignment: HAlign = .start, maxItemsInEachColumn: Int = .max,
                                 maxLines: Int = .max,
                                 overflow: ContextualFlowColumnOverflow = .clip,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                 content: @escaping (ContextualFlowItemScope, Int) -> Void) {
    let state = remember { FlowLayoutOverflowState() }
    state.set(overflow)
    SubcomposeLayout(modifier, file: file, line: line, column: column) { scope, c in
        contextualFlowMeasure(scope, c, horizontal: false, itemCount: itemCount, main: verticalArrangement,
                              cross: horizontalArrangement, crossAlign: itemHorizontalAlignment.offset,
                              maxItems: maxItemsInEachColumn, maxLines: maxLines, overflow: overflow, state: state, content: content)
    }
}

func contextualFlowMeasure(_ scope: SubcomposeMeasureScope, _ c: Constraints, horizontal: Bool, itemCount: Int,
                           main: Arrangement, cross: Arrangement, crossAlign: @escaping (CGFloat) -> CGFloat,
                           maxItems: Int, maxLines: Int, overflow: FlowLayoutOverflow, state: FlowLayoutOverflowState,
                           content: @escaping (ContextualFlowItemScope, Int) -> Void) -> MeasureResult {
    let mainMax = horizontal ? c.maxW : c.maxH, crossMax = horizontal ? c.maxH : c.maxW
    // Compose gives nothing its own size in these cases.
    if itemCount <= 0 || maxLines == 0 || maxItems == 0 || (c.maxH == 0 && overflow.type != .visible) { return scope.layout(0, 0) { _ in } }
    let gap = flowSpacing(main)
    let childConstraints = horizontal ? Constraints(maxW: mainMax, maxH: crossMax) : Constraints(maxW: crossMax, maxH: mainMax)
    if overflow.hasIndicator {
        state.itemCount = itemCount
        state.itemShown = 0
        state.overflowItem = { isExpandable, shown in
            guard let indicator = isExpandable ? overflow.expand : overflow.collapse else { return nil }
            let slot = OverflowSlot(isExpandable: isExpandable, itemCount: itemCount, shown: shown)
            return scope.subcomposeAgain(slot) { indicator(FlowLayoutOverflowScope(state)) }.first.map { flowItem($0, childConstraints, horizontal: horizontal) }
        }
        state.seeMore = state.overflowItem?(true, 0)
        state.collapse = state.overflowItem?(false, 0)
        var pending: [any Measurable] = [], index = 0
        let lines = flowBreakWithIndicator(state, mainMax: mainMax, crossMax: crossMax, spacing: gap, crossSpacing: flowSpacing(cross),
                                           maxItems: maxItems, maxLines: maxLines, hasNext: { !pending.isEmpty || index < itemCount }) { info in
            while pending.isEmpty && index < itemCount {
                let i = index
                pending = scope.subcomposeAgain(ContextualSlot(index: i, line: info.lineIndex, inLine: info.indexInLine)) { content(info, i) }
                index += 1
            }
            return pending.isEmpty ? nil : flowItem(pending.removeFirst(), childConstraints, horizontal: horizontal)
        }
        state.overflowItem = nil        // it holds the state and the measure scope
        return flowPlace({ scope.layout($0, $1, $2) }, lines, c, horizontal: horizontal, main: main, cross: cross, crossAlign: crossAlign)
    }
    var lines: [[FlowItem]] = [[]]
    var used: CGFloat = 0
    var index = 0
    // As `flowMeasure`'s: what is visible isn't cut. `crossUsed` and `lineCross`: the room across the lines take.
    let lineLimit = overflow.type == .visible ? Int.max : maxLines
    var crossUsed: CGFloat = 0, lineCross: CGFloat = 0
    items: while index < itemCount {
        let lineIdx = lines.count - 1
        let inLine = lines[lineIdx].count
        let left = inLine == 0 ? mainMax : max(0, mainMax - used - gap)
        let ctxScope = ContextualFlowItemScope(lineIndex: lineIdx, indexInLine: inLine, maxMainAxisSizeInLine: left,
                                               maxCrossAxisSize: max(0, crossMax - crossUsed))
        let i = index
        let slot = ContextualSlot(index: i, line: lineIdx, inLine: inLine)
        let ms = scope.subcomposeAgain(slot) { content(ctxScope, i) }
        // Every composable an index emits is an item of its own.
        for (j, m) in ms.enumerated() {
            let item = flowItem(m, childConstraints, horizontal: horizontal)
            var line = lines.count - 1
            if !lines[line].isEmpty && (used + gap + item.main > mainMax + 0.001 || lines[line].count >= maxItems) {
                if j == 0 {
                    // Doesn't fit: drop this attempt, start a new line and compose the item again with the new context.
                    scope.unuse(slot)
                    if lines.count >= lineLimit { break items }
                    lines.append([]); used = 0
                    crossUsed += lineCross + flowSpacing(cross); lineCross = 0
                    continue items
                }
                if lines.count >= lineLimit { break items }
                lines.append([]); line += 1
                crossUsed += lineCross + flowSpacing(cross); lineCross = 0
            }
            // Compose's willOverflowCrossAxis: nothing below the room is composed.
            if overflow.type != .visible && item.cross > crossMax - crossUsed + 0.001 { break items }
            lineCross = max(lineCross, item.cross)
            used = lines[line].isEmpty ? item.main : used + gap + item.main
            lines[line].append(item)
        }
        index += 1
    }
    lines.removeAll { $0.isEmpty }
    return flowPlace({ scope.layout($0, $1, $2) }, lines, c, horizontal: horizontal, main: main, cross: cross, crossAlign: crossAlign)
}

/// Sizes the items of the broken lines and places them.
func flowPlace(_ layout: (CGFloat, CGFloat, @escaping (PlacementScope) -> Void) -> MeasureResult, _ broken: [[FlowItem]], _ constraints: Constraints, horizontal: Bool,
               main: Arrangement, cross: Arrangement, crossAlign: @escaping (CGFloat) -> CGFloat) -> MeasureResult {
    var lines = broken
    let mainMax = horizontal ? constraints.maxW : constraints.maxH, crossMax = horizontal ? constraints.maxH : constraints.maxW
    let gap = flowSpacing(main)
    flowResize(&lines, horizontal: horizontal, gap: gap, mainMax: mainMax, crossMax: crossMax)
    // `alignBy` within a line, as the Row or Column that each of Compose's lines is: the lines meet, and the line grows to hold them.
    let lineBefore = lines.map { $0.compactMap(\.lineAt).max() ?? 0 }
    let lineCross = lines.enumerated().map { li, l in
        max(l.map(\.cross).max() ?? 0, lineBefore[li] + (l.compactMap { i in i.lineAt.map { i.cross - $0 } }.max() ?? 0))
    }
    let lineMain = lines.map { l in l.reduce(0) { $0 + $1.main } + gap * CGFloat(max(0, l.count - 1)) }
    // As in Compose: the widest line, at least the min constraint (fillMaxWidth makes arrangements spread).
    let mainSize = min(max(lineMain.max() ?? 0, horizontal ? constraints.minW : constraints.minH), mainMax)
    let crossSize = min(max(lineCross.reduce(0, +) + cross.spacing * CGFloat(max(0, lines.count - 1)),
                            horizontal ? constraints.minH : constraints.minW), crossMax)
    let crossOffsets = cross.arrange(crossSize, lineCross)
    return layout(horizontal ? mainSize : crossSize, horizontal ? crossSize : mainSize) { placement in
        // An arrangement of one's own places for the direction itself; Arrangement.Absolute's isn't mirrored either.
        let own = (main.isCustom || main.absolute) && horizontal, ownCross = cross.absolute && !horizontal
        for (li, line) in lines.enumerated() {
            let offs = main.placed(mainSize, line.map(\.main), own ? placement.layoutDirection : .ltr)
            for (i, it) in line.enumerated() {
                let cp = crossOffsets[li] + (it.lineAt.map { lineBefore[li] - $0 }
                    ?? (it.alignsBy ? 0 : it.crossOffset(lineCross[li] - it.cross, horizontal, crossAlign)))
                if own { it.p.place(x: offs[i], y: cp) } else if ownCross { it.p.place(x: cp, y: offs[i]) } else if horizontal { it.p.placeRelative(x: offs[i], y: cp) } else { it.p.placeRelative(x: cp, y: offs[i]) }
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
    /// `alignBy`: whether the child asked for it, and where its line is, if it has one.
    var alignsBy = false
    var lineAt: CGFloat? = nil

    func crossOffset(_ space: CGFloat, _ horizontal: Bool, _ fallback: (CGFloat) -> CGFloat) -> CGFloat {
        guard let align else { return fallback(space) }
        return horizontal ? align.v.offset(space) : align.h.offset(space)
    }
}

extension FlowItem {
    /// Asked again after the item is measured again.
    mutating func readLine() {
        guard let node = (m as? NodeMeasurable)?.node, let line = node.modifier.alignByLine else { return }
        alignsBy = true
        lineAt = node.alignmentLinePosition(line)
    }
}

/// A child measured for wrapping. A weighted one counts by its min intrinsic size, as in Compose.
func flowItem(_ m: Measurable, _ constraints: Constraints, horizontal: Bool) -> FlowItem {
    let p = m.measureAgain(constraints)      // weights and fillMaxRowHeight ask again, as may an overflow indicator
    let modifier = (((m as? IntrinsicStandIn)?.of ?? m) as? NodeMeasurable)?.node.modifier
    let weight = modifier?.weight ?? 0
    let fill = modifier?.elements.contains { if case .weight(_, let f) = $0 { return f } else { return false } } ?? false
    var main = horizontal ? p.width : p.height, cross = horizontal ? p.height : p.width
    let mainMax = horizontal ? constraints.maxW : constraints.maxH, crossMax = horizontal ? constraints.maxH : constraints.maxW
    let crossFill = (m.parentData as? FlowLayoutData)?.fillCrossAxisFraction
    if (weight > 0 || crossFill != nil) && mainMax.isFinite {
        main = min(mainMax, horizontal ? m.minIntrinsicWidth(crossMax) : m.minIntrinsicHeight(crossMax))
        cross = min(crossMax, horizontal ? m.minIntrinsicHeight(main) : m.minIntrinsicWidth(main))
    }
    var item = FlowItem(p: p, main: main, cross: cross, m: m, weight: weight, fill: fill,
                        crossFill: crossFill, align: modifier?.parentAlignment)
    item.readLine()
    return item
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
            let p = it.m.measureAgain(c)
            lines[li][i].p = p; lines[li][i].main = horizontal ? p.width : p.height; lines[li][i].cross = horizontal ? p.height : p.width
            lines[li][i].readLine()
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
            let p = it.m.measureAgain(c)
            lines[li][i].p = p; lines[li][i].cross = horizontal ? p.height : p.width
            lines[li][i].readLine()
        }
    }
}

/// Slot id: an item is recomposed when its line context changes.
struct ContextualSlot: Hashable { let index: Int; let line: Int; let inLine: Int }
struct OverflowSlot: Hashable { let isExpandable: Bool; let itemCount: Int; let shown: Int }

/// Shared measure for both orientations; "main" is the wrapping axis. `measurables` holds the items, then the indicators.
/// Compose's FlowLayout measure policy, with its own intrinsic sizes.
struct FlowMeasurePolicy: MultiContentMeasurePolicy {
    let horizontal: Bool
    let main, cross: Arrangement
    let crossAlign: (CGFloat) -> CGFloat
    let maxItems, maxLines: Int
    let overflow: FlowLayoutOverflow
    let state: FlowLayoutOverflowState

    func measure(_ scope: MeasureScope, _ measurables: [[Measurable]], _ constraints: Constraints) -> MeasureResult {
        flowMeasure(scope, measurables, constraints, horizontal: horizontal, mainArrangement: main, crossArrangement: cross,
                    crossAlign: crossAlign, maxItems: maxItems, maxLines: maxLines, overflow: overflow, state: state)
    }

    func minIntrinsicWidth(_ scope: IntrinsicMeasureScope, _ measurables: [[Measurable]], _ height: CGFloat) -> CGFloat? {
        horizontal ? minMainAxis(measurables, height) : crossAxis(measurables, height)
    }
    func minIntrinsicHeight(_ scope: IntrinsicMeasureScope, _ measurables: [[Measurable]], _ width: CGFloat) -> CGFloat? {
        horizontal ? crossAxis(measurables, width) : minMainAxis(measurables, width)
    }
    func maxIntrinsicWidth(_ scope: IntrinsicMeasureScope, _ measurables: [[Measurable]], _ height: CGFloat) -> CGFloat? {
        horizontal ? maxMainAxis(measurables, height) : crossAxis(measurables, height)
    }
    func maxIntrinsicHeight(_ scope: IntrinsicMeasureScope, _ measurables: [[Measurable]], _ width: CGFloat) -> CGFloat? {
        horizontal ? crossAxis(measurables, width) : maxMainAxis(measurables, width)
    }

    private func mainSize(_ m: Measurable, _ other: CGFloat) -> CGFloat { horizontal ? m.minIntrinsicWidth(other) : m.minIntrinsicHeight(other) }
    private func crossSize(_ m: Measurable, _ other: CGFloat) -> CGFloat { horizontal ? m.minIntrinsicHeight(other) : m.minIntrinsicWidth(other) }

    private func maxMainAxis(_ measurables: [[Measurable]], _ available: CGFloat) -> CGFloat {
        let children = measurables.first ?? [], spacing = flowSpacing(main)
        var fixed: CGFloat = 0, current: CGFloat = 0, lastBreak = 0
        for (index, child) in children.enumerated() {
            let size = (horizontal ? child.maxIntrinsicWidth(available) : child.maxIntrinsicHeight(available)) + spacing
            if index + 1 - lastBreak == maxItems || index + 1 == children.count {
                lastBreak = index
                current += size - spacing
                fixed = max(fixed, current)
                current = 0
            } else {
                current += size
            }
        }
        return fixed
    }

    private func minMainAxis(_ measurables: [[Measurable]], _ crossAvailable: CGFloat) -> CGFloat {
        let children = measurables.first ?? [], spacing = flowSpacing(main)
        if children.isEmpty { return 0 }
        let mains = children.map { mainSize($0, crossAvailable) }
        let crosses = zip(children, mains).map { crossSize($0, $1) }
        var canBeShown = maxLines != .max && maxItems != .max ? maxItems * maxLines : .max
        let indicator = canBeShown < children.count && overflow.hasIndicator
            || canBeShown >= children.count && maxLines >= overflow.minLinesToShowCollapse && overflow.type == .expandOrCollapseIndicator
        if indicator { canBeShown -= 1 }
        canBeShown = min(canBeShown, children.count)
        let sum = mains.reduce(0, +) + CGFloat(children.count - 1) * spacing
        var used = sum, crossUsed = crosses.max() ?? 0
        var low = mains.max() ?? 0, high = sum
        // Compose searches whole pixels.
        let pixel = 1 / PixelGrid.scale
        while low <= high {
            if crossUsed == crossAvailable { return used }
            used = PixelGrid.floor((low + high) / 2)
            let broken = lines(measurables, mains: mains, crosses: crosses, used)
            crossUsed = broken.cross
            if crossUsed > crossAvailable || broken.shown < canBeShown {
                low = used + pixel
                if low > high { return low }
            } else if crossUsed < crossAvailable {
                high = used - pixel
            } else {
                return used
            }
        }
        return used
    }

    private func crossAxis(_ measurables: [[Measurable]], _ mainAvailable: CGFloat) -> CGFloat {
        let children = measurables.first ?? []
        let crosses = children.map { crossSize($0, mainAvailable) }
        let mains = zip(children, crosses).map { mainSize($0, $1) }
        return lines(measurables, mains: mains, crosses: crosses, mainAvailable).cross
    }

    /// The room the lines take across when they may be `mainMax` long, and how many items that shows.
    private func lines(_ measurables: [[Measurable]], mains: [CGFloat], crosses: [CGFloat], _ mainMax: CGFloat) -> (cross: CGFloat, shown: Int) {
        let children = measurables.first ?? []
        if children.isEmpty { return (0, 0) }
        func item(_ m: Measurable, _ a: CGFloat, _ b: CGFloat) -> FlowItem {
            FlowItem(p: Placeable(width: horizontal ? a : b, height: horizontal ? b : a), main: a, cross: b, m: m, weight: 0, fill: false, crossFill: nil, align: nil)
        }
        func indicator(_ i: Int) -> FlowItem? {
            guard i < measurables.count, let m = measurables[i].first else { return nil }
            let c = crossSize(m, mainMax)
            return item(m, mainSize(m, c), c)
        }
        let s = FlowLayoutOverflowState()
        s.set(overflow)
        s.itemCount = children.count
        s.seeMore = indicator(1)
        s.collapse = indicator(2)
        var index = 0
        let broken = flowBreakWithIndicator(s, mainMax: mainMax, crossMax: .infinity, spacing: flowSpacing(main), crossSpacing: flowSpacing(cross),
                                            maxItems: maxItems, maxLines: maxLines, hasNext: { index < children.count }) { _ in
            defer { index += 1 }
            return item(children[index], mains[index], crosses[index])
        }
        let total = broken.reduce(0) { $0 + ($1.map(\.cross).max() ?? 0) } + flowSpacing(cross) * CGFloat(max(0, broken.count - 1))
        return (total, max(s.itemShown, 0))
    }
}

/// Compose breaks lines with the spacing rounded up to whole pixels.
func flowSpacing(_ a: Arrangement) -> CGFloat { a.exact ? a.spacing : PixelGrid.ceil(a.spacing) }

func flowMeasure(_ scope: MeasureScope, _ measurables: [[any Measurable]], _ constraints: Constraints,
                 horizontal: Bool, mainArrangement: Arrangement, crossArrangement: Arrangement,
                 crossAlign: @escaping (CGFloat) -> CGFloat, maxItems: Int, maxLines: Int,
                 overflow: FlowLayoutOverflow, state: FlowLayoutOverflowState) -> MeasureResult {
    let mainMax = horizontal ? constraints.maxW : constraints.maxH
    let crossMax = horizontal ? constraints.maxH : constraints.maxW
    // Children get the full main extent and unbounded cross extent, as in Compose.
    let childConstraints = horizontal ? Constraints(maxW: mainMax, maxH: crossMax)
                                      : Constraints(maxW: crossMax, maxH: mainMax)
    let gap = flowSpacing(mainArrangement)
    let items = measurables.first ?? []
    // Compose gives nothing its own size in these cases.
    if maxLines == 0 || maxItems == 0 || items.isEmpty || (constraints.maxH == 0 && overflow != .visible) {
        return scope.layout(0, 0) { _ in }
    }
    if overflow.hasIndicator {
        state.itemCount = items.count
        state.itemShown = -1
        state.overflowItem = nil
        state.seeMore = measurables.count > 1 ? measurables[1].first.map { flowItem($0, childConstraints, horizontal: horizontal) } : nil
        state.collapse = measurables.count > 2 ? measurables[2].first.map { flowItem($0, childConstraints, horizontal: horizontal) } : nil
        var index = 0
        let lines = flowBreakWithIndicator(state, mainMax: mainMax, crossMax: crossMax, spacing: gap, crossSpacing: flowSpacing(crossArrangement),
                                           maxItems: maxItems, maxLines: maxLines, hasNext: { index < items.count }) { _ in
            defer { index += 1 }
            return flowItem(items[index], childConstraints, horizontal: horizontal)
        }
        state.itemShown = max(state.itemShown, 0)
        return flowPlace({ scope.layout($0, $1, $2) }, lines, constraints, horizontal: horizontal, main: mainArrangement, cross: crossArrangement, crossAlign: crossAlign)
    }
    let lineLimit = overflow == .visible ? Int.max : max(0, maxLines)

    var lines: [[FlowItem]] = []
    var current: [FlowItem] = []
    var used: CGFloat = 0
    var crossLeft = crossMax, lineCrossMax: CGFloat = 0, full = false      // FlowLayoutBuildingBlocks.getWrapInfo
    for m in items {
        if full { break }
        let item = flowItem(m, childConstraints, horizontal: horizontal)
        let needed = current.isEmpty ? item.main : used + gap + item.main
        if !current.isEmpty && (needed > mainMax + 0.001 || current.count >= maxItems) {
            lines.append(current)
            current = []
            used = 0
            crossLeft -= flowSpacing(crossArrangement) + lineCrossMax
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
    return flowPlace({ scope.layout($0, $1, $2) }, lines, constraints, horizontal: horizontal, main: mainArrangement, cross: crossArrangement, crossAlign: crossAlign)
}
#endif
