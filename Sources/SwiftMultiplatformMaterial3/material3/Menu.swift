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
// Modified for SwiftMultiplatform: translated to Swift, with DropdownMenu of AndroidMenu.android.kt.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Where a menu goes next to what it belongs to; if it doesn't fit there, the next best place.
public struct MenuAnchorPosition {
    let xCandidates, yCandidates: (MenuPositionScope) -> [CGFloat]
    public static let Above = MenuAnchorPosition(xCandidates: { [$0.startToAnchorStart, $0.endToAnchorEnd, $0.nearSide] }, yCandidates: { [$0.bottomToAnchorTop, $0.topToAnchorBottom, $0.centerToAnchorTop, $0.nearEnd] })
    public static let Below = MenuAnchorPosition(xCandidates: { [$0.startToAnchorStart, $0.endToAnchorEnd, $0.nearSide] }, yCandidates: { [$0.topToAnchorBottom, $0.bottomToAnchorTop, $0.centerToAnchorTop, $0.nearEnd] })
    public static let Left = MenuAnchorPosition(xCandidates: { [$0.endToAnchorStart, $0.startToAnchorEnd, $0.nearSide] }, yCandidates: { [$0.topToAnchorTop, $0.bottomToAnchorBottom, $0.nearEnd] })
    public static let Right = MenuAnchorPosition(xCandidates: { [$0.startToAnchorEnd, $0.endToAnchorStart, $0.nearSide] }, yCandidates: { [$0.topToAnchorTop, $0.bottomToAnchorBottom, $0.nearEnd] })
    public static let Start = Left, End = Right
    public static func Custom(xCandidates: @escaping (MenuPositionScope) -> [CGFloat], yCandidates: @escaping (MenuPositionScope) -> [CGFloat]) -> MenuAnchorPosition {
        MenuAnchorPosition(xCandidates: xCandidates, yCandidates: yCandidates)
    }
}

public protocol DropdownMenuPopupPositionProvider: PopupPositionProvider {
    /// The point the menu grows from.
    var transformOrigin: TransformOrigin { get }
}

/// A menu that opens next to the layout it is in, usually a Box around the button for it.
public func DropdownMenu(expanded: Bool, onDismissRequest: @escaping () -> Void, modifier: Modifier = .empty, offset: CGPoint = .zero, scrollState: ScrollState? = nil,
                         properties: PopupProperties = PopupProperties(focusable: true), shape: Shape? = nil, containerColor: Color? = nil,
                         tonalElevation: CGFloat = 0, shadowElevation: CGFloat = 3, border: BorderStroke? = nil,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [expanded, SameClosure(f: onDismissRequest), modifier, offset, scrollState as Any, properties, shape as Any, containerColor as Any, tonalElevation, shadowElevation, border as Any, SameClosure(f: content)]) {
        let state = remember(file: file, line: line, column: column) { MutableTransitionState(false) }
        // Remembered here, so a long menu opens again where it was.
        let ownScroll = rememberScrollState(file: file, line: line, column: column &+ 1)
        if state.targetState != expanded { state.targetState = expanded }
        guard state.currentState || state.targetState else { return }
        let provider = remember(offset.x, offset.y, file: file, line: line, column: column) { DropdownMenuPositionProvider(offset, .Below, horizontalMargin: 0) }
        Popup(popupPositionProvider: provider, onDismissRequest: onDismissRequest, properties: properties, file: file, line: line, column: column) {
            // The menu's items are no children of what opened it.
            CompositionLocalProvider(LocalParentSemantics.provides(ParentSemantics())) {
                DropdownMenuContent(modifier, state, { provider.transformOrigin }, scrollState ?? ownScroll, shape ?? MenuDefaults.shape, containerColor ?? MenuDefaults.containerColor,
                                    tonalElevation, shadowElevation, border, content)
            }
        }
    }
}

/// One line of a menu.
public func DropdownMenuItem(text: @escaping () -> Void, onClick: @escaping () -> Void, modifier: Modifier = .empty, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil,
                             enabled: Bool = true, colors: MenuItemColors? = nil, contentPadding: EdgeInsets = EdgeInsets(horizontal: 12, vertical: 0), interactionSource: MutableInteractionSource? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: text), SameClosure(f: onClick), modifier, SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), enabled, colors as Any, contentPadding, interactionSource as Any]) {
        let c = colors ?? MenuDefaults.itemColors()
        let m = modifier.clickable(interactionSource: interactionSource, indication: ripple(), enabled: enabled, file: file, line: line, column: column, onClick: onClick)
            .fillMaxWidth().sizeIn(minWidth: DropdownMenuItemDefaultMinWidth, minHeight: 48, maxWidth: DropdownMenuItemDefaultMaxWidth).paddingRelative(contentPadding)
        ProvideTextStyle(LocalMaterialTypography.current.labelLarge) {
            Row(m, verticalAlignment: .center, file: file, line: line, column: column) {
                if let leadingIcon {
                    CompositionLocalProvider(LocalContentColor.provides(enabled ? c.leadingIconColor : c.disabledLeadingIconColor)) {
                        Box(Modifier.empty.defaultMinSize(minWidth: ListTokens.itemLeadingIconSize), content: leadingIcon)
                    }
                }
                CompositionLocalProvider(LocalContentColor.provides(enabled ? c.textColor : c.disabledTextColor)) {
                    Box(Modifier.empty.weight(1).paddingRelative(EdgeInsets(left: leadingIcon != nil ? DropdownMenuItemHorizontalPadding : 0, top: 0, right: trailingIcon != nil ? DropdownMenuItemHorizontalPadding : 0, bottom: 0)), content: text)
                }
                if let trailingIcon {
                    CompositionLocalProvider(LocalContentColor.provides(enabled ? c.trailingIconColor : c.disabledTrailingIconColor)) {
                        Box(Modifier.empty.defaultMinSize(minWidth: ListTokens.itemTrailingIconSize), content: trailingIcon)
                    }
                }
            }
        }
    }
}

public struct MenuItemColors: Equatable {
    public var textColor, leadingIconColor, trailingIconColor, disabledTextColor, disabledLeadingIconColor, disabledTrailingIconColor, containerColor, disabledContainerColor: Color
    public init(textColor: Color, leadingIconColor: Color, trailingIconColor: Color, disabledTextColor: Color, disabledLeadingIconColor: Color, disabledTrailingIconColor: Color,
                containerColor: Color = .transparent, disabledContainerColor: Color = .transparent) {
        self.textColor = textColor; self.leadingIconColor = leadingIconColor; self.trailingIconColor = trailingIconColor
        self.disabledTextColor = disabledTextColor; self.disabledLeadingIconColor = disabledLeadingIconColor; self.disabledTrailingIconColor = disabledTrailingIconColor
        self.containerColor = containerColor; self.disabledContainerColor = disabledContainerColor
    }
    public func copy(textColor: Color? = nil, leadingIconColor: Color? = nil, trailingIconColor: Color? = nil, disabledTextColor: Color? = nil, disabledLeadingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil, containerColor: Color? = nil, disabledContainerColor: Color? = nil) -> MenuItemColors {
        MenuItemColors(textColor: textColor ?? self.textColor, leadingIconColor: leadingIconColor ?? self.leadingIconColor, trailingIconColor: trailingIconColor ?? self.trailingIconColor, disabledTextColor: disabledTextColor ?? self.disabledTextColor, disabledLeadingIconColor: disabledLeadingIconColor ?? self.disabledLeadingIconColor, disabledTrailingIconColor: disabledTrailingIconColor ?? self.disabledTrailingIconColor, containerColor: containerColor ?? self.containerColor, disabledContainerColor: disabledContainerColor ?? self.disabledContainerColor)
    }
}

func DropdownMenuContent(_ modifier: Modifier, _ state: MutableTransitionState<Bool>, _ origin: @escaping () -> TransformOrigin, _ scroll: ScrollState, _ shape: Shape, _ color: Color,
                         _ tonal: CGFloat, _ shadow: CGFloat, _ border: BorderStroke?, _ content: @escaping () -> Void) {
    Surface(Modifier.empty.graphicsLayer(block: menuMotion(state, origin)), shape: shape, color: color, tonalElevation: tonal, shadowElevation: shadow, border: border) {
        Column(modifier.padding(EdgeInsets(horizontal: 0, vertical: DropdownMenuVerticalPadding)).width(.max).verticalScroll(scroll), content: content)
    }
}

// MARK: Material 3 Expressive's menus

/// A menu made of `DropdownMenuGroup`s, each a sheet of its own.
public func DropdownMenuPopup(expanded: Bool, onDismissRequest: @escaping () -> Void, modifier: Modifier = .empty, popupPositionProvider: DropdownMenuPopupPositionProvider? = nil,
                              properties: PopupProperties = PopupProperties(focusable: true), file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [expanded, SameClosure(f: onDismissRequest), modifier, popupPositionProvider as Any, properties, SameClosure(f: content)]) {
        let state = remember(file: file, line: line, column: column) { MutableTransitionState(false) }
        if state.targetState != expanded { state.targetState = expanded }
        guard state.currentState || state.targetState else { return }
        let own = MenuDefaults.rememberDropdownMenuPopupPositionProvider(.Below, file: file, line: line, column: column), provider = popupPositionProvider ?? own
        Popup(popupPositionProvider: provider, onDismissRequest: onDismissRequest, properties: properties, file: file, line: line, column: column) {
            let look = menuMotion(state) { provider.transformOrigin }
            CompositionLocalProvider(LocalParentSemantics.provides(ParentSemantics())) {
                Column(modifier.width(.max).graphicsLayer(block: look), content: content)
            }
        }
    }
}

/// Items that belong together. Once the pointer has been over it and left, its corners get smaller.
public func DropdownMenuGroup(shapes: MenuGroupShapes, modifier: Modifier = .empty, containerColor: Color? = nil, tonalElevation: CGFloat = 0, shadowElevation: CGFloat = 3, border: BorderStroke? = nil,
                              contentPadding: EdgeInsets = MenuDefaults.DropdownMenuGroupContentPadding, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [shapes, modifier, containerColor as Any, tonalElevation, shadowElevation, border as Any, contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own, hovered = source.collectIsHoveredAsState().value
        let been = remember(file: file, line: line, column: column) { Once() }
        if hovered { been.happened = true }
        let shape = rememberAnimatedShape(been.happened && !hovered ? shapes.inactiveShape : shapes.shape, MotionSchemeKeyTokens.fastSpatial, restartOn: EqualKey(shapes), file: file, line: line, column: column)
        Surface(Modifier.empty.hoverable(source), shape: shape, color: containerColor ?? MenuDefaults.groupStandardContainerColor, tonalElevation: tonalElevation, shadowElevation: shadowElevation, border: border,
                file: file, line: line, column: column) { Column(modifier.paddingRelative(contentPadding), content: content) }
    }
}
private final class Once { var happened = false }

/// A line of a group that does something.
public func DropdownMenuItem(onClick: @escaping () -> Void, text: @escaping () -> Void, shape: Shape, modifier: Modifier = .empty, leadingIcon: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil,
                             supportingText: (() -> Void)? = nil, enabled: Bool = true, colors: MenuItemColors? = nil, horizontalArrangement: Arrangement? = nil,
                             contentPadding: EdgeInsets = MenuDefaults.DropdownMenuSelectableItemContentPadding, interactionSource: MutableInteractionSource? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), SameClosure(f: text), shape, modifier, SameClosure(f: leadingIcon), SameClosure(f: trailingContent), SameClosure(f: supportingText), enabled, colors as Any, horizontalArrangement as Any, contentPadding, interactionSource as Any]) {
        let c = colors ?? MenuDefaults.itemColors()
        let box = enabled ? c.containerColor : c.disabledContainerColor, icon = enabled ? c.leadingIconColor : c.disabledLeadingIconColor
        let ink = enabled ? c.textColor : c.disabledTextColor, end = enabled ? c.trailingIconColor : c.disabledTrailingIconColor
        menuItem(false, onClick, text, modifier, supportingText, leadingIcon, nil, trailingContent, enabled, box, icon, ink, end, MenuDefaults.itemShapes(shape: shape), .button, horizontalArrangement, contentPadding, interactionSource, file, line, column)
    }
}

/// A line of a group that is on or off. Its corners and colour change with that.
public func CheckableDropdownMenuItem(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, text: @escaping () -> Void, shapes: MenuItemShapes, modifier: Modifier = .empty, leadingIcon: (() -> Void)? = nil, checkedLeadingIcon: (() -> Void)? = nil,
                             trailingContent: (() -> Void)? = nil, supportingText: (() -> Void)? = nil, enabled: Bool = true, colors: SelectableMenuItemColors? = nil,
                             horizontalArrangement: Arrangement? = nil, contentPadding: EdgeInsets = MenuDefaults.DropdownMenuSelectableItemContentPadding, interactionSource: MutableInteractionSource? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), SameClosure(f: text), shapes, modifier, SameClosure(f: leadingIcon), SameClosure(f: checkedLeadingIcon), SameClosure(f: trailingContent), SameClosure(f: supportingText), enabled, colors as Any, horizontalArrangement as Any, contentPadding, interactionSource as Any]) {
        let c = colors ?? MenuDefaults.selectableItemColors()
        let box = !enabled ? c.disabledContainerColor : checked ? c.selectedContainerColor : c.containerColor, icon = !enabled ? c.disabledLeadingIconColor : checked ? c.selectedLeadingIconColor : c.leadingIconColor
        let ink = !enabled ? c.disabledTextColor : checked ? c.selectedTextColor : c.textColor, end = !enabled ? c.disabledTrailingContentColor : checked ? c.selectedTrailingContentColor : c.trailingContentColor
        menuItem(checked, { onCheckedChange(!checked) }, text, modifier, supportingText, leadingIcon, checkedLeadingIcon, trailingContent, enabled, box, icon, ink, end, shapes, .checkbox, horizontalArrangement, contentPadding, interactionSource, file, line, column)
    }
}

/// A line of a group of which one is chosen.
public func SelectableDropdownMenuItem(selected: Bool, onClick: @escaping () -> Void, text: @escaping () -> Void, shapes: MenuItemShapes, modifier: Modifier = .empty, leadingIcon: (() -> Void)? = nil, selectedLeadingIcon: (() -> Void)? = nil,
                             trailingContent: (() -> Void)? = nil, supportingText: (() -> Void)? = nil, enabled: Bool = true, colors: SelectableMenuItemColors? = nil,
                             horizontalArrangement: Arrangement? = nil, contentPadding: EdgeInsets = MenuDefaults.DropdownMenuSelectableItemContentPadding, interactionSource: MutableInteractionSource? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: text), shapes, modifier, SameClosure(f: leadingIcon), SameClosure(f: selectedLeadingIcon), SameClosure(f: trailingContent), SameClosure(f: supportingText), enabled, colors as Any, horizontalArrangement as Any, contentPadding, interactionSource as Any]) {
        let c = colors ?? MenuDefaults.selectableItemColors()
        let box = !enabled ? c.disabledContainerColor : selected ? c.selectedContainerColor : c.containerColor, icon = !enabled ? c.disabledLeadingIconColor : selected ? c.selectedLeadingIconColor : c.leadingIconColor
        let ink = !enabled ? c.disabledTextColor : selected ? c.selectedTextColor : c.textColor, end = !enabled ? c.disabledTrailingContentColor : selected ? c.selectedTrailingContentColor : c.trailingContentColor
        menuItem(selected, onClick, text, modifier, supportingText, leadingIcon, selectedLeadingIcon, trailingContent, enabled, box, icon, ink, end, shapes, .radioButton, horizontalArrangement, contentPadding, interactionSource, file, line, column)
    }
}

private func menuItem(_ selected: Bool, _ onClick: @escaping () -> Void, _ text: @escaping () -> Void, _ modifier: Modifier, _ supporting: (() -> Void)?, _ leading: (() -> Void)?, _ selectedLeading: (() -> Void)?,
                      _ trailing: (() -> Void)?, _ enabled: Bool, _ box: Color, _ iconColor: Color, _ ink: Color, _ endColor: Color, _ shapes: MenuItemShapes, _ role: Role, _ arrangement: Arrangement?,
                      _ padding: EdgeInsets, _ given: MutableInteractionSource?, _ file: StaticString, _ line: UInt, _ column: UInt) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = given ?? own
    let color = animateColorAsState(box, animationSpec: MotionSchemeKeyTokens.fastEffects, file: file, line: line, column: column)
    let shape = rememberAnimatedShape(selected ? shapes.selectedShape : shapes.shape, MotionSchemeKeyTokens.fastSpatial, restartOn: EqualKey(shapes), file: file, line: line, column: column)
    let outer = modifier.semantics(file: file, line: line, column: column) { $0.role = role }.fillMaxWidth().padding(EdgeInsets(horizontal: 4, vertical: supporting != nil ? 2 : 0))
        .minimumInteractiveComponentSize(file: file, line: line, column: column)
    let type = LocalMaterialTypography.current, small = SegmentedMenuTokens.itemLeadingIconSize, contentColor = contentColorFor(color)
    let icon = { (draw: @escaping () -> Void) in _ = Box(Modifier.empty.defaultMinSize(minWidth: small), content: draw) }
    let parts = {
        if leading != nil || selectedLeading != nil {
            CompositionLocalProvider(LocalContentColor.provides(iconColor)) {
                Box(contentAlignment: .center) {
                    if let selectedLeading, leading == nil {
                        AnimatedVisibility(selected, enter: expandHorizontally(animationSpec: MotionSchemeKeyTokens.fastSpatial) + fadeIn(animationSpec: MotionSchemeKeyTokens.fastEffects),
                                           exit: shrinkHorizontally(animationSpec: MotionSchemeKeyTokens.fastSpatial) + fadeOut(animationSpec: MotionSchemeKeyTokens.fastEffects)) { _ in icon(selectedLeading) }
                    } else { key(selected) { icon(selected ? selectedLeading ?? leading! : leading!) } }
                }
            }
        }
        CompositionLocalProvider(LocalContentColor.provides(ink)) {
            Box(contentAlignment: .centerStart) {
                if let supporting { Column { ProvideTextStyle(type.labelLarge, content: text); ProvideTextStyle(type.bodyMedium, content: supporting) } } else { text() }
            }
        }
        if let trailing {
            CompositionLocalProvider(LocalContentColor.provides(endColor)) { Box(Modifier.empty.defaultMinSize(minWidth: small), contentAlignment: .center, content: trailing) }
        }
    }
    interactiveSurface(outer, shape, color, contentColor, 0, 0, nil, {
        $0.childSemantics(file: file, line: line, column: column)
            .selectable(selected: selected, interactionSource: source, indication: ripple(color: contentColor, focusRingShape: shape), enabled: enabled, file: file, line: line, column: column, onClick: onClick)
    }, file, line, column) {
        ProvideTextStyle(type.labelLarge) {
            let m = Modifier.empty.sizeIn(minWidth: DropdownMenuItemDefaultMinWidth, minHeight: SegmentedMenuTokens.item, maxWidth: DropdownMenuItemDefaultMaxWidth).paddingRelative(padding)
            // Google's default constant passed on means the menu's own arrangement, as nothing does.
            if let arrangement, arrangement != MenuDefaults.DropdownMenuItemHorizontalArrangement { Row(m, horizontalArrangement: arrangement, verticalAlignment: .center, content: parts) }
            else { MenuRow(m, hasLeading: leading != nil || selectedLeading != nil, hasTrailing: trailing != nil, content: parts) }
        }
    }
}

/// A Row with the original's MenuArrangement: the text next to the icon, what trails at the end.
private func MenuRow(_ modifier: Modifier, hasLeading: Bool, hasTrailing: Bool, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let precise = shouldUsePrecisionPointerComponentSizing
    Layout(modifier, file: file, line: line, column: column, content: content) { (s: MeasureScope, ms: [Measurable], c: Constraints) in
        let gap = PixelGrid.round(precise ? 12 : 8)
        var used: CGFloat = 0, ps: [Placeable] = []
        for m in ms {
            let p = m.measure(Constraints(minW: 0, maxW: max(0, c.maxW - used), minH: 0, maxH: c.maxH))
            ps.append(p); used += p.width + (ps.count < ms.count ? gap : 0)
        }
        let w = max(used, c.minW), h = min(max(ps.map(\.height).max() ?? 0, c.minH), c.maxH)
        return s.layout(w, h) { _ in
            for (i, p) in ps.enumerated() {
                let x = i == 0 ? 0 : i == 1 && hasLeading ? ps[0].width + gap : w - p.width
                p.placeRelative(x: x, y: PixelGrid.halved(h - p.height))
            }
        }
    }
}

public struct SelectableMenuItemColors: Equatable {
    public var textColor, containerColor, leadingIconColor, trailingContentColor, disabledTextColor, disabledContainerColor, disabledLeadingIconColor, disabledTrailingContentColor: Color
    public var selectedTextColor, selectedContainerColor, selectedLeadingIconColor, selectedTrailingContentColor: Color
    public init(textColor: Color, containerColor: Color, leadingIconColor: Color, trailingContentColor: Color, disabledTextColor: Color, disabledContainerColor: Color, disabledLeadingIconColor: Color, disabledTrailingContentColor: Color, selectedTextColor: Color, selectedContainerColor: Color, selectedLeadingIconColor: Color, selectedTrailingContentColor: Color) {
        self.textColor = textColor
        self.containerColor = containerColor
        self.leadingIconColor = leadingIconColor
        self.trailingContentColor = trailingContentColor
        self.disabledTextColor = disabledTextColor
        self.disabledContainerColor = disabledContainerColor
        self.disabledLeadingIconColor = disabledLeadingIconColor
        self.disabledTrailingContentColor = disabledTrailingContentColor
        self.selectedTextColor = selectedTextColor
        self.selectedContainerColor = selectedContainerColor
        self.selectedLeadingIconColor = selectedLeadingIconColor
        self.selectedTrailingContentColor = selectedTrailingContentColor
    }
    public func copy(textColor: Color? = nil, containerColor: Color? = nil, leadingIconColor: Color? = nil, trailingContentColor: Color? = nil, disabledTextColor: Color? = nil, disabledContainerColor: Color? = nil, disabledLeadingIconColor: Color? = nil, disabledTrailingContentColor: Color? = nil, selectedTextColor: Color? = nil, selectedContainerColor: Color? = nil, selectedLeadingIconColor: Color? = nil, selectedTrailingContentColor: Color? = nil) -> SelectableMenuItemColors {
        SelectableMenuItemColors(textColor: textColor ?? self.textColor, containerColor: containerColor ?? self.containerColor, leadingIconColor: leadingIconColor ?? self.leadingIconColor, trailingContentColor: trailingContentColor ?? self.trailingContentColor, disabledTextColor: disabledTextColor ?? self.disabledTextColor, disabledContainerColor: disabledContainerColor ?? self.disabledContainerColor, disabledLeadingIconColor: disabledLeadingIconColor ?? self.disabledLeadingIconColor, disabledTrailingContentColor: disabledTrailingContentColor ?? self.disabledTrailingContentColor, selectedTextColor: selectedTextColor ?? self.selectedTextColor, selectedContainerColor: selectedContainerColor ?? self.selectedContainerColor, selectedLeadingIconColor: selectedLeadingIconColor ?? self.selectedLeadingIconColor, selectedTrailingContentColor: selectedTrailingContentColor ?? self.selectedTrailingContentColor)
    }
}
/// An item's shape, and the one it has while selected.
public struct MenuItemShapes: Equatable {
    public var shape: Shape, selectedShape: Shape
    public init(shape: Shape, selectedShape: Shape) { self.shape = shape; self.selectedShape = selectedShape }
    public func copy(shape: Shape? = nil, selectedShape: Shape? = nil) -> MenuItemShapes {
        MenuItemShapes(shape: shape ?? self.shape, selectedShape: selectedShape ?? self.selectedShape)
    }
}
/// A group's shape, and the one it has after the pointer went to another group.
public struct MenuGroupShapes: Equatable {
    public var shape: Shape, inactiveShape: Shape
    public init(shape: Shape, inactiveShape: Shape) { self.shape = shape; self.inactiveShape = inactiveShape }
    public func copy(shape: Shape? = nil, inactiveShape: Shape? = nil) -> MenuGroupShapes {
        MenuGroupShapes(shape: shape ?? self.shape, inactiveShape: inactiveShape ?? self.inactiveShape)
    }
}

/// How a menu appears and goes: it grows from where it touches its anchor, and fades.
private func menuMotion(_ state: MutableTransitionState<Bool>, _ origin: @escaping () -> TransformOrigin) -> (inout GraphicsLayerScope) -> Void {
    let transition = updateTransition(transitionState: state, label: "DropDownMenu")
    let grow = MotionSchemeKeyTokens.fastSpatial, fade = MotionSchemeKeyTokens.fastEffects
    let scale = transition.animateFloat(transitionSpec: { _ in grow }) { $0 ? 1 : 0.8 }
    let alpha = transition.animateFloat(transitionSpec: { _ in fade }) { $0 ? 1 : 0 }
    return { l in l.scaleX = CGFloat(scale.value); l.scaleY = l.scaleX; l.alpha = CGFloat(alpha.value); l.transformOrigin = origin() }
}

/// The menu grows from the middle of where it touches or overlaps the anchor.
func calculateTransformOrigin(_ anchor: CGRect, _ menu: CGRect) -> TransformOrigin {
    func pivot(_ a0: CGFloat, _ a1: CGFloat, _ m0: CGFloat, _ m1: CGFloat) -> CGFloat {
        if m0 >= a1 { return 0 }
        if m1 <= a0 { return 1 }
        if m1 == m0 { return 0 }
        return ((max(a0, m0) + min(a1, m1)) / 2 - m0) / (m1 - m0)
    }
    return TransformOrigin(pivot(anchor.minX, anchor.maxX, menu.minX, menu.maxX), pivot(anchor.minY, anchor.maxY, menu.minY, menu.maxY))
}
let MenuVerticalMargin: CGFloat = 48, MenuHorizontalMargin: CGFloat = 8, DropdownMenuItemHorizontalPadding: CGFloat = 12, DropdownMenuVerticalPadding: CGFloat = 8
let DropdownMenuItemDefaultMinWidth: CGFloat = 112, DropdownMenuItemDefaultMaxWidth: CGFloat = 280
#endif
