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
// Modified for SwiftMultiplatform: translated to Swift. Touch counts as the input mode: a field that gets the focus opens the bar.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The speed measurement's switch (SM_SURFACE_COLOR_IN_COMPOSITION=1): the bar's colour read while composing, so that a change recomposes.
/// Off (the default) it is Compose's colour producer, read while drawing.
var searchBarColorReadsInComposition = getenv("SM_SURFACE_COLOR_IN_COMPOSITION") != nil

/// The closed search bar. A tap on it opens `state`; show an `Expanded…SearchBar` with the same state and field next to it.
public func SearchBar(state: SearchBarState, inputField: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, colors: SearchBarColors? = nil, tonalElevation: CGFloat = SearchBarDefaults.TonalElevation,
                      shadowElevation: CGFloat = SearchBarDefaults.ShadowElevation, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, SameClosure(f: inputField), modifier, shape as Any, colors as Any, tonalElevation, shadowElevation]) {
        let c = colors ?? SearchBarDefaults.colors()
        collapsedSearchBar(state, inputField, modifier, shape ?? SearchBarDefaults.inputFieldShape, c.containerColor, tonalElevation, shadowElevation, file, line, column)
    }
}

/// The field of a closed bar never brings the keyboard: that is for the open one. Its input session is kept here.
private func disableSoftKeyboard(_ file: StaticString, _ line: UInt, _ column: UInt, content: () -> Void) {
    InterceptPlatformTextInput({ _, _ in
        while true { try await Task.sleep(nanoseconds: 3_600_000_000_000) }      // until the session is cancelled
    }, file: file, line: line, column: column, content: content)
}

private func collapsedSearchBar(_ state: SearchBarState, _ inputField: @escaping () -> Void, _ modifier: Modifier, _ shape: Shape, _ color: Color, _ tonal: CGFloat, _ shadow: CGFloat,
                                _ file: StaticString, _ line: UInt, _ column: UInt) {
    disableSoftKeyboard(file, line, column) {
        Surface(modifier.onGloballyPositioned { let b = $0.boundsInRoot(clipBounds: false); if state.collapsed.untrackedValue != b { state.collapsed.value = b } }, shape: shape, color: color, contentColor: contentColorFor(color),
                tonalElevation: tonal, shadowElevation: shadow, content: inputField)
    }
}

@available(*, deprecated, message: "Use AppBarWithSearch instead")
public func TopSearchBar(state: SearchBarState, inputField: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, colors: SearchBarColors? = nil, tonalElevation: CGFloat = SearchBarDefaults.TonalElevation,
                         shadowElevation: CGFloat = SearchBarDefaults.ShadowElevation, windowInsets: WindowInsets? = nil, scrollBehavior: SearchBarScrollBehavior? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, SameClosure(f: inputField), modifier, shape as Any, colors as Any, tonalElevation, shadowElevation, windowInsets as Any, scrollBehavior as Any]) {
        var c = SearchBarDefaults.appBarWithSearchColors(searchBarColors: colors, appBarContainerColor: .clear)
        c.scrolledSearchBarContainerColor = nil; c.scrolledAppBarContainerColor = nil
        AppBarWithSearch(state: state, inputField: inputField, modifier: modifier, shape: shape, colors: c, tonalElevation: tonalElevation, shadowElevation: shadowElevation, windowInsets: windowInsets, scrollBehavior: scrollBehavior,
                         file: file, line: line, column: column)
    }
}

/// A top bar with a search bar in the middle, and buttons beside it.
public func AppBarWithSearch(state: SearchBarState, inputField: @escaping () -> Void, modifier: Modifier = .empty, navigationIcon: (() -> Void)? = nil, actions: (() -> Void)? = nil, shape: Shape? = nil,
                             colors: AppBarWithSearchColors? = nil, tonalElevation: CGFloat = SearchBarDefaults.TonalElevation, shadowElevation: CGFloat = SearchBarDefaults.ShadowElevation,
                             contentPadding: EdgeInsets = SearchBarDefaults.AppBarContentPadding, windowInsets: WindowInsets? = nil, scrollBehavior: SearchBarScrollBehavior? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, SameClosure(f: inputField), modifier, SameClosure(f: navigationIcon), SameClosure(f: actions), shape as Any, colors as Any, tonalElevation, shadowElevation, contentPadding, windowInsets as Any, scrollBehavior as Any]) {
        let c = colors ?? SearchBarDefaults.appBarWithSearchColors(), insets = windowInsets ?? SearchBarDefaults.windowInsets, shape = shape ?? SearchBarDefaults.inputFieldShape
        let clear = c.appBarContainerColor == .clear
        let over = remember(scrollBehavior.map { ObjectIdentifier($0) }, file: file, line: line, column: column) { derivedStateOf { (scrollBehavior?.overlappedFraction() ?? 0) > 0.01 } }.value
        let back = animateValueAsState(over ? c.scrolledAppBarContainerColor ?? c.appBarContainerColor : c.appBarContainerColor, converter: .color, animationSpec: MotionSchemeKeyTokens.defaultEffects, file: file, line: line, column: column)
        let bar = over ? c.scrolledSearchBarContainerColor ?? c.searchBarColors.containerColor : c.searchBarColors.containerColor
        var colorNow: () -> Color = { back.value }
        if searchBarColorReadsInComposition { let now = back.value; colorNow = { now } }
        Surface(backgroundColor: colorNow, modifier: modifier.then(scrollBehavior?.searchBarScrollBehaviorModifier ?? .empty).fillMaxWidth().windowInsetsPadding(insets).semantics(file: file, line: line, column: column) { $0.isTraversalGroup = true },
                tonalElevation: clear ? 0 : tonalElevation, shadowElevation: clear ? 0 : shadowElevation, file: file, line: line, column: column) {
            Row(Modifier.empty.paddingRelative(contentPadding), verticalAlignment: .center) {
                if let navigationIcon {
                    Box(Modifier.empty.padding(start: AppBarWithSearchHorizontalPadding)) { CompositionLocalProvider(LocalContentColor.provides(c.appBarNavigationIconColor), content: navigationIcon) }
                }
                // The open bar over the whole screen starts at this one's place, so this one goes.
                let visible = !state.expandsToFullScreen || !state.isExpanded || state.targetValue == .Expanded
                Box(Modifier.empty.weight(1).alpha(visible ? 1 : 0)) {
                    collapsedSearchBar(state, inputField, Modifier.empty.padding(horizontal: SearchBarAsTopBarPadding, vertical: AppBarWithSearchVerticalPadding).widthIn(min: SearchBarMinWidth, max: SearchBarMaxWidth).align(.center),
                                       shape, bar, clear ? tonalElevation : 0, clear ? shadowElevation : 0, #fileID, #line, #column)
                }
                if let actions {
                    Box(Modifier.empty.padding(end: AppBarWithSearchHorizontalPadding)) {
                        CompositionLocalProvider(LocalContentColor.provides(c.appBarActionIconColor)) { Row(horizontalArrangement: .end, verticalAlignment: .center, content: actions) }
                    }
                }
            }
        }
    }
}

/// The open search bar over the whole screen, in the Expressive way: the field keeps its own rounded box.
public func ExpandedFullScreenContainedSearchBar(state: SearchBarState, inputField: @escaping () -> Void, modifier: Modifier = .empty, collapsedShape: Shape? = nil, colors: SearchBarColors? = nil,
                                                 tonalElevation: CGFloat = SearchBarDefaults.TonalElevation, shadowElevation: CGFloat = SearchBarDefaults.ShadowElevation, windowInsets: @escaping () -> WindowInsets = { SearchBarDefaults.fullScreenWindowInsets },
                                                 properties: DialogProperties = DialogProperties(), file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [state, SameClosure(f: inputField), modifier, collapsedShape as Any, colors as Any, tonalElevation, shadowElevation, SameFunction(windowInsets), properties, SameClosure(f: content)]) {
        if !state.expandsToFullScreen { state.expandsToFullScreen = true }
        let c = colors ?? SearchBarDefaults.containedColors(state)
        expandedFullScreen(state, properties, inputField, file, line, column) { field, back in
            fullScreenLayout(state, back, field, FullScreenExpandedHorizontalPadding, modifier, collapsedShape ?? SearchBarDefaults.inputFieldShape, c.containerColor, tonalElevation, shadowElevation, windowInsets(), true, content)
        }
    }
}

/// The open search bar over the whole screen. It grows out of the closed one.
public func ExpandedFullScreenSearchBar(state: SearchBarState, inputField: @escaping () -> Void, modifier: Modifier = .empty, collapsedShape: Shape? = nil, colors: SearchBarColors? = nil,
                                        tonalElevation: CGFloat = SearchBarDefaults.TonalElevation, shadowElevation: CGFloat = SearchBarDefaults.ShadowElevation, windowInsets: @escaping () -> WindowInsets = { SearchBarDefaults.fullScreenWindowInsets },
                                        properties: DialogProperties = DialogProperties(), file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [state, SameClosure(f: inputField), modifier, collapsedShape as Any, colors as Any, tonalElevation, shadowElevation, SameFunction(windowInsets), properties, SameClosure(f: content)]) {
        if !state.expandsToFullScreen { state.expandsToFullScreen = true }
        let c = colors ?? SearchBarDefaults.colors()
        expandedFullScreen(state, properties, inputField, file, line, column) { field, back in
            fullScreenLayout(state, back, field, 0, modifier, collapsedShape ?? SearchBarDefaults.inputFieldShape, c.containerColor, tonalElevation, shadowElevation, windowInsets(), false) {
                HorizontalDivider(color: c.dividerColor)
                content()
            }
        }
    }
}

/// The field gets the focus when the bar opens; the keyboard goes when it starts to close.
private func focusWhenOpen(_ state: SearchBarState, _ focus: FocusRequester) {
    let keyboard = LocalSoftwareKeyboardController.current
    LaunchedEffect(true) { _ in focus.requestFocus() }
    LaunchedEffect(state.targetValue) { _ in if state.targetValue == .Collapsed { keyboard?.hide() } }
}

private func expandedFullScreen(_ state: SearchBarState, _ properties: DialogProperties, _ inputField: @escaping () -> Void, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping (@escaping () -> Void, SearchBarBack) -> Void) {
    guard state.isExpanded else { return }
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let light = LocalContentColor.current.luminance() < 0.5
    BasicEdgeToEdgeDialog({ scope.launch { await state.animateToCollapsed() } }, properties, lightStatusBars: light, lightNavigationBars: light, file, line, column) {
        let focus = remember { FocusRequester() }, back = remember { SearchBarBack() }
        PredictiveBackHandler(enabled: properties.dismissOnBackPress && !back.done.value) { progress in
            for await event in progress {
                if back.first.value == nil { back.first.value = event }
                back.last.value = event
            }
            if Task.isCancelled { back.first.value = nil; back.last.value = nil }
            else { back.done.value = true; _ = scope.launch { await state.animateToCollapsed() } }
        }
        content({ Box(Modifier.empty.focusRequester(focus), propagateMinConstraints: true, content: inputField) }, back)
        focusWhenOpen(state, focus)
    }
}

/// The open search bar as a box of its own under the closed one's place, with a gap between the field and the results.
public func ExpandedDockedSearchBarWithGap(state: SearchBarState, inputField: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, dropdownShape: Shape = SearchBarDefaults.dockedDropdownShape,
                                           dropdownGapSize: CGFloat = SearchBarDefaults.dockedDropdownGapSize, dropdownScrimColor: Color? = nil, colors: SearchBarColors? = nil,
                                           tonalElevation: CGFloat = SearchBarDefaults.TonalElevation, shadowElevation: CGFloat = SearchBarDefaults.ShadowElevation,
                                           properties: PopupProperties = PopupProperties(focusable: true, clippingEnabled: false), file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [state, SameClosure(f: inputField), modifier, shape as Any, dropdownShape, dropdownGapSize, dropdownScrimColor as Any, colors as Any, tonalElevation, shadowElevation, properties, SameClosure(f: content)]) {
        let c = colors ?? SearchBarDefaults.colors()
        expandedDocked(state, properties, dropdownScrimColor ?? SearchBarDefaults.dockedDropdownScrimColor, inputField, file, line, column) { field in
            dockedLayout(state, field, modifier, shape ?? SearchBarDefaults.dockedShape, (dropdownShape, dropdownGapSize), c, tonalElevation, shadowElevation, content)
        }
    }
}

/// The open search bar as one box: the field, a line and the results.
public func ExpandedDockedSearchBar(state: SearchBarState, inputField: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, colors: SearchBarColors? = nil,
                                    tonalElevation: CGFloat = SearchBarDefaults.TonalElevation, shadowElevation: CGFloat = SearchBarDefaults.ShadowElevation,
                                    properties: PopupProperties = PopupProperties(focusable: true, clippingEnabled: false), file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [state, SameClosure(f: inputField), modifier, shape as Any, colors as Any, tonalElevation, shadowElevation, properties, SameClosure(f: content)]) {
        let c = colors ?? SearchBarDefaults.colors()
        expandedDocked(state, properties, nil, inputField, file, line, column) { field in
            dockedLayout(state, field, modifier, shape ?? SearchBarDefaults.dockedShape, nil, c, tonalElevation, shadowElevation, content)
        }
    }
}

private final class SearchBarPositionProvider: PopupPositionProvider {
    let state: SearchBarState, atTop: Bool
    init(_ s: SearchBarState, _ atTop: Bool) { state = s; self.atTop = atTop }
    func calculatePosition(anchorBounds: CGRect, windowSize: CGSize, layoutDirection: LayoutDirection, popupContentSize: CGSize) -> CGPoint { atTop ? .zero : state.collapsed.value.origin }
}

private func expandedDocked(_ state: SearchBarState, _ properties: PopupProperties, _ scrim: Color?, _ inputField: @escaping () -> Void, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping (@escaping () -> Void) -> Void) {
    guard state.isExpanded else { return }
    let hasScrim = scrim != nil && scrim != .clear, scope = rememberCoroutineScope(file: file, line: line, column: column), close = { _ = scope.launch { await state.animateToCollapsed() } }
    let provider = remember(ObjectIdentifier(state), hasScrim, file: file, line: line, column: column) { SearchBarPositionProvider(state, hasScrim) }
    Popup(popupPositionProvider: provider, onDismissRequest: close, properties: properties, file: file, line: line, column: column) {
        let focus = remember { FocusRequester() }
        let field = { Box(Modifier.empty.focusRequester(focus), propagateMinConstraints: true, content: inputField) }
        if hasScrim, let scrim {
            Box(Modifier.empty.fillMaxSize().drawBehind { $0.drawRect(scrim.copy(alpha: scrim.alpha * state.progress)) }.clickable { close() }) {
                Box(Modifier.empty.offset { state.collapsed.value.origin }) { content(field) }
            }
        } else {
            content(field)
        }
        focusWhenOpen(state, focus)
    }
}

/// The bar that opens where it is, over what is around it.
@available(*, deprecated, message: "Use SearchBar with SearchBarState, and ExpandedFullScreenSearchBar to display results.")
public func SearchBar(inputField: @escaping () -> Void, expanded: Bool, onExpandedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, shape: Shape? = nil, colors: SearchBarColors? = nil,
                      tonalElevation: CGFloat = SearchBarDefaults.TonalElevation, shadowElevation: CGFloat = SearchBarDefaults.ShadowElevation, windowInsets: WindowInsets? = nil,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: inputField), expanded, SameFunction(onExpandedChange), modifier, shape as Any, colors as Any, tonalElevation, shadowElevation, windowInsets as Any, SameClosure(f: content)]) {
        let progress = remember(file: file, line: line, column: column) { Animatable(expanded ? Float(1) : 0) }
        let swipe = remember(file: file, line: line, column: column) { SearchBarSwipe() }
        LaunchedEffect(expanded, file: file, line: line, column: column) { _ in
            let now = progress.value, to: Float = expanded ? 1 : 0
            if now != to { _ = await progress.animateTo(to, animationSpec: now > 0 && now < 1 ? AnimationPredictiveBackExitFloatSpec : expanded ? AnimationEnterFloatSpec : AnimationExitFloatSpec) }
            if !expanded { swipe.reset() }       // closed: what was left of a swipe is forgotten
        }
        let scope = rememberCoroutineScope(file: file, line: line, column: column)
        PredictiveBackHandler(enabled: expanded, file: file, line: line, column: column) { events in
            swipe.final.value = .nan
            for await event in events {
                if swipe.first.value == nil { swipe.first.value = event }
                swipe.current.value = event
                progress.snapTo(1 - PredictiveBack.transform(event.progress))
            }
            if Task.isCancelled {
                _ = scope.launch { _ = await progress.animateTo(1, animationSpec: AnimationPredictiveBackExitFloatSpec); swipe.reset() }
            } else {
                swipe.final.value = progress.value
                onExpandedChange(false)
            }
        }
        let c = colors ?? SearchBarDefaults.colors(), standard = SearchBarDefaults.inputFieldShape, shape = shape ?? standard, open = SearchBarDefaults.fullScreenShape, insets = windowInsets ?? SearchBarDefaults.windowInsets
        let showContent = remember(file: file, line: line, column: column) { derivedStateOf { progress.value > 0 } }.value
        swipe.isRtl = LocalLayoutDirection.current == .rtl
        let unconsumed = remember(file: file, line: line, column: column) { mutableStateOf(WindowInsets()) }
        Layout(modifier.zIndex(1).onConsumedWindowInsetsChanged { let left = insets.exclude($0); if unconsumed.untrackedValue != left { unconsumed.value = left } }.consumeWindowInsets(insets), file: file, line: line, column: column, content: {
            morphingSurface(.surface, c.containerColor, tonalElevation, shadowElevation) { shape == standard ? .rounded(SearchBarCornerRadius * CGFloat(1 - progress.value)) : progress.value == 1 ? open : shape }
            Box(Modifier.empty.layoutId(SearchPart.field), propagateMinConstraints: true, content: inputField)
            if showContent {
                Column(Modifier.empty.layoutId(SearchPart.content).graphicsLayer { g in g.alpha = CGFloat(progress.value) }) {
                    HorizontalDivider(color: c.dividerColor)
                    CompositionLocalProvider(LocalContentColor.provides(contentColorFor(c.containerColor)), content: content)
                }
            }
        }) { (scope: MeasureScope, parts: [Measurable], k: Constraints) -> MeasureResult in
            func part(_ p: SearchPart) -> Measurable? { parts.first { $0.layoutId == AnyHashable(p) } }
            let f = CGFloat(progress.value), field = part(.field)!, pad = PixelGrid.round(SearchBarVerticalPadding), top = PixelGrid.round(unconsumed.value.top) + pad
            let startWidth = k.constrainWidth(field.maxIntrinsicWidth(k.maxH)), startHeight = k.constrainHeight(field.minIntrinsicHeight(k.maxW))
            let final = swipe.final.value, pulled: CGFloat = swipe.current.value == nil ? 0 : final.isNaN ? 1 : final <= 0 ? 0 : f / CGFloat(final)
            let fromW = mix(startWidth, PixelGrid.round(k.maxW * SearchBarPredictiveBackMinScale), pulled), fromH = mix(top + startHeight, PixelGrid.round(k.maxH * SearchBarPredictiveBackMinScale), pulled)
            let height = mix(fromH, k.maxH, f), above = mix(top, 0, f), below = mix(0, pad, f)
            let bar = field.measure(Constraints(minW: mix(fromW, k.maxW, f), maxW: k.maxW, minH: startHeight, maxH: startHeight)), w = bar.width
            let surface = part(.surface)!.measure(Constraints(minW: w, maxW: w, minH: height - above, maxH: height - above))
            let results = part(.content)?.measure(Constraints(minW: w, maxW: w, minH: 0, maxH: k.maxH.isFinite ? max(0, k.maxH - (top + startHeight + pad)) : k.maxH))
            return scope.layout(w, height) { _ in
                var x: CGFloat = 0, y: CGFloat = 0
                if let current = swipe.current.value, let first = swipe.first.value, pulled != 0 {
                    let margin = PixelGrid.round(SearchBarPredictiveBackMinMargin)
                    let direction: CGFloat = current.swipeEdge == BackEventCompat.EDGE_LEFT ? 1 : -1
                    x = PixelGrid.round((k.maxW * SearchBarPredictiveBackMaxOffsetXRatio - margin) * (1 - f) * pulled * direction * (swipe.isRtl ? -1 : 1))
                    let delta = CGFloat(current.touchY - first.touchY) / PixelGrid.scale
                    let room = min(max(PixelGrid.halved(k.maxH - height) - margin, 0), PixelGrid.round(SearchBarPredictiveBackMaxOffsetY))
                    y = PixelGrid.round(mix(0, room, abs(delta) / k.maxH) * pulled * (delta < 0 ? -1 : delta > 0 ? 1 : 0))
                }
                surface.placeRelative(x: x, y: y + above)
                bar.placeRelative(x: x, y: y + top)
                results?.placeRelative(x: x, y: y + top + bar.height + below)
            }
        }
    }
}

@available(*, deprecated, message: "Use SearchBar with SearchBarState, and ExpandedDockedSearchBar to display results.")
public func DockedSearchBar(inputField: @escaping () -> Void, expanded: Bool, onExpandedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, shape: Shape? = nil, colors: SearchBarColors? = nil,
                            tonalElevation: CGFloat = SearchBarDefaults.TonalElevation, shadowElevation: CGFloat = SearchBarDefaults.ShadowElevation, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: inputField), expanded, SameFunction(onExpandedChange), modifier, shape as Any, colors as Any, tonalElevation, shadowElevation, SameClosure(f: content)]) {
        let c = colors ?? SearchBarDefaults.colors()
        Surface(modifier.zIndex(1).width(SearchBarMinWidth), shape: shape ?? SearchBarDefaults.dockedShape, color: c.containerColor, contentColor: contentColorFor(c.containerColor), tonalElevation: tonalElevation,
                shadowElevation: shadowElevation, file: file, line: line, column: column) {
            Column {
                inputField()
                AnimatedVisibility(expanded, enter: fadeIn(animationSpec: AnimationEnterFloatSpec) + expandVertically(animationSpec: AnimationEnterFloatSpec),
                                   exit: fadeOut(animationSpec: AnimationExitFloatSpec) + shrinkVertically(animationSpec: AnimationExitFloatSpec)) { _ in
                    let most = LocalConfiguration.current.screenHeightDp * DockedExpandedTableMaxHeightScreenRatio
                    Column(Modifier.empty.heightIn(min: min(DockedExpandedTableMinHeight, most), max: most)) {
                        HorizontalDivider(color: c.dividerColor)
                        content()
                    }
                }
            }
        }
        BackHandler(enabled: expanded, file: file, line: line, column: column) { onExpandedChange(false) }
    }
}

public enum SearchBarValue { case Collapsed, Expanded }

/// How far a search bar is open. The closed and the open bar share it.
public final class SearchBarState {
    let animatable: Animatable<Float>, contentAnimatable: Animatable<Float>
    let animationSpecForExpand, animationSpecForCollapse: AnimationSpec
    private let fadeInSpec, fadeOutSpec: AnimationSpec, target: MutableState<SearchBarValue>
    private let fullScreen = mutableStateOf(false)
    /// The closed bar's place in the window.
    let collapsed = mutableStateOf(CGRect.zero)
    var expandsToFullScreen: Bool { get { fullScreen.value } set { fullScreen.value = newValue } }

    public convenience init(initialValue: SearchBarValue, animationSpecForExpand: AnimationSpec, animationSpecForCollapse: AnimationSpec, animationSpecForContentFadeIn: AnimationSpec = .snap(),
                            animationSpecForContentFadeOut: AnimationSpec = .snap()) {
        let at: Float = initialValue == .Expanded ? 1 : 0
        self.init(at, at, animationSpecForExpand, animationSpecForCollapse, animationSpecForContentFadeIn, animationSpecForContentFadeOut)
    }
    init(_ progress: Float, _ contentProgress: Float, _ expand: AnimationSpec, _ collapse: AnimationSpec, _ fadeIn: AnimationSpec, _ fadeOut: AnimationSpec) {
        animatable = Animatable(progress); contentAnimatable = Animatable(contentProgress)
        animationSpecForExpand = expand; animationSpecForCollapse = collapse; fadeInSpec = fadeIn; fadeOutSpec = fadeOut
        target = mutableStateOf(progress == 1 ? .Expanded : .Collapsed)
    }
    /// 0 closed, 1 open.
    public var progress: Float { min(max(animatable.value, 0), 1) }
    var contentProgress: Float { min(max(contentAnimatable.value, 0), 1) }
    public var isAnimating: Bool { animatable.isRunning }
    public var targetValue: SearchBarValue { target.value }
    /// Closed only once it is there; a spring may stop just short of it.
    public var currentValue: SearchBarValue { current.value }
    private lazy var current = derivedStateOf { [unowned self] in animatable.value <= 0.02 ? SearchBarValue.Collapsed : .Expanded }
    var isExpanded: Bool { currentValue == .Expanded }

    @MainActor public func animateToExpanded() async { await animate(.Expanded, animationSpecForExpand, fadeInSpec) }
    @MainActor public func animateToCollapsed() async { await animate(.Collapsed, animationSpecForCollapse, fadeOutSpec) }
    @MainActor private func animate(_ to: SearchBarValue, _ spec: AnimationSpec, _ fade: AnimationSpec) async {
        if target.untrackedValue != to { target.value = to }
        let end: Float = to == .Expanded ? 1 : 0, content = contentAnimatable
        let fading = Task { @MainActor in _ = await content.animateTo(end, animationSpec: fade) }
        await withTaskCancellationHandler {
            _ = await animatable.animateTo(end, animationSpec: spec)
            await fading.value
        } onCancel: { fading.cancel() }
    }
    @MainActor public func snapTo(_ fraction: Float) { animatable.snapTo(fraction); target.value = fraction == 1 ? .Expanded : .Collapsed }
}

private func searchBarState(_ initial: SearchBarValue, _ expand: AnimationSpec, _ collapse: AnimationSpec, _ fadeIn: AnimationSpec, _ fadeOut: AnimationSpec, _ file: StaticString, _ line: UInt, _ column: UInt) -> SearchBarState {
    rememberSaveable(initial, SpecKeys(specs: [expand, collapse, fadeIn, fadeOut]), saver: Saver<SearchBarState, [Double]>(save: { [Double($0.progress), Double($0.contentProgress)] }, restore: { SearchBarState(Float($0[0]), Float($0[1]), expand, collapse, fadeIn, fadeOut) }), file: file, line: line, column: column) {
        SearchBarState(initialValue: initial, animationSpecForExpand: expand, animationSpecForCollapse: collapse, animationSpecForContentFadeIn: fadeIn, animationSpecForContentFadeOut: fadeOut)
    }
}
private struct SpecKeys: Hashable {
    let specs: [AnimationSpec]
    func hash(into h: inout Hasher) { h.combine(specs.count) }
}
public func rememberSearchBarState(initialValue: SearchBarValue = .Collapsed, animationSpecForExpand: AnimationSpec? = nil, animationSpecForCollapse: AnimationSpec? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SearchBarState {
    searchBarState(initialValue, animationSpecForExpand ?? MotionSchemeKeyTokens.slowSpatial, animationSpecForCollapse ?? MotionSchemeKeyTokens.defaultSpatial, .snap(), .snap(), file, line, column)
}
/// For `ExpandedFullScreenContainedSearchBar`.
public func rememberContainedSearchBarState(initialValue: SearchBarValue = .Collapsed, animationSpecForExpand: AnimationSpec? = nil, animationSpecForCollapse: AnimationSpec? = nil, animationSpecForContentFadeIn: AnimationSpec? = nil,
                                            animationSpecForContentFadeOut: AnimationSpec? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SearchBarState {
    searchBarState(initialValue, animationSpecForExpand ?? MotionSchemeKeyTokens.fastSpatial, animationSpecForCollapse ?? MotionSchemeKeyTokens.fastSpatial, animationSpecForContentFadeIn ?? AnimationForContentFadeInSpec,
                   animationSpecForContentFadeOut ?? AnimationForContentFadeOutSpec, file, line, column)
}
/// For `ExpandedDockedSearchBarWithGap`.
public func rememberSearchBarWithGapState(initialValue: SearchBarValue = .Collapsed, animationSpecForExpand: AnimationSpec? = nil, animationSpecForCollapse: AnimationSpec? = nil, animationSpecForContentFadeIn: AnimationSpec? = nil,
                                          animationSpecForContentFadeOut: AnimationSpec? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SearchBarState {
    searchBarState(initialValue, animationSpecForExpand ?? MotionSchemeKeyTokens.defaultSpatial, animationSpecForCollapse ?? MotionSchemeKeyTokens.fastSpatial, animationSpecForContentFadeIn ?? AnimationForContentFadeInSpec,
                   animationSpecForContentFadeOut ?? AnimationForContentFadeOutSpec, file, line, column)
}

public final class SearchBarScrollState {
    private let offset: MutableState<CGFloat>, limit: MutableState<CGFloat>, content: MutableState<CGFloat>
    public init(initialScrollOffsetLimit: CGFloat = -.greatestFiniteMagnitude, initialScrollOffset: CGFloat = 0, initialContentOffset: CGFloat = 0) {
        offset = mutableStateOf(initialScrollOffset); limit = mutableStateOf(initialScrollOffsetLimit); content = mutableStateOf(initialContentOffset)
    }
    public var scrollOffset: CGFloat { get { offset.value } set { offset.value = min(max(newValue, scrollOffsetLimit), 0) } }
    /// How far the bar can go up, as a negative number.
    public var scrollOffsetLimit: CGFloat { get { limit.value } set { if limit.untrackedValue != newValue { limit.value = newValue } } }
    public var contentOffset: CGFloat { get { content.value } set { content.value = newValue } }
}
public func rememberSearchBarScrollState(initialScrollOffsetLimit: CGFloat = -.greatestFiniteMagnitude, initialScrollOffset: CGFloat = 0, initialContentOffset: CGFloat = 0,
                                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SearchBarScrollState {
    rememberSaveable(saver: Saver<SearchBarScrollState, [Double]>(save: { [Double($0.scrollOffsetLimit), Double($0.scrollOffset), Double($0.contentOffset)] },
        restore: { SearchBarScrollState(initialScrollOffsetLimit: CGFloat($0[0]), initialScrollOffset: CGFloat($0[1]), initialContentOffset: CGFloat($0[2])) }), file: file, line: line, column: column) {
        SearchBarScrollState(initialScrollOffsetLimit: initialScrollOffsetLimit, initialScrollOffset: initialScrollOffset, initialContentOffset: initialContentOffset)
    }
}

/// How a bar with search follows the content under it.
public protocol SearchBarScrollBehavior: AnyObject {
    var scrollState: SearchBarScrollState { get }
    var nestedScrollConnection: NestedScrollConnection { get }
    var searchBarScrollBehaviorModifier: Modifier { get }
}
extension SearchBarScrollBehavior {
    func overlappedFraction() -> CGFloat {
        let limit = scrollState.scrollOffsetLimit
        return limit != 0 ? 1 - min(max(limit - scrollState.contentOffset, limit), 0) / limit : 0
    }
}

private final class SearchBarDragState: DraggableState {
    let state: SearchBarScrollState
    init(_ s: SearchBarScrollState) { state = s }
    func dispatchRawDelta(_ delta: CGFloat) { state.scrollOffset += delta }
}

private final class EnterAlwaysSearchBarScrollBehavior: SearchBarScrollBehavior, NestedScrollConnection {
    let scrollState: SearchBarScrollState
    var canScroll: () -> Bool
    let reverseLayout: Bool, snapSpec: AnimationSpec, flingSpec: DecayAnimationSpec
    private let drag: SearchBarDragState
    var nestedScrollConnection: NestedScrollConnection { self }
    init(_ s: SearchBarScrollState, _ canScroll: @escaping () -> Bool, _ reverse: Bool, _ snap: AnimationSpec, _ fling: DecayAnimationSpec) {
        scrollState = s; self.canScroll = canScroll; reverseLayout = reverse; snapSpec = snap; flingSpec = fling; drag = SearchBarDragState(s)
    }
    var searchBarScrollBehaviorModifier: Modifier {
        let s = scrollState
        return Modifier.empty.draggable(drag, orientation: .vertical, enabled: canScroll(), onDragStopped: { v in Task { @MainActor in _ = await self.settle(v) } })
            .clipToBounds()
            .layout { m, k in
                let p = m.measure(k), offset = PixelGrid.round(s.scrollOffset)
                return SwiftMultiplatform.layout(p.width, max(0, p.height + offset)) { _ in p.placeWithLayer(x: 0, y: offset, layerBlock: { _ in }) }
            }
            .onSizeChanged { s.scrollOffsetLimit = -$0.height }
    }
    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard canScroll() else { return .zero }
        let old = scrollState.scrollOffset
        scrollState.scrollOffset += available.y
        return !reverseLayout && old != scrollState.scrollOffset ? CGPoint(x: 0, y: available.y) : .zero
    }
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard canScroll() else { return .zero }
        if reverseLayout, available.y > 0 {
            scrollState.scrollOffset += available.y; scrollState.contentOffset += available.y
            return CGPoint(x: 0, y: available.y)
        }
        if !reverseLayout { scrollState.scrollOffset += consumed.y; scrollState.contentOffset += consumed.y }
        return .zero
    }
    @MainActor func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity { canScroll() ? await settle(available.y) : .Zero }

    @MainActor private func settle(_ velocity: CGFloat) async -> Velocity {
        let s = scrollState, fraction = s.scrollOffsetLimit != 0 ? s.scrollOffset / s.scrollOffsetLimit : 0
        if fraction < 0.01 || fraction == 1 { return .Zero }
        var remaining = velocity
        if abs(velocity) > 1 {
            var last: CGFloat = 0
            await AnimationState(0, initialVelocity: Float(velocity)).animateDecay(flingSpec) { a in
                let v = CGFloat(a.value), delta = v - last, before = s.scrollOffset
                s.scrollOffset = before + delta
                last = v; remaining = CGFloat(a.velocity)
                if abs(delta - abs(before - s.scrollOffset)) > 0.5 { a.cancelAnimation() }
            }
        }
        if s.scrollOffsetLimit < s.scrollOffset, s.scrollOffset < 0 {
            await AnimationState(Float(s.scrollOffset)).animateTo(fraction < 0.5 ? 0 : Float(s.scrollOffsetLimit), animationSpec: snapSpec) { s.scrollOffset = CGFloat($0.value) }
        }
        return Velocity(0, remaining)
    }
}

public enum SearchBarDefaults {
    public static let TonalElevation: CGFloat = 0, ShadowElevation: CGFloat = 0, InputFieldHeight = SearchBarTokens.containerHeight
    public static var inputFieldShape: Shape { SearchBarTokens.containerShape(LocalMaterialShapes.current) }
    public static var fullScreenShape: Shape { SearchViewTokens.fullScreenContainerShape(LocalMaterialShapes.current) }
    public static var collapsedContainedSearchBarColor: Color { SearchBarTokens.containerColor(LocalMaterialColorScheme.current) }
    public static var fullScreenContainedSearchBarColor: Color { LocalMaterialColorScheme.current.surfaceContainerLow }
    public static var dockedShape: Shape { SearchViewTokens.dockedContainerShape(LocalMaterialShapes.current) }
    public static let dockedDropdownShape: Shape = .rounded(12), dockedDropdownGapSize: CGFloat = 2
    public static var dockedDropdownScrimColor: Color { ScrimTokens.containerColor(LocalMaterialColorScheme.current).copy(alpha: ScrimTokens.containerOpacity) }
    public static let AppBarContentPadding = EdgeInsets()
    public static var windowInsets: WindowInsets { WindowInsets.systemBarsForVisualComponents.only([.left, .right, .top]) }
    public static var fullScreenWindowInsets: WindowInsets { .safeDrawing }

    /// Leaves as the content goes up, comes back as soon as it goes down.
    public static func enterAlwaysSearchBarScrollBehavior(_ scrollState: SearchBarScrollState? = nil, canScroll: @escaping () -> Bool = { true }, snapAnimationSpec: AnimationSpec? = nil, flingAnimationSpec: DecayAnimationSpec? = nil,
                                                          reverseLayout: Bool = false, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SearchBarScrollBehavior {
        let own = rememberSearchBarScrollState(file: file, line: line, column: column), s = scrollState ?? own
        let snap = snapAnimationSpec ?? MotionSchemeKeyTokens.defaultEffects
        let behavior = remember(ObjectIdentifier(s), SpecKeys(specs: [snap]), reverseLayout, file: file, line: line, column: column) {
            EnterAlwaysSearchBarScrollBehavior(s, canScroll, reverseLayout, snap, flingAnimationSpec ?? splineBasedDecay())
        }
        behavior.canScroll = canScroll       // the newest one, as a new lambda makes a new behaviour in Kotlin
        return behavior
    }
    public static func colors(containerColor: Color? = nil, dividerColor: Color? = nil, inputFieldColors: TextFieldColors? = nil) -> SearchBarColors {
        let c = LocalMaterialColorScheme.current
        return SearchBarColors(containerColor: containerColor ?? SearchBarTokens.containerColor(c), dividerColor: dividerColor ?? SearchViewTokens.dividerColor(c), inputFieldColors: inputFieldColors ?? SearchBarDefaults.inputFieldColors())
    }
    /// For a field that keeps its own box over the whole screen.
    public static func containedColors(_ state: SearchBarState) -> SearchBarColors {
        let box = collapsedContainedSearchBarColor
        return colors(containerColor: state.isExpanded ? fullScreenContainedSearchBarColor : box, inputFieldColors: inputFieldColors(focusedContainerColor: box, unfocusedContainerColor: box, disabledContainerColor: box))
    }
    public static func appBarWithSearchColors(searchBarColors: SearchBarColors? = nil, scrolledSearchBarContainerColor: Color? = nil, appBarContainerColor: Color? = nil, scrolledAppBarContainerColor: Color? = nil,
                                              appBarNavigationIconColor: Color? = nil, appBarActionIconColor: Color? = nil) -> AppBarWithSearchColors {
        let c = LocalMaterialColorScheme.current
        return AppBarWithSearchColors(searchBarColors: searchBarColors ?? colors(), scrolledSearchBarContainerColor: scrolledSearchBarContainerColor ?? c.surfaceContainerHighest, appBarContainerColor: appBarContainerColor ?? AppBarTokens.containerColor(c),
                                      scrolledAppBarContainerColor: scrolledAppBarContainerColor ?? AppBarTokens.onScrollContainerColor(c), appBarNavigationIconColor: appBarNavigationIconColor ?? AppBarTokens.leadingIconColor(c),
                                      appBarActionIconColor: appBarActionIconColor ?? AppBarTokens.trailingIconColor(c))
    }
    /// The field's colours: no box of its own, the bar has one.
    public static func inputFieldColors(focusedTextColor: Color? = nil, unfocusedTextColor: Color? = nil, disabledTextColor: Color? = nil, cursorColor: Color? = nil,
        textSelectionColors: TextSelectionColors? = nil, focusedLeadingIconColor: Color? = nil, unfocusedLeadingIconColor: Color? = nil, disabledLeadingIconColor: Color? = nil,
        focusedTrailingIconColor: Color? = nil, unfocusedTrailingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil, focusedPlaceholderColor: Color? = nil,
        unfocusedPlaceholderColor: Color? = nil, disabledPlaceholderColor: Color? = nil, focusedPrefixColor: Color? = nil, unfocusedPrefixColor: Color? = nil,
        disabledPrefixColor: Color? = nil, focusedSuffixColor: Color? = nil, unfocusedSuffixColor: Color? = nil, disabledSuffixColor: Color? = nil,
        focusedContainerColor: Color? = nil, unfocusedContainerColor: Color? = nil, disabledContainerColor: Color? = nil) -> TextFieldColors {
        let c = LocalMaterialColorScheme.current
        return TextFieldDefaults.colors(
            focusedTextColor: focusedTextColor ?? SearchBarTokens.inputTextColor(c), unfocusedTextColor: unfocusedTextColor ?? SearchBarTokens.inputTextColor(c),
            disabledTextColor: disabledTextColor ?? FilledTextFieldTokens.disabledInputColor(c).copy(alpha: FilledTextFieldTokens.disabledInputOpacity), focusedContainerColor: focusedContainerColor ?? .clear,
            unfocusedContainerColor: unfocusedContainerColor ?? .clear, disabledContainerColor: disabledContainerColor ?? .clear,
            cursorColor: cursorColor ?? FilledTextFieldTokens.caretColor(c), focusedLeadingIconColor: focusedLeadingIconColor ?? SearchBarTokens.leadingIconColor(c),
            unfocusedLeadingIconColor: unfocusedLeadingIconColor ?? SearchBarTokens.leadingIconColor(c), disabledLeadingIconColor: disabledLeadingIconColor ?? FilledTextFieldTokens.disabledLeadingIconColor(c).copy(alpha: FilledTextFieldTokens.disabledLeadingIconOpacity),
            focusedTrailingIconColor: focusedTrailingIconColor ?? SearchBarTokens.trailingIconColor(c), unfocusedTrailingIconColor: unfocusedTrailingIconColor ?? SearchBarTokens.trailingIconColor(c),
            disabledTrailingIconColor: disabledTrailingIconColor ?? FilledTextFieldTokens.disabledTrailingIconColor(c).copy(alpha: FilledTextFieldTokens.disabledTrailingIconOpacity), focusedPlaceholderColor: focusedPlaceholderColor ?? SearchBarTokens.supportingTextColor(c),
            unfocusedPlaceholderColor: unfocusedPlaceholderColor ?? SearchBarTokens.supportingTextColor(c), disabledPlaceholderColor: disabledPlaceholderColor ?? FilledTextFieldTokens.disabledInputColor(c).copy(alpha: FilledTextFieldTokens.disabledInputOpacity),
            focusedPrefixColor: focusedPrefixColor ?? FilledTextFieldTokens.inputPrefixColor(c), unfocusedPrefixColor: unfocusedPrefixColor ?? FilledTextFieldTokens.inputPrefixColor(c),
            disabledPrefixColor: disabledPrefixColor ?? FilledTextFieldTokens.inputPrefixColor(c).copy(alpha: FilledTextFieldTokens.disabledInputOpacity), focusedSuffixColor: focusedSuffixColor ?? FilledTextFieldTokens.inputSuffixColor(c),
            unfocusedSuffixColor: unfocusedSuffixColor ?? FilledTextFieldTokens.inputSuffixColor(c), disabledSuffixColor: disabledSuffixColor ?? FilledTextFieldTokens.inputSuffixColor(c).copy(alpha: FilledTextFieldTokens.disabledInputOpacity),
            textSelectionColors: textSelectionColors)
    }

    /// The field for both the closed and the open bar. Use one `textFieldState` for both.
    public static func InputField(textFieldState: TextFieldState, searchBarState: SearchBarState, onSearch: @escaping (String) -> Void, modifier: Modifier = .empty, enabled: Bool = true, readOnly: Bool = false, textStyle: TextStyle? = nil,
                                  placeholder: (() -> Void)? = nil, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, prefix: (() -> Void)? = nil, suffix: (() -> Void)? = nil,
                                  inputTransformation: InputTransformation? = nil, outputTransformation: OutputTransformation? = nil, scrollState: ScrollState? = nil, shape: Shape? = nil, colors: TextFieldColors? = nil, interactionSource: MutableInteractionSource? = nil,
                                  keyboardOptions: KeyboardOptions = .Default, lineLimits: TextFieldLineLimits = .singleLine, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [textFieldState, searchBarState, SameFunction(onSearch), modifier, enabled, readOnly, textStyle as Any, SameClosure(f: placeholder), SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), SameClosure(f: prefix), SameClosure(f: suffix), inputTransformation as Any, outputTransformation as Any, shape as Any, colors as Any, interactionSource as Any, keyboardOptions, lineLimits, scrollState as Any]) {
            let scope = rememberCoroutineScope(file: file, line: line, column: column), expand = { _ = scope.launch { await searchBarState.animateToExpanded() } }
            searchField(textFieldState, searchBarState.isExpanded, touchOnly: true, expand, onSearch, modifier, enabled, readOnly, textStyle, TextFieldSlots(nil, placeholder, leadingIcon, trailingIcon, prefix, suffix, nil), inputTransformation, outputTransformation,
                        shape ?? inputFieldShape, colors ?? inputFieldColors(), interactionSource, keyboardOptions, lineLimits, file, line, column, scrollState: scrollState)
        }
    }

    @available(*, deprecated, message: "Use SearchBarDefaults.InputField with SearchBarState.")
    public static func InputField(state: TextFieldState, onSearch: @escaping (String) -> Void, expanded: Bool, onExpandedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, enabled: Bool = true, placeholder: (() -> Void)? = nil,
                                  leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, scrollState: ScrollState? = nil, colors: TextFieldColors? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [state, SameFunction(onSearch), expanded, SameFunction(onExpandedChange), modifier, enabled, SameClosure(f: placeholder), SameClosure(f: leadingIcon), SameClosure(f: trailingIcon), colors as Any, interactionSource as Any, scrollState as Any]) {
            searchField(state, expanded, { onExpandedChange(true) }, onSearch, modifier, enabled, false, nil, TextFieldSlots(nil, placeholder, leadingIcon, trailingIcon, nil, nil, nil), nil, nil,
                        inputFieldShape, colors ?? inputFieldColors(), interactionSource, .Default, .singleLine, file, line, column, scrollState: scrollState)
        }
    }

    private static func searchField(_ state: TextFieldState, _ expanded: Bool, touchOnly: Bool = false, _ expand: @escaping () -> Void, _ onSearch: @escaping (String) -> Void, _ modifier: Modifier, _ enabled: Bool, _ readOnly: Bool, _ style: TextStyle?, _ given: TextFieldSlots,
                                    _ input: InputTransformation?, _ output: OutputTransformation?, _ shape: Shape, _ colors: TextFieldColors, _ given2: MutableInteractionSource?, _ keyboard: KeyboardOptions, _ lines: TextFieldLineLimits,
                                    _ file: StaticString, _ line: UInt, _ column: UInt, scrollState: ScrollState?) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = given2 ?? own, focused = source.collectIsFocusedAsState().value, focus = LocalFocusManager.current, modes = LocalInputModeManager.current
        var style = style ?? LocalTextStyle.current, keyboard = keyboard.merge(KeyboardOptions(imeAction: .search)), slots = given
        if style.color == nil { style.color = colors.text(enabled, false, focused) }
        if let icon = given.leading { slots.leading = { Box(Modifier.empty.offset(x: SearchBarIconOffsetX), content: icon) } }
        if let icon = given.trailing { slots.trailing = { Box(Modifier.empty.offset(x: -SearchBarIconOffsetX), content: icon) } }
        let m = modifier.onPreviewKeyEvent(file: file, line: line, column: column) { e in
            guard touchOnly, e.key == .DirectionDown || e.key == .NumPadDirectionDown, expanded || modes.inputMode != .touch else { return false }
            if e.type == .keyDown { if expanded { focus.moveFocus(.down) } else { expand() } }
            return true
        }
        .sizeIn(minWidth: SearchBarMinWidth, minHeight: InputFieldHeight, maxWidth: SearchBarMaxWidth)
        .onFocusChanged(file: file, line: line, column: column) { if $0.isFocused, !expanded, !touchOnly || modes.inputMode == .touch { expand() } }
        .semantics(file: file, line: line, column: column) { s in
            s.contentDescription = composeString("m3c_search_bar_search", "Search")
            if expanded { s.stateDescription = composeString("m3c_suggestions_available", "Suggestions below") }
        }
        CompositionLocalProvider(LocalTextSelectionColors.provides(colors.textSelectionColors), file: file, line: line, column: column) {
            CoreTextField(state: state, modifier: m, enabled: enabled, readOnly: readOnly, inputTransformation: input, textStyle: style, keyboardOptions: keyboard, onKeyboardAction: { _ in onSearch(state.text) }, lineLimits: lines,
                          onTextLayout: nil, cursorBrush: .solid(colors.cursor(false)), outputTransformation: output, decorator: { inner in
                var shown = state.text
                if let output { let b = TextFieldBuffer(text: shown, selection: state.selection); output.transformOutput(b); shown = b.text }
                commonDecorationBox(shown.isEmpty, inner, .inside(), slots, lines == .singleLine, enabled, false, source, TextFieldDefaults.contentPaddingWithoutLabel(), colors) {
                    let back = animateColorAsState(colors.container(enabled, false, focused), animationSpec: MotionSchemeKeyTokens.fastEffects)
                    let ring = isInsetFocusRingTheme && (!touchOnly || modes.inputMode != .touch)
                    let indication = touchOnly ? ripple(focusRingShape: shape, enablePressIndication: false, enableFocusIndication: true, enableHoverIndication: false, enableDragIndication: false) : ripple(focusRingShape: shape)
                    Box(Modifier.empty.background(back, shape: shape).then(ring ? Modifier.empty.indication(source, indication) : .empty)) {}
                }
            }, secure: nil, onValueChange: nil, interactionSource: source, scrollState: scrollState, file: file, line: line, column: column)
        }
        // A tap on a field that has the focus already opens the bar too.
        let open = rememberUpdatedState({ if !expanded { expand() } }, file: file, line: line, column: column)
        DisposableEffect(ObjectIdentifier(source), file: file, line: line, column: column) {
            let token = source.addObserver { if $0 is PressInteraction.Release { open.value() } }
            return { source.removeObserver(token) }
        }
        // So does typing.
        let length = state.text.utf16.count, before = remember(file: file, line: line, column: column) { LengthBox(length) }
        SideEffect {
            if length > before.value, focused { open.value() }
            before.value = length
        }
        LaunchedEffect(expanded, file: file, line: line, column: column &+ 1) { _ in
            guard !expanded, focused, !touchOnly || modes.inputMode == .touch else { return }
            guard (try? await delay(AnimationDelayMillis)) != nil else { return }
            focus.clearFocus()
        }
    }
}
private final class LengthBox { var value: Int; init(_ v: Int) { value = v } }

public struct SearchBarColors: Equatable {
    public var containerColor: Color, dividerColor: Color, inputFieldColors: TextFieldColors
    public init(containerColor: Color, dividerColor: Color, inputFieldColors: TextFieldColors) {
        self.containerColor = containerColor; self.dividerColor = dividerColor; self.inputFieldColors = inputFieldColors
    }
    public func copy(containerColor: Color? = nil, dividerColor: Color? = nil, inputFieldColors: TextFieldColors? = nil) -> SearchBarColors {
        SearchBarColors(containerColor: containerColor ?? self.containerColor, dividerColor: dividerColor ?? self.dividerColor, inputFieldColors: inputFieldColors ?? self.inputFieldColors)
    }
}
/// Without a scrolled colour the bar keeps its colour while content is under it.
public struct AppBarWithSearchColors: Equatable {
    public var searchBarColors: SearchBarColors, scrolledSearchBarContainerColor: Color?, appBarContainerColor: Color, scrolledAppBarContainerColor: Color?, appBarNavigationIconColor: Color, appBarActionIconColor: Color
    public init(searchBarColors: SearchBarColors, scrolledSearchBarContainerColor: Color? = nil, appBarContainerColor: Color, scrolledAppBarContainerColor: Color? = nil, appBarNavigationIconColor: Color, appBarActionIconColor: Color) {
        self.searchBarColors = searchBarColors; self.scrolledSearchBarContainerColor = scrolledSearchBarContainerColor; self.appBarContainerColor = appBarContainerColor
        self.scrolledAppBarContainerColor = scrolledAppBarContainerColor; self.appBarNavigationIconColor = appBarNavigationIconColor; self.appBarActionIconColor = appBarActionIconColor
    }
}

private enum SearchPart: Hashable { case field, surface, content }
/// Kotlin's `lerp` of two Ints.
private func mix(_ a: CGFloat, _ b: CGFloat, _ f: CGFloat) -> CGFloat { a + PixelGrid.round((b - a) * f) }

/// A Surface whose shape changes while it is drawn, without composing it again.
private func morphingSurface(_ part: SearchPart, _ color: Color, _ tonal: CGFloat, _ shadow: CGFloat, _ shape: @escaping () -> Shape) {
    let scheme = LocalMaterialColorScheme.current
    Box(Modifier.empty.layoutId(part).graphicsLayer { g in g.shape = shape(); g.clip = true; g.shadowElevation = shadow }.background(color == scheme.surface && LocalTonalElevationEnabled.current ? scheme.surfaceColorAtElevation(tonal) : color).semantics { $0.isTraversalGroup = true }.pointerInput(true) { _ in }) {}
}

private func dockedLayout(_ state: SearchBarState, _ inputField: @escaping () -> Void, _ modifier: Modifier, _ shape: Shape, _ dropdown: (shape: Shape, gap: CGFloat)?, _ c: SearchBarColors, _ tonal: CGFloat, _ shadow: CGFloat, _ content: @escaping () -> Void) {
    let scope = rememberCoroutineScope()
    BackHandler(enabled: state.isExpanded) { _ = scope.launch { await state.animateToCollapsed() } }
    Surface(modifier.imePadding(), shape: dropdown == nil ? shape : .rectangle, color: dropdown == nil ? c.containerColor : .clear, contentColor: contentColorFor(c.containerColor), tonalElevation: tonal, shadowElevation: shadow) {
        let most = LocalConfiguration.current.screenHeightDp * (dropdown == nil ? DockedExpandedTableMaxHeightScreenRatio : DockedExpandedWithGapTableMaxHeightScreenRatio), least = min(DockedExpandedTableMinHeight, most)
        Layout(contents: [
            { if dropdown != nil { Box(Modifier.empty.background(c.containerColor, shape: shape).clip(shape), content: inputField) } else { inputField() } },
            {
                if let dropdown {
                    let far = remember { derivedStateOf { state.progress > 0.1 } }.value
                    AnimatedVisibility(far && state.targetValue == .Expanded, modifier: Modifier.empty.padding(top: dropdown.gap).background(c.containerColor, shape: dropdown.shape).clip(dropdown.shape).graphicsLayer { g in g.alpha = CGFloat(state.contentProgress) },
                                       enter: slideIn(animationSpec: state.animationSpecForExpand) { CGPoint(x: 0, y: PixelGrid.round(-$0.height / 2)) },
                                       exit: slideOut(animationSpec: state.animationSpecForCollapse) { CGPoint(x: 0, y: PixelGrid.round(-$0.height / 2)) }) { _ in Column(content: content) }
                } else {
                    Column {
                        HorizontalDivider(color: c.dividerColor)
                        content()
                    }
                }
            },
        ], measurePolicy: { _, parts, base in
            let closed = state.collapsed.value, high = mix(closed.height, PixelGrid.round(most), max(0, CGFloat(state.animatable.value)))
            let maxW = base.constrainWidth(closed.width > 0 ? closed.width : base.maxW), maxH = base.constrainHeight(high), minH = base.constrainHeight(min(PixelGrid.round(least), high))
            let fields = parts[0].map { $0.measure(Constraints(maxW: maxW, maxH: maxH)) }, w = fields.map(\.width).max() ?? 0, h = fields.map(\.height).max() ?? 0
            let results = parts[1].map { $0.measure(Constraints(maxW: w, maxH: max(0, maxH - h))) }
            let height = h + (results.map(\.height).max() ?? 0), width = max(w, results.map(\.width).max() ?? 0)
            return layout(min(max(width, base.minW), maxW), min(max(height, minH), maxH)) { _ in
                fields.forEach { $0.place(x: 0, y: 0) }
                results.forEach { $0.place(x: 0, y: h) }
            }
        })
    }
}

private func fullScreenLayout(_ state: SearchBarState, _ back: SearchBarBack, _ inputField: @escaping () -> Void, _ fieldPadding: CGFloat, _ modifier: Modifier, _ collapsedShape: Shape, _ color: Color, _ tonal: CGFloat, _ shadow: CGFloat, _ insets: WindowInsets,
                              _ contained: Bool, _ content: @escaping () -> Void) {
    let open = SearchBarDefaults.fullScreenShape
    let unconsumed = remember { mutableStateOf(WindowInsets()) }, nonTop = unconsumed.value.only([.left, .right, .bottom])
    Layout(modifier.onConsumedWindowInsetsChanged { let left = insets.exclude($0); if unconsumed.untrackedValue != left { unconsumed.value = left } }.consumeWindowInsets(insets), content: {
        morphingSurface(.surface, color, tonal, shadow) {
            if collapsedShape == .circle, open == .rectangle {
                let radius = SearchBarCornerRadius * CGFloat(max(1 - state.progress, back.progress))
                return radius < 0.001 ? .rectangle : .rounded(radius)
            }
            return state.progress < 0.5 ? collapsedShape : open
        }
        Box(Modifier.empty.layoutId(SearchPart.field).padding(nonTop.only(.horizontal).asEdgeInsets).clip(collapsedShape), propagateMinConstraints: true, content: inputField)
        Column(Modifier.empty.layoutId(SearchPart.content).graphicsLayer { g in g.alpha = CGFloat(contained ? state.contentProgress : state.progress) }.padding(nonTop.asEdgeInsets), content: content)
    }) { (scope: MeasureScope, parts: [Measurable], k: Constraints) -> MeasureResult in
        func part(_ p: SearchPart) -> Measurable { parts.first { $0.layoutId == AnyHashable(p) }! }
        let closed = state.collapsed.value, progress = CGFloat(state.progress), raw = CGFloat(state.animatable.value)
        let closedW = closed.width != 0 ? closed.width : PixelGrid.round(SearchBarMinWidth), closedH = closed.height != 0 ? closed.height : PixelGrid.round(SearchBarDefaults.InputFieldHeight)
        let pulled = CGFloat(back.progress)
        let endW = max(PixelGrid.round(k.maxW * SearchBarPredictiveBackMinScale), closedW), endH = max(PixelGrid.round(k.maxH * SearchBarPredictiveBackMinScale), closedH)
        let shrunkW = mix(k.maxW, endW, pulled), shrunkH = mix(k.maxH, endH, pulled)
        let width = contained ? shrunkW : k.constrainWidth(mix(closedW, shrunkW, progress)), height = contained ? shrunkH : k.constrainHeight(mix(closedH, shrunkH, progress))
        let surface = part(.surface).measure(Constraints(minW: width, maxW: width, minH: height, maxH: height))
        let fieldW = max(0, mix(closedW, width - 2 * PixelGrid.round(fieldPadding), raw)), field = part(.field).measure(Constraints(minW: fieldW, maxW: fieldW, minH: closedH, maxH: closedH))
        let vertical = PixelGrid.round(SearchBarVerticalPadding), topPadding = PixelGrid.round(unconsumed.value.top) + (contained ? PixelGrid.round(AppBarWithSearchVerticalPadding) : vertical)
        let top = mix(0, topPadding, min(progress, 1 - pulled)), bottom = contained ? vertical : mix(0, vertical, progress)
        let results = part(.content).measure(Constraints(minW: width, maxW: width, minH: 0, maxH: max(0, height - (field.height + top + bottom))))
        return scope.layout(k.maxW, k.maxH) { _ in
            var endX: CGFloat = 0, endY: CGFloat = 0
            if let last = back.last.value {
                let margin = PixelGrid.round(SearchBarPredictiveBackMinMargin)
                let side = last.swipeEdge == BackEventCompat.EDGE_LEFT ? k.maxW - margin - endW : margin
                endX = min(max(side, closed.maxX - endW), closed.minX)
                if let first = back.first.value {
                    let delta = CGFloat(last.touchY - first.touchY) / PixelGrid.scale
                    let room = min(max(PixelGrid.halved(k.maxH - endH) - margin, 0), PixelGrid.round(SearchBarPredictiveBackMaxOffsetY))
                    endY = min(mix(0, room, abs(delta) / k.maxH) * (delta < 0 ? -1 : delta > 0 ? 1 : 0) + topPadding, closed.minY)
                }
            }
            let offX = mix(0, endX, pulled), x = contained ? offX : mix(closed.minX, offX, progress)
            let centre = closed.midX + (x + width / 2 - closed.midX) * raw
            let offY = mix(0, endY, pulled), y = mix(closed.minY, offY, progress)
            surface.placeWithLayer(x: x, y: contained ? offY : y) { g in if contained { g.alpha = CGFloat(state.progress) } }
            field.place(x: PixelGrid.round(centre - field.width / 2), y: y + top)
            results.place(x: x, y: y + top + field.height + bottom)
        }
    }
}

private final class SearchBarSwipe {
    let first = mutableStateOf(Optional<BackEventCompat>.none), current = mutableStateOf(Optional<BackEventCompat>.none), final = mutableStateOf(Float.nan)
    var isRtl = false
    func reset() { final.value = .nan; first.value = nil; current.value = nil }
}

/// The back gesture over a full screen bar: where it began and where it is. `done` once it has closed the bar.
private final class SearchBarBack {
    let first = mutableStateOf(Optional<BackEventCompat>.none), last = mutableStateOf(Optional<BackEventCompat>.none), done = mutableStateOf(false)
    var progress: Float { last.value.map { PredictiveBack.transform($0.progress) } ?? 0 }
}

private let SearchBarPredictiveBackMinScale: CGFloat = 9 / 10, SearchBarPredictiveBackMinMargin: CGFloat = 8
private let SearchBarPredictiveBackMaxOffsetXRatio: CGFloat = 1 / 20, SearchBarPredictiveBackMaxOffsetY: CGFloat = 24
private let AppBarWithSearchHorizontalPadding: CGFloat = 4, FullScreenExpandedHorizontalPadding: CGFloat = 8, SearchBarIconOffsetX: CGFloat = 4
private let SearchBarCornerRadius = SearchBarDefaults.InputFieldHeight / 2
let SearchBarAsTopBarPadding: CGFloat = 8, AppBarWithSearchVerticalPadding: CGFloat = 4, SearchBarVerticalPadding: CGFloat = 8
let SearchBarMinWidth: CGFloat = 360, SearchBarMaxWidth: CGFloat = 720, DockedExpandedTableMinHeight: CGFloat = 240
private let DockedExpandedTableMaxHeightScreenRatio: CGFloat = 2 / 3, DockedExpandedWithGapTableMaxHeightScreenRatio: CGFloat = 1 / 2
private let AnimationDelayMillis = 100, AnimationExitEasing = CubicBezierEasing(0, 1, 0, 1)
private let AnimationEnterFloatSpec = AnimationSpec.tween(durationMillis: 600, delayMillis: AnimationDelayMillis, easing: CubicBezierEasing(0.05, 0.7, 0.1, 1))
private let AnimationExitFloatSpec = AnimationSpec.tween(durationMillis: 350, delayMillis: AnimationDelayMillis, easing: AnimationExitEasing)
private let AnimationPredictiveBackExitFloatSpec = AnimationSpec.tween(durationMillis: 350, easing: AnimationExitEasing)
private let AnimationForContentFadeInSpec = AnimationSpec.tween(durationMillis: 100, delayMillis: 50, easing: CubicBezierEasing(0.3, 0, 1, 1))
private let AnimationForContentFadeOutSpec = AnimationSpec.tween(durationMillis: 100, easing: CubicBezierEasing(0, 0, 0, 1))
#endif
