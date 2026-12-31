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
// Modified for SwiftMultiplatform: translated to Swift. Left out: the deprecated enterAlwaysScrollBehavior with reverseLayout.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A bar with a title, a navigation icon and actions. Give its `scrollBehavior`'s connection to the content around the
/// list (`Modifier.nestedScroll`) and the bar moves with it.
public func TopAppBar(title: @escaping () -> Void, modifier: Modifier = .empty, navigationIcon: @escaping () -> Void = {},
                      actions: @escaping () -> Void = {}, expandedHeight: CGFloat = TopAppBarDefaults.TopAppBarExpandedHeight,
                      windowInsets: WindowInsets? = nil, colors: TopAppBarColors? = nil, scrollBehavior: TopAppBarScrollBehavior? = nil, contentPadding: EdgeInsets = TopAppBarDefaults.ContentPadding,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: title), modifier, SameClosure(f: navigationIcon), SameClosure(f: actions), expandedHeight, windowInsets as Any, colors as Any, scrollBehavior as Any, contentPadding]) {
        singleRowTopAppBar(modifier, title, nil, .start, navigationIcon, actions, expandedHeight, contentPadding, windowInsets, colors, scrollBehavior, file, line, column)
    }
}

/// The bar with a smaller line under its title. `titleHorizontalAlignment` can put both in the middle.
public func TopAppBar(title: @escaping () -> Void, subtitle: @escaping () -> Void, modifier: Modifier = .empty, navigationIcon: @escaping () -> Void = {},
                      actions: @escaping () -> Void = {}, titleHorizontalAlignment: HAlign = .start, expandedHeight: CGFloat = TopAppBarDefaults.TopAppBarExpandedHeight,
                      windowInsets: WindowInsets? = nil, colors: TopAppBarColors? = nil, scrollBehavior: TopAppBarScrollBehavior? = nil, contentPadding: EdgeInsets = TopAppBarDefaults.ContentPadding,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: title), SameClosure(f: subtitle), modifier, SameClosure(f: navigationIcon), SameClosure(f: actions), titleHorizontalAlignment, expandedHeight, windowInsets as Any, colors as Any, scrollBehavior as Any, contentPadding]) {
        singleRowTopAppBar(modifier, title, subtitle, titleHorizontalAlignment, navigationIcon, actions, expandedHeight, contentPadding, windowInsets, colors, scrollBehavior, file, line, column)
    }
}

/// The title is in the middle of the bar.
public func CenterAlignedTopAppBar(title: @escaping () -> Void, modifier: Modifier = .empty, navigationIcon: @escaping () -> Void = {},
                                   actions: @escaping () -> Void = {}, expandedHeight: CGFloat = TopAppBarDefaults.TopAppBarExpandedHeight,
                                   windowInsets: WindowInsets? = nil, colors: TopAppBarColors? = nil, scrollBehavior: TopAppBarScrollBehavior? = nil, contentPadding: EdgeInsets = TopAppBarDefaults.ContentPadding,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: title), modifier, SameClosure(f: navigationIcon), SameClosure(f: actions), expandedHeight, windowInsets as Any, colors as Any, scrollBehavior as Any, contentPadding]) {
        singleRowTopAppBar(modifier, title, nil, .center, navigationIcon, actions, expandedHeight, contentPadding, windowInsets, colors, scrollBehavior, file, line, column)
    }
}

/// The title has a row of its own under the icons. It moves up between them as the content scrolls.
public func MediumTopAppBar(title: @escaping () -> Void, modifier: Modifier = .empty, navigationIcon: @escaping () -> Void = {}, actions: @escaping () -> Void = {},
                            collapsedHeight: CGFloat = TopAppBarDefaults.MediumAppBarCollapsedHeight, expandedHeight: CGFloat = TopAppBarDefaults.MediumAppBarExpandedHeight,
                            windowInsets: WindowInsets? = nil, colors: TopAppBarColors? = nil, scrollBehavior: TopAppBarScrollBehavior? = nil,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: title), modifier, SameClosure(f: navigationIcon), SameClosure(f: actions), collapsedHeight, expandedHeight, windowInsets as Any, colors as Any, scrollBehavior as Any]) {
        let t = LocalMaterialTypography.current
        twoRowsTopAppBar(modifier, title, AppBarMediumTokens.titleFont(t), MediumTitleBottomPadding, title, AppBarSmallTokens.titleFont(t), nil, TextStyle(), nil, TextStyle(), .start,
                         navigationIcon, actions, collapsedHeight.orDefault(TopAppBarDefaults.MediumAppBarCollapsedHeight), expandedHeight.orDefault(TopAppBarDefaults.MediumAppBarExpandedHeight),
                         windowInsets, colors, scrollBehavior, file, line, column)
    }
}

/// The Expressive medium bar: a bigger title, a second line if there is one.
public func MediumFlexibleTopAppBar(title: @escaping () -> Void, modifier: Modifier = .empty, subtitle: (() -> Void)? = nil, navigationIcon: @escaping () -> Void = {}, actions: @escaping () -> Void = {},
                            titleHorizontalAlignment: HAlign = .start, collapsedHeight: CGFloat = TopAppBarDefaults.MediumAppBarCollapsedHeight, expandedHeight: CGFloat? = nil,
                            windowInsets: WindowInsets? = nil, colors: TopAppBarColors? = nil, scrollBehavior: TopAppBarScrollBehavior? = nil,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: title), modifier, SameClosure(f: subtitle), SameClosure(f: navigationIcon), SameClosure(f: actions), titleHorizontalAlignment, collapsedHeight, expandedHeight as Any, windowInsets as Any, colors as Any, scrollBehavior as Any]) {
        let t = LocalMaterialTypography.current
        twoRowsTopAppBar(modifier, title, AppBarMediumFlexibleTokens.titleFont(t), MediumTitleBottomPadding, title, AppBarSmallTokens.titleFont(t), subtitle ?? {}, AppBarMediumFlexibleTokens.subtitleFont(t), subtitle ?? {}, AppBarSmallTokens.subtitleFont(t), titleHorizontalAlignment,
                         navigationIcon, actions, collapsedHeight.orDefault(TopAppBarDefaults.MediumAppBarCollapsedHeight), expandedHeight.given ?? (subtitle != nil ? TopAppBarDefaults.MediumFlexibleAppBarWithSubtitleExpandedHeight : TopAppBarDefaults.MediumFlexibleAppBarWithoutSubtitleExpandedHeight),
                         windowInsets, colors, scrollBehavior, file, line, column)
    }
}

/// Like the medium bar with a higher second row.
public func LargeTopAppBar(title: @escaping () -> Void, modifier: Modifier = .empty, navigationIcon: @escaping () -> Void = {}, actions: @escaping () -> Void = {},
                            collapsedHeight: CGFloat = TopAppBarDefaults.LargeAppBarCollapsedHeight, expandedHeight: CGFloat = TopAppBarDefaults.LargeAppBarExpandedHeight,
                            windowInsets: WindowInsets? = nil, colors: TopAppBarColors? = nil, scrollBehavior: TopAppBarScrollBehavior? = nil,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: title), modifier, SameClosure(f: navigationIcon), SameClosure(f: actions), collapsedHeight, expandedHeight, windowInsets as Any, colors as Any, scrollBehavior as Any]) {
        let t = LocalMaterialTypography.current
        twoRowsTopAppBar(modifier, title, AppBarLargeTokens.titleFont(t), LargeTitleBottomPadding, title, AppBarSmallTokens.titleFont(t), nil, TextStyle(), nil, TextStyle(), .start,
                         navigationIcon, actions, collapsedHeight.orDefault(TopAppBarDefaults.LargeAppBarCollapsedHeight), expandedHeight.orDefault(TopAppBarDefaults.LargeAppBarExpandedHeight),
                         windowInsets, colors, scrollBehavior, file, line, column)
    }
}

/// The Expressive large bar: a bigger title, a second line if there is one.
public func LargeFlexibleTopAppBar(title: @escaping () -> Void, modifier: Modifier = .empty, subtitle: (() -> Void)? = nil, navigationIcon: @escaping () -> Void = {}, actions: @escaping () -> Void = {},
                            titleHorizontalAlignment: HAlign = .start, collapsedHeight: CGFloat = TopAppBarDefaults.LargeAppBarCollapsedHeight, expandedHeight: CGFloat? = nil,
                            windowInsets: WindowInsets? = nil, colors: TopAppBarColors? = nil, scrollBehavior: TopAppBarScrollBehavior? = nil,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: title), modifier, SameClosure(f: subtitle), SameClosure(f: navigationIcon), SameClosure(f: actions), titleHorizontalAlignment, collapsedHeight, expandedHeight as Any, windowInsets as Any, colors as Any, scrollBehavior as Any]) {
        let t = LocalMaterialTypography.current
        twoRowsTopAppBar(modifier, title, AppBarLargeFlexibleTokens.titleFont(t), LargeTitleBottomPadding, title, AppBarSmallTokens.titleFont(t), subtitle ?? {}, AppBarLargeFlexibleTokens.subtitleFont(t), subtitle ?? {}, AppBarSmallTokens.subtitleFont(t), titleHorizontalAlignment,
                         navigationIcon, actions, collapsedHeight.orDefault(TopAppBarDefaults.LargeAppBarCollapsedHeight), expandedHeight.given ?? (subtitle != nil ? TopAppBarDefaults.LargeFlexibleAppBarWithSubtitleExpandedHeight : TopAppBarDefaults.LargeFlexibleAppBarWithoutSubtitleExpandedHeight),
                         windowInsets, colors, scrollBehavior, file, line, column)
    }
}

/// Two rows of your own: `title` and `subtitle` get true for the open bar's row, false for the row that stays.
public func TwoRowsTopAppBar(title: @escaping (Bool) -> Void, modifier: Modifier = .empty, subtitle: ((Bool) -> Void)? = nil, navigationIcon: @escaping () -> Void = {}, actions: @escaping () -> Void = {},
                             titleHorizontalAlignment: HAlign = .start, collapsedHeight: CGFloat? = nil, expandedHeight: CGFloat? = nil,
                             windowInsets: WindowInsets? = nil, colors: TopAppBarColors? = nil, scrollBehavior: TopAppBarScrollBehavior? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameFunction(title), modifier, SameFunction(subtitle), SameClosure(f: navigationIcon), SameClosure(f: actions), titleHorizontalAlignment, collapsedHeight as Any, expandedHeight as Any, windowInsets as Any, colors as Any, scrollBehavior as Any]) {
        let t = LocalMaterialTypography.current
        twoRowsTopAppBar(modifier, { title(true) }, AppBarMediumFlexibleTokens.titleFont(t), 0, { title(false) }, AppBarSmallTokens.titleFont(t),
                         { subtitle?(true) }, AppBarMediumFlexibleTokens.subtitleFont(t), { subtitle?(false) }, AppBarSmallTokens.subtitleFont(t), titleHorizontalAlignment,
                         navigationIcon, actions, collapsedHeight.given ?? TopAppBarDefaults.MediumAppBarCollapsedHeight,
                         expandedHeight.given ?? (subtitle != nil ? TopAppBarDefaults.MediumFlexibleAppBarWithSubtitleExpandedHeight : TopAppBarDefaults.MediumFlexibleAppBarWithoutSubtitleExpandedHeight),
                         windowInsets, colors, scrollBehavior, file, line, column)
    }
}

/// A bar at the bottom with actions and, at its end, a floating button.
public func BottomAppBar(actions: @escaping () -> Void, modifier: Modifier = .empty, floatingActionButton: (() -> Void)? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
                         tonalElevation: CGFloat = BottomAppBarDefaults.ContainerElevation, contentPadding: EdgeInsets = BottomAppBarDefaults.ContentPadding, windowInsets: WindowInsets? = nil,
                         scrollBehavior: BottomAppBarScrollBehavior? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: actions), modifier, SameClosure(f: floatingActionButton), containerColor as Any, contentColor as Any, tonalElevation, contentPadding, windowInsets as Any, scrollBehavior as Any]) {
        BottomAppBar(modifier: modifier, containerColor: containerColor, contentColor: contentColor, tonalElevation: tonalElevation, contentPadding: contentPadding, windowInsets: windowInsets,
                     scrollBehavior: scrollBehavior, file: file, line: line, column: column) {
            Row(Modifier.empty.weight(1), verticalAlignment: .center, content: actions)
            if let floatingActionButton {
                Box(Modifier.empty.fillMaxHeight().padding(top: FABVerticalPadding, end: FABHorizontalPadding), contentAlignment: .topStart, content: floatingActionButton)
            }
        }
    }
}

/// A bar at the bottom with a row of anything.
public func BottomAppBar(modifier: Modifier = .empty, containerColor: Color? = nil, contentColor: Color? = nil, tonalElevation: CGFloat = BottomAppBarDefaults.ContainerElevation,
                         contentPadding: EdgeInsets = BottomAppBarDefaults.ContentPadding, windowInsets: WindowInsets? = nil, scrollBehavior: BottomAppBarScrollBehavior? = nil,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, containerColor as Any, contentColor as Any, tonalElevation, contentPadding, windowInsets as Any, scrollBehavior as Any, SameClosure(f: content)]) {
        bottomAppBarLayout(BottomAppBarTokens.containerHeight, .start, modifier, containerColor, contentColor, tonalElevation, contentPadding, windowInsets, scrollBehavior, file, line, column, content)
    }
}

/// The Expressive bottom bar: lower, with its items spread out.
public func FlexibleBottomAppBar(modifier: Modifier = .empty, containerColor: Color? = nil, contentColor: Color? = nil, contentPadding: EdgeInsets = BottomAppBarDefaults.FlexibleContentPadding,
                                 horizontalArrangement: Arrangement = BottomAppBarDefaults.FlexibleHorizontalArrangement, expandedHeight: CGFloat = BottomAppBarDefaults.FlexibleBottomAppBarHeight,
                                 windowInsets: WindowInsets? = nil, scrollBehavior: BottomAppBarScrollBehavior? = nil,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, containerColor as Any, contentColor as Any, contentPadding, horizontalArrangement, expandedHeight, windowInsets as Any, scrollBehavior as Any, SameClosure(f: content)]) {
        bottomAppBarLayout(expandedHeight.isFinite && expandedHeight > 0 ? expandedHeight : BottomAppBarDefaults.FlexibleBottomAppBarHeight, horizontalArrangement, modifier, containerColor, contentColor,
                           ElevationTokens.level0, contentPadding, windowInsets, scrollBehavior, file, line, column, content)
    }
}

private func bottomAppBarLayout(_ containerHeight: CGFloat, _ arrangement: Arrangement, _ modifier: Modifier, _ containerColor: Color?, _ contentColor: Color?, _ tonalElevation: CGFloat, _ contentPadding: EdgeInsets,
                                _ windowInsets: WindowInsets?, _ scrollBehavior: BottomAppBarScrollBehavior?, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let color = containerColor ?? BottomAppBarDefaults.containerColor, insets = windowInsets ?? BottomAppBarDefaults.windowInsets
    // With TalkBack the bar stays.
    let active = LocalAccessibilityManager.current.isVoiceOverRunning ? nil : scrollBehavior
    var drag = Modifier.empty
    if let b = active, !b.isPinned {
        drag = drag.draggable(rememberDraggableState(file: file, line: line, column: column) { b.state.heightOffset -= $0 }, orientation: .vertical,
            onDragStopped: { v in Task { @MainActor in _ = await settleAppBarBottom(b.state, v, b.flingAnimationSpec, b.snapAnimationSpec) } }, file: file, line: line, column: column)
    }
    let m = modifier.layout(file: file, line: line, column: column) { measurable, constraints in
        let p = measurable.measure(constraints)
        active?.state.heightOffsetLimit = -p.height
        return SwiftMultiplatform.layout(p.width, PixelGrid.round(max(0, p.height + (active?.state.heightOffset ?? 0)))) { _ in p.place(x: 0, y: 0) }
    }
    Surface(m.then(drag), shape: BottomAppBarTokens.containerShape(LocalMaterialShapes.current), color: color, contentColor: contentColor ?? contentColorFor(color), tonalElevation: tonalElevation, file: file, line: line, column: column) {
        Row(Modifier.empty.fillMaxWidth().windowInsetsPadding(insets).height(containerHeight).paddingRelative(contentPadding), horizontalArrangement: arrangement, verticalAlignment: .center, content: content)
    }
}

private func topBarDrag(_ behavior: TopAppBarScrollBehavior?, _ file: StaticString, _ line: UInt, _ column: UInt) -> Modifier {
    guard let b = behavior, !b.isPinned else { return .empty }
    return Modifier.empty.draggable(rememberDraggableState(file: file, line: line, column: column) { b.state.heightOffset += $0 }, orientation: .vertical,
        onDragStopped: { v in Task { @MainActor in _ = await settleAppBar(b.state, v, b.flingAnimationSpec, b.snapAnimationSpec) } }, file: file, line: line, column: column)
}

// An unspecified or infinite height means the default one.
private extension CGFloat { func orDefault(_ own: CGFloat) -> CGFloat { isFinite ? self : own } }
private extension Optional where Wrapped == CGFloat { var given: CGFloat? { flatMap { $0.isFinite ? $0 : nil } } }

private func singleRowTopAppBar(_ modifier: Modifier, _ title: @escaping () -> Void, _ subtitle: (() -> Void)?, _ alignment: HAlign, _ navigationIcon: @escaping () -> Void, _ actions: @escaping () -> Void,
                                _ expandedHeight: CGFloat, _ contentPadding: EdgeInsets, _ windowInsets: WindowInsets?, _ colors: TopAppBarColors?, _ scrollBehavior: TopAppBarScrollBehavior?,
                                _ file: StaticString, _ line: UInt, _ column: UInt) {
    let expandedHeight = expandedHeight.isFinite ? expandedHeight : TopAppBarDefaults.TopAppBarExpandedHeight
    let colors = colors ?? TopAppBarDefaults.topAppBarColors(), insets = windowInsets ?? TopAppBarDefaults.windowInsets, t = LocalMaterialTypography.current
    // Material changes the colour at once when something is under the bar; the animation makes it a fade.
    let overlapping = remember(scrollBehavior.map { ObjectIdentifier($0) }, file: file, line: line, column: column) {
        derivedStateOf { (scrollBehavior?.state.overlappedFraction ?? 0) > 0.01 }
    }
    let container = animateValueAsState(colors.containerColor(overlapping.value ? 1 : 0), converter: .color, animationSpec: MotionSchemeKeyTokens.defaultEffects, file: file, line: line, column: column)
    let drag = topBarDrag(scrollBehavior, file, line, column)
    // Read while drawing: the fade recomposes nothing.
    Box(modifier.then(drag).drawBehind { $0.drawRect(container.value) }.semantics { $0.isTraversalGroup = true }.pointerInput(true) { _ in },
        file: file, line: line, column: column) {
        TopAppBarLayout(
            modifier: Modifier.empty.windowInsetsPadding(insets).clipToBounds().adjustHeightOffsetLimit(scrollBehavior),
            scrolledOffset: { scrollBehavior?.state.heightOffset ?? 0 }, colors: colors, title: title, titleStyle: AppBarSmallTokens.titleFont(t), subtitle: subtitle, subtitleStyle: AppBarSmallTokens.subtitleFont(t),
            titleAlpha: nil, bottomTitle: false, alignment: alignment, titleBottomPadding: 0, hideTitleSemantics: false,
            navigationIcon: navigationIcon, actions: actions, height: expandedHeight, contentPadding: contentPadding)
    }
}

private func twoRowsTopAppBar(_ modifier: Modifier, _ title: @escaping () -> Void, _ titleStyle: TextStyle, _ titleBottomPadding: CGFloat, _ smallTitle: @escaping () -> Void, _ smallTitleStyle: TextStyle,
                              _ subtitle: (() -> Void)?, _ subtitleStyle: TextStyle, _ smallSubtitle: (() -> Void)?, _ smallSubtitleStyle: TextStyle, _ alignment: HAlign,
                              _ navigationIcon: @escaping () -> Void, _ actions: @escaping () -> Void, _ collapsedHeight: CGFloat, _ expandedHeight: CGFloat,
                              _ windowInsets: WindowInsets?, _ colors: TopAppBarColors?, _ scrollBehavior: TopAppBarScrollBehavior?, _ file: StaticString, _ line: UInt, _ column: UInt) {
    precondition(expandedHeight >= collapsedHeight, "The expandedHeight is expected to be greater or equal to the collapsedHeight")
    let colors = colors ?? TopAppBarDefaults.topAppBarColors(), insets = windowInsets ?? TopAppBarDefaults.windowInsets
    // The colour follows the finger here, without a spring of its own.
    let fraction = { Float(scrollBehavior?.state.collapsedFraction ?? 0) }
    let hideTop = remember(scrollBehavior.map { ObjectIdentifier($0) }, file: file, line: line, column: column) { derivedStateOf { fraction() < 0.5 } }
    let drag = topBarDrag(scrollBehavior, file, line, column)
    Box(modifier.then(drag).drawBehind { $0.drawRect(colors.containerColor(fraction())) }.semantics { $0.isTraversalGroup = true }.pointerInput(true) { _ in },
        file: file, line: line, column: column) {
        Column {
            TopAppBarLayout(
                modifier: Modifier.empty.windowInsetsPadding(insets).clipToBounds(),
                scrolledOffset: { 0 }, colors: colors, title: smallTitle, titleStyle: smallTitleStyle, subtitle: smallSubtitle, subtitleStyle: smallSubtitleStyle,
                titleAlpha: { TopTitleAlphaEasing.transform(fraction()) }, bottomTitle: false, alignment: alignment, titleBottomPadding: 0, hideTitleSemantics: hideTop.value,
                navigationIcon: navigationIcon, actions: actions, height: collapsedHeight, contentPadding: TopAppBarDefaults.ContentPadding)
            TopAppBarLayout(
                modifier: Modifier.empty.windowInsetsPadding(insets.only(.horizontal)).clipToBounds().adjustHeightOffsetLimit(scrollBehavior),
                scrolledOffset: { scrollBehavior?.state.heightOffset ?? 0 }, colors: colors, title: title, titleStyle: titleStyle, subtitle: subtitle, subtitleStyle: subtitleStyle,
                titleAlpha: { 1 - fraction() }, bottomTitle: true, alignment: alignment, titleBottomPadding: PixelGrid.round(titleBottomPadding), hideTitleSemantics: !hideTop.value,
                navigationIcon: {}, actions: {}, height: expandedHeight - collapsedHeight, contentPadding: TopAppBarDefaults.ContentPadding)
        }
    }
}

private extension Modifier {
    /// The offset limit hides the whole bar.
    __consuming func adjustHeightOffsetLimit(_ b: TopAppBarScrollBehavior?) -> Modifier {
        guard let state = b?.state else { return self }
        return onSizeChanged { state.heightOffsetLimit = -($0.height - state.heightOffset) }
    }
}

private func TopAppBarLayout(modifier: Modifier, scrolledOffset: @escaping () -> CGFloat, colors: TopAppBarColors, title: @escaping () -> Void, titleStyle: TextStyle,
                             subtitle: (() -> Void)?, subtitleStyle: TextStyle, titleAlpha: (() -> Float)?, bottomTitle: Bool, alignment: HAlign, titleBottomPadding: CGFloat, hideTitleSemantics: Bool,
                             navigationIcon: @escaping () -> Void, actions: @escaping () -> Void, height: CGFloat, contentPadding: EdgeInsets) {
    Layout(modifier, measurePolicy: TopAppBarMeasurePolicy(scrolledOffset: scrolledOffset, bottomTitle: bottomTitle, alignment: alignment, titleBottomPadding: titleBottomPadding, height: height, contentPadding: contentPadding)) {
        Box(Modifier.empty.layoutId("navigationIcon").padding(start: TopAppBarHorizontalPadding)) {
            CompositionLocalProvider(LocalContentColor.provides(colors.navigationIconContentColor), content: navigationIcon)
        }
        var m = Modifier.empty.layoutId("title").padding(horizontal: TopAppBarHorizontalPadding)
        if hideTitleSemantics { m = m.clearAndSetSemantics { _ in } } else if subtitle != nil { m = m.semantics { $0.isTraversalGroup = true } }
        if let titleAlpha { m = m.graphicsLayer { g in g.alpha = CGFloat(titleAlpha()) } }
        if let subtitle {
            Column(m, horizontalAlignment: alignment) {
                ProvideContentColorTextStyle(colors.titleContentColor, titleStyle, content: title)
                ProvideContentColorTextStyle(colors.subtitleContentColor, subtitleStyle, content: subtitle)
            }
        } else {
            Box(m) { ProvideContentColorTextStyle(colors.titleContentColor, titleStyle, content: title) }
        }
        Box(Modifier.empty.layoutId("actionIcons").padding(end: TopAppBarHorizontalPadding)) {
            CompositionLocalProvider(LocalContentColor.provides(colors.actionIconContentColor)) {
                Row(horizontalArrangement: .end, verticalAlignment: .center) { actions() }
            }
        }
    }
}

private struct TopAppBarMeasurePolicy: MeasurePolicy {
    let scrolledOffset: () -> CGFloat, bottomTitle: Bool, alignment: HAlign, titleBottomPadding: CGFloat, height: CGFloat, contentPadding: EdgeInsets

    func measure(_ scope: MeasureScope, _ measurables: [Measurable], _ constraints: Constraints) -> MeasureResult {
        func measured(_ id: String, _ maxW: CGFloat? = nil) -> Placeable {
            var c = constraints; c.minW = 0; if let maxW { c.maxW = maxW }
            return measurables.first { $0.layoutId == AnyHashable(id) }!.measure(c)
        }
        let icon = measured("navigationIcon"), actions = measured("actionIcons"), rtl = scope.layoutDirection == .rtl
        let startPad = PixelGrid.round(contentPadding.left), endPad = PixelGrid.round(contentPadding.right)
        let topPad = PixelGrid.round(contentPadding.top), bottomPad = PixelGrid.round(contentPadding.bottom), width = constraints.maxW
        let start = max(PixelGrid.round(TopAppBarTitleInset), icon.width)
        let title = measured("title", width.isFinite ? max(0, width - start - actions.width - startPad - endPad) : .infinity), baseline = title[LastBaseline] ?? 0
        let offset = scrolledOffset(), full = max(PixelGrid.round(height), title.height) + topPad + bottomPad
        let h = constraints.maxH.isFinite ? max(0, full + PixelGrid.round(offset.isNaN ? 0 : offset)) : full
        let inner = h + topPad - bottomPad
        return scope.layout(width, h) { _ in
            icon.placeRelative(x: startPad, y: PixelGrid.halved(inner - icon.height))
            // In the middle of the whole bar, unless an icon is in the way.
            var x = alignment.offset(width - title.width)
            if x < start { x += startPad + (start - x) }
            else if x + title.width > width - actions.width { x += startPad + (width - actions.width - (x + title.width)) }
            var y = PixelGrid.halved(inner - title.height)
            if bottomTitle {
                y = inner - title.height
                if titleBottomPadding != 0 {
                    // The padding is to the last line of text, less if the title would not fit.
                    let fromBottom = titleBottomPadding - (title.height - baseline), over = fromBottom + title.height - full
                    y -= max(0, over > 0 ? fromBottom - over : fromBottom)
                }
            }
            title.placeRelative(x: x, y: y)
            actions.placeRelative(x: width - actions.width - endPad, y: PixelGrid.halved(inner - actions.height))
        }
    }
    func minIntrinsicWidth(_ m: [Measurable], _ height: CGFloat) -> CGFloat? { m.reduce(0) { $0 + $1.minIntrinsicWidth(height) } }
    func maxIntrinsicWidth(_ m: [Measurable], _ height: CGFloat) -> CGFloat? { m.reduce(0) { $0 + $1.maxIntrinsicWidth(height) } }
    func minIntrinsicHeight(_ m: [Measurable], _ width: CGFloat) -> CGFloat? { m.reduce(height) { max($0, $1.minIntrinsicHeight(width)) } }
    func maxIntrinsicHeight(_ m: [Measurable], _ width: CGFloat) -> CGFloat? { m.reduce(height) { max($0, $1.maxIntrinsicHeight(width)) } }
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
    public static let TopAppBarExpandedHeight = AppBarSmallTokens.containerHeight, MediumAppBarCollapsedHeight = AppBarSmallTokens.containerHeight, LargeAppBarCollapsedHeight = AppBarSmallTokens.containerHeight
    public static let MediumAppBarExpandedHeight = AppBarMediumTokens.containerHeight, LargeAppBarExpandedHeight = AppBarLargeTokens.containerHeight
    public static let MediumFlexibleAppBarWithoutSubtitleExpandedHeight = AppBarMediumFlexibleTokens.containerHeight, MediumFlexibleAppBarWithSubtitleExpandedHeight = AppBarMediumFlexibleTokens.largeContainerHeight
    public static let LargeFlexibleAppBarWithoutSubtitleExpandedHeight = AppBarLargeFlexibleTokens.containerHeight, LargeFlexibleAppBarWithSubtitleExpandedHeight = AppBarLargeFlexibleTokens.largeContainerHeight
    public static let ContentPadding = EdgeInsets()
    public static var windowInsets: WindowInsets { WindowInsets.systemBarsForVisualComponents.only([.left, .right, .top]) }
    public static let flingAnimationSpec: DecayAnimationSpec = splineBasedDecay()
    public static var snapAnimationSpec: AnimationSpec { MotionSchemeKeyTokens.defaultEffects }

    public static func topAppBarColors(containerColor: Color? = nil, scrolledContainerColor: Color? = nil, navigationIconContentColor: Color? = nil,
                                       titleContentColor: Color? = nil, actionIconContentColor: Color? = nil, subtitleContentColor: Color? = nil) -> TopAppBarColors {
        let c = LocalMaterialColorScheme.current
        return TopAppBarColors(containerColor: containerColor ?? AppBarTokens.containerColor(c),
                               scrolledContainerColor: scrolledContainerColor ?? AppBarTokens.onScrollContainerColor(c),
                               navigationIconContentColor: navigationIconContentColor ?? AppBarTokens.leadingIconColor(c),
                               titleContentColor: titleContentColor ?? AppBarTokens.titleColor(c),
                               actionIconContentColor: actionIconContentColor ?? AppBarTokens.trailingIconColor(c),
                               subtitleContentColor: subtitleContentColor ?? AppBarTokens.subtitleColor(c))
    }

    /// Stays; only its colour changes when content is under it.
    public static func pinnedScrollBehavior(_ state: TopAppBarState? = nil, canScroll: @escaping () -> Bool = { true }, isScrollingContentAtStart: (() -> Bool)? = nil,
                                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TopAppBarScrollBehavior {
        let own = rememberTopAppBarState(file: file, line: line, column: column), s = state ?? own
        if let isScrollingContentAtStart { s.isScrollingContentAtStart = isScrollingContentAtStart }
        return remember(ObjectIdentifier(s), file: file, line: line, column: column) { PinnedScrollBehavior(s, canScroll) }.with(canScroll)
    }
    /// The same, knowing from `scrollableState` whether the content is at its start.
    public static func pinnedScrollBehavior(scrollableState: ScrollableState, _ state: TopAppBarState? = nil, canScroll: @escaping () -> Bool = { true },
                                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TopAppBarScrollBehavior {
        pinnedScrollBehavior(state, canScroll: canScroll, isScrollingContentAtStart: { !scrollableState.canScrollBackward }, file: file, line: line, column: column)
    }
    public static func enterAlwaysScrollBehavior(scrollableState: ScrollableState, _ state: TopAppBarState? = nil, canScroll: @escaping () -> Bool = { true }, snapAnimationSpec: AnimationSpec? = TopAppBarDefaults.snapAnimationSpec,
                                                 flingAnimationSpec: DecayAnimationSpec? = TopAppBarDefaults.flingAnimationSpec, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TopAppBarScrollBehavior {
        enterAlwaysScrollBehavior(state, canScroll: canScroll, snapAnimationSpec: snapAnimationSpec, flingAnimationSpec: flingAnimationSpec, isScrollingContentAtStart: { !scrollableState.canScrollBackward },
                                  file: file, line: line, column: column)
    }
    /// Leaves as the content goes up, comes back as soon as it goes down.
    public static func enterAlwaysScrollBehavior(_ state: TopAppBarState? = nil, canScroll: @escaping () -> Bool = { true }, snapAnimationSpec: AnimationSpec? = TopAppBarDefaults.snapAnimationSpec, flingAnimationSpec: DecayAnimationSpec? = TopAppBarDefaults.flingAnimationSpec, isScrollingContentAtStart: (() -> Bool)? = nil,
                                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TopAppBarScrollBehavior {
        let own = rememberTopAppBarState(file: file, line: line, column: column), s = state ?? own
        if let isScrollingContentAtStart { s.isScrollingContentAtStart = isScrollingContentAtStart }
        return remember(ObjectIdentifier(s), file: file, line: line, column: column) { EnterAlwaysScrollBehavior(s, canScroll, snapAnimationSpec, flingAnimationSpec) }.with(canScroll, snapAnimationSpec, flingAnimationSpec)
    }
    /// Leaves as the content goes up, comes back when the content is at its top again.
    public static func exitUntilCollapsedScrollBehavior(_ state: TopAppBarState? = nil, canScroll: @escaping () -> Bool = { true }, snapAnimationSpec: AnimationSpec? = TopAppBarDefaults.snapAnimationSpec, flingAnimationSpec: DecayAnimationSpec? = TopAppBarDefaults.flingAnimationSpec,
                                                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TopAppBarScrollBehavior {
        let own = rememberTopAppBarState(file: file, line: line, column: column), s = state ?? own
        return remember(ObjectIdentifier(s), file: file, line: line, column: column) { ExitUntilCollapsedScrollBehavior(s, canScroll, snapAnimationSpec, flingAnimationSpec) }.with(canScroll, snapAnimationSpec, flingAnimationSpec)
    }
}

public func rememberTopAppBarState(initialHeightOffsetLimit: CGFloat = -.greatestFiniteMagnitude, initialHeightOffset: CGFloat = 0, initialContentOffset: CGFloat = 0,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> TopAppBarState {
    rememberSaveable(saver: Saver<TopAppBarState, [Double]>(
        save: { [Double($0.heightOffsetLimit), Double($0.heightOffset), Double($0.contentOffset)] },
        restore: { TopAppBarState(heightOffsetLimit: CGFloat($0[0]), heightOffset: CGFloat($0[1]), contentOffset: CGFloat($0[2])) }),
        file: file, line: line, column: column) { TopAppBarState(heightOffsetLimit: initialHeightOffsetLimit, heightOffset: initialHeightOffset, contentOffset: initialContentOffset) }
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
    /// False for a list that was already scrolled when the bar came.
    var isScrollingContentAtStart: () -> Bool = { true }
    /// How much of the bar has content under it.
    public var overlappedFraction: CGFloat {
        if !isScrollingContentAtStart(), contentOffset == 0 { return 1 }
        guard heightOffsetLimit != 0 else { return 0 }
        return 1 - min(max(heightOffsetLimit + abs(contentOffset), heightOffsetLimit), 0) / heightOffsetLimit
    }
}

public struct TopAppBarColors: Equatable {
    public var containerColor: Color, scrolledContainerColor: Color, navigationIconContentColor: Color, titleContentColor: Color, actionIconContentColor: Color, subtitleContentColor: Color
    func containerColor(_ fraction: Float) -> Color { lerp(containerColor, scrolledContainerColor, FastOutLinearInEasing.transform(fraction)) }
}

private final class PinnedScrollBehavior: TopAppBarScrollBehavior, NestedScrollConnection {
    let state: TopAppBarState; var canScroll: () -> Bool
    func with(_ canScroll: @escaping () -> Bool) -> Self { self.canScroll = canScroll; return self }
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
    let state: TopAppBarState; var canScroll: () -> Bool
    /// Those of the last composition: the original makes a new behavior when they change.
    func with(_ canScroll: @escaping () -> Bool, _ snap: AnimationSpec?, _ fling: DecayAnimationSpec?) -> Self { self.canScroll = canScroll; snapAnimationSpec = snap; flingAnimationSpec = fling; return self }
    let isPinned = false
    private(set) var snapAnimationSpec: AnimationSpec?, flingAnimationSpec: DecayAnimationSpec?
    var nestedScrollConnection: NestedScrollConnection { self }
    init(_ s: TopAppBarState, _ canScroll: @escaping () -> Bool, _ snap: AnimationSpec?, _ fling: DecayAnimationSpec?) { state = s; self.canScroll = canScroll; snapAnimationSpec = snap; flingAnimationSpec = fling }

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
    let state: TopAppBarState; var canScroll: () -> Bool
    /// Those of the last composition: the original makes a new behavior when they change.
    func with(_ canScroll: @escaping () -> Bool, _ snap: AnimationSpec?, _ fling: DecayAnimationSpec?) -> Self { self.canScroll = canScroll; snapAnimationSpec = snap; flingAnimationSpec = fling; return self }
    let isPinned = false
    private(set) var snapAnimationSpec: AnimationSpec?, flingAnimationSpec: DecayAnimationSpec?
    var nestedScrollConnection: NestedScrollConnection { self }
    init(_ s: TopAppBarState, _ canScroll: @escaping () -> Bool, _ snap: AnimationSpec?, _ fling: DecayAnimationSpec?) { state = s; self.canScroll = canScroll; snapAnimationSpec = snap; flingAnimationSpec = fling }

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
private func settleAppBar<S: AppBarHeightState>(_ state: S, _ velocity: CGFloat, _ fling: DecayAnimationSpec?, _ snap: AnimationSpec?) async -> Velocity {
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

/// What the top and the bottom bar's states share.
private protocol AppBarHeightState: AnyObject {
    var heightOffset: CGFloat { get set }
    var heightOffsetLimit: CGFloat { get set }
    var collapsedFraction: CGFloat { get }
}
extension TopAppBarState: AppBarHeightState {}
extension BottomAppBarState: AppBarHeightState {}

@MainActor
private func settleAppBarBottom(_ state: BottomAppBarState, _ velocity: CGFloat, _ fling: DecayAnimationSpec?, _ snap: AnimationSpec?) async -> Velocity { await settleAppBar(state, velocity, fling, snap) }

/// How a bottom app bar follows the content above it.
public protocol BottomAppBarScrollBehavior: AnyObject {
    var state: BottomAppBarState { get }
    var isPinned: Bool { get }
    var snapAnimationSpec: AnimationSpec? { get }
    var flingAnimationSpec: DecayAnimationSpec? { get }
    var nestedScrollConnection: NestedScrollConnection { get }
}

public enum BottomAppBarDefaults {
    public static var containerColor: Color { BottomAppBarTokens.containerColor(LocalMaterialColorScheme.current) }
    public static let ContainerElevation: CGFloat = 0
    public static let ContentPadding = EdgeInsets(left: BottomAppBarHorizontalPadding, top: BottomAppBarVerticalPadding, right: BottomAppBarHorizontalPadding)
    public static var windowInsets: WindowInsets { WindowInsets.systemBarsForVisualComponents.only([.left, .right, .bottom]) }
    public static var bottomAppBarFabColor: Color { FabSecondaryContainerTokens.containerColor(LocalMaterialColorScheme.current) }
    public static let FlexibleContentPadding = EdgeInsets(left: DockedToolbarTokens.containerLeadingSpace, right: DockedToolbarTokens.containerTrailingSpace)
    public static let FlexibleBottomAppBarHeight = DockedToolbarTokens.containerHeight
    public static let FlexibleHorizontalArrangement = Arrangement.spaceBetween
    /// For a few items that should stay together in the middle.
    public static let FlexibleFixedHorizontalArrangement = Arrangement.spacedBy(DockedToolbarTokens.containerMaxSpacing, alignment: HAlign.center)
    public static var snapAnimationSpec: AnimationSpec { MotionSchemeKeyTokens.fastSpatial }
    public static let flingAnimationSpec: DecayAnimationSpec = splineBasedDecay()

    /// Leaves as the content goes up, comes back as soon as it goes down.
    public static func exitAlwaysScrollBehavior(_ state: BottomAppBarState? = nil, canScroll: @escaping () -> Bool = { true }, snapAnimationSpec: AnimationSpec? = BottomAppBarDefaults.snapAnimationSpec,
                                                flingAnimationSpec: DecayAnimationSpec? = BottomAppBarDefaults.flingAnimationSpec,
                                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> BottomAppBarScrollBehavior {
        let own = rememberBottomAppBarState(file: file, line: line, column: column), s = state ?? own
        return remember(ObjectIdentifier(s), file: file, line: line, column: column) { ExitAlwaysScrollBehavior(s, canScroll, snapAnimationSpec, flingAnimationSpec) }.with(canScroll, snapAnimationSpec, flingAnimationSpec)
    }
}

public func rememberBottomAppBarState(initialHeightOffsetLimit: CGFloat = -.greatestFiniteMagnitude, initialHeightOffset: CGFloat = 0, initialContentOffset: CGFloat = 0,
                                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> BottomAppBarState {
    rememberSaveable(saver: Saver<BottomAppBarState, [Double]>(
        save: { [Double($0.heightOffsetLimit), Double($0.heightOffset), Double($0.contentOffset)] },
        restore: { BottomAppBarState(heightOffsetLimit: CGFloat($0[0]), heightOffset: CGFloat($0[1]), contentOffset: CGFloat($0[2])) }),
        file: file, line: line, column: column) { BottomAppBarState(heightOffsetLimit: initialHeightOffsetLimit, heightOffset: initialHeightOffset, contentOffset: initialContentOffset) }
}

public final class BottomAppBarState {
    private let limit: MutableState<CGFloat>, height: MutableState<CGFloat>, content: MutableState<CGFloat>
    public init(heightOffsetLimit: CGFloat = -.greatestFiniteMagnitude, heightOffset: CGFloat = 0, contentOffset: CGFloat = 0) {
        limit = mutableStateOf(heightOffsetLimit); height = mutableStateOf(heightOffset); content = mutableStateOf(contentOffset)
    }
    /// How far the bar can go down, as a negative number.
    public var heightOffsetLimit: CGFloat { get { limit.value } set { if limit.untrackedValue != newValue { limit.value = newValue } } }
    public var heightOffset: CGFloat { get { height.value } set { height.value = min(max(newValue, heightOffsetLimit), 0) } }
    public var contentOffset: CGFloat { get { content.value } set { content.value = newValue } }
    /// 0 fully shown, 1 fully collapsed.
    public var collapsedFraction: CGFloat { heightOffsetLimit != 0 ? heightOffset / heightOffsetLimit : 0 }
}

private final class ExitAlwaysScrollBehavior: BottomAppBarScrollBehavior, NestedScrollConnection {
    let state: BottomAppBarState; var canScroll: () -> Bool
    /// Those of the last composition: the original makes a new behavior when they change.
    func with(_ canScroll: @escaping () -> Bool, _ snap: AnimationSpec?, _ fling: DecayAnimationSpec?) -> Self { self.canScroll = canScroll; snapAnimationSpec = snap; flingAnimationSpec = fling; return self }
    let isPinned = false
    private(set) var snapAnimationSpec: AnimationSpec?, flingAnimationSpec: DecayAnimationSpec?
    var nestedScrollConnection: NestedScrollConnection { self }
    init(_ s: BottomAppBarState, _ canScroll: @escaping () -> Bool, _ snap: AnimationSpec?, _ fling: DecayAnimationSpec?) { state = s; self.canScroll = canScroll; snapAnimationSpec = snap; flingAnimationSpec = fling }

    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard canScroll() else { return .zero }
        state.contentOffset += consumed.y
        state.heightOffset += consumed.y
        return .zero
    }
    @MainActor func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity {
        if available.y > 0, state.heightOffset == 0 || state.heightOffset == state.heightOffsetLimit { state.contentOffset = 0 }
        return await settleAppBarBottom(state, available.y, flingAnimationSpec, snapAnimationSpec)
    }
}

let BottomAppBarVerticalPadding: CGFloat = 16 - 12
private let BottomAppBarHorizontalPadding: CGFloat = 16 - 12
private let FABHorizontalPadding: CGFloat = 16 - BottomAppBarHorizontalPadding, FABVerticalPadding: CGFloat = 12 - BottomAppBarVerticalPadding
let TopTitleAlphaEasing = CubicBezierEasing(0.8, 0, 0.8, 0.15)
private let MediumTitleBottomPadding: CGFloat = 24, LargeTitleBottomPadding: CGFloat = 28
private let TopAppBarHorizontalPadding: CGFloat = 4
private let TopAppBarTitleInset: CGFloat = 16 - TopAppBarHorizontalPadding
#endif
