/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for MetalCompose: translated to Swift. Here so far: ModalNavigationDrawer, ModalDrawerSheet and
// NavigationDrawerItem. Not here yet: the dismissible and permanent drawers, the sheet shrinking during a
// predictive back swipe (Back closes the drawer), and the ripple (rows use the highlight).
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

public enum DrawerValue: String, Hashable { case closed, open }

private let DrawerPositionalThreshold: CGFloat = 0.5
private let DrawerVelocityThreshold: CGFloat = 400
private let MinimumDrawerWidth: CGFloat = 240

/// State of a navigation drawer: open or closed, and where it is in between.
public final class DrawerState {
    let anchoredDraggableState: AnchoredDraggableState<DrawerValue>
    let confirmStateChange: (DrawerValue) -> Bool
    var openDrawerMotionSpec: AnimationSpec = .snap()
    var closeDrawerMotionSpec: AnimationSpec = .snap()

    public init(initialValue: DrawerValue, confirmStateChange: @escaping (DrawerValue) -> Bool = { _ in true }) {
        self.confirmStateChange = confirmStateChange
        anchoredDraggableState = AnchoredDraggableState(
            initialValue: initialValue, positionalThreshold: { $0 * DrawerPositionalThreshold },
            velocityThreshold: { DrawerVelocityThreshold }, confirmValueChange: confirmStateChange)
    }

    public var currentValue: DrawerValue { anchoredDraggableState.settledValue }
    public var isOpen: Bool { currentValue == .open }
    public var isClosed: Bool { currentValue == .closed }
    public var isAnimationRunning: Bool { anchoredDraggableState.isAnimationRunning }
    public var targetValue: DrawerValue { anchoredDraggableState.targetValue }
    /// NaN before the first layout.
    public var currentOffset: CGFloat { anchoredDraggableState.offset }

    @MainActor public func open() async { await anchoredDraggableState.animateTo(.open, animationSpec: openDrawerMotionSpec) }
    @MainActor public func close() async { await anchoredDraggableState.animateTo(.closed, animationSpec: closeDrawerMotionSpec) }
    @MainActor public func snapTo(_ target: DrawerValue) { anchoredDraggableState.snapTo(target) }
}

/// Kept over rotation, as in Compose.
public func rememberDrawerState(_ initialValue: DrawerValue, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                confirmStateChange: @escaping (DrawerValue) -> Bool = { _ in true }) -> DrawerState {
    rememberSaveable(saver: Saver<DrawerState, String>(
        save: { $0.currentValue.rawValue },
        restore: { DrawerValue(rawValue: $0).map { DrawerState(initialValue: $0, confirmStateChange: confirmStateChange) } }),
        file: file, line: line, column: column) { DrawerState(initialValue: initialValue, confirmStateChange: confirmStateChange) }.value
}

private func calculateFraction(_ a: CGFloat, _ b: CGFloat, _ pos: CGFloat) -> CGFloat {
    a == b || pos.isNaN ? 0 : min(max((pos - a) / (b - a), 0), 1)
}

/// A drawer that slides over `content` with a scrim behind it; opens with a swipe or `drawerState.open()`.
public func ModalNavigationDrawer(drawerContent: @escaping () -> Void, modifier: Modifier = .empty, drawerState: DrawerState,
                                  gesturesEnabled: Bool = true, scrimColor: Color? = nil,
                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                  content: @escaping () -> Void) {
    // MotionScheme.standard(): DefaultSpatial and FastEffects.
    let spatial = AnimationSpec.spring(dampingRatio: StandardMotionTokens.springDefaultSpatialDamping, stiffness: StandardMotionTokens.springDefaultSpatialStiffness)
    let effects = AnimationSpec.spring(dampingRatio: StandardMotionTokens.springFastEffectsDamping, stiffness: StandardMotionTokens.springFastEffectsStiffness)
    drawerState.openDrawerMotionSpec = spatial
    drawerState.closeDrawerMotionSpec = effects
    let state = drawerState.anchoredDraggableState
    state.snapAnimationSpec = spatial
    let isRtl = LocalLayoutDirection.current == .rtl
    let scrim = scrimColor ?? DrawerDefaults.scrimColor
    let close = { if drawerState.confirmStateChange(.closed) { Task { @MainActor in await drawerState.close() } } }

    Box(modifier.fillMaxSize().anchoredDraggable(state, orientation: .horizontal, enabled: gesturesEnabled, reverseDirection: isRtl),
        file: file, line: line, column: column) {
        Box { content() }
        Scrim(contentDescription: "Close navigation menu", onClick: drawerState.isOpen ? { if gesturesEnabled { close() } } : nil,
              alpha: { Float(calculateFraction(state.anchors.positionOf(.closed), 0, state.offset)) }, color: scrim)
        Layout(Modifier.empty.offset {
                let o = drawerState.currentOffset
                return CGPoint(x: !o.isNaN ? o : drawerState.isOpen ? 0 : -DrawerDefaults.MaximumDrawerWidth, y: 0)
            }.semantics { s in
                s.paneTitle = "Navigation menu"
                if drawerState.isOpen { s.dismiss { close(); return true } }
            }, content: drawerContent) { measurables, constraints in
            let loose = Constraints(minW: 0, maxW: constraints.maxW, minH: 0, maxH: constraints.maxH)
            let placeables = measurables.map { $0.measure(loose) }
            let width = placeables.map(\.width).max() ?? 0, height = placeables.map(\.height).max() ?? 0
            return layout(width, height) { _ in
                if state.anchors.positionOf(.closed) != -width {
                    state.updateAnchors(DraggableAnchors { $0.at(.closed, -width); $0.at(.open, 0) })
                }
                // Only a visible drawer is placed, so focus and TalkBack don't go to something off the screen.
                if calculateFraction(-width, 0, state.offset) != 0 { for p in placeables { p.placeRelative(x: 0, y: 0) } }
            }
        }
    }
    BackHandler(enabled: drawerState.targetValue == .open, onBack: close)
}

/// The sheet inside a modal drawer. Given the state it stretches when the opening spring overshoots, so no gap shows.
public func ModalDrawerSheet(_ drawerState: DrawerState? = nil, modifier: Modifier = .empty, drawerShape: Shape = DrawerDefaults.shape,
                             drawerContainerColor: Color? = nil, drawerContentColor: Color? = nil, windowInsets: WindowInsets? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let colors = LocalMaterialColorScheme.current
    let maxWidth = NavigationDrawerTokens.containerWidth, isRtl = LocalLayoutDirection.current == .rtl
    let offset: () -> CGFloat = { let o = drawerState?.currentOffset ?? 0; return o.isNaN ? 0 : o }
    let insets = windowInsets ?? DrawerDefaults.windowInsets
    Box(modifier.sizeIn(minWidth: MinimumDrawerWidth, maxWidth: maxWidth)
            .graphicsLayer { g in
                let o = offset()
                g.scaleX = o > 0 ? 1 + o / maxWidth : 1
                g.transformOrigin = TransformOrigin(isRtl ? 0 : 1, 0.5)
            }
            .fillMaxHeight().clip(drawerShape).background(drawerContainerColor ?? DrawerDefaults.modalContainerColor)
            .pointerInput("sheet") { scope in try await scope.detectTapGestures(onTap: { _ in }) },       // a Surface keeps taps
        file: file, line: line, column: column) {
        CompositionLocalProvider(LocalContentColor.provides(drawerContentColor ?? colors.onSurface)) {
            Column(Modifier.empty.sizeIn(minWidth: MinimumDrawerWidth, maxWidth: maxWidth)
                .graphicsLayer { g in
                    let o = offset()
                    g.scaleX = o > 0 ? 1 / (1 + o / maxWidth) : 1
                    g.transformOrigin = TransformOrigin(isRtl ? 0 : 1, 0)
                }
                .windowInsetsPadding(insets), content: content)
        }
    }
}

public enum DrawerDefaults {
    public static let ModalDrawerElevation: CGFloat = 0
    public static let MaximumDrawerWidth = NavigationDrawerTokens.containerWidth
    public static let shape = NavigationDrawerTokens.containerShape
    public static var scrimColor: Color { ScrimDefaults.color }
    public static var modalContainerColor: Color { NavigationDrawerTokens.modalContainerColor(LocalMaterialColorScheme.current) }
    public static var windowInsets: WindowInsets {
        WindowInsets.systemBars.only(LocalLayoutDirection.current == .rtl ? [.top, .bottom, .right] : [.top, .bottom, .left])
    }
}

/// One destination in a drawer.
public func NavigationDrawerItem(label: @escaping () -> Void, selected: Bool, onClick: @escaping () -> Void, modifier: Modifier = .empty,
                                 icon: (() -> Void)? = nil, badge: (() -> Void)? = nil,
                                 shape: Shape = NavigationDrawerItemDefaults.shape, colors: NavigationDrawerItemColors? = nil,
                                 interactionSource: MutableInteractionSource? = nil,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let colors = colors ?? NavigationDrawerItemDefaults.colors()
    Row(modifier.heightIn(min: NavigationDrawerTokens.activeIndicatorHeight).fillMaxWidth().clip(shape)
            .background(selected ? colors.selectedContainerColor : colors.unselectedContainerColor)
            .selectable(selected: selected, interactionSource: interactionSource, role: .tab, onClick: onClick)
            .padding(start: 16, end: 24),
        verticalAlignment: .center, file: file, line: line, column: column) {
        if let icon {
            CompositionLocalProvider(LocalContentColor.provides(selected ? colors.selectedIconColor : colors.unselectedIconColor), content: icon)
            Spacer(Modifier.empty.width(12))
        }
        Box(Modifier.empty.weight(1)) {
            CompositionLocalProvider(LocalContentColor.provides(selected ? colors.selectedTextColor : colors.unselectedTextColor), content: label)
        }
        if let badge {
            Spacer(Modifier.empty.width(12))
            CompositionLocalProvider(LocalContentColor.provides(selected ? colors.selectedBadgeColor : colors.unselectedBadgeColor), content: badge)
        }
    }
}

public struct NavigationDrawerItemColors: Equatable {
    public var selectedIconColor: Color, unselectedIconColor: Color, selectedTextColor: Color, unselectedTextColor: Color
    public var selectedContainerColor: Color, unselectedContainerColor: Color, selectedBadgeColor: Color, unselectedBadgeColor: Color
}

public enum NavigationDrawerItemDefaults {
    public static let shape = NavigationDrawerTokens.activeIndicatorShape
    /// Horizontal padding for a row in a drawer.
    public static let ItemPadding = EdgeInsets(horizontal: 12, vertical: 0)
    public static func colors() -> NavigationDrawerItemColors {
        let c = LocalMaterialColorScheme.current, t = NavigationDrawerTokens.self
        return NavigationDrawerItemColors(
            selectedIconColor: t.activeIconColor(c), unselectedIconColor: t.inactiveIconColor(c),
            selectedTextColor: t.activeLabelTextColor(c), unselectedTextColor: t.inactiveLabelTextColor(c),
            selectedContainerColor: t.activeIndicatorColor(c), unselectedContainerColor: Color(0, 0, 0, 0),
            selectedBadgeColor: t.activeLabelTextColor(c), unselectedBadgeColor: t.inactiveLabelTextColor(c))
    }
}
#endif
