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
// Modified for SwiftMultiplatform: translated to Swift, without the deprecated rows.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Tabs that share the width, for the main places of a screen; the line under the chosen one is as wide as its content.
public func PrimaryTabRow(selectedTabIndex: Int, modifier: Modifier = .empty, containerColor: Color? = nil, contentColor: Color? = nil, indicator: ((TabIndicatorScope) -> Void)? = nil,
        divider: @escaping () -> Void = { HorizontalDivider() }, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, tabs: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selectedTabIndex, modifier, containerColor as Any, contentColor as Any, SameFunction(indicator), SameClosure(f: divider), SameClosure(f: tabs)]) {
        tabRow(modifier, containerColor ?? TabRowDefaults.primaryContainerColor, contentColor ?? TabRowDefaults.primaryContentColor,
               indicator ?? { TabRowDefaults.PrimaryIndicator($0.tabIndicatorOffset(selectedTabIndex, matchContentSize: true), width: nil) }, divider, tabs, file, line, column)
    }
}

/// Tabs that share the width, inside a page; the line is as wide as the tab.
public func SecondaryTabRow(selectedTabIndex: Int, modifier: Modifier = .empty, containerColor: Color? = nil, contentColor: Color? = nil, indicator: ((TabIndicatorScope) -> Void)? = nil,
        divider: @escaping () -> Void = { HorizontalDivider() }, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, tabs: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selectedTabIndex, modifier, containerColor as Any, contentColor as Any, SameFunction(indicator), SameClosure(f: divider), SameClosure(f: tabs)]) {
        tabRow(modifier, containerColor ?? TabRowDefaults.secondaryContainerColor, contentColor ?? TabRowDefaults.secondaryContentColor,
               indicator ?? { TabRowDefaults.SecondaryIndicator($0.tabIndicatorOffset(selectedTabIndex, matchContentSize: false)) }, divider, tabs, file, line, column)
    }
}

/// Tabs as wide as they need, that scroll to the chosen one.
public func PrimaryScrollableTabRow(selectedTabIndex: Int, modifier: Modifier = .empty, scrollState: ScrollState? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
        edgePadding: CGFloat = TabRowDefaults.ScrollableTabRowEdgeStartPadding, indicator: ((TabIndicatorScope) -> Void)? = nil, divider: @escaping () -> Void = { HorizontalDivider() },
        minTabWidth: CGFloat = TabRowDefaults.ScrollableTabRowMinTabWidth, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, tabs: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selectedTabIndex, modifier, scrollState as Any, containerColor as Any, contentColor as Any, edgePadding, SameFunction(indicator), SameClosure(f: divider), minTabWidth, SameClosure(f: tabs)]) {
        scrollableTabRow(selectedTabIndex, modifier, containerColor ?? TabRowDefaults.primaryContainerColor, contentColor ?? TabRowDefaults.primaryContentColor, edgePadding, minTabWidth, scrollState,
                         indicator ?? { TabRowDefaults.PrimaryIndicator($0.tabIndicatorOffset(selectedTabIndex, matchContentSize: true), width: nil) }, divider, tabs, file, line, column)
    }
}

public func SecondaryScrollableTabRow(selectedTabIndex: Int, modifier: Modifier = .empty, scrollState: ScrollState? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
        edgePadding: CGFloat = TabRowDefaults.ScrollableTabRowEdgeStartPadding, indicator: ((TabIndicatorScope) -> Void)? = nil, divider: @escaping () -> Void = { HorizontalDivider() },
        minTabWidth: CGFloat = TabRowDefaults.ScrollableTabRowMinTabWidth, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, tabs: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selectedTabIndex, modifier, scrollState as Any, containerColor as Any, contentColor as Any, edgePadding, SameFunction(indicator), SameClosure(f: divider), minTabWidth, SameClosure(f: tabs)]) {
        scrollableTabRow(selectedTabIndex, modifier, containerColor ?? TabRowDefaults.secondaryContainerColor, contentColor ?? TabRowDefaults.secondaryContentColor, edgePadding, minTabWidth, scrollState,
                         indicator ?? { TabRowDefaults.SecondaryIndicator($0.tabIndicatorOffset(selectedTabIndex, matchContentSize: false)) }, divider, tabs, file, line, column)
    }
}

public struct TabPosition: Equatable {
    public let left, width, contentWidth: CGFloat
    public var right: CGFloat { left + width }
}

/// What an indicator needs to follow the tabs.
public final class TabIndicatorScope {
    let positions = mutableStateOf([TabPosition]())
    var spec: AnimationSpec = .spring(), scope: TaskScope?

    /// Measures an indicator with the tabs' places.
    public func tabIndicatorLayout(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ measure: @escaping (Measurable, Constraints, [TabPosition]) -> MeasureResult) -> Modifier {
        Modifier.empty.layout(file: file, line: line, column: column) { [positions] m, c in measure(m, c, positions.value) }
    }
    /// Puts an indicator under the chosen tab and moves it, in place and width, when another is chosen.
    public func tabIndicatorOffset(_ selectedTabIndex: Int, matchContentSize: Bool = false, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        // Each indicator has its own animations (Compose's node).
        let own = remember(file: file, line: line, column: column) { TabIndicatorAnimations() }
        return Modifier.empty.layout(file: file, line: line, column: column) { [self] m, c in
            let all = positions.value
            guard all.indices.contains(selectedTabIndex) else { return SwiftMultiplatform.layout(0, 0) { _ in } }
            let to = all[selectedTabIndex], w = follow(&own.width, matchContentSize ? to.contentWidth : to.width), x = follow(&own.offset, to.left)
            let wide = max(PixelGrid.round(w), 0), p = m.measure(Constraints(minW: wide, maxW: wide, minH: c.minH, maxH: c.maxH))
            return SwiftMultiplatform.layout(p.width, p.height) { _ in p.placeRelative(x: PixelGrid.round(x), y: 0) }
        }
    }
    /// There at first, then with the theme's spring.
    private func follow(_ a: inout Animatable<CGFloat>?, _ target: CGFloat) -> CGFloat {
        guard let a else { let new = Animatable(target, converter: .cgFloat); a = new; return new.value }
        if a.targetValue != target { let spec = self.spec; scope?.launch { _ = await a.animateTo(target, animationSpec: spec) } }
        return a.value
    }
}

private final class TabIndicatorAnimations { var width: Animatable<CGFloat>?, offset: Animatable<CGFloat>? }

private func rememberTabIndicatorScope() -> TabIndicatorScope {
    let s = remember { TabIndicatorScope() }
    s.spec = MotionSchemeKeyTokens.defaultSpatial; s.scope = rememberCoroutineScope()
    return s
}

private func tabRow(_ modifier: Modifier, _ container: Color, _ content: Color, _ indicator: @escaping (TabIndicatorScope) -> Void, _ divider: @escaping () -> Void, _ tabs: @escaping () -> Void,
                    _ file: StaticString, _ line: UInt, _ column: UInt) {
    Surface(modifier.selectableGroup(), color: container, contentColor: content, file: file, line: line, column: column) {
        let scope = rememberTabIndicatorScope()
        Layout(Modifier.empty.fillMaxWidth(), contents: [tabs, divider, { indicator(scope) }]) { m, groups, c in
            let d = m.density, tabs = groups[0], width = c.maxW, count = tabs.count
            let one = count > 0 ? ((width * d).rounded() / CGFloat(count)).rounded(.down) / d : 0
            let height = tabs.map { $0.maxIntrinsicHeight(one) }.max() ?? 0
            let places = tabs.indices.map { TabPosition(left: one * CGFloat($0), width: one, contentWidth: max(min(tabs[$0].maxIntrinsicWidth(height), one) - horizontalTabTextPadding * 2, 24)) }
            if scope.positions.value != places { scope.positions.value = places }
            let placed = tabs.map { $0.measure(.fixed(width: one, height: height)) }
            let lines = groups[1].map { $0.measure(Constraints(minW: c.minW, maxW: c.maxW, minH: 0, maxH: c.maxH)) }
            let marks = groups[2].map { $0.measure(Constraints(minW: one, maxW: one, minH: 0, maxH: height)) }
            return m.layout(width, height) { _ in
                for (i, p) in placed.enumerated() { p.placeRelative(x: one * CGFloat(i), y: 0) }
                for p in lines { p.placeRelative(x: 0, y: height - p.height) }
                for p in marks { p.placeRelative(x: 0, y: height - p.height) }
            }
        }
    }
}

private func scrollableTabRow(_ selected: Int, _ modifier: Modifier, _ container: Color, _ content: Color, _ edge: CGFloat, _ least: CGFloat, _ given: ScrollState?, _ indicator: @escaping (TabIndicatorScope) -> Void,
                              _ divider: @escaping () -> Void, _ tabs: @escaping () -> Void, _ file: StaticString, _ line: UInt, _ column: UInt) {
    let own = rememberScrollState(), scroll = given ?? own
    Surface(modifier, color: container, contentColor: content, file: file, line: line, column: column) {
        let scope = rememberTabIndicatorScope(), data = remember(EqualKey(ObjectIdentifier(scroll))) { ScrollableTabData(scroll) }
        data.spec = MotionSchemeKeyTokens.defaultSpatial; data.scope = rememberCoroutineScope()
        Box(contentAlignment: .bottomStart) {
            divider()
            Layout(Modifier.empty.fillMaxWidth().wrapContentSize(.centerStart).horizontalScroll(scroll).selectableGroup().clipToBounds(), contents: [tabs, { indicator(scope) }]) { m, groups, c in
                let tabs = groups[0], pad = PixelGrid.round(edge), minimum = PixelGrid.round(least), height = tabs.map { $0.maxIntrinsicHeight(.infinity) }.max() ?? 0
                let placed = tabs.map { $0.measure(Constraints(minW: minimum, maxW: c.maxW, minH: height, maxH: height)) }
                var left = edge, places: [TabPosition] = [], width = pad * 2
                for (i, p) in placed.enumerated() {
                    let w = max(least, p.width)
                    places.append(TabPosition(left: left, width: w, contentWidth: max(tabs[i].maxIntrinsicWidth(.infinity) - horizontalTabTextPadding * 2, 24)))
                    left += w; width += PixelGrid.round(w)
                }
                if scope.positions.value != places { scope.positions.value = places }
                let chosen = places.indices.contains(selected) ? places[selected] : nil
                let marks = groups[1].map { $0.measure(Constraints(minW: 0, maxW: PixelGrid.round(chosen?.contentWidth ?? 0), minH: 0, maxH: height)) }
                return m.layout(width, height) { s in
                    for (i, p) in placed.enumerated() { p.placeRelative(x: PixelGrid.round(places[i].left), y: 0) }
                    for p in marks { p.placeRelative(x: max(0, PixelGrid.halved(PixelGrid.round(chosen?.width ?? 0) - p.width)), y: height - p.height) }
                    data.onLaidOut(pad, places, selected)
                }
            }
        }
    }
}

/// Brings the chosen tab to the middle.
private final class ScrollableTabData {
    let scroll: ScrollState
    var spec: AnimationSpec = .spring(), scope: TaskScope?, selected: Int?
    init(_ s: ScrollState) { scroll = s }
    func onLaidOut(_ edge: CGFloat, _ places: [TabPosition], _ index: Int) {
        guard selected != index else { return }
        selected = index
        guard places.indices.contains(index), let last = places.last else { return }
        let scroll = self.scroll, spec = self.spec, tab = places[index], total = PixelGrid.round(last.right) + edge
        scope?.launch {
            guard scroll.maxValue.isFinite else { return }         // known once the row has its size
            let seen = total - scroll.maxValue, to = PixelGrid.round(tab.left) - (PixelGrid.halved(seen) - PixelGrid.halved(PixelGrid.round(tab.width)))
            await scroll.animateScrollTo(min(max(to, 0), max(total - seen, 0)), animationSpec: spec)
        }
    }
}

extension ScrollState {
    /// Compose's animateScrollTo with a spec.
    @MainActor func animateScrollTo(_ value: CGFloat, animationSpec: AnimationSpec) async {
        stopFling()
        let from = self.value, to = min(max(0, value), maxValue.isFinite ? maxValue : value)
        guard from != to else { return }
        setScrollInProgress(true); defer { setScrollInProgress(false) }
        await animate(initialValue: Float(from), targetValue: Float(to), animationSpec: animationSpec) { v, _ in self.scrollTo(CGFloat(v)) }
    }
}

extension PixelGrid {
    /// Half of a whole number of pixels, as Kotlin divides integers.
    static func halved(_ v: CGFloat) -> CGFloat { ((v * scale).rounded() / 2).rounded(.towardZero) / scale }
}

public enum TabRowDefaults {
    public static let ScrollableTabRowMinTabWidth: CGFloat = 90
    public static let ScrollableTabRowEdgeStartPadding: CGFloat = 52
    public static var primaryContainerColor: Color { PrimaryNavigationTabTokens.containerColor(LocalMaterialColorScheme.current) }
    public static var secondaryContainerColor: Color { SecondaryNavigationTabTokens.containerColor(LocalMaterialColorScheme.current) }
    public static var primaryContentColor: Color { PrimaryNavigationTabTokens.activeLabelTextColor(LocalMaterialColorScheme.current) }
    public static var secondaryContentColor: Color { SecondaryNavigationTabTokens.activeLabelTextColor(LocalMaterialColorScheme.current) }

    @available(*, deprecated, renamed: "primaryContainerColor")
    public static var containerColor: Color { primaryContainerColor }
    @available(*, deprecated, renamed: "primaryContentColor")
    public static var contentColor: Color { primaryContentColor }
    @available(*, deprecated, message: "Use SecondaryIndicator instead.")
    public static func Indicator(_ modifier: Modifier = .empty, height: CGFloat = 3, color: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        SecondaryIndicator(modifier, height: height, color: color, file: file, line: line, column: column)
    }

    /// The rounded line of a primary row; `width` nil is as wide as it is measured.
    public static func PrimaryIndicator(_ modifier: Modifier = .empty, width: CGFloat? = 24, height: CGFloat = 3, color: Color? = nil, shape: Shape = .rounded(3), file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [modifier, width as Any, height, color as Any, shape]) {
            let m = modifier.requiredHeight(height)
            Spacer((width.map { m.requiredWidth($0) } ?? m).background(color ?? PrimaryNavigationTabTokens.activeIndicatorColor(LocalMaterialColorScheme.current), shape: shape), file: file, line: line, column: column)
        }
    }
    public static func SecondaryIndicator(_ modifier: Modifier = .empty, height: CGFloat = 3, color: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [modifier, height, color as Any]) {
            Box(modifier.fillMaxWidth().height(height).background(color ?? PrimaryNavigationTabTokens.activeIndicatorColor(LocalMaterialColorScheme.current)), file: file, line: line, column: column) {}
        }
    }
}

public extension Modifier {
    /// The old indicator modifier: as wide as the tab, moving to it. Replaced by `TabIndicatorScope.tabIndicatorOffset`.
    func tabIndicatorOffset(_ currentTabPosition: TabPosition, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let spec = MotionSchemeKeyTokens.defaultSpatial
        let width = animateFloatState(Float(currentTabPosition.width), animationSpec: spec, file: file, line: line, column: column)
        let left = animateFloatState(Float(currentTabPosition.left), animationSpec: spec, file: file, line: line, column: column &+ 1)
        return fillMaxWidth().wrapContentSize(.bottomStart).layout(file: file, line: line, column: column) { measurable, constraints in
            let wide = PixelGrid.round(CGFloat(width.value))
            let p = measurable.measure(constraints.copy(minWidth: wide, maxWidth: wide))
            return SwiftMultiplatform.layout(p.width, p.height) { _ in p.placeRelative(x: PixelGrid.round(CGFloat(left.value)), y: 0) }
        }
    }
}

/// Replaced by PrimaryTabRow and SecondaryTabRow. The indicator gets the tabs' positions.
@available(*, deprecated, message: "Replaced with PrimaryTabRow and SecondaryTabRow.")
public func TabRow(selectedTabIndex: Int, modifier: Modifier = .empty, containerColor: Color? = nil, contentColor: Color? = nil,
                   indicator: (([TabPosition]) -> Void)? = nil, divider: @escaping () -> Void = { HorizontalDivider() },
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, tabs: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selectedTabIndex, modifier, containerColor as Any, contentColor as Any, SameFunction(indicator), SameClosure(f: divider), SameClosure(f: tabs)]) {
        let indicator = indicator ?? { positions in
            if selectedTabIndex < positions.count {
                TabRowDefaults.SecondaryIndicator(Modifier.empty.tabIndicatorOffset(positions[selectedTabIndex]))
            }
        }
        Surface(modifier.selectableGroup(), color: containerColor ?? TabRowDefaults.primaryContainerColor,
                contentColor: contentColor ?? TabRowDefaults.primaryContentColor, file: file, line: line, column: column) {
            SubcomposeLayout(Modifier.empty.fillMaxWidth()) { scope, constraints in
                let width = constraints.maxW
                let measurables = scope.subcompose("tabs", tabs)
                let count = measurables.count
                let tabWidth = count > 0 ? PixelGrid.floor(width / CGFloat(count)) : 0
                let height = measurables.map { $0.maxIntrinsicHeight(tabWidth) }.max() ?? 0
                let placed = measurables.map { $0.measure(.fixed(width: tabWidth, height: height)) }
                let positions = (0..<count).map { i in
                    TabPosition(left: tabWidth * CGFloat(i), width: tabWidth,
                                contentWidth: max(min(measurables[i].maxIntrinsicWidth(height), tabWidth) - horizontalTabTextPadding * 2, 24))
                }
                let lines = scope.subcompose("divider", divider).map { $0.measure(constraints.copy(minHeight: 0)) }
                let marks = scope.subcompose("indicator") { indicator(positions) }.map { $0.measure(.fixed(width: width, height: height)) }
                return scope.layout(width, height) { _ in
                    for (i, p) in placed.enumerated() { p.placeRelative(x: CGFloat(i) * tabWidth, y: 0) }
                    for p in lines { p.placeRelative(x: 0, y: height - p.height) }
                    for p in marks { p.placeRelative(x: 0, y: 0) }
                }
            }
        }
    }
}

/// Replaced by PrimaryScrollableTabRow and SecondaryScrollableTabRow.
@available(*, deprecated, message: "Replaced with PrimaryScrollableTabRow and SecondaryScrollableTabRow.")
public func ScrollableTabRow(selectedTabIndex: Int, modifier: Modifier = .empty, containerColor: Color? = nil, contentColor: Color? = nil,
                             edgePadding: CGFloat = TabRowDefaults.ScrollableTabRowEdgeStartPadding,
                             indicator: (([TabPosition]) -> Void)? = nil, divider: @escaping () -> Void = { HorizontalDivider() },
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, tabs: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selectedTabIndex, modifier, containerColor as Any, contentColor as Any, edgePadding, SameFunction(indicator), SameClosure(f: divider), SameClosure(f: tabs)]) {
        let indicator = indicator ?? { positions in
            TabRowDefaults.SecondaryIndicator(Modifier.empty.tabIndicatorOffset(positions[selectedTabIndex]))
        }
        let scroll = rememberScrollState(file: file, line: line, column: column)
        Surface(modifier, color: containerColor ?? TabRowDefaults.primaryContainerColor,
                contentColor: contentColor ?? TabRowDefaults.primaryContentColor, file: file, line: line, column: column) {
            let data = remember(EqualKey(ObjectIdentifier(scroll))) { ScrollableTabData(scroll) }
            data.spec = MotionSchemeKeyTokens.defaultSpatial; data.scope = rememberCoroutineScope()
            SubcomposeLayout(Modifier.empty.fillMaxWidth().wrapContentSize(.centerStart).horizontalScroll(scroll).selectableGroup().clipToBounds()) { s, constraints in
                let minimum = PixelGrid.round(TabRowDefaults.ScrollableTabRowMinTabWidth), pad = PixelGrid.round(edgePadding)
                let measurables = s.subcompose("tabs", tabs)
                let height = measurables.map { $0.maxIntrinsicHeight(.infinity) }.max() ?? 0
                let placed = measurables.map { $0.measure(constraints.copy(minWidth: minimum, minHeight: height, maxHeight: height)) }
                var positions: [TabPosition] = [], left = pad
                for (i, p) in placed.enumerated() {
                    let content = min(measurables[i].maxIntrinsicWidth(p.height), p.width) - horizontalTabTextPadding * 2
                    positions.append(TabPosition(left: left, width: p.width, contentWidth: content))
                    left += p.width
                }
                let width = left + pad
                let lines = s.subcompose("divider", divider).map { $0.measure(constraints.copy(minWidth: width, maxWidth: width, minHeight: 0)) }
                let marks = s.subcompose("indicator") { indicator(positions) }.map { $0.measure(.fixed(width: width, height: height)) }
                return s.layout(width, height) { _ in
                    for (i, p) in placed.enumerated() { p.placeRelative(x: positions[i].left, y: 0) }
                    for p in lines { p.placeRelative(x: 0, y: height - p.height) }
                    for p in marks { p.placeRelative(x: 0, y: 0) }
                    data.onLaidOut(pad, positions, selectedTabIndex)
                }
            }
        }
    }
}
#endif
