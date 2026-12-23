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
// Modified for MetalCompose: translated to Swift. Here so far: the small TopAppBar, its state and scroll behaviours.
// Missing: subtitles, centred, medium and large bars, bottom bars.
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

/// A bar with a title, a navigation icon and actions. Give its `scrollBehavior`'s connection to the content around the
/// list (`Modifier.nestedScroll`) and the bar moves with it.
public func TopAppBar(title: @escaping () -> Void, modifier: Modifier = .empty, navigationIcon: @escaping () -> Void = {},
                      actions: @escaping () -> Void = {}, expandedHeight: CGFloat = TopAppBarDefaults.TopAppBarExpandedHeight,
                      windowInsets: WindowInsets? = nil, colors: TopAppBarColors? = nil, scrollBehavior: TopAppBarScrollBehavior? = nil,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let colors = colors ?? TopAppBarDefaults.topAppBarColors(), insets = windowInsets ?? TopAppBarDefaults.windowInsets
    // Material changes the colour at once when something is under the bar; the animation makes it a fade.
    let overlapping = remember(scrollBehavior.map { ObjectIdentifier($0) }, file: file, line: line, column: column) {
        derivedStateOf { (scrollBehavior?.state.overlappedFraction ?? 0) > 0.01 }
    }
    let container = animateColorAsState(colors.containerColor(overlapping.value ? 1 : 0), animationSpec:
        .spring(dampingRatio: StandardMotionTokens.springDefaultEffectsDamping, stiffness: StandardMotionTokens.springDefaultEffectsStiffness),
        file: file, line: line, column: column)
    var drag = Modifier.empty
    if let b = scrollBehavior, !b.isPinned {
        drag = drag.draggable(rememberDraggableState(file: file, line: line, column: column) { b.state.heightOffset += $0 }, orientation: .vertical,
            onDragStopped: { v in Task { @MainActor in _ = await settleAppBar(b.state, v, b.flingAnimationSpec, b.snapAnimationSpec) } },
            file: file, line: line, column: column)
    }
    Box(modifier.then(drag).background(container).semantics { $0.isTraversalGroup = true }.pointerInput(true) { _ in },
        file: file, line: line, column: column) {
        TopAppBarLayout(
            modifier: Modifier.empty.windowInsetsPadding(insets).clipToBounds().adjustHeightOffsetLimit(scrollBehavior),
            scrolledOffset: { scrollBehavior?.state.heightOffset ?? 0 }, colors: colors, title: title,
            navigationIcon: navigationIcon, actions: actions, height: expandedHeight)
    }
}

private extension Modifier {
    /// The offset limit hides the whole bar.
    func adjustHeightOffsetLimit(_ b: TopAppBarScrollBehavior?) -> Modifier {
        guard let state = b?.state else { return self }
        return onSizeChanged { state.heightOffsetLimit = -($0.height - state.heightOffset) }
    }
}

private func TopAppBarLayout(modifier: Modifier, scrolledOffset: @escaping () -> CGFloat, colors: TopAppBarColors, title: @escaping () -> Void,
                             navigationIcon: @escaping () -> Void, actions: @escaping () -> Void, height: CGFloat) {
    Layout(modifier, measurePolicy: TopAppBarMeasurePolicy(scrolledOffset: scrolledOffset, height: height)) {
        Box(Modifier.empty.layoutId("navigationIcon").padding(start: TopAppBarHorizontalPadding)) {
            CompositionLocalProvider(LocalContentColor.provides(colors.navigationIconContentColor), content: navigationIcon)
        }
        Box(Modifier.empty.layoutId("title").padding(horizontal: TopAppBarHorizontalPadding)) {
            CompositionLocalProvider(LocalContentColor.provides(colors.titleContentColor), LocalTextStyle.provides(LocalTextStyle.current.merge(LocalMaterialTypography.current.titleLarge)), content: title)
        }
        Box(Modifier.empty.layoutId("actionIcons").padding(end: TopAppBarHorizontalPadding)) {
            CompositionLocalProvider(LocalContentColor.provides(colors.actionIconContentColor)) {
                Row(horizontalArrangement: .end, verticalAlignment: .center) { actions() }
            }
        }
    }
}

private struct TopAppBarMeasurePolicy: MeasurePolicy {
    let scrolledOffset: () -> CGFloat, height: CGFloat

    func measure(_ scope: MeasureScope, _ measurables: [Measurable], _ constraints: Constraints) -> MeasureResult {
        func measured(_ id: String, _ maxW: CGFloat? = nil) -> Placeable {
            var c = constraints; c.minW = 0; if let maxW { c.maxW = maxW }
            return measurables.first { $0.layoutId == AnyHashable(id) }!.measure(c)
        }
        let icon = measured("navigationIcon"), actions = measured("actionIcons")
        let start = max(TopAppBarTitleInset, icon.width)
        let title = measured("title", constraints.maxW.isFinite ? max(0, constraints.maxW - start - actions.width) : .infinity)
        let offset = scrolledOffset(), full = max(height, title.height)
        let h = constraints.maxH.isFinite ? max(0, full + PixelGrid.round(offset.isNaN ? 0 : offset)) : full
        return scope.layout(constraints.maxW, h) { _ in
            func centred(_ p: Placeable) -> CGFloat { PixelGrid.round((h - p.height) / 2) }
            icon.placeRelative(x: 0, y: centred(icon))
            title.placeRelative(x: start, y: centred(title))
            actions.placeRelative(x: constraints.maxW - actions.width, y: centred(actions))
        }
    }
}

/// How a top app bar follows the content under it.
public protocol TopAppBarScrollBehavior: AnyObject {
    var state: TopAppBarState { get }
    var isPinned: Bool { get }
    var snapAnimationSpec: AnimationSpec? { get }
    var flingAnimationSpec: DecayAnimationSpec? { get }
    var nestedScrollConnection: NestedScrollConnection { get }
}

public enum TopAppBarDefaults {
    public static let TopAppBarExpandedHeight = AppBarSmallTokens.containerHeight
    public static var windowInsets: WindowInsets { WindowInsets.systemBars.only([.left, .right, .top]) }
    static let snapAnimationSpec = AnimationSpec.spring(dampingRatio: StandardMotionTokens.springDefaultEffectsDamping,
                                                        stiffness: StandardMotionTokens.springDefaultEffectsStiffness)

    public static func topAppBarColors(containerColor: Color? = nil, scrolledContainerColor: Color? = nil, navigationIconContentColor: Color? = nil,
                                       titleContentColor: Color? = nil, actionIconContentColor: Color? = nil) -> TopAppBarColors {
        let c = LocalMaterialColorScheme.current
        return TopAppBarColors(containerColor: containerColor ?? AppBarTokens.containerColor(c),
                               scrolledContainerColor: scrolledContainerColor ?? AppBarTokens.onScrollContainerColor(c),
                               navigationIconContentColor: navigationIconContentColor ?? AppBarTokens.leadingIconColor(c),
                               titleContentColor: titleContentColor ?? AppBarTokens.titleColor(c),
                               actionIconContentColor: actionIconContentColor ?? AppBarTokens.trailingIconColor(c))
    }

    /// Stays; only its colour changes when content is under it.
    public static func pinnedScrollBehavior(_ state: TopAppBarState? = nil, canScroll: @escaping () -> Bool = { true },
                                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TopAppBarScrollBehavior {
        let own = rememberTopAppBarState(file: file, line: line, column: column), s = state ?? own
        return remember(ObjectIdentifier(s), file: file, line: line, column: column) { PinnedScrollBehavior(s, canScroll) }
    }
    /// Leaves as the content goes up, comes back as soon as it goes down.
    public static func enterAlwaysScrollBehavior(_ state: TopAppBarState? = nil, canScroll: @escaping () -> Bool = { true },
                                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TopAppBarScrollBehavior {
        let own = rememberTopAppBarState(file: file, line: line, column: column), s = state ?? own
        return remember(ObjectIdentifier(s), file: file, line: line, column: column) { EnterAlwaysScrollBehavior(s, canScroll) }
    }
    /// Leaves as the content goes up, comes back when the content is at its top again.
    public static func exitUntilCollapsedScrollBehavior(_ state: TopAppBarState? = nil, canScroll: @escaping () -> Bool = { true },
                                                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TopAppBarScrollBehavior {
        let own = rememberTopAppBarState(file: file, line: line, column: column), s = state ?? own
        return remember(ObjectIdentifier(s), file: file, line: line, column: column) { ExitUntilCollapsedScrollBehavior(s, canScroll) }
    }
}

public func rememberTopAppBarState(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TopAppBarState {
    rememberSaveable(saver: Saver<TopAppBarState, [Double]>(
        save: { [Double($0.heightOffsetLimit), Double($0.heightOffset), Double($0.contentOffset)] },
        restore: { TopAppBarState(heightOffsetLimit: CGFloat($0[0]), heightOffset: CGFloat($0[1]), contentOffset: CGFloat($0[2])) }),
        file: file, line: line, column: column) { TopAppBarState() }.value
}

public final class TopAppBarState {
    private let height: MutableState<CGFloat>, content: MutableState<CGFloat>
    /// How far the bar can go up, as a negative number.
    public var heightOffsetLimit: CGFloat
    public init(heightOffsetLimit: CGFloat = -.greatestFiniteMagnitude, heightOffset: CGFloat = 0, contentOffset: CGFloat = 0) {
        self.heightOffsetLimit = heightOffsetLimit
        height = mutableStateOf(heightOffset); content = mutableStateOf(contentOffset)
    }
    public var heightOffset: CGFloat { get { height.value } set { height.value = min(max(newValue, heightOffsetLimit), 0) } }
    /// How far the content under the bar has been scrolled.
    public var contentOffset: CGFloat { get { content.value } set { content.value = newValue } }
    /// 0 fully shown, 1 fully collapsed.
    public var collapsedFraction: CGFloat { heightOffsetLimit != 0 ? heightOffset / heightOffsetLimit : 0 }
    /// How much of the bar has content under it.
    public var overlappedFraction: CGFloat {
        guard heightOffsetLimit != 0 else { return 0 }
        return 1 - min(max(heightOffsetLimit + abs(contentOffset), heightOffsetLimit), 0) / heightOffsetLimit
    }
}

public struct TopAppBarColors: Equatable {
    public var containerColor: Color, scrolledContainerColor: Color, navigationIconContentColor: Color, titleContentColor: Color, actionIconContentColor: Color
    func containerColor(_ fraction: Float) -> Color { lerp(containerColor, scrolledContainerColor, FastOutLinearInEasing.transform(fraction)) }
}

private final class PinnedScrollBehavior: TopAppBarScrollBehavior, NestedScrollConnection {
    let state: TopAppBarState, canScroll: () -> Bool
    let isPinned = true, snapAnimationSpec: AnimationSpec? = nil, flingAnimationSpec: DecayAnimationSpec? = nil
    var nestedScrollConnection: NestedScrollConnection { self }
    init(_ s: TopAppBarState, _ canScroll: @escaping () -> Bool) { state = s; self.canScroll = canScroll }

    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        if canScroll() { state.contentOffset += consumed.y }
        return .zero
    }
    @MainActor func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity {
        if available.y > 0 { state.contentOffset = 0 }          // at the top: forget rounding errors
        return .Zero
    }
}

private final class EnterAlwaysScrollBehavior: TopAppBarScrollBehavior, NestedScrollConnection {
    let state: TopAppBarState, canScroll: () -> Bool
    let isPinned = false, snapAnimationSpec: AnimationSpec? = TopAppBarDefaults.snapAnimationSpec, flingAnimationSpec: DecayAnimationSpec? = splineBasedDecay()
    var nestedScrollConnection: NestedScrollConnection { self }
    init(_ s: TopAppBarState, _ canScroll: @escaping () -> Bool) { state = s; self.canScroll = canScroll }

    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard canScroll() else { return .zero }
        let old = state.heightOffset
        state.heightOffset += available.y
        // While the bar moves, the content under it waits.
        return old != state.heightOffset ? CGPoint(x: 0, y: available.y) : .zero
    }
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        if canScroll() { state.contentOffset += consumed.y }
        return .zero
    }
    @MainActor func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity {
        if available.y > 0 { state.contentOffset = 0 }
        return await settleAppBar(state, available.y, flingAnimationSpec, snapAnimationSpec)
    }
}

private final class ExitUntilCollapsedScrollBehavior: TopAppBarScrollBehavior, NestedScrollConnection {
    let state: TopAppBarState, canScroll: () -> Bool
    let isPinned = false, snapAnimationSpec: AnimationSpec? = TopAppBarDefaults.snapAnimationSpec, flingAnimationSpec: DecayAnimationSpec? = splineBasedDecay()
    var nestedScrollConnection: NestedScrollConnection { self }
    init(_ s: TopAppBarState, _ canScroll: @escaping () -> Bool) { state = s; self.canScroll = canScroll }

    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard canScroll(), available.y <= 0 else { return .zero }     // going down: the content first
        let old = state.heightOffset
        state.heightOffset += available.y
        return old != state.heightOffset ? CGPoint(x: 0, y: available.y) : .zero
    }
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard canScroll() else { return .zero }
        state.contentOffset += consumed.y
        let old = state.heightOffset
        if available.y < 0 || consumed.y < 0 { state.heightOffset += consumed.y }
        else if available.y > 0 { state.heightOffset += available.y }
        return CGPoint(x: 0, y: state.heightOffset - old)
    }
    @MainActor func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity {
        if available.y > 0 { state.contentOffset = 0 }
        return await settleAppBar(state, available.y, flingAnimationSpec, snapAnimationSpec)
    }
}

/// Goes on with the fling, then to whichever end is nearer.
@MainActor
private func settleAppBar(_ state: TopAppBarState, _ velocity: CGFloat, _ fling: DecayAnimationSpec?, _ snap: AnimationSpec?) async -> Velocity {
    if state.collapsedFraction < 0.01 || state.collapsedFraction == 1 { return .Zero }
    var remaining = velocity
    if let fling, abs(velocity) > 1 {
        var last: CGFloat = 0
        await AnimationState(0, initialVelocity: Float(velocity)).animateDecay(fling) { s in
            let v = CGFloat(s.value), delta = v - last, before = state.heightOffset
            state.heightOffset = before + delta
            last = v; remaining = CGFloat(s.velocity)
            if abs(delta - abs(before - state.heightOffset)) > 0.5 { s.cancelAnimation() }
        }
    }
    if let snap, state.heightOffset < 0, state.heightOffset > state.heightOffsetLimit {
        await AnimationState(Float(state.heightOffset)).animateTo(state.collapsedFraction < 0.5 ? 0 : Float(state.heightOffsetLimit), animationSpec: snap) {
            state.heightOffset = CGFloat($0.value)
        }
    }
    return Velocity(0, remaining)
}

private let TopAppBarHorizontalPadding: CGFloat = 4
private let TopAppBarTitleInset: CGFloat = 16 - TopAppBarHorizontalPadding
#endif
