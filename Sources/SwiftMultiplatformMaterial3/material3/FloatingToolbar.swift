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
// Modified for SwiftMultiplatform: translated to Swift. One function lays out both directions. Not here yet: the English labels of the accessibility actions are not translated.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A row of actions floating over the content. The leading and trailing content only show while `expanded`.
public func HorizontalFloatingToolbar(expanded: Bool, modifier: Modifier = .empty, colors: FloatingToolbarColors? = nil, contentPadding: EdgeInsets = FloatingToolbarDefaults.ContentPadding,
                                      scrollBehavior: FloatingToolbarScrollBehavior? = nil, shape: Shape? = nil, leadingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil,
                                      expandedShadowElevation: CGFloat = 0, collapsedShadowElevation: CGFloat = 0, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [expanded, modifier, colors as Any, contentPadding, scrollBehavior as Any, shape as Any, SameClosure(f: leadingContent), SameClosure(f: trailingContent), expandedShadowElevation, collapsedShadowElevation, SameClosure(f: content)]) {
        toolbar(false, expanded, modifier, colors, contentPadding, scrollBehavior, shape, leadingContent, trailingContent, expandedShadowElevation, collapsedShadowElevation, file, line, column, content)
    }
}

/// With a floating action button next to it. Collapsed, only that button is left, and larger.
public func HorizontalFloatingToolbar(expanded: Bool, floatingActionButton: @escaping () -> Void, modifier: Modifier = .empty, colors: FloatingToolbarColors? = nil,
                                      contentPadding: EdgeInsets = FloatingToolbarDefaults.ContentPadding, scrollBehavior: FloatingToolbarScrollBehavior? = nil, shape: Shape? = nil,
                                      floatingActionButtonPosition: FloatingToolbarHorizontalFabPosition = .end, animationSpec: AnimationSpec? = nil,
                                      expandedShadowElevation: CGFloat = 1, collapsedShadowElevation: CGFloat = 0, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [expanded, SameClosure(f: floatingActionButton), modifier, colors as Any, contentPadding, scrollBehavior as Any, shape as Any, floatingActionButtonPosition, animationSpec as Any, expandedShadowElevation, collapsedShadowElevation, SameClosure(f: content)]) {
        toolbarWithFab(false, expanded, floatingActionButton, floatingActionButtonPosition == .end, modifier, colors, contentPadding, scrollBehavior, shape, animationSpec, expandedShadowElevation, collapsedShadowElevation, file, line, column, content)
    }
}

/// A column of actions floating over the content. The leading and trailing content only show while `expanded`.
public func VerticalFloatingToolbar(expanded: Bool, modifier: Modifier = .empty, colors: FloatingToolbarColors? = nil, contentPadding: EdgeInsets = FloatingToolbarDefaults.ContentPadding,
                                      scrollBehavior: FloatingToolbarScrollBehavior? = nil, shape: Shape? = nil, leadingContent: (() -> Void)? = nil, trailingContent: (() -> Void)? = nil,
                                      expandedShadowElevation: CGFloat = 0, collapsedShadowElevation: CGFloat = 0, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [expanded, modifier, colors as Any, contentPadding, scrollBehavior as Any, shape as Any, SameClosure(f: leadingContent), SameClosure(f: trailingContent), expandedShadowElevation, collapsedShadowElevation, SameClosure(f: content)]) {
        toolbar(true, expanded, modifier, colors, contentPadding, scrollBehavior, shape, leadingContent, trailingContent, expandedShadowElevation, collapsedShadowElevation, file, line, column, content)
    }
}

/// With a floating action button next to it. Collapsed, only that button is left, and larger.
public func VerticalFloatingToolbar(expanded: Bool, floatingActionButton: @escaping () -> Void, modifier: Modifier = .empty, colors: FloatingToolbarColors? = nil,
                                      contentPadding: EdgeInsets = FloatingToolbarDefaults.ContentPadding, scrollBehavior: FloatingToolbarScrollBehavior? = nil, shape: Shape? = nil,
                                      floatingActionButtonPosition: FloatingToolbarVerticalFabPosition = .bottom, animationSpec: AnimationSpec? = nil,
                                      expandedShadowElevation: CGFloat = 1, collapsedShadowElevation: CGFloat = 0, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [expanded, SameClosure(f: floatingActionButton), modifier, colors as Any, contentPadding, scrollBehavior as Any, shape as Any, floatingActionButtonPosition, animationSpec as Any, expandedShadowElevation, collapsedShadowElevation, SameClosure(f: content)]) {
        toolbarWithFab(true, expanded, floatingActionButton, floatingActionButtonPosition == .bottom, modifier, colors, contentPadding, scrollBehavior, shape, animationSpec, expandedShadowElevation, collapsedShadowElevation, file, line, column, content)
    }
}

public enum FloatingToolbarHorizontalFabPosition { case start, end }
public enum FloatingToolbarVerticalFabPosition { case top, bottom }
/// Where a toolbar goes when scrolling hides it.
public enum FloatingToolbarExitDirection { case bottom, top, start, end }

public struct FloatingToolbarColors: Equatable {
    public var toolbarContainerColor: Color, toolbarContentColor: Color, fabContainerColor: Color, fabContentColor: Color
    public init(toolbarContainerColor: Color, toolbarContentColor: Color, fabContainerColor: Color, fabContentColor: Color) {
        self.toolbarContainerColor = toolbarContainerColor; self.toolbarContentColor = toolbarContentColor; self.fabContainerColor = fabContainerColor; self.fabContentColor = fabContentColor
    }
}

public enum FloatingToolbarDefaults {
    public static let ContainerSize = FloatingToolbarTokens.containerHeight, ScreenOffset = FloatingToolbarTokens.containerExternalPadding, ScrollDistanceThreshold: CGFloat = 40
    public static let ContainerExpandedElevation: CGFloat = 0, ContainerCollapsedElevation: CGFloat = 0, ContainerExpandedElevationWithFab: CGFloat = 1, ContainerCollapsedElevationWithFab: CGFloat = 0
    public static let ContentPadding = EdgeInsets(left: 8, top: 8, right: 8, bottom: 8)
    public static var ContainerShape: Shape { FloatingToolbarTokens.containerShape(LocalMaterialShapes.current) }
    static let fabSmall = FabBaselineTokens.containerWidth, fabLarge = FabMediumTokens.containerWidth, toolbarToFabGap: CGFloat = 8
    public static func animationSpec() -> AnimationSpec { MotionSchemeKeyTokens.fastSpatial }

    /// Hides the toolbar as the content under it scrolls on, and shows it as soon as it scrolls back.
    public static func exitAlwaysScrollBehavior(exitDirection: FloatingToolbarExitDirection, state: FloatingToolbarState? = nil, snapAnimationSpec: AnimationSpec? = nil,
                                                flingAnimationSpec: DecayAnimationSpec? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> FloatingToolbarScrollBehavior {
        let own = rememberFloatingToolbarState(file: file, line: line, column: column), s = state ?? own
        let snap = snapAnimationSpec ?? MotionSchemeKeyTokens.defaultEffects, fling = flingAnimationSpec ?? splineBasedDecay()
        let behavior = remember(exitDirection, ObjectIdentifier(s), file: file, line: line, column: column) {
            FloatingToolbarScrollBehavior(exitDirection, s, snap, fling)
        }
        behavior.snapAnimationSpec = snap; behavior.flingAnimationSpec = fling
        return behavior
    }

    public static func horizontalEnterTransition(expandFrom: HAlign) -> EnterTransition { expandHorizontally(animationSpec: animationSpec(), expandFrom: expandFrom) }
    public static func verticalEnterTransition(expandFrom: VAlign) -> EnterTransition { expandVertically(animationSpec: animationSpec(), expandFrom: expandFrom) }
    public static func horizontalExitTransition(shrinkTowards: HAlign) -> ExitTransition { shrinkHorizontally(animationSpec: animationSpec(), shrinkTowards: shrinkTowards) }
    public static func verticalExitTransition(shrinkTowards: VAlign) -> ExitTransition { shrinkVertically(animationSpec: animationSpec(), shrinkTowards: shrinkTowards) }

    public static func standardFloatingToolbarColors(toolbarContainerColor: Color? = nil, toolbarContentColor: Color? = nil, fabContainerColor: Color? = nil, fabContentColor: Color? = nil) -> FloatingToolbarColors {
        let c = LocalMaterialColorScheme.current, box = FloatingToolbarTokens.standardContainerColor(c)
        return FloatingToolbarColors(toolbarContainerColor: toolbarContainerColor ?? box, toolbarContentColor: toolbarContentColor ?? contentColorFor(box),
                                     fabContainerColor: fabContainerColor ?? c.primaryContainer, fabContentColor: fabContentColor ?? contentColorFor(c.primaryContainer))
    }
    public static func vibrantFloatingToolbarColors(toolbarContainerColor: Color? = nil, toolbarContentColor: Color? = nil, fabContainerColor: Color? = nil, fabContentColor: Color? = nil) -> FloatingToolbarColors {
        let c = LocalMaterialColorScheme.current, box = FloatingToolbarTokens.vibrantContainerColor(c)
        return FloatingToolbarColors(toolbarContainerColor: toolbarContainerColor ?? box, toolbarContentColor: toolbarContentColor ?? contentColorFor(box),
                                     fabContainerColor: fabContainerColor ?? c.tertiaryContainer, fabContentColor: fabContentColor ?? contentColorFor(c.tertiaryContainer))
    }

    /// For the toolbar's `floatingActionButton`: they fill the size the toolbar gives them.
    public static func VibrantFloatingActionButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
                                                   interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, shape as Any, containerColor as Any, contentColor as Any, interactionSource as Any, SameClosure(f: content)]) {
            let c = vibrantFloatingToolbarColors()
            FloatingActionButton(onClick: onClick, modifier: modifier.fillMaxSize(), shape: shape, containerColor: containerColor ?? c.fabContainerColor, contentColor: contentColor ?? c.fabContentColor,
                                 elevation: FloatingActionButtonDefaults.elevation(defaultElevation: 3, pressedElevation: 3, focusedElevation: 3, hoveredElevation: 6),
                                 interactionSource: interactionSource, file: file, line: line, column: column, content: content)
        }
    }
    public static func StandardFloatingActionButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
                                                   interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, shape as Any, containerColor as Any, contentColor as Any, interactionSource as Any, SameClosure(f: content)]) {
            let c = standardFloatingToolbarColors()
            FloatingActionButton(onClick: onClick, modifier: modifier.fillMaxSize(), shape: shape, containerColor: containerColor ?? c.fabContainerColor, contentColor: contentColor ?? c.fabContentColor,
                                 elevation: FloatingActionButtonDefaults.elevation(defaultElevation: 3, pressedElevation: 3, focusedElevation: 3, hoveredElevation: 6),
                                 interactionSource: interactionSource, file: file, line: line, column: column, content: content)
        }
    }
}

public extension Modifier {
    /// Collapses and expands a toolbar as the content inside this scrolls. `reverseLayout` for lists that start at the bottom.
    __consuming func floatingToolbarVerticalNestedScroll(expanded: Bool, onExpand: @escaping () -> Void, onCollapse: @escaping () -> Void,
                                             expandScrollDistanceThreshold: CGFloat = 40, collapseScrollDistanceThreshold: CGFloat = 40, reverseLayout: Bool = false,
                                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let c = remember(file: file, line: line, column: column) { ScrollExpansion() }
        c.update(expanded, onExpand, onCollapse, reverseLayout, expandScrollDistanceThreshold, collapseScrollDistanceThreshold)
        return nestedScroll(c)
    }
}
private final class ScrollExpansion: NestedScrollConnection {
    private var offset: CGFloat = 0, threshold: CGFloat = 0, expanded: Bool?, expandAfter: CGFloat = 0, collapseAfter: CGFloat = 0, factor: CGFloat = 1
    private var onExpand: () -> Void = {}, onCollapse: () -> Void = {}
    func update(_ e: Bool, _ expand: @escaping () -> Void, _ collapse: @escaping () -> Void, _ reverse: Bool, _ expandAt: CGFloat, _ collapseAt: CGFloat) {
        onExpand = expand; onCollapse = collapse; factor = reverse ? -1 : 1
        guard e != expanded || expandAt != expandAfter || collapseAt != collapseAfter else { return }
        expanded = e; expandAfter = expandAt; collapseAfter = collapseAt
        threshold = e ? offset - collapseAt : offset + expandAt
    }
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        let d = consumed.y * factor
        offset += d
        if d < 0, offset <= threshold { threshold = offset + expandAfter; onCollapse() }
        else if d > 0, offset >= threshold { threshold = offset - collapseAfter; onExpand() }
        return .zero
    }
}

public func rememberFloatingToolbarState(initialOffsetLimit: CGFloat = -.greatestFiniteMagnitude, initialOffset: CGFloat = 0, initialContentOffset: CGFloat = 0,
                                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> FloatingToolbarState {
    rememberSaveable(saver: Saver<FloatingToolbarState, [Double]>(
        save: { [Double($0.offsetLimit), Double($0.offset), Double($0.contentOffset)] },
        restore: { FloatingToolbarState(initialOffsetLimit: CGFloat($0[0]), initialOffset: CGFloat($0[1]), initialContentOffset: CGFloat($0[2])) }),
        file: file, line: line, column: column) {
            FloatingToolbarState(initialOffsetLimit: initialOffsetLimit, initialOffset: initialOffset, initialContentOffset: initialContentOffset)
        }
}
/// Kotlin's interface and factory in one: an app's own state subclasses it and overrides the properties.
open class FloatingToolbarState {
    private let limit: MutableState<CGFloat>, shift: MutableState<CGFloat>, content: MutableState<CGFloat>
    /// How far the toolbar can leave, as a negative number.
    open var offsetLimit: CGFloat { get { limit.value } set { limit.value = newValue } }
    public init(initialOffsetLimit: CGFloat = -.greatestFiniteMagnitude, initialOffset: CGFloat = 0, initialContentOffset: CGFloat = 0) {
        limit = mutableStateOf(initialOffsetLimit); shift = mutableStateOf(initialOffset); content = mutableStateOf(initialContentOffset)
    }
    /// How far the toolbar has left: 0 in place, `offsetLimit` gone.
    open var offset: CGFloat { get { shift.value } set { shift.value = min(max(newValue, offsetLimit), 0) } }
    open var contentOffset: CGFloat { get { content.value } set { content.value = newValue } }
    var collapsedFraction: CGFloat { offsetLimit != 0 ? offset / offsetLimit : 0 }
}

/// Give it to the toolbar, and to `nestedScroll` around the scrolling content.
/// An app's own behaviour subclasses it and overrides the connection's methods or the modifier.
open class FloatingToolbarScrollBehavior: NestedScrollConnection {
    public let exitDirection: FloatingToolbarExitDirection, state: FloatingToolbarState
    public internal(set) var snapAnimationSpec: AnimationSpec, flingAnimationSpec: DecayAnimationSpec
    private lazy var drag = DefaultDraggableState { [unowned self] d in
        switch exitDirection {
        case .start: state.offset += rtl ? -d : d
        case .end: state.offset -= rtl ? -d : d
        case .top: state.offset += d
        case .bottom: state.offset -= d
        }
    }
    private var rtl = false
    public init(_ exitDirection: FloatingToolbarExitDirection, _ state: FloatingToolbarState, _ snapAnimationSpec: AnimationSpec, _ flingAnimationSpec: DecayAnimationSpec) {
        self.exitDirection = exitDirection; self.state = state; self.snapAnimationSpec = snapAnimationSpec; self.flingAnimationSpec = flingAnimationSpec
    }

    open func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint { .zero }
    @MainActor open func onPreFling(_ available: Velocity) async -> Velocity { .Zero }

    open func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        state.contentOffset += consumed.y; state.offset += consumed.y
        return .zero
    }
    @MainActor open func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity {
        if available.y > 0, state.offset == 0 || state.offset == state.offsetLimit { state.contentOffset = 0 }
        return await settle(available.y)
    }
    @MainActor private func settle(_ velocity: CGFloat) async -> Velocity {
        let state = state
        if state.collapsedFraction < 0.01 || state.collapsedFraction == 1 { return .Zero }
        var remaining = velocity
        if abs(velocity) > 1 {
            var last: CGFloat = 0
            await AnimationState(0, initialVelocity: Float(velocity)).animateDecay(flingAnimationSpec) { s in
                let v = CGFloat(s.value), delta = v - last, before = state.offset
                state.offset = before + delta
                last = v; remaining = CGFloat(s.velocity)
                if abs(delta - abs(before - state.offset)) > 0.5 { s.cancelAnimation() }
            }
        }
        if state.offset < 0, state.offset > state.offsetLimit {
            await AnimationState(Float(state.offset)).animateTo(state.collapsedFraction < 0.5 ? 0 : Float(state.offsetLimit), animationSpec: snapAnimationSpec) { state.offset = CGFloat($0.value) }
        }
        return Velocity(0, remaining)
    }
    /// Puts the behaviour on a component of your own. Call it while composing.
    open func floatingScrollBehaviorModifier(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        modifier(rememberCoroutineScope(file: file, line: line, column: column), LocalLayoutDirection.current == .rtl, file: file, line: line, column: column)
    }
    /// Moves the toolbar, lets it be dragged and finds out how far it can go.
    func modifier(_ scope: TaskScope, _ rtl: Bool, file: StaticString, line: UInt, column: UInt) -> Modifier {
        self.rtl = rtl
        let d = exitDirection, state = state, sideways = d == .start || d == .end
        return Modifier.empty.layout(file: file, line: line, column: column) { m, c in
            let p = m.measure(c)
            return SwiftMultiplatform.layout(p.width, p.height) { _ in
                let o = PixelGrid.round(sideways && rtl ? -state.offset : state.offset)
                switch d {
                case .start: p.placeWithLayer(x: o, y: 0) { _ in }
                case .end: p.placeWithLayer(x: -o, y: 0) { _ in }
                case .top: p.placeWithLayer(x: 0, y: o) { _ in }
                case .bottom: p.placeWithLayer(x: 0, y: -o) { _ in }
                }
            }
        }
        .draggable(drag, orientation: sideways ? .horizontal : .vertical, onDragStopped: { [unowned self] v in scope.launch { _ = await self.settle(v) } }, file: file, line: line, column: column)
        .onGloballyPositioned(file: file, line: line, column: column) { c in
            let at = c.positionInParent, around = c.parentSize, limit: CGFloat
            switch d {
            case .start: limit = rtl ? around.width - at.x : c.size.width + at.x
            case .end: limit = rtl ? c.size.width + at.x : around.width - at.x
            case .top: limit = c.size.height + at.y
            case .bottom: limit = around.height - at.y
            }
            state.offsetLimit = -(limit - state.offset)
        }
    }
}

/// TalkBack users get every action: the toolbar stays open for them, unless they collapse it with this.
private func toolbarActions(_ expanded: Bool, _ forced: MutableState<Bool>) -> ParentSemantics {
    ParentSemantics { $0.customActions = [CustomAccessibilityAction(label: expanded ? composeString("m3c_floating_toolbar_collapse", "Collapse toolbar") : composeString("m3c_floating_toolbar_expand", "Expand toolbar")) { forced.value = expanded; return true }] }
}

private func toolbar(_ vertical: Bool, _ wanted: Bool, _ modifier: Modifier, _ colors: FloatingToolbarColors?, _ padding: EdgeInsets, _ behavior: FloatingToolbarScrollBehavior?, _ shape: Shape?,
                     _ leading: (() -> Void)?, _ trailing: (() -> Void)?, _ high: CGFloat, _ low: CGFloat, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let reader = LocalAccessibilityManager.current.isVoiceOverRunning, forced = rememberSaveable(file: file, line: line, column: column) { mutableStateOf(false) }
    let expanded = !forced.value && (reader || wanted), colors = colors ?? FloatingToolbarDefaults.standardFloatingToolbarColors(), shape = shape ?? FloatingToolbarDefaults.ContainerShape
    let shadow = animateFloatState(Float(expanded ? high : low), animationSpec: MotionSchemeKeyTokens.fastSpatial, file: file, line: line, column: column)
    // Derived: the toolbar recomposes when it leaves or returns, not for every step of the slide.
    let away = remember(behavior.map { ObjectIdentifier($0) }, file: file, line: line, column: column &+ 1) { derivedStateOf { behavior.map { $0.state.offset != 0 } ?? false } }
    let scope = rememberCoroutineScope(file: file, line: line, column: column), rtl = LocalLayoutDirection.current == .rtl, hidden = away.value
    var m = modifier
    if hidden { m = m.focusProperties { $0.canFocus = false } }
    if !reader, let behavior { m = m.then(behavior.modifier(scope, rtl, file: file, line: line, column: column)) }
    m = m.graphicsLayer { $0.shadowElevation = CGFloat(shadow.value); $0.shape = shape; $0.clip = true }
    m = (vertical ? m.widthIn(min: FloatingToolbarDefaults.ContainerSize) : m.heightIn(min: FloatingToolbarDefaults.ContainerSize)).background(colors.toolbarContainerColor, shape: shape).paddingRelative(padding)
    let middle = Modifier.empty.then(BalancedPaddingElement(leading: expanded && leading != nil, trailing: expanded && trailing != nil, animationSpec: MotionSchemeKeyTokens.defaultEffects))
    let spec = MotionSchemeKeyTokens.fastSpatial
    let inner = {
        CompositionLocalProvider(LocalContentColor.provides(colors.toolbarContentColor)) {
            if let leading {
                AnimatedVisibility(expanded, enter: vertical ? expandVertically(animationSpec: spec, expandFrom: .bottom) : expandHorizontally(animationSpec: spec, expandFrom: .start),
                                   exit: vertical ? shrinkVertically(animationSpec: spec, shrinkTowards: .bottom) : shrinkHorizontally(animationSpec: spec, shrinkTowards: .end)) { _ in
                    if vertical { Column(content: leading) } else { Row(content: leading) }
                }
            }
            CompositionLocalProvider(LocalParentSemantics.provides(toolbarActions(expanded, forced))) {
                if vertical { Column(middle, content: content) } else { Row(middle, content: content) }
            }
            if let trailing {
                AnimatedVisibility(expanded, enter: vertical ? expandVertically(animationSpec: spec, expandFrom: .top) : expandHorizontally(animationSpec: spec, expandFrom: .end),
                                   exit: vertical ? shrinkVertically(animationSpec: spec, shrinkTowards: .top) : shrinkHorizontally(animationSpec: spec, shrinkTowards: .start)) { _ in
                    if vertical { Column(content: trailing) } else { Row(content: trailing) }
                }
            }
        }
    }
    if vertical { Column(m, verticalArrangement: .center, horizontalAlignment: .center, file: file, line: line, column: column, content: inner) }
    else { Row(m, horizontalArrangement: .center, verticalAlignment: .center, file: file, line: line, column: column, content: inner) }
}

private func toolbarWithFab(_ vertical: Bool, _ wanted: Bool, _ fab: @escaping () -> Void, _ fabLast: Bool, _ modifier: Modifier, _ colors: FloatingToolbarColors?, _ padding: EdgeInsets,
                            _ behavior: FloatingToolbarScrollBehavior?, _ shape: Shape?, _ spec: AnimationSpec?, _ high: CGFloat, _ low: CGFloat,
                            _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    typealias D = FloatingToolbarDefaults
    let reader = LocalAccessibilityManager.current.isVoiceOverRunning, forced = rememberSaveable(file: file, line: line, column: column) { mutableStateOf(false) }
    let expanded = !forced.value && (reader || wanted), colors = colors ?? D.standardFloatingToolbarColors(), shape = shape ?? D.ContainerShape
    let progress = animateFloatState(expanded ? 1 : 0, animationSpec: spec ?? MotionSchemeKeyTokens.fastSpatial, file: file, line: line, column: column)
    let scope = rememberCoroutineScope(file: file, line: line, column: column), rtl = LocalLayoutDirection.current == .rtl
    var m = vertical ? modifier.defaultMinSize(minWidth: D.fabLarge) : modifier.defaultMinSize(minHeight: D.fabLarge)
    if !reader, let behavior { m = m.then(behavior.modifier(scope, rtl, file: file, line: line, column: column)) }
    Layout(m, file: file, line: line, column: column, content: {
        let box = Modifier.empty.background(colors.toolbarContainerColor).paddingRelative(padding), scroll = rememberScrollState()
        CompositionLocalProvider(LocalContentColor.provides(colors.toolbarContentColor)) {
            if vertical { Column(box.verticalScroll(scroll), horizontalAlignment: .center, content: content) }
            else { Row(box.horizontalScroll(scroll), verticalAlignment: .center, content: content) }
        }
        CompositionLocalProvider(LocalParentSemantics.provides(toolbarActions(expanded, forced))) { Box(content: fab) }
    }) { (s: MeasureScope, ms: [Measurable], c: Constraints) in
        let t = CGFloat(progress.value), side = PixelGrid.round(D.fabLarge + (D.fabSmall - D.fabLarge) * t), bar = PixelGrid.round(D.ContainerSize)
        let f = ms[1].measure(Constraints(minW: side, maxW: side, minH: side, maxH: side))
        // Along the toolbar, and across it.
        let full = vertical ? ms[0].maxIntrinsicHeight(bar) : ms[0].maxIntrinsicWidth(bar)
        let long = max(0, (full * t * PixelGrid.scale + 1e-4).rounded(.down) / PixelGrid.scale)
        var tc = c
        if vertical { tc.maxH = min(long, c.maxH); tc.minH = min(c.minH, tc.maxH); tc.minW = min(bar, c.minW) }
        else { tc.maxW = min(long, c.maxW); tc.minW = min(c.minW, tc.maxW); tc.minH = min(bar, c.minH) }
        let p = ms[0].measure(tc), length = full + PixelGrid.round(D.toolbarToFabGap) + PixelGrid.round(D.fabSmall), across = vertical ? c.minW : c.minH
        let pAlong = vertical ? p.height : p.width, fAlong = vertical ? f.height : f.width
        let pAt = fabLast ? full - pAlong : length - full, fAt = fabLast ? length - fAlong : 0
        let pSide = PixelGrid.halved(across - (vertical ? p.width : p.height)), fSide = PixelGrid.halved(across - (vertical ? f.width : f.height))
        return s.layout(vertical ? across : length, vertical ? length : across) { _ in
            p.placeRelativeWithLayer(x: vertical ? pSide : pAt, y: vertical ? pAt : pSide) {
                $0.shadowElevation = low + (high - low) * min(CGFloat(progress.value), 1); $0.shape = shape; $0.clip = true
            }
            f.placeRelative(x: vertical ? fSide : fAt, y: vertical ? fAt : fSide)
        }
    }
}

/// Buttons are often higher than wide to the eye, because of the space added for the finger. With nothing beside them, the same
/// space goes to the other two sides.
private struct BalancedPaddingElement: ModifierNodeElement {
    let leading: Bool, trailing: Bool
    /// From the theme, read while composing: the node animates from a coroutine, where there is no theme to read.
    let animationSpec: AnimationSpec
    func create() -> BalancedPaddingNode { BalancedPaddingNode(leading, trailing, animationSpec) }
    func update(_ n: BalancedPaddingNode) { n.leading = leading; n.trailing = trailing; n.animationSpec = animationSpec; n.animate() }
}
private final class BalancedPaddingNode: ModifierNode, LayoutModifierNode {
    var leading: Bool, trailing: Bool
    var animationSpec: AnimationSpec
    private let amount: Animatable<Float>
    init(_ l: Bool, _ t: Bool, _ spec: AnimationSpec) { leading = l; trailing = t; animationSpec = spec; amount = Animatable(l || t ? 0 : 1) }
    func animate() {
        let amount = amount, to: Float = leading || trailing ? 0 : 1, spec = animationSpec
        coroutineScope.launch { _ = await amount.animateTo(to, animationSpec: spec) }
    }
    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        let p = measurable.measure(constraints)
        var top: CGFloat = 0, left: CGFloat = 0
        if !leading || !trailing {
            let a = CGFloat(amount.value)
            top = (p[MinimumInteractiveTopAlignmentLine] ?? 0) * a; left = (p[MinimumInteractiveLeftAlignmentLine] ?? 0) * a
        }
        let w = p.width + PixelGrid.round(max(0, (top - left) * 2)), h = p.height + PixelGrid.round(max(0, (left - top) * 2))
        return layout(w, h) { _ in p.place(x: PixelGrid.halved(w - p.width), y: PixelGrid.halved(h - p.height)) }
    }
}
#endif
