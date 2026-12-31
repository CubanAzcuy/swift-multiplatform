/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift, strings in English. The dialog is a layer in the same view. The content padding is EdgeInsets, left as start.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A rail that is narrow with labels under the icons, or wide with labels beside them; `state` says which.
public func WideNavigationRail(modifier: Modifier = .empty, state: WideNavigationRailState? = nil, shape: Shape? = nil, colors: WideNavigationRailColors? = nil, header: (() -> Void)? = nil,
                               windowInsets: WindowInsets? = nil, arrangement: Arrangement = WideNavigationRailDefaults.arrangement, contentPadding: EdgeInsets = WideNavigationRailDefaults.ContentPadding,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, state as Any, shape as Any, colors as Any, SameClosure(f: header), windowInsets as Any, arrangement, contentPadding, SameClosure(f: content)]) {
        let own = rememberWideNavigationRailState(file: file, line: line, column: column), state = state ?? own
        WideNavigationRailLayout(modifier, false, state.targetValue.isExpanded, colors ?? WideNavigationRailDefaults.colors(), shape ?? WideNavigationRailDefaults.shape,
                                 header, windowInsets ?? WideNavigationRailDefaults.windowInsets, arrangement, contentPadding, file, line, column, content)
    }
}

private func WideNavigationRailLayout(_ modifier: Modifier, _ isModal: Bool, _ expanded: Bool, _ colors: WideNavigationRailColors, _ shape: Shape, _ header: (() -> Void)?,
                                      _ windowInsets: WindowInsets, _ arrangement: Arrangement, _ contentPadding: EdgeInsets,
                                      _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let currentWidth = remember(file: file, line: line, column: column &+ 2) { Ref(CGFloat(0)) }
    let actualMaxExpandedWidth = remember(file: file, line: line, column: column &+ 3) { Ref(CGFloat(0)) }
    let size = LocalMinimumInteractiveComponentSize.current, minimumA11ySize = size.isFinite && size > 0 ? size : 0
    let animationSpec = MotionSchemeKeyTokens.defaultSpatial, widthSpec = isModal ? MotionSchemeKeyTokens.fastSpatial : animationSpec
    func dp(_ target: CGFloat, _ spec: AnimationSpec, _ salt: UInt) -> MutableState<CGFloat> {
        animateValueAsState(target, converter: .cgFloat, animationSpec: spec, file: file, line: line, column: column &+ salt)
    }
    let minWidth = dp(expanded ? ExpandedRailMinWidth : CollapsedRailWidth, widthSpec, 4)
    let widthFullRange = dp(expanded ? ExpandedRailMaxWidth : CollapsedRailWidth, widthSpec, 5)
    let itemVerticalSpacedBy = dp(expanded ? 0 : NavigationRailCollapsedTokens.itemVerticalSpace, animationSpec, 6)
    let itemMinHeight = dp(expanded ? minimumA11ySize : NavigationRailBaselineItemTokens.containerHeight, animationSpec, 7)

    Surface(modifier, shape: shape, color: isModal ? colors.modalContainerColor : colors.containerColor, contentColor: isModal ? colors.modalContentColor : colors.contentColor,
            file: file, line: line, column: column) {
        Layout(Modifier.empty.fillMaxHeight().windowInsetsPadding(windowInsets).widthIn(max: ExpandedRailMaxWidth).paddingRelative(contentPadding)
                   .selectableGroup().semantics { $0.isTraversalGroup = true },
               content: {
            if let header { Box(Modifier.empty.layoutId("header")) { header() } }
            content()
        }) { (measurables: [Measurable], constraints: Constraints) -> MeasureResult in
            func px(_ v: CGFloat) -> CGFloat { PixelGrid.round(v) }
            let height = constraints.maxH
            var actualExpandedMinWidth = constraints.minW, actualMinWidth = constraints.minW
            if constraints.minW == 0 {
                actualExpandedMinWidth = min(px(ExpandedRailMinWidth), constraints.maxW)
                actualMinWidth = min(px(minWidth.value), constraints.maxW)
            }
            if measurables.isEmpty { return layout(actualMinWidth, height) }
            let loose = constraints.loosened
            var items = measurables, constraintsOffset: CGFloat = 0, headerPlaceable: Placeable? = nil
            if header != nil, let first = measurables.first(where: { $0.layoutId == AnyHashable("header") }) {
                let placeable = first.measure(loose)
                headerPlaceable = placeable
                items.removeFirst()
                constraintsOffset = placeable.height
            }
            let side = px(WNRItemHorizontalPadding), a11y = px(minimumA11ySize), itemMin = px(itemMinHeight.value)
            let itemMaxWidth = max(expanded ? loose.maxW - side : actualMinWidth, a11y), itemMaxHeight = max(loose.maxH, itemMin)
            var expandedItemMaxWidth: CGFloat = 0
            let placeables = items.map { item -> Placeable in
                let p = item.measure(loose.offset(vertical: -constraintsOffset).constrain(Constraints(minW: a11y, maxW: itemMaxWidth, minH: itemMin, maxH: itemMaxHeight)))
                if expanded && expandedItemMaxWidth < p.width { expandedItemMaxWidth = p.width + side }
                constraintsOffset = p.height
                return p
            }
            // A collapsed rail has a fixed width; an expanded one can be as wide as the room.
            var width = actualMinWidth
            if expanded {
                let widest = max(expandedItemMaxWidth, headerPlaceable?.width ?? 0)
                if widest > actualMinWidth && widest > actualExpandedMinWidth {
                    // The full range, so there is no jump when the content is wider than the least expanded width.
                    width = min(px(widthFullRange.value), min(max(widest, actualExpandedMinWidth), constraints.maxW))
                    actualMaxExpandedWidth.value = width
                }
            } else if actualMaxExpandedWidth.value > 0 {
                width = min(max(px(widthFullRange.value), actualMinWidth), max(currentWidth.value, actualMinWidth))
            }
            currentWidth.value = width
            let spacing = px(itemVerticalSpacedBy.value)
            return layout(width, height) { _ in
                var headerOffset: CGFloat = 0
                if let h = headerPlaceable, h.height > 0 {
                    h.placeRelative(x: 0, y: 0)
                    headerOffset += h.height + px(WNRHeaderPadding)
                }
                if placeables.isEmpty { return }
                let top = px(contentPadding.top), bottom = px(contentPadding.bottom), centred = arrangement == .center
                // Centred items are centred in the whole rail, not in the room below the header.
                let room = centred ? height + top + bottom : height - headerOffset
                let sizes = placeables.indices.map { placeables[$0].height + ($0 < placeables.count - 1 ? spacing : 0) }
                let y = arrangement.arrange(room, sizes), offset = centred ? -top : headerOffset
                for (i, p) in placeables.enumerated() { p.placeRelative(x: 0, y: y[i] + offset) }
            }
        }
    }
}

/// The narrow rail stays in the page (unless `hideOnCollapse`); expanded, it opens over everything with what is behind darkened.
public func ModalWideNavigationRail(modifier: Modifier = .empty, state: WideNavigationRailState? = nil, hideOnCollapse: Bool = false, collapsedShape: Shape? = nil, expandedShape: Shape? = nil,
                                    colors: WideNavigationRailColors? = nil, header: (() -> Void)? = nil, expandedHeaderTopPadding: CGFloat = 0, windowInsets: WindowInsets? = nil,
                                    arrangement: Arrangement = WideNavigationRailDefaults.arrangement, expandedProperties: ModalWideNavigationRailProperties = WideNavigationRailDefaults.ModalExpandedProperties,
                                    contentPadding: EdgeInsets = WideNavigationRailDefaults.ContentPadding,
                                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, state as Any, hideOnCollapse, collapsedShape as Any, expandedShape as Any, colors as Any, SameClosure(f: header), expandedHeaderTopPadding, windowInsets as Any, arrangement, expandedProperties, contentPadding, SameClosure(f: content)]) {
        let own = rememberWideNavigationRailState(file: file, line: line, column: column), state = state ?? own
        let colors = colors ?? WideNavigationRailDefaults.colors(), insets = windowInsets ?? WideNavigationRailDefaults.windowInsets
        let collapsed = collapsedShape ?? WideNavigationRailDefaults.modalCollapsedShape, open = expandedShape ?? WideNavigationRailDefaults.modalExpandedShape
        // The same content moves between the rail in the page and the one over it, keeping its state.
        let movable = remember(file: file, line: line, column: column &+ 8) { movableContentOf { (c: () -> Void) in c() } }
        let rememberContent: () -> Void = hideOnCollapse ? content : { movable(content) }

        let modalState = remember(ObjectIdentifier(state), file: file, line: line, column: column &+ 9) { ModalWideNavigationRailState(state, MotionSchemeKeyTokens.defaultSpatial) }
        let positionProgress = animateFloatState(state.targetValue.isExpanded ? 1 : 0, animationSpec: MotionSchemeKeyTokens.defaultEffects, file: file, line: line, column: column &+ 10)
        let isCollapsed = remember(file: file, line: line, column: column &+ 11) { derivedStateOf { positionProgress.value == 0 } }.value
        let modalExpanded = remember(file: file, line: line, column: column &+ 12) { derivedStateOf { positionProgress.value >= 0.3 } }.value
        let scope = rememberCoroutineScope(file: file, line: line, column: column &+ 13)
        let animateToDismiss = { _ = scope.launch { if hideOnCollapse { await modalState.collapse() }; await state.collapse() } }
        let modalAnimateToDismiss: @MainActor () async -> Void = { if hideOnCollapse && !modalState.targetValue.isExpanded { await state.collapse() } }

        if !hideOnCollapse {
            // This rail stays while the other is open, so the page's layout doesn't change.
            WideNavigationRailLayout(modifier, false, false, colors, collapsed, header, insets, arrangement, contentPadding, file, line, column &+ 14) {
                if isCollapsed { rememberContent() }
            }
        } else {
            // 1 and 2: the dialog is there and has been laid out.
            let ready = !isCollapsed && modalState.anchoredDraggableState.anchors.size > 0
            let target = !ready ? 0 : state.targetValue.isExpanded ? 2 : 1
            LaunchedEffect(target, file: file, line: line, column: column &+ 15) { _ in
                if target == 2 { scope.launch { await modalState.expand() } } else if target == 1 { scope.launch { await modalState.collapse() } }
            }
        }

        if !isCollapsed {
            ModalWideNavigationRailDialog({ _ = scope.launch { await state.collapse() } }, expandedProperties, file, line, column &+ 16) {
                Box(Modifier.empty.fillMaxSize().imePadding().onKeyEvent {
                    if $0.type == .keyUp && $0.key == .Escape { scope.launch { await state.collapse() }; return true }
                    return false
                }) {
                    // How far the back gesture has shrunk the rail; new each time the rail opens.
                    let back = remember { RailPredictiveBack() }, isRtl = LocalLayoutDirection.current == .rtl
                    PredictiveBackHandler(enabled: expandedProperties.shouldDismissOnBackPress) { progress in
                        for await event in progress {
                            back.swipeEdgeMatchesRail.value = (event.swipeEdge == BackEventCompat.EDGE_LEFT) != isRtl
                            back.progress.snapTo(PredictiveBack.transform(event.progress))
                        }
                        if Task.isCancelled { _ = scope.launch { _ = await back.progress.animateTo(0) } } else { _ = scope.launch { await state.collapse() } }
                    }
                    let isScrimVisible = hideOnCollapse ? modalState.targetValue != .collapsed : modalExpanded
                    let alpha = animateFloatState(isScrimVisible ? 1 : 0, animationSpec: MotionSchemeKeyTokens.defaultEffects)
                    Scrim(contentDescription: composeString("m3c_wide_navigation_rail_close_rail", "Close rail"), onClick: animateToDismiss, alpha: { alpha.value }, color: colors.modalScrimColor)
                    ModalWideNavigationRailContent(back, hideOnCollapse || modalExpanded, hideOnCollapse, modalAnimateToDismiss, modifier, modalState, colors, open,
                        { Box(Modifier.empty.padding(top: expandedHeaderTopPadding)) { header?() } }, insets, arrangement, contentPadding, rememberContent)
                }
            }
        }
    }
}

private let PredictiveBackMaxScaleXDistance: CGFloat = 24, PredictiveBackMaxScaleYDistance: CGFloat = 48, PredictiveBackPivotFractionY: CGFloat = 0.5

private final class RailPredictiveBack {
    let progress = Animatable(Float(0)), swipeEdgeMatchesRail = mutableStateOf(true)
    let outer = LayerSize(), inner = LayerSize()
    func scaleX(_ width: CGFloat) -> CGFloat {
        let direction: CGFloat = swipeEdgeMatchesRail.value ? 1 : -1
        return width == 0 ? 1 : 1 + direction * min(PredictiveBackMaxScaleXDistance, width) * CGFloat(progress.value) / width
    }
    func scaleY(_ height: CGFloat) -> CGFloat { PredictiveBack.shrink(height, PredictiveBackMaxScaleYDistance, CGFloat(progress.value)) }
}

private func ModalWideNavigationRailContent(_ back: RailPredictiveBack, _ expanded: Bool, _ isStandaloneModal: Bool, _ modalAnimateToDismiss: @escaping @MainActor () async -> Void, _ modifier: Modifier,
                                            _ railState: ModalWideNavigationRailState, _ colors: WideNavigationRailColors, _ shape: Shape, _ header: @escaping () -> Void,
                                            _ windowInsets: WindowInsets, _ arrangement: Arrangement, _ contentPadding: EdgeInsets, _ content: @escaping () -> Void,
                                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let dragged = railState.anchoredDraggableState, isRtl = LocalLayoutDirection.current == .rtl
    let surface = modifier.widthIn(max: ExpandedRailMaxWidth).fillMaxHeight()
        .semantics { $0.paneTitle = composeString("m3c_wide_navigation_rail_pane_title", "Navigation rail") }
        .graphicsLayer { g in
            let size = back.outer.value
            guard back.progress.value > 0, !dragged.offset.isNaN, size.width != 0 else { return }
            g.scaleX = back.scaleX(size.width); g.scaleY = back.scaleY(size.height)
            g.transformOrigin = TransformOrigin(isRtl ? 1 : 0, PredictiveBackPivotFractionY)
        }
        .measured(back.outer)
        .draggableAnchors(dragged, orientation: .horizontal, anchors: { railSize, _ in
            let minValue = isStandaloneModal ? -railSize.width : 0
            return (DraggableAnchors { $0.at(.collapsed, minValue); $0.at(.expanded, 0) }, railState.targetValue)
        }, file: file, line: line, column: column)
        .anchoredDraggable(dragged, orientation: .horizontal, enabled: isStandaloneModal, reverseDirection: isRtl, settle: { velocity in
            #if os(Android) || os(Linux)
            let remaining = await dragged.settleWithinAnchors(velocity)
            #else
            let remaining = await dragged.settle(velocity)
            #endif
            await modalAnimateToDismiss()
            return remaining
        }, file: file, line: line, column: column)
    Surface(surface, shape: shape, color: colors.modalContainerColor, contentColor: colors.modalContentColor, file: file, line: line, column: column) {
        // The content keeps its proportions and place while the rail around it changes.
        let inside = Modifier.empty.graphicsLayer { g in
            guard back.progress.value > 0 else { return }
            let x = back.scaleX(back.inner.value.width), y = back.scaleY(back.inner.value.height)
            g.scaleX = x != 0 ? y / x : 1
            g.transformOrigin = TransformOrigin(isRtl ? 0 : 1, PredictiveBackPivotFractionY)
        }.measured(back.inner)
        WideNavigationRailLayout(inside, true, expanded, colors, shape, header, windowInsets, arrangement, contentPadding, file, line, column &+ 1, content)
    }
}

/// As the one above, with the same padding collapsed and expanded.
public func WideNavigationRailItem(selected: Bool, onClick: @escaping () -> Void, icon: @escaping () -> Void, label: (() -> Void)?, railExpanded: Bool, modifier: Modifier = .empty,
                                   enabled: Bool = true, iconPosition: NavigationItemIconPosition? = nil, colors: NavigationItemColors? = nil, interactionSource: MutableInteractionSource? = nil,
                                   indicatorPadding: EdgeInsets, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    WideNavigationRailItem(selected: selected, onClick: onClick, icon: icon, label: label, railExpanded: railExpanded, modifier: modifier, enabled: enabled, iconPosition: iconPosition,
                           colors: colors, interactionSource: interactionSource, indicatorPadding: DynamicPaddingValues(indicatorPadding, indicatorPadding, isExpanded: railExpanded),
                           file: file, line: line, column: column)
}

public func WideNavigationRailItem(selected: Bool, onClick: @escaping () -> Void, icon: @escaping () -> Void, label: (() -> Void)?, railExpanded: Bool, modifier: Modifier = .empty,
                                   enabled: Bool = true, iconPosition: NavigationItemIconPosition? = nil, colors: NavigationItemColors? = nil, interactionSource: MutableInteractionSource? = nil,
                                   indicatorPadding: DynamicPaddingValues? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: icon), SameClosure(f: label), railExpanded, modifier, enabled, iconPosition as Any, colors as Any, interactionSource as Any, indicatorPadding as Any]) {
        AnimatedNavigationItem(selected: selected, onClick: onClick, icon: icon,
            indicatorShape: NavigationRailBaselineItemTokens.activeIndicatorShape(LocalMaterialShapes.current), topIconIndicatorWidth: NavigationRailVerticalItemTokens.activeIndicatorWidth,
            topIconLabelTextStyle: NavigationRailVerticalItemTokens.labelTextFont(LocalMaterialTypography.current),
            startIconLabelTextStyle: NavigationRailHorizontalItemTokens.labelTextFont(LocalMaterialTypography.current),
            indicatorPadding: indicatorPadding ?? WideNavigationRailItemDefaults.indicatorPadding(railExpanded: railExpanded),
            topIconIndicatorToLabelVerticalPadding: NavigationRailVerticalItemTokens.iconLabelSpace,
            noLabelIndicatorPadding: (NavigationRailVerticalItemTokens.activeIndicatorWidth - NavigationRailBaselineItemTokens.iconSize) / 2,
            startIconToLabelHorizontalPadding: NavigationRailHorizontalItemTokens.iconLabelSpace, itemHorizontalPadding: WNRItemHorizontalPadding,
            colors: colors ?? WideNavigationRailItemDefaults.colors(), modifier: modifier, enabled: enabled, label: label,
            iconPosition: iconPosition ?? WideNavigationRailItemDefaults.iconPositionFor(railExpanded: railExpanded), interactionSource: interactionSource,
            file: file, line: line, column: column)
    }
}

public struct WideNavigationRailColors: Equatable {
    public var containerColor, contentColor, modalContainerColor, modalScrimColor, modalContentColor: Color
    public init(containerColor: Color, contentColor: Color, modalContainerColor: Color, modalScrimColor: Color, modalContentColor: Color) {
        self.containerColor = containerColor; self.contentColor = contentColor; self.modalContainerColor = modalContainerColor
        self.modalScrimColor = modalScrimColor; self.modalContentColor = modalContentColor
    }
    public func copy(containerColor: Color? = nil, contentColor: Color? = nil, modalContainerColor: Color? = nil, modalScrimColor: Color? = nil, modalContentColor: Color? = nil) -> WideNavigationRailColors {
        WideNavigationRailColors(containerColor: containerColor.specified ?? self.containerColor, contentColor: contentColor.specified ?? self.contentColor, modalContainerColor: modalContainerColor.specified ?? self.modalContainerColor, modalScrimColor: modalScrimColor.specified ?? self.modalScrimColor, modalContentColor: modalContentColor.specified ?? self.modalContentColor)
    }
}

public enum WideNavigationRailDefaults {
    public static var shape: Shape { NavigationRailCollapsedTokens.containerShape(LocalMaterialShapes.current) }
    public static var arrangement: Arrangement { .top }
    public static var windowInsets: WindowInsets { NavigationRailDefaults.windowInsets }
    public static var modalCollapsedShape: Shape { shape }
    public static var modalExpandedShape: Shape { NavigationRailExpandedTokens.modalContainerShape(LocalMaterialShapes.current) }
    public static let ModalExpandedProperties = ModalWideNavigationRailProperties()
    public static let ContentPadding = EdgeInsets(left: 0, top: NavigationRailCollapsedTokens.topSpace, right: 0, bottom: 0)

    public static func colors(containerColor: Color? = nil, contentColor: Color? = nil, modalContainerColor: Color? = nil, modalScrimColor: Color? = nil,
                              modalContentColor: Color? = nil) -> WideNavigationRailColors {
        let c = LocalMaterialColorScheme.current
        let container = containerColor ?? NavigationRailCollapsedTokens.containerColor(c), modal = modalContainerColor ?? NavigationRailExpandedTokens.modalContainerColor(c)
        return WideNavigationRailColors(containerColor: container, contentColor: contentColor ?? contentColorFor(container), modalContainerColor: modal,
            modalScrimColor: modalScrimColor ?? ScrimDefaults.color, modalContentColor: modalContentColor ?? contentColorFor(modal))
    }
}

public enum WideNavigationRailItemDefaults {
    public static func indicatorPadding(railExpanded: Bool, collapsedPadding: EdgeInsets = WideNavigationRailItemDefaults.IndicatorCollapsedPadding,
                                        expandedPadding: EdgeInsets = WideNavigationRailItemDefaults.IndicatorExpandedPadding) -> DynamicPaddingValues {
        DynamicPaddingValues(collapsedPadding, expandedPadding, isExpanded: railExpanded)
    }
    public static func iconPositionFor(railExpanded: Bool) -> NavigationItemIconPosition { railExpanded ? .start : .top }

    public static func colors(selectedIconColor: Color? = nil, selectedTextColorTopIconPosition: Color? = nil, selectedTextColorStartIconPosition: Color? = nil,
                              selectedIndicatorColor: Color? = nil, unselectedIconColor: Color? = nil, unselectedTextColor: Color? = nil,
                              disabledIconColor: Color? = nil, disabledTextColor: Color? = nil) -> NavigationItemColors {
        let c = LocalMaterialColorScheme.current
        typealias T = NavigationRailColorTokens
        let icon = unselectedIconColor ?? T.itemInactiveIcon(c), text = unselectedTextColor ?? T.itemInactiveLabelText(c)
        return NavigationItemColors(selectedIconColor: selectedIconColor ?? T.itemActiveIcon(c),
            selectedTextColorTopIconPosition: selectedTextColorTopIconPosition ?? T.itemActiveLabelText(c),
            selectedTextColorStartIconPosition: selectedTextColorStartIconPosition ?? T.itemActiveIcon(c),
            selectedIndicatorColor: selectedIndicatorColor ?? T.itemActiveIndicator(c), unselectedIconColor: icon, unselectedTextColor: text,
            disabledIconColor: disabledIconColor ?? icon.copy(alpha: 0.38), disabledTextColor: disabledTextColor ?? text.copy(alpha: 0.38))
    }

    public static let IndicatorCollapsedPadding = EdgeInsets(
        horizontal: (NavigationRailVerticalItemTokens.activeIndicatorWidth - NavigationRailBaselineItemTokens.iconSize) / 2,
        vertical: (NavigationRailVerticalItemTokens.activeIndicatorHeight - NavigationRailBaselineItemTokens.iconSize) / 2)
    public static let IndicatorExpandedPadding = EdgeInsets(
        horizontal: NavigationRailHorizontalItemTokens.fullWidthLeadingSpace,
        vertical: (NavigationRailHorizontalItemTokens.activeIndicatorHeight - NavigationRailBaselineItemTokens.iconSize) / 2)
}

private let WNRItemHorizontalPadding: CGFloat = 20
private var WNRHeaderPadding: CGFloat { NavigationRailBaselineItemTokens.headerSpaceMinimum }
private var CollapsedRailWidth: CGFloat { NavigationRailCollapsedTokens.containerWidth }
private var ExpandedRailMinWidth: CGFloat { NavigationRailExpandedTokens.containerWidthMinimum }
private var ExpandedRailMaxWidth: CGFloat { NavigationRailExpandedTokens.containerWidthMaximum }
#endif
