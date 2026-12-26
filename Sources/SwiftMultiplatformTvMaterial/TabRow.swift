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
// Modified for SwiftMultiplatform: translated to Swift. The indicator is composed while measuring, where the tabs' places are already known, not while placing. It moves and grows without being composed again.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension TabRowDefaults {
    public static func TabSeparator(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) { Spacer(.width(8), file: file, line: line, column: column) }

    /// A pill behind the chosen tab.
    public static func PillIndicator(currentTabPosition: DpRect, doesTabRowHaveFocus: Bool, modifier: Modifier = .empty, activeColor: Color? = nil, inactiveColor: Color? = nil,
                                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        let c = MaterialThemeValues.colorScheme
        let width = animateValueAsState(currentTabPosition.right - currentTabPosition.left, converter: .cgFloat, file: file, line: line, column: column)
        let left = animateValueAsState(currentTabPosition.left, converter: .cgFloat, file: file, line: line, column: column &+ 1)
        let color = animateValueAsState(doesTabRowHaveFocus ? activeColor ?? c.onSurface : inactiveColor ?? c.secondaryContainer.copy(alpha: 0.4), converter: .color, file: file, line: line, column: column &+ 2)
        Indicator(modifier, x: left, y: currentTabPosition.top, width: width, height: currentTabPosition.bottom - currentTabPosition.top, color: color, shape: RoundedCornerShape(percent: 50), zIndex: -1, file, line, column)
    }

    /// A line under the chosen tab.
    public static func UnderlinedIndicator(currentTabPosition: DpRect, doesTabRowHaveFocus: Bool, modifier: Modifier = .empty, activeColor: Color? = nil, inactiveColor: Color? = nil,
                                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        let c = MaterialThemeValues.colorScheme, unfocusedUnderlineWidth: CGFloat = 10, indicatorHeight: CGFloat = 2, tabWidth = currentTabPosition.right - currentTabPosition.left
        let width = animateValueAsState(doesTabRowHaveFocus ? tabWidth : unfocusedUnderlineWidth, converter: .cgFloat, file: file, line: line, column: column)
        let left = animateValueAsState(doesTabRowHaveFocus ? currentTabPosition.left : currentTabPosition.left + tabWidth / 2 - unfocusedUnderlineWidth / 2, converter: .cgFloat,
                                       file: file, line: line, column: column &+ 1)
        let color = animateValueAsState(doesTabRowHaveFocus ? activeColor ?? c.primary : inactiveColor ?? c.secondary, converter: .color, file: file, line: line, column: column &+ 2)
        Indicator(modifier, x: left, y: 0, width: width, height: indicatorHeight, color: color, shape: .rectangle, zIndex: 0, file, line, column)
    }

    private static func Indicator(_ modifier: Modifier, x: MutableState<CGFloat>, y: CGFloat, width: MutableState<CGFloat>, height: CGFloat, color: MutableState<Color>, shape: Shape, zIndex: CGFloat,
                                  _ file: StaticString, _ line: UInt, _ column: UInt) {
        Box(modifier.fillMaxWidth().wrapContentSize(.bottomStart).offset(file: file, line: line, column: column) { CGPoint(x: x.value, y: y) }
            .layout(file: file, line: line, column: column) { measurable, constraints in
                let p = measurable.measure(constraints.constrain(Constraints(minW: width.value, maxW: width.value, minH: height, maxH: height)))
                return layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
            }
            .drawBehind(file: file, line: line, column: column) { s in s.drawOutline(shape.createOutline(size: s.size, layoutDirection: .ltr), color: color.value) }
            .zIndex(zIndex), file: file, line: line, column: column) {}
    }
}

/// Tabs in a row, which scrolls when they don't fit. `indicator` gets where each tab is and whether the row has the focus.
public func TabRow(selectedTabIndex: Int, modifier: Modifier = .empty, containerColor: Color = TabRowDefaults.ContainerColor, contentColor: Color? = nil, separator: (() -> Void)? = nil,
                   indicator: (([DpRect], Bool) -> Void)? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, tabs: @escaping (TabRowScope) -> Void) {
    restartable(siteKey(file, line, column), [selectedTabIndex, modifier, containerColor, contentColor as Any, SameClosure(f: separator), SameFunction(indicator), SameFunction(tabs)]) {
        let scrollState = rememberScrollState(file: file, line: line, column: column), focus = remember(file: file, line: line, column: column) { mutableStateOf(false) }
        let separator = separator ?? { TabRowDefaults.TabSeparator() }
        let indicator = indicator ?? { positions, focused in
            if positions.indices.contains(selectedTabIndex) { TabRowDefaults.PillIndicator(currentTabPosition: positions[selectedTabIndex], doesTabRowHaveFocus: focused) }
        }
        Surface(modifier.clipToBounds().horizontalScroll(scrollState).onFocusChanged(file: file, line: line, column: column) { focus.value = $0.hasFocus }.selectableGroup(file: file, line: line, column: column),
                shape: .rectangle, colors: SurfaceDefaults.colors(containerColor: containerColor, contentColor: contentColor ?? TabRowDefaults.contentColor()), file: file, line: line, column: column) {
            SubcomposeLayout { scope, constraints in
                var loose = constraints
                loose.minW = 0; loose.minH = 0
                let tabParts = scope.subcompose(TabRowSlots.tabs) { tabs(TabRowScopeImpl(hasFocus: focus.value)) }.map { $0.measure(loose) }
                let separators = scope.subcompose(TabRowSlots.separator) { for i in 0..<max(0, tabParts.count - 1) { key(i) { separator() } } }.map { $0.measure(loose) }
                let gap = separators.first?.width ?? 0
                var positions: [DpRect] = [], left: CGFloat = 0
                for p in tabParts { positions.append(DpRect(left: left, top: 0, right: left + p.width, bottom: p.height)); left += p.width + gap }
                let width = max(0, left - gap), height = tabParts.map(\.height).max() ?? 0, fixed = Constraints(minW: width, maxW: width, minH: height, maxH: height)
                let marks = scope.subcompose(TabRowSlots.indicator) { indicator(positions, focus.value) }.map { $0.measure(fixed) }
                return scope.layout(width, height) { _ in
                    for (i, p) in tabParts.enumerated() {
                        p.placeRelative(x: positions[i].left, y: 0)
                        if i < separators.count, i < tabParts.count - 1 { separators[i].placeRelative(x: positions[i].right, y: 0) }
                    }
                    for m in marks { m.placeRelative(x: 0, y: 0) }
                }
            }
        }
    }
}
private enum TabRowSlots { case tabs, indicator, separator }

public enum TabRowDefaults {
    public static let ContainerColor = Color.clear
    public static func contentColor() -> Color { MaterialThemeValues.colorScheme.onSurface }
}

extension Density {
    func buildTabPosition(placeable: Placeable, initialLeft: Int = 0, initialTop: Int = 0) -> DpRect {
        return DpRect(left: initialLeft.toDp(), right: (initialLeft + placeable.width).toDp(), top: initialTop.toDp(), bottom: (initialTop + placeable.height).toDp())
    }
}
#endif
