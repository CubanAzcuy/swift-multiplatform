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
// Modified for MetalCompose: translated to Swift, with DropdownMenu of AndroidMenu.android.kt. Not here yet: groups and selectable items (Material 3 Expressive's menus).
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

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
    let state = remember(file: file, line: line, column: column) { MutableTransitionState(false) }
    if state.targetState != expanded { state.targetState = expanded }
    guard state.currentState || state.targetState else { return }
    let provider = remember(offset.x, offset.y, file: file, line: line, column: column) { DropdownMenuPositionProvider(offset, .Below, horizontalMargin: 0) }
    Popup(popupPositionProvider: provider, onDismissRequest: onDismissRequest, properties: properties, file: file, line: line, column: column) {
        DropdownMenuContent(modifier, state, { provider.transformOrigin }, scrollState ?? rememberScrollState(), shape ?? MenuDefaults.shape, containerColor ?? MenuDefaults.containerColor,
                            tonalElevation, shadowElevation, border, content)
    }
}

/// One line of a menu.
public func DropdownMenuItem(text: @escaping () -> Void, onClick: @escaping () -> Void, modifier: Modifier = .empty, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil,
                             enabled: Bool = true, colors: MenuItemColors? = nil, contentPadding: EdgeInsets = EdgeInsets(horizontal: 12, vertical: 0), interactionSource: MutableInteractionSource? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let c = colors ?? MenuDefaults.itemColors()
    let m = modifier.clickable(interactionSource: interactionSource, indication: ripple(), enabled: enabled, file: file, line: line, column: column, onClick: onClick)
        .fillMaxWidth().sizeIn(minWidth: DropdownMenuItemDefaultMinWidth, minHeight: 48, maxWidth: DropdownMenuItemDefaultMaxWidth).padding(contentPadding)
    ProvideTextStyle(LocalMaterialTypography.current.labelLarge) {
        Row(m, verticalAlignment: .center, file: file, line: line, column: column) {
            if let leadingIcon {
                CompositionLocalProvider(LocalContentColor.provides(enabled ? c.leadingIconColor : c.disabledLeadingIconColor)) {
                    Box(Modifier.empty.defaultMinSize(minWidth: ListTokens.itemLeadingIconSize), content: leadingIcon)
                }
            }
            CompositionLocalProvider(LocalContentColor.provides(enabled ? c.textColor : c.disabledTextColor)) {
                Box(Modifier.empty.weight(1).padding(EdgeInsets(left: leadingIcon != nil ? DropdownMenuItemHorizontalPadding : 0, top: 0, right: trailingIcon != nil ? DropdownMenuItemHorizontalPadding : 0, bottom: 0)), content: text)
            }
            if let trailingIcon {
                CompositionLocalProvider(LocalContentColor.provides(enabled ? c.trailingIconColor : c.disabledTrailingIconColor)) {
                    Box(Modifier.empty.defaultMinSize(minWidth: ListTokens.itemTrailingIconSize), content: trailingIcon)
                }
            }
        }
    }
}

public struct MenuItemColors: Equatable {
    public var textColor, leadingIconColor, trailingIconColor, disabledTextColor, disabledLeadingIconColor, disabledTrailingIconColor: Color
    public init(textColor: Color, leadingIconColor: Color, trailingIconColor: Color, disabledTextColor: Color, disabledLeadingIconColor: Color, disabledTrailingIconColor: Color) {
        self.textColor = textColor; self.leadingIconColor = leadingIconColor; self.trailingIconColor = trailingIconColor
        self.disabledTextColor = disabledTextColor; self.disabledLeadingIconColor = disabledLeadingIconColor; self.disabledTrailingIconColor = disabledTrailingIconColor
    }
}

func DropdownMenuContent(_ modifier: Modifier, _ state: MutableTransitionState<Bool>, _ origin: @escaping () -> TransformOrigin, _ scroll: ScrollState, _ shape: Shape, _ color: Color,
                         _ tonal: CGFloat, _ shadow: CGFloat, _ border: BorderStroke?, _ content: @escaping () -> Void) {
    let transition = updateTransition(transitionState: state, label: "DropDownMenu")
    let grow = MotionSchemeKeyTokens.fastSpatial, fade = MotionSchemeKeyTokens.fastEffects
    let scale = transition.animateFloat(transitionSpec: { _ in grow }) { $0 ? 1 : 0.8 }
    let alpha = transition.animateFloat(transitionSpec: { _ in fade }) { $0 ? 1 : 0 }
    Surface(Modifier.empty.graphicsLayer { l in
        l.scaleX = CGFloat(scale.value); l.scaleY = l.scaleX; l.alpha = CGFloat(alpha.value); l.transformOrigin = origin()
    }, shape: shape, color: color, tonalElevation: tonal, shadowElevation: shadow, border: border) {
        Column(modifier.padding(EdgeInsets(horizontal: 0, vertical: DropdownMenuVerticalPadding)).width(.max).verticalScroll(scroll), content: content)
    }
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
