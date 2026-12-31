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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

public enum ListItemDefaults {
    public static var ContentPadding: EdgeInsets { EdgeInsets(left: ListTokens.itemLeadingSpace, top: topPadding, right: ListTokens.itemTrailingSpace, bottom: bottomPadding) }
    static var topPadding: CGFloat { shouldUsePrecisionPointerComponentSizing ? 12 : ListTokens.itemTopSpace }
    static var bottomPadding: CGFloat { shouldUsePrecisionPointerComponentSizing ? 12 : ListTokens.itemBottomSpace }
    public static let SegmentedGap = ListTokens.segmentedGap
    public static var Elevation: CGFloat { ListTokens.itemContainerElevation }
    public static var shape: Shape { ListTokens.itemContainerShape(LocalMaterialShapes.current) }
    public static var containerColor: Color { ListTokens.itemContainerColor(LocalMaterialColorScheme.current) }
    public static var contentColor: Color { ListTokens.itemLabelTextColor(LocalMaterialColorScheme.current) }
    public static func colors(containerColor: Color? = nil, contentColor: Color? = nil, leadingContentColor: Color? = nil, trailingContentColor: Color? = nil,
        overlineContentColor: Color? = nil, supportingContentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil,
        disabledLeadingContentColor: Color? = nil, disabledTrailingContentColor: Color? = nil, disabledOverlineContentColor: Color? = nil, disabledSupportingContentColor: Color? = nil,
        selectedContainerColor: Color? = nil, selectedContentColor: Color? = nil, selectedLeadingContentColor: Color? = nil, selectedTrailingContentColor: Color? = nil,
        selectedOverlineContentColor: Color? = nil, selectedSupportingContentColor: Color? = nil, draggedContainerColor: Color? = nil, draggedContentColor: Color? = nil,
        draggedLeadingContentColor: Color? = nil, draggedTrailingContentColor: Color? = nil, draggedOverlineContentColor: Color? = nil, draggedSupportingContentColor: Color? = nil) -> ListItemColors {
        let c = LocalMaterialColorScheme.current
        return ListItemColors(containerColor: containerColor ?? ListTokens.itemContainerColor(c),
            contentColor: contentColor ?? ListTokens.itemLabelTextColor(c),
            leadingContentColor: leadingContentColor ?? ListTokens.itemLeadingIconColor(c),
            trailingContentColor: trailingContentColor ?? ListTokens.itemTrailingIconColor(c),
            overlineContentColor: overlineContentColor ?? ListTokens.itemOverlineColor(c),
            supportingContentColor: supportingContentColor ?? ListTokens.itemSupportingTextColor(c),
            disabledContainerColor: disabledContainerColor ?? ListTokens.itemContainerColor(c),
            disabledContentColor: disabledContentColor ?? ListTokens.itemDisabledLabelTextColor(c).copy(alpha: ListTokens.itemDisabledLabelTextOpacity),
            disabledLeadingContentColor: disabledLeadingContentColor ?? ListTokens.itemDisabledLeadingIconColor(c).copy(alpha: ListTokens.itemDisabledLeadingIconOpacity),
            disabledTrailingContentColor: disabledTrailingContentColor ?? ListTokens.itemDisabledTrailingIconColor(c).copy(alpha: ListTokens.itemDisabledTrailingIconOpacity),
            disabledOverlineContentColor: disabledOverlineContentColor ?? ListTokens.itemDisabledOverlineColor(c).copy(alpha: ListTokens.itemDisabledOverlineOpacity),
            disabledSupportingContentColor: disabledSupportingContentColor ?? ListTokens.itemDisabledSupportingTextColor(c).copy(alpha: ListTokens.itemDisabledSupportingTextOpacity),
            selectedContainerColor: selectedContainerColor ?? ListTokens.itemSelectedContainerColor(c),
            selectedContentColor: selectedContentColor ?? ListTokens.itemSelectedLabelTextColor(c),
            selectedLeadingContentColor: selectedLeadingContentColor ?? ListTokens.itemSelectedLeadingIconColor(c),
            selectedTrailingContentColor: selectedTrailingContentColor ?? ListTokens.itemSelectedTrailingIconColor(c),
            selectedOverlineContentColor: selectedOverlineContentColor ?? ListTokens.itemSelectedOverlineColor(c),
            selectedSupportingContentColor: selectedSupportingContentColor ?? ListTokens.itemSelectedSupportingTextColor(c),
            draggedContainerColor: draggedContainerColor ?? ReorderListTokens.itemContainerColor(c),
            draggedContentColor: draggedContentColor ?? ReorderListTokens.itemLabelTextColor(c),
            draggedLeadingContentColor: draggedLeadingContentColor ?? ReorderListTokens.itemLeadingIconColor(c),
            draggedTrailingContentColor: draggedTrailingContentColor ?? ReorderListTokens.itemTrailingIconColor(c),
            draggedOverlineContentColor: draggedOverlineContentColor ?? ReorderListTokens.itemOverlineColor(c),
            draggedSupportingContentColor: draggedSupportingContentColor ?? ReorderListTokens.itemSupportingTextColor(c))
    }
    public static func segmentedColors(containerColor: Color? = nil, contentColor: Color? = nil, leadingContentColor: Color? = nil, trailingContentColor: Color? = nil,
        overlineContentColor: Color? = nil, supportingContentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil,
        disabledLeadingContentColor: Color? = nil, disabledTrailingContentColor: Color? = nil, disabledOverlineContentColor: Color? = nil, disabledSupportingContentColor: Color? = nil,
        selectedContainerColor: Color? = nil, selectedContentColor: Color? = nil, selectedLeadingContentColor: Color? = nil, selectedTrailingContentColor: Color? = nil,
        selectedOverlineContentColor: Color? = nil, selectedSupportingContentColor: Color? = nil, draggedContainerColor: Color? = nil, draggedContentColor: Color? = nil,
        draggedLeadingContentColor: Color? = nil, draggedTrailingContentColor: Color? = nil, draggedOverlineContentColor: Color? = nil, draggedSupportingContentColor: Color? = nil) -> ListItemColors {
        let c = LocalMaterialColorScheme.current
        return ListItemColors(containerColor: containerColor ?? ListTokens.itemSegmentedContainerColor(c),
            contentColor: contentColor ?? ListTokens.itemLabelTextColor(c),
            leadingContentColor: leadingContentColor ?? ListTokens.itemLeadingIconColor(c),
            trailingContentColor: trailingContentColor ?? ListTokens.itemTrailingIconColor(c),
            overlineContentColor: overlineContentColor ?? ListTokens.itemOverlineColor(c),
            supportingContentColor: supportingContentColor ?? ListTokens.itemSupportingTextColor(c),
            disabledContainerColor: disabledContainerColor ?? ListTokens.itemSegmentedContainerColor(c),
            disabledContentColor: disabledContentColor ?? ListTokens.itemDisabledLabelTextColor(c).copy(alpha: ListTokens.itemDisabledLabelTextOpacity),
            disabledLeadingContentColor: disabledLeadingContentColor ?? ListTokens.itemDisabledLeadingIconColor(c).copy(alpha: ListTokens.itemDisabledLeadingIconOpacity),
            disabledTrailingContentColor: disabledTrailingContentColor ?? ListTokens.itemDisabledTrailingIconColor(c).copy(alpha: ListTokens.itemDisabledTrailingIconOpacity),
            disabledOverlineContentColor: disabledOverlineContentColor ?? ListTokens.itemDisabledOverlineColor(c).copy(alpha: ListTokens.itemDisabledOverlineOpacity),
            disabledSupportingContentColor: disabledSupportingContentColor ?? ListTokens.itemDisabledSupportingTextColor(c).copy(alpha: ListTokens.itemDisabledSupportingTextOpacity),
            selectedContainerColor: selectedContainerColor ?? ListTokens.itemSelectedContainerColor(c),
            selectedContentColor: selectedContentColor ?? ListTokens.itemSelectedLabelTextColor(c),
            selectedLeadingContentColor: selectedLeadingContentColor ?? ListTokens.itemSelectedLeadingIconColor(c),
            selectedTrailingContentColor: selectedTrailingContentColor ?? ListTokens.itemSelectedTrailingIconColor(c),
            selectedOverlineContentColor: selectedOverlineContentColor ?? ListTokens.itemSelectedOverlineColor(c),
            selectedSupportingContentColor: selectedSupportingContentColor ?? ListTokens.itemSelectedSupportingTextColor(c),
            draggedContainerColor: draggedContainerColor ?? ReorderListTokens.itemContainerColor(c),
            draggedContentColor: draggedContentColor ?? ReorderListTokens.itemLabelTextColor(c),
            draggedLeadingContentColor: draggedLeadingContentColor ?? ReorderListTokens.itemLeadingIconColor(c),
            draggedTrailingContentColor: draggedTrailingContentColor ?? ReorderListTokens.itemTrailingIconColor(c),
            draggedOverlineContentColor: draggedOverlineContentColor ?? ReorderListTokens.itemOverlineColor(c),
            draggedSupportingContentColor: draggedSupportingContentColor ?? ReorderListTokens.itemSupportingTextColor(c))
    }
    public static func shapes(shape: Shape? = nil, selectedShape: Shape? = nil, pressedShape: Shape? = nil, focusedShape: Shape? = nil, hoveredShape: Shape? = nil, draggedShape: Shape? = nil) -> ListItemShapes {
        let s = LocalMaterialShapes.current
        return ListItemShapes(shape: shape ?? ListTokens.itemContainerExpressiveShape(s), selectedShape: selectedShape ?? ListTokens.itemSelectedContainerExpressiveShape(s),
                              pressedShape: pressedShape ?? ListTokens.itemPressedContainerExpressiveShape(s), focusedShape: focusedShape ?? ListTokens.itemFocusedContainerExpressiveShape(s),
                              hoveredShape: hoveredShape ?? ListTokens.itemHoveredContainerExpressiveShape(s), draggedShape: draggedShape ?? ReorderListTokens.itemShape(s))
    }
    /// The shapes of row `index` of `count`: the group's own corners outside, small ones between.
    public static func segmentedShapes(index: Int, count: Int, defaultShapes: ListItemShapes? = nil) -> ListItemShapes {
        var shapes = defaultShapes ?? ListItemDefaults.shapes()
        let first = index == 0 || count == 1, last = index == count - 1 || count == 1
        guard first || last else { return shapes }
        let base = shapes.shape, outer = ListTokens.containerShape(LocalMaterialShapes.current)
        // Rounded by the same measure on both sides: the radii stay numbers.
        if case let .rounded(ts, te, be, bs, percent, absolute) = base.kind, case let .rounded(ots, ote, obe, obs, p2, _) = outer.kind, percent == p2 {
            shapes.shape = Shape(kind: .rounded(topStart: first ? ots : ts, topEnd: first ? ote : te, bottomEnd: last ? obe : be, bottomStart: last ? obs : bs, percent: percent, absolute: absolute))
        } else if let own = cornerSizes(base), let group = cornerSizes(outer) {
            // CornerBasedShape.copy: the row's kind of corner (rounded or cut) with the group's sizes.
            let c = own.corners, o = group.corners
            shapes.shape = Shape(kind: .sized([first ? o[0] : c[0], first ? o[1] : c[1], last ? o[2] : c[2], last ? o[3] : c[3]], cut: own.cut, absolute: own.absolute))
        }
        return shapes
    }
    /// The four corners (topStart, topEnd, bottomEnd, bottomStart) of a CornerBasedShape; nil for any other shape.
    private static func cornerSizes(_ shape: Shape) -> (corners: [CornerSize], cut: Bool, absolute: Bool)? {
        func sizes(_ all: [CGFloat], _ percent: Bool) -> [CornerSize] { all.map { percent ? CornerSize(percent: Int(min(max($0, 0), 100).rounded())) : CornerSize(size: $0) } }
        switch shape.kind {
        case let .rounded(ts, te, be, bs, percent, absolute): return (sizes([ts, te, be, bs], percent), false, absolute)
        case let .cut(ts, te, be, bs, percent, absolute): return (sizes([ts, te, be, bs], percent), true, absolute)
        case let .sized(corners, cut, absolute): return (corners, cut, absolute)
        case .circle: return (sizes([50, 50, 50, 50], true), false, false)
        default: return nil
        }
    }
    /// In the middle of a low row, at the top of a tall one.
    public static func verticalAlignment() -> VAlign {
        let breakpoint = verticalAlignmentBreakpoint
        return VAlign { size, space in (space < breakpoint ? VAlign.center : VAlign.top).align(size, space) }
    }
    static var verticalAlignmentBreakpoint: CGFloat {
        PixelGrid.round((ListTokens.itemThreeLineContainerHeight + ListTokens.itemTwoLineContainerHeight) / 2 - topPadding - bottomPadding)
    }
    public static func elevation(elevation: CGFloat = 0, draggedElevation: CGFloat = 8) -> ListItemElevation { ListItemElevation(elevation: elevation, draggedElevation: draggedElevation) }
}

public struct ListItemColors: Equatable {
    public var containerColor, contentColor, leadingContentColor, trailingContentColor, overlineContentColor, supportingContentColor,
        disabledContainerColor, disabledContentColor, disabledLeadingContentColor, disabledTrailingContentColor, disabledOverlineContentColor, disabledSupportingContentColor,
        selectedContainerColor, selectedContentColor, selectedLeadingContentColor, selectedTrailingContentColor, selectedOverlineContentColor, selectedSupportingContentColor,
        draggedContainerColor, draggedContentColor, draggedLeadingContentColor, draggedTrailingContentColor, draggedOverlineContentColor, draggedSupportingContentColor: Color
    func container(_ enabled: Bool, _ selected: Bool, _ dragged: Bool) -> Color { !enabled ? disabledContainerColor : dragged ? draggedContainerColor : selected ? selectedContainerColor : containerColor }
    func content(_ enabled: Bool, _ selected: Bool, _ dragged: Bool) -> Color { !enabled ? disabledContentColor : dragged ? draggedContentColor : selected ? selectedContentColor : contentColor }
    func leading(_ enabled: Bool, _ selected: Bool, _ dragged: Bool) -> Color { !enabled ? disabledLeadingContentColor : dragged ? draggedLeadingContentColor : selected ? selectedLeadingContentColor : leadingContentColor }
    func trailing(_ enabled: Bool, _ selected: Bool, _ dragged: Bool) -> Color { !enabled ? disabledTrailingContentColor : dragged ? draggedTrailingContentColor : selected ? selectedTrailingContentColor : trailingContentColor }
    func overline(_ enabled: Bool, _ selected: Bool, _ dragged: Bool) -> Color { !enabled ? disabledOverlineContentColor : dragged ? draggedOverlineContentColor : selected ? selectedOverlineContentColor : overlineContentColor }
    func supporting(_ enabled: Bool, _ selected: Bool, _ dragged: Bool) -> Color { !enabled ? disabledSupportingContentColor : dragged ? draggedSupportingContentColor : selected ? selectedSupportingContentColor : supportingContentColor }
    public func containerColor(enabled: Bool, selected: Bool, dragged: Bool) -> Color { container(enabled, selected, dragged) }
    public func contentColor(enabled: Bool, selected: Bool, dragged: Bool) -> Color { content(enabled, selected, dragged) }
    public func leadingContentColor(enabled: Bool, selected: Bool, dragged: Bool) -> Color { leading(enabled, selected, dragged) }
    public func trailingContentColor(enabled: Bool, selected: Bool, dragged: Bool) -> Color { trailing(enabled, selected, dragged) }
    public func overlineContentColor(enabled: Bool, selected: Bool, dragged: Bool) -> Color { overline(enabled, selected, dragged) }
    public func supportingContentColor(enabled: Bool, selected: Bool, dragged: Bool) -> Color { supporting(enabled, selected, dragged) }
    public init(containerColor: Color, contentColor: Color, leadingContentColor: Color, trailingContentColor: Color, overlineContentColor: Color, supportingContentColor: Color, disabledContainerColor: Color, disabledContentColor: Color, disabledLeadingContentColor: Color, disabledTrailingContentColor: Color, disabledOverlineContentColor: Color, disabledSupportingContentColor: Color, selectedContainerColor: Color, selectedContentColor: Color, selectedLeadingContentColor: Color, selectedTrailingContentColor: Color, selectedOverlineContentColor: Color, selectedSupportingContentColor: Color, draggedContainerColor: Color, draggedContentColor: Color, draggedLeadingContentColor: Color, draggedTrailingContentColor: Color, draggedOverlineContentColor: Color, draggedSupportingContentColor: Color) {
        self.containerColor = containerColor
        self.contentColor = contentColor
        self.leadingContentColor = leadingContentColor
        self.trailingContentColor = trailingContentColor
        self.overlineContentColor = overlineContentColor
        self.supportingContentColor = supportingContentColor
        self.disabledContainerColor = disabledContainerColor
        self.disabledContentColor = disabledContentColor
        self.disabledLeadingContentColor = disabledLeadingContentColor
        self.disabledTrailingContentColor = disabledTrailingContentColor
        self.disabledOverlineContentColor = disabledOverlineContentColor
        self.disabledSupportingContentColor = disabledSupportingContentColor
        self.selectedContainerColor = selectedContainerColor
        self.selectedContentColor = selectedContentColor
        self.selectedLeadingContentColor = selectedLeadingContentColor
        self.selectedTrailingContentColor = selectedTrailingContentColor
        self.selectedOverlineContentColor = selectedOverlineContentColor
        self.selectedSupportingContentColor = selectedSupportingContentColor
        self.draggedContainerColor = draggedContainerColor
        self.draggedContentColor = draggedContentColor
        self.draggedLeadingContentColor = draggedLeadingContentColor
        self.draggedTrailingContentColor = draggedTrailingContentColor
        self.draggedOverlineContentColor = draggedOverlineContentColor
        self.draggedSupportingContentColor = draggedSupportingContentColor
    }
    public func copy(containerColor: Color? = nil, contentColor: Color? = nil, leadingContentColor: Color? = nil, trailingContentColor: Color? = nil, overlineContentColor: Color? = nil, supportingContentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil, disabledLeadingContentColor: Color? = nil, disabledTrailingContentColor: Color? = nil, disabledOverlineContentColor: Color? = nil, disabledSupportingContentColor: Color? = nil, selectedContainerColor: Color? = nil, selectedContentColor: Color? = nil, selectedLeadingContentColor: Color? = nil, selectedTrailingContentColor: Color? = nil, selectedOverlineContentColor: Color? = nil, selectedSupportingContentColor: Color? = nil, draggedContainerColor: Color? = nil, draggedContentColor: Color? = nil, draggedLeadingContentColor: Color? = nil, draggedTrailingContentColor: Color? = nil, draggedOverlineContentColor: Color? = nil, draggedSupportingContentColor: Color? = nil) -> ListItemColors {
        ListItemColors(containerColor: containerColor ?? self.containerColor, contentColor: contentColor ?? self.contentColor, leadingContentColor: leadingContentColor ?? self.leadingContentColor, trailingContentColor: trailingContentColor ?? self.trailingContentColor, overlineContentColor: overlineContentColor ?? self.overlineContentColor, supportingContentColor: supportingContentColor ?? self.supportingContentColor, disabledContainerColor: disabledContainerColor ?? self.disabledContainerColor, disabledContentColor: disabledContentColor ?? self.disabledContentColor, disabledLeadingContentColor: disabledLeadingContentColor ?? self.disabledLeadingContentColor, disabledTrailingContentColor: disabledTrailingContentColor ?? self.disabledTrailingContentColor, disabledOverlineContentColor: disabledOverlineContentColor ?? self.disabledOverlineContentColor, disabledSupportingContentColor: disabledSupportingContentColor ?? self.disabledSupportingContentColor, selectedContainerColor: selectedContainerColor ?? self.selectedContainerColor, selectedContentColor: selectedContentColor ?? self.selectedContentColor, selectedLeadingContentColor: selectedLeadingContentColor ?? self.selectedLeadingContentColor, selectedTrailingContentColor: selectedTrailingContentColor ?? self.selectedTrailingContentColor, selectedOverlineContentColor: selectedOverlineContentColor ?? self.selectedOverlineContentColor, selectedSupportingContentColor: selectedSupportingContentColor ?? self.selectedSupportingContentColor, draggedContainerColor: draggedContainerColor ?? self.draggedContainerColor, draggedContentColor: draggedContentColor ?? self.draggedContentColor, draggedLeadingContentColor: draggedLeadingContentColor ?? self.draggedLeadingContentColor, draggedTrailingContentColor: draggedTrailingContentColor ?? self.draggedTrailingContentColor, draggedOverlineContentColor: draggedOverlineContentColor ?? self.draggedOverlineContentColor, draggedSupportingContentColor: draggedSupportingContentColor ?? self.draggedSupportingContentColor)
    }
}

public struct ListItemShapes: Equatable {
    public var shape, selectedShape, pressedShape, focusedShape, hoveredShape, draggedShape: Shape
    public init(shape: Shape, selectedShape: Shape, pressedShape: Shape, focusedShape: Shape, hoveredShape: Shape, draggedShape: Shape) {
        self.shape = shape
        self.selectedShape = selectedShape
        self.pressedShape = pressedShape
        self.focusedShape = focusedShape
        self.hoveredShape = hoveredShape
        self.draggedShape = draggedShape
    }
    public func copy(shape: Shape? = nil, selectedShape: Shape? = nil, pressedShape: Shape? = nil, focusedShape: Shape? = nil, hoveredShape: Shape? = nil, draggedShape: Shape? = nil) -> ListItemShapes {
        ListItemShapes(shape: shape ?? self.shape, selectedShape: selectedShape ?? self.selectedShape, pressedShape: pressedShape ?? self.pressedShape, focusedShape: focusedShape ?? self.focusedShape, hoveredShape: hoveredShape ?? self.hoveredShape, draggedShape: draggedShape ?? self.draggedShape)
    }
}

public struct ListItemElevation: Equatable {
    public var elevation, draggedElevation: CGFloat
    public init(elevation: CGFloat = 0, draggedElevation: CGFloat = 8) { self.elevation = elevation; self.draggedElevation = draggedElevation }
}
#endif
