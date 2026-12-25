/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Not here yet: the smaller sizes for a mouse and the focus ring.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A row of a list: content, with something before, after, above and below it.
public func ListItem(modifier: Modifier = .empty, enabled: Bool = true, leadingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil, overlineContent: (() -> Void)? = nil,
        supportingContent: (() -> Void)? = nil, verticalAlignment: VAlign? = nil, shapes: ListItemShapes? = nil, colors: ListItemColors? = nil, elevation: ListItemElevation = ListItemElevation(),
        contentPadding: EdgeInsets? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, enabled, SameClosure(f: leadingContent), SameClosure(f: trailingContent), SameClosure(f: overlineContent), SameClosure(f: supportingContent), verticalAlignment as Any, shapes as Any, colors as Any, elevation, contentPadding as Any, SameClosure(f: content)]) {
        interactiveListItem(modifier, content, leadingContent, trailingContent, overlineContent, supportingContent, verticalAlignment, enabled, false, { if !enabled { $0.disabled() } }, nil, nil, nil, nil,
                            colors ?? ListItemDefaults.colors(), shapes ?? ListItemDefaults.shapes(), elevation, contentPadding ?? ListItemDefaults.ContentPadding, file, line, column)
    }
}

/// A row that does something when tapped.
public func ListItem(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, leadingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil, overlineContent: (() -> Void)? = nil,
        supportingContent: (() -> Void)? = nil, verticalAlignment: VAlign? = nil, onLongClick: (() -> Void)? = nil, onLongClickLabel: String? = nil, shapes: ListItemShapes? = nil, colors: ListItemColors? = nil, elevation: ListItemElevation = ListItemElevation(),
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, SameClosure(f: leadingContent), SameClosure(f: trailingContent), SameClosure(f: overlineContent), SameClosure(f: supportingContent), verticalAlignment as Any, SameClosure(f: onLongClick), onLongClickLabel as Any, shapes as Any, colors as Any, elevation, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
        interactiveListItem(modifier, content, leadingContent, trailingContent, overlineContent, supportingContent, verticalAlignment, enabled, false, { _ in }, onClick, onLongClick, onLongClickLabel, interactionSource,
                            colors ?? ListItemDefaults.colors(), shapes ?? ListItemDefaults.shapes(), elevation, contentPadding ?? ListItemDefaults.ContentPadding, file, line, column)
    }
}

/// A row of which one is chosen.
public func ListItem(selected: Bool, onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, leadingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil, overlineContent: (() -> Void)? = nil,
        supportingContent: (() -> Void)? = nil, verticalAlignment: VAlign? = nil, onLongClick: (() -> Void)? = nil, onLongClickLabel: String? = nil, shapes: ListItemShapes? = nil, colors: ListItemColors? = nil, elevation: ListItemElevation = ListItemElevation(),
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), modifier, enabled, SameClosure(f: leadingContent), SameClosure(f: trailingContent), SameClosure(f: overlineContent), SameClosure(f: supportingContent), verticalAlignment as Any, SameClosure(f: onLongClick), onLongClickLabel as Any, shapes as Any, colors as Any, elevation, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
        interactiveListItem(modifier, content, leadingContent, trailingContent, overlineContent, supportingContent, verticalAlignment, enabled, selected, { $0.selected = selected; $0.role = .radioButton }, onClick, onLongClick, onLongClickLabel, interactionSource,
                            colors ?? ListItemDefaults.colors(), shapes ?? ListItemDefaults.shapes(), elevation, contentPadding ?? ListItemDefaults.ContentPadding, file, line, column)
    }
}

/// A row that is turned on and off.
public func ListItem(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, enabled: Bool = true, leadingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil, overlineContent: (() -> Void)? = nil,
        supportingContent: (() -> Void)? = nil, verticalAlignment: VAlign? = nil, onLongClick: (() -> Void)? = nil, onLongClickLabel: String? = nil, shapes: ListItemShapes? = nil, colors: ListItemColors? = nil, elevation: ListItemElevation = ListItemElevation(),
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, enabled, SameClosure(f: leadingContent), SameClosure(f: trailingContent), SameClosure(f: overlineContent), SameClosure(f: supportingContent), verticalAlignment as Any, SameClosure(f: onLongClick), onLongClickLabel as Any, shapes as Any, colors as Any, elevation, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
        interactiveListItem(modifier, content, leadingContent, trailingContent, overlineContent, supportingContent, verticalAlignment, enabled, checked, { $0.toggleableState = checked ? .on : .off; $0.role = .checkbox }, { onCheckedChange(!checked) }, onLongClick, onLongClickLabel, interactionSource,
                            colors ?? ListItemDefaults.colors(), shapes ?? ListItemDefaults.shapes(), elevation, contentPadding ?? ListItemDefaults.ContentPadding, file, line, column)
    }
}

/// A row of a list: content, with something before, after, above and below it, in a group of joined rows (`ListItemDefaults.segmentedShapes`).
public func SegmentedListItem(shapes: ListItemShapes, modifier: Modifier = .empty, enabled: Bool = true, leadingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil, overlineContent: (() -> Void)? = nil,
        supportingContent: (() -> Void)? = nil, verticalAlignment: VAlign? = nil, colors: ListItemColors? = nil, elevation: ListItemElevation = ListItemElevation(),
        contentPadding: EdgeInsets? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [shapes, modifier, enabled, SameClosure(f: leadingContent), SameClosure(f: trailingContent), SameClosure(f: overlineContent), SameClosure(f: supportingContent), verticalAlignment as Any, colors as Any, elevation, contentPadding as Any, SameClosure(f: content)]) {
        interactiveListItem(modifier, content, leadingContent, trailingContent, overlineContent, supportingContent, verticalAlignment, enabled, false, { if !enabled { $0.disabled() } }, nil, nil, nil, nil,
                            colors ?? ListItemDefaults.segmentedColors(), shapes, elevation, contentPadding ?? ListItemDefaults.ContentPadding, file, line, column)
    }
}

/// A row that does something when tapped, in a group of joined rows (`ListItemDefaults.segmentedShapes`).
public func SegmentedListItem(onClick: @escaping () -> Void, shapes: ListItemShapes, modifier: Modifier = .empty, enabled: Bool = true, leadingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil, overlineContent: (() -> Void)? = nil,
        supportingContent: (() -> Void)? = nil, verticalAlignment: VAlign? = nil, onLongClick: (() -> Void)? = nil, onLongClickLabel: String? = nil, colors: ListItemColors? = nil, elevation: ListItemElevation = ListItemElevation(),
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), shapes, modifier, enabled, SameClosure(f: leadingContent), SameClosure(f: trailingContent), SameClosure(f: overlineContent), SameClosure(f: supportingContent), verticalAlignment as Any, SameClosure(f: onLongClick), onLongClickLabel as Any, colors as Any, elevation, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
        interactiveListItem(modifier, content, leadingContent, trailingContent, overlineContent, supportingContent, verticalAlignment, enabled, false, { _ in }, onClick, onLongClick, onLongClickLabel, interactionSource,
                            colors ?? ListItemDefaults.segmentedColors(), shapes, elevation, contentPadding ?? ListItemDefaults.ContentPadding, file, line, column)
    }
}

/// A row of which one is chosen, in a group of joined rows (`ListItemDefaults.segmentedShapes`).
public func SegmentedListItem(selected: Bool, onClick: @escaping () -> Void, shapes: ListItemShapes, modifier: Modifier = .empty, enabled: Bool = true, leadingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil, overlineContent: (() -> Void)? = nil,
        supportingContent: (() -> Void)? = nil, verticalAlignment: VAlign? = nil, onLongClick: (() -> Void)? = nil, onLongClickLabel: String? = nil, colors: ListItemColors? = nil, elevation: ListItemElevation = ListItemElevation(),
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), shapes, modifier, enabled, SameClosure(f: leadingContent), SameClosure(f: trailingContent), SameClosure(f: overlineContent), SameClosure(f: supportingContent), verticalAlignment as Any, SameClosure(f: onLongClick), onLongClickLabel as Any, colors as Any, elevation, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
        interactiveListItem(modifier, content, leadingContent, trailingContent, overlineContent, supportingContent, verticalAlignment, enabled, selected, { $0.selected = selected; $0.role = .radioButton }, onClick, onLongClick, onLongClickLabel, interactionSource,
                            colors ?? ListItemDefaults.segmentedColors(), shapes, elevation, contentPadding ?? ListItemDefaults.ContentPadding, file, line, column)
    }
}

/// A row that is turned on and off, in a group of joined rows (`ListItemDefaults.segmentedShapes`).
public func SegmentedListItem(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, shapes: ListItemShapes, modifier: Modifier = .empty, enabled: Bool = true, leadingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil, overlineContent: (() -> Void)? = nil,
        supportingContent: (() -> Void)? = nil, verticalAlignment: VAlign? = nil, onLongClick: (() -> Void)? = nil, onLongClickLabel: String? = nil, colors: ListItemColors? = nil, elevation: ListItemElevation = ListItemElevation(),
        contentPadding: EdgeInsets? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), shapes, modifier, enabled, SameClosure(f: leadingContent), SameClosure(f: trailingContent), SameClosure(f: overlineContent), SameClosure(f: supportingContent), verticalAlignment as Any, SameClosure(f: onLongClick), onLongClickLabel as Any, colors as Any, elevation, contentPadding as Any, interactionSource as Any, SameClosure(f: content)]) {
        interactiveListItem(modifier, content, leadingContent, trailingContent, overlineContent, supportingContent, verticalAlignment, enabled, checked, { $0.toggleableState = checked ? .on : .off; $0.role = .checkbox }, { onCheckedChange(!checked) }, onLongClick, onLongClickLabel, interactionSource,
                            colors ?? ListItemDefaults.segmentedColors(), shapes, elevation, contentPadding ?? ListItemDefaults.ContentPadding, file, line, column)
    }
}

/// The row from before Material 3 Expressive, without states of its own.
@_disfavoredOverload             // `ListItem { }` is the one above
public func ListItem(headlineContent: @escaping () -> Void, modifier: Modifier = .empty, overlineContent: (() -> Void)? = nil, supportingContent: (() -> Void)? = nil, leadingContent: (() -> Void)? = nil,
        trailingContent: (() -> Void)? = nil, colors: ListItemColors? = nil, tonalElevation: CGFloat = 0, shadowElevation: CGFloat = 0, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: headlineContent), modifier, SameClosure(f: overlineContent), SameClosure(f: supportingContent), SameClosure(f: leadingContent), SameClosure(f: trailingContent), colors as Any, tonalElevation, shadowElevation]) {
        let c = colors ?? ListItemDefaults.colors(), t = LocalMaterialTypography.current, fontScale = LocalDensity.current.fontScale
        func styled(_ ink: Color, _ style: TextStyle, _ padding: EdgeInsets, _ content: (() -> Void)?) -> () -> Void {
            guard let content else { return {} }
            return { Box(Modifier.empty.paddingRelative(padding)) { CompositionLocalProvider(LocalContentColor.provides(ink), LocalTextStyle.provides(LocalTextStyle.current.merge(style)), content: content) } }
        }
        Surface(Modifier.empty.semantics(mergeDescendants: true, file: file, line: line, column: column) { _ in }.then(modifier), shape: ListTokens.itemContainerShape(LocalMaterialShapes.current), color: c.containerColor, contentColor: c.contentColor,
                tonalElevation: tonalElevation, shadowElevation: shadowElevation, file: file, line: line, column: column) {
            Layout(contents: [
                styled(c.contentColor, ListTokens.itemLabelTextFont(t), EdgeInsets(), headlineContent), styled(c.overlineContentColor, ListTokens.itemOverlineFont(t), EdgeInsets(), overlineContent),
                styled(c.supportingContentColor, ListTokens.itemSupportingTextFont(t), EdgeInsets(), supportingContent),
                leadingContent.map { l in { Box(Modifier.empty.padding(end: 16)) { CompositionLocalProvider(LocalContentColor.provides(c.leadingContentColor), content: l) } } } ?? {},
                trailingContent.map { l in { Box(Modifier.empty.padding(start: 16)) { CompositionLocalProvider(LocalContentColor.provides(c.trailingContentColor), LocalTextStyle.provides(LocalTextStyle.current.merge(ListTokens.itemTrailingSupportingTextFont(t))), content: l) } } } ?? {},
            ], measurePolicy: ListItemPolicy(width: { parts, of in
                func size(_ i: Int) -> CGFloat { parts[i].first.map(of) ?? 0 }
                return PixelGrid.round(32) + size(3) + max(size(0), max(size(1), size(2))) + size(4)
            }, height: { parts, width, of in
                var remaining = width == .infinity ? width : max(0, width - PixelGrid.round(32))
                let leading = sideHeight(parts[3].first, &remaining, of), trailing = sideHeight(parts[4].first, &remaining, of)
                func size(_ i: Int) -> CGFloat { parts[i].first.map { of($0, remaining) } ?? 0 }
                let headline = size(0), overline = size(1), supporting = size(2)
                let lines = lineCount(overline > 0, supporting > 0, supporting > PixelGrid.round(30 * fontScale))
                return max(PixelGrid.round(leastHeight(lines)), PixelGrid.round(lines == 3 ? 24 : 16) + max(leading, max(headline + overline + supporting, trailing)))
            }) { scope, parts, k in
                let side = PixelGrid.round(32), start = PixelGrid.round(16)
                // How tall the text below will be decides the padding, before anything is measured.
                let ends = (parts[3].first?.minIntrinsicWidth(k.maxH) ?? 0) + (parts[4].first?.minIntrinsicWidth(k.maxH) ?? 0)
                let guess = parts[2].first?.minIntrinsicHeight(max(0, k.maxW - ends - side)) ?? 0
                let early = lineCount(parts[1].first != nil, parts[2].first != nil, guess > PixelGrid.round(30 * fontScale)), room = Constraints(maxW: k.maxW, maxH: k.maxH).less(side, PixelGrid.round(early == 3 ? 24 : 16))
                let leading = parts[3].first?.measure(room); var x = leading?.width ?? 0
                let trailing = parts[4].first?.measure(room.less(x, 0)); x += trailing?.width ?? 0
                let headline = parts[0].first?.measure(room.less(x, 0)); var y = headline?.height ?? 0
                let supporting = parts[2].first?.measure(room.less(x, y)); y += supporting?.height ?? 0
                let overline = parts[1].first?.measure(room.less(x, y)); y += overline?.height ?? 0
                let lines = lineCount(overline != nil, supporting != nil, isMultiline(supporting)), top = lines == 3 ? CGFloat(12) : 8
                let main = max(headline?.width ?? 0, max(overline?.width ?? 0, supporting?.width ?? 0))
                let width = k.maxW.isFinite ? k.maxW : side + x + main
                let height = min(max(max(k.minH, PixelGrid.round(leastHeight(lines))), PixelGrid.round(top * 2) + max(leading?.height ?? 0, max(y, trailing?.height ?? 0))), k.maxH)
                return scope.layout(width, height) { _ in
                    func at(_ h: CGFloat) -> CGFloat { lines == 3 ? PixelGrid.round(top) : VAlign.center.offset(height - h) }
                    leading?.placeRelative(x: start, y: at(leading!.height))
                    let left = start + (leading?.width ?? 0); var y = at(y)
                    overline?.placeRelative(x: left, y: y); y += overline?.height ?? 0
                    headline?.placeRelative(x: left, y: y); y += headline?.height ?? 0
                    supporting?.placeRelative(x: left, y: y)
                    trailing?.placeRelative(x: width - start - trailing!.width, y: at(trailing!.height))
                }
            })
        }
    }
}

private func lineCount(_ overline: Bool, _ supporting: Bool, _ long: Bool) -> Int { (overline && supporting) || long ? 3 : overline || supporting ? 2 : 1 }
private func isMultiline(_ p: Placeable?) -> Bool { p.map { $0[FirstBaseline] != $0[LastBaseline] } ?? false }
private func leastHeight(_ lines: Int) -> CGFloat { lines == 1 ? ListTokens.itemOneLineContainerHeight : lines == 2 ? ListTokens.itemTwoLineContainerHeight : ListTokens.itemThreeLineContainerHeight }
private extension Constraints {
    func less(_ x: CGFloat, _ y: CGFloat) -> Constraints { Constraints(minW: max(0, minW - x), maxW: max(0, maxW - x), minH: max(0, minH - y), maxH: max(0, maxH - y)) }
}

private struct ListColorState: Equatable { var enabled, selected, dragged: Bool }

private func interactiveListItem(_ modifier: Modifier, _ content: @escaping () -> Void, _ leading: (() -> Void)?, _ trailing: (() -> Void)?, _ overline: (() -> Void)?, _ supporting: (() -> Void)?, _ alignment: VAlign?,
        _ enabled: Bool, _ selected: Bool, _ semantics: @escaping (SemanticsPropertyReceiver) -> Void, _ onClick: (() -> Void)?, _ onLongClick: (() -> Void)?, _ onLongClickLabel: String?, _ given: MutableInteractionSource?,
        _ colors: ListItemColors, _ shapes: ListItemShapes, _ elevation: ListItemElevation, _ padding: EdgeInsets, _ file: StaticString, _ line: UInt, _ column: UInt) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = given ?? own, acts = onClick != nil
    let pressed = acts && source.collectIsPressedAsState().value, focused = acts && source.collectIsFocusedAsState().value
    let hovered = acts && source.collectIsHoveredAsState().value, dragged = acts && source.collectIsDraggedAsState().value
    let spec = MotionSchemeKeyTokens.defaultEffects, moving = MotionSchemeKeyTokens.fastSpatial
    let wanted = pressed ? shapes.pressedShape : dragged ? shapes.draggedShape : selected ? shapes.selectedShape : focused ? shapes.focusedShape : hovered ? shapes.hoveredShape : shapes.shape
    let shape = rememberAnimatedShape(wanted, moving, restartOn: EqualKey(shapes), file: file, line: line, column: column)
    let change = updateTransition(ListColorState(enabled: enabled, selected: selected, dragged: dragged), label: "ListColor", file: file, line: line, column: column)
    let back = change.animateColor(transitionSpec: { _ in spec }) { colors.container($0.enabled, $0.selected, $0.dragged) }.value
    let main = change.animateColor(transitionSpec: { _ in spec }) { colors.content($0.enabled, $0.selected, $0.dragged) }.value
    let before = change.animateColor(transitionSpec: { _ in spec }) { colors.leading($0.enabled, $0.selected, $0.dragged) }.value
    let after = change.animateColor(transitionSpec: { _ in spec }) { colors.trailing($0.enabled, $0.selected, $0.dragged) }.value
    let above = change.animateColor(transitionSpec: { _ in spec }) { colors.overline($0.enabled, $0.selected, $0.dragged) }.value
    let below = change.animateColor(transitionSpec: { _ in spec }) { colors.supporting($0.enabled, $0.selected, $0.dragged) }.value
    let lift = animateFloatState(Float(dragged ? elevation.draggedElevation : elevation.elevation), animationSpec: moving, file: file, line: line, column: column)
    let raised = remember(file: file, line: line, column: column) { derivedStateOf { lift.value > 0 } }.value
    let t = LocalMaterialTypography.current, gap = ListTokens.itemBetweenSpace, least = LocalMinimumInteractiveComponentSize.current, fontScale = LocalDensity.current.fontScale
    func part(_ ink: Color, _ style: TextStyle, _ inset: EdgeInsets, _ side: CGFloat?, _ content: (() -> Void)?) -> () -> Void {
        guard let content else { return {} }
        return {
            Box(Modifier.empty.padding(inset)) {
                CompositionLocalProvider(LocalContentColor.provides(ink), LocalTextStyle.provides(LocalTextStyle.current.merge(style)),
                                         LocalMinimumInteractiveComponentSize.provides(side.map { max(0, least - $0 - gap) } ?? least), content: content)
            }
        }
    }
    var m = modifier.semantics(mergeDescendants: true, file: file, line: line, column: column, semantics)
    if acts { m = m.minimumInteractiveComponentSize(file: file, line: line, column: column) }
    m = m.zIndex(raised ? 1 : 0).graphicsLayer { $0.shadowElevation = CGFloat(lift.value); $0.shape = shape; $0.clip = false }.background(back, shape: shape).clip(shape)
    if let onClick {
        m = m.combinedClickable(interactionSource: source, indication: ripple(focusRingShape: shape), enabled: enabled, onLongClickLabel: onLongClickLabel, onLongClick: onLongClick, file: file, line: line, column: column, onClick: onClick)
    }
    let vertical = padding.top + padding.bottom
    CompositionLocalProvider(LocalContentColor.provides(main)) {
        Layout(m.paddingRelative(padding), contents: [
            part(before, ListTokens.itemLeadingAvatarLabelFont(t), EdgeInsets(right: gap), padding.left, leading), part(after, ListTokens.itemTrailingSupportingTextFont(t), EdgeInsets(left: gap), padding.right, trailing),
            part(above, ListTokens.itemOverlineFont(t), EdgeInsets(), nil, overline), part(below, ListTokens.itemSupportingTextFont(t), EdgeInsets(), nil, supporting), part(main, ListTokens.itemLabelTextFont(t), EdgeInsets(), nil, content),
        ], measurePolicy: ListItemPolicy(width: { parts, of in
            func size(_ i: Int) -> CGFloat { parts[i].first.map(of) ?? 0 }
            return size(0) + max(size(4), max(size(2), size(3))) + size(1)
        }, height: { parts, width, of in
            var remaining = width
            let leading = sideHeight(parts[0].first, &remaining, of), trailing = sideHeight(parts[1].first, &remaining, of)
            func size(_ i: Int) -> CGFloat { parts[i].first.map { of($0, remaining) } ?? 0 }
            let overline = size(2), supporting = size(3), content = size(4)
            let lines = lineCount(overline > 0, supporting > 0, supporting > PixelGrid.round(30 * fontScale))
            return max(PixelGrid.round(max(0, leastHeight(lines) - vertical)), max(leading, max(content + overline + supporting, trailing)))
        }) { scope, parts, k in
            let room = Constraints(maxW: k.maxW, maxH: k.maxH)
            let leading = parts[0].first?.measure(room); var x = leading?.width ?? 0
            let trailing = parts[1].first?.measure(room.less(x, 0)); x += trailing?.width ?? 0
            let overline = parts[2].first?.measure(room.less(x, 0)); var y = overline?.height ?? 0
            let content = parts[4].first?.measure(room.less(x, y)); y += content?.height ?? 0
            let supporting = parts[3].first?.measure(room.less(x, y)); y += supporting?.height ?? 0
            let lines = lineCount(overline != nil, supporting != nil, isMultiline(supporting))
            let width = k.maxW.isFinite ? k.maxW : x + max(content?.width ?? 0, max(overline?.width ?? 0, supporting?.width ?? 0))
            let floor = k.minH == 0 ? min(PixelGrid.round(max(0, leastHeight(lines) - vertical)), k.maxH) : k.minH
            let height = min(max(floor, max(leading?.height ?? 0, max(y, trailing?.height ?? 0))), k.maxH)
            // Unless told otherwise, short rows are centred and tall ones start at the top.
            let align = alignment ?? (height < PixelGrid.round((ListTokens.itemThreeLineContainerHeight + ListTokens.itemTwoLineContainerHeight) / 2 - ListItemDefaults.topPadding - ListItemDefaults.bottomPadding) ? .center : .top)
            return scope.layout(width, height) { _ in
                leading?.placeRelative(x: 0, y: align.offset(height - leading!.height))
                let left = leading?.width ?? 0; var at = align.offset(height - y)
                overline?.placeRelative(x: left, y: at); at += overline?.height ?? 0
                content?.placeRelative(x: left, y: at); at += content?.height ?? 0
                supporting?.placeRelative(x: left, y: at)
                trailing?.placeRelative(x: width - trailing!.width, y: align.offset(height - trailing!.height))
            }
        }, file: file, line: line, column: column)
    }
}

/// The height of the leading or trailing content, which then takes its width from what is left for the texts.
private func sideHeight(_ part: Measurable?, _ remaining: inout CGFloat, _ of: (Measurable, CGFloat) -> CGFloat) -> CGFloat {
    guard let part else { return 0 }
    let height = of(part, remaining)
    if remaining != .infinity { remaining = max(0, remaining - part.maxIntrinsicWidth(.infinity)) }
    return height
}

/// The two rows' measure policies, with Compose's intrinsic sizes.
private struct ListItemPolicy: MultiContentMeasurePolicy {
    let width: ([[Measurable]], (Measurable) -> CGFloat) -> CGFloat
    let height: ([[Measurable]], CGFloat, (Measurable, CGFloat) -> CGFloat) -> CGFloat
    let block: (MeasureScope, [[Measurable]], Constraints) -> MeasureResult

    func measure(_ scope: MeasureScope, _ measurables: [[Measurable]], _ constraints: Constraints) -> MeasureResult { block(scope, measurables, constraints) }
    func minIntrinsicWidth(_ scope: IntrinsicMeasureScope, _ m: [[Measurable]], _ h: CGFloat) -> CGFloat? { width(m) { $0.minIntrinsicWidth(h) } }
    func maxIntrinsicWidth(_ scope: IntrinsicMeasureScope, _ m: [[Measurable]], _ h: CGFloat) -> CGFloat? { width(m) { $0.maxIntrinsicWidth(h) } }
    func minIntrinsicHeight(_ scope: IntrinsicMeasureScope, _ m: [[Measurable]], _ w: CGFloat) -> CGFloat? { height(m, w) { $0.minIntrinsicHeight($1) } }
    func maxIntrinsicHeight(_ scope: IntrinsicMeasureScope, _ m: [[Measurable]], _ w: CGFloat) -> CGFloat? { height(m, w) { $0.maxIntrinsicHeight($1) } }
}
#endif
