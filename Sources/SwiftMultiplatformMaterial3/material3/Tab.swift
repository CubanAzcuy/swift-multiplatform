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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// One tab of a tab row, with text, an icon or both.
@_disfavoredOverload
public func Tab(selected: Bool, onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, text: (() -> Void)? = nil, icon: (() -> Void)? = nil, selectedContentColor: Color? = nil,
                unselectedContentColor: Color? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), modifier, enabled, SameClosure(f: text), SameClosure(f: icon), selectedContentColor as Any, unselectedContentColor as Any, interactionSource as Any]) {
        Tab(selected: selected, onClick: onClick, modifier: modifier, enabled: enabled, selectedContentColor: selectedContentColor, unselectedContentColor: unselectedContentColor, interactionSource: interactionSource,
            file: file, line: line, column: column) { tabBaselineLayout(text, icon) }
    }
}

/// A tab with its icon before the text.
public func LeadingIconTab(selected: Bool, onClick: @escaping () -> Void, text: @escaping () -> Void, icon: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, selectedContentColor: Color? = nil,
                           unselectedContentColor: Color? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), SameClosure(f: text), SameClosure(f: icon), modifier, enabled, selectedContentColor as Any, unselectedContentColor as Any, interactionSource as Any]) {
        let active = selectedContentColor ?? LocalContentColor.current, ink = ripple(color: active)
        tabTransition(active, unselectedContentColor ?? active, selected, file, line, column) {
            Row(modifier.height(smallTabHeight).selectable(selected: selected, interactionSource: interactionSource, indication: ink, enabled: enabled, role: .tab, file: file, line: line, column: column, onClick: onClick)
                    .padding(horizontal: horizontalTabTextPadding).fillMaxWidth(),
                horizontalArrangement: .center, verticalAlignment: .center) {
                icon()
                Spacer(Modifier.empty.requiredWidth(8))
                ProvideTextStyle(tabTextStyle(), content: text)
            }
        }
    }
}

/// A tab with anything in it.
@_disfavoredOverload
public func Tab(selected: Bool, onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, selectedContentColor: Color? = nil, unselectedContentColor: Color? = nil,
                interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), modifier, enabled, selectedContentColor as Any, unselectedContentColor as Any, interactionSource as Any, SameClosure(f: content)]) {
        let active = selectedContentColor ?? LocalContentColor.current, ink = ripple(color: active)
        tabTransition(active, unselectedContentColor ?? active, selected, file, line, column) {
            Column(modifier.selectable(selected: selected, interactionSource: interactionSource, indication: ink, enabled: enabled, role: .tab, file: file, line: line, column: column, onClick: onClick).fillMaxWidth(),
                   verticalArrangement: .center, horizontalAlignment: .center, content: content)
        }
    }
}

private func tabTextStyle() -> TextStyle {
    var style = PrimaryNavigationTabTokens.labelTextFont(LocalMaterialTypography.current)
    style.textAlign = .center
    return style
}

private func tabTransition(_ active: Color, _ inactive: Color, _ selected: Bool, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    // The spec belongs to the direction: slower into the tab than out of it.
    let color = animateColorAsState(selected ? active : inactive, animationSpec: selected ? MotionSchemeKeyTokens.defaultEffects : MotionSchemeKeyTokens.fastEffects, file: file, line: line, column: column)
    CompositionLocalProvider(LocalContentColor.provides(color), file: file, line: line, column: column, content: content)
}

private func tabBaselineLayout(_ text: (() -> Void)?, _ icon: (() -> Void)?) {
    let style = tabTextStyle(), oneLine: CGFloat = 14, twoLines: CGFloat = 6, iconGap: CGFloat = 20 * LocalDensity.current.fontScale
    let bounds = remember { BadgeBounds() }
    Layout(content: {
        CompositionLocalProvider(LocalBadgeBounds.provides(bounds)) {
            if let text { Box(Modifier.empty.layoutId("text").padding(horizontal: horizontalTabTextPadding)) { ProvideTextStyle(style, content: text) } }
            if let icon { Box(Modifier.empty.layoutId("icon"), content: icon) }
        }
    }) { (scope: MeasureScope, parts: [Measurable], c: Constraints) -> MeasureResult in
        let words = parts.first { $0.layoutId == AnyHashable("text") }?.measure(Constraints(minW: c.minW, maxW: c.maxW, minH: 0, maxH: c.maxH))
        let picture = parts.first { $0.layoutId == AnyHashable("icon") }?.measure(c)
        let width = max(words?.width ?? 0, picture?.width ?? 0), gap = PixelGrid.round(iconGap)
        let height = max(PixelGrid.round(words != nil && picture != nil ? 72 : smallTabHeight), (picture?.height ?? 0) + (words?.height ?? 0) + gap)
        func half(_ v: CGFloat) -> CGFloat { PixelGrid.halved(v) }
        return scope.layout(width, height) { s in
            bounds.node = s.parent?.parent        // the whole tab, the Column around this
            if let words, let picture {
                let first = words[FirstBaseline] ?? 0, last = words[LastBaseline] ?? 0
                let y = height - last - PixelGrid.round(first == last ? oneLine : twoLines) - PixelGrid.round(PrimaryNavigationTabTokens.activeIndicatorHeight)
                words.placeRelative(x: half(width - words.width), y: y)
                picture.placeRelative(x: half(width - picture.width), y: y - (picture.height + gap - first))
            } else if let one = words ?? picture { one.placeRelative(x: 0, y: half(height - one.height)) }
        }
    }
}

private let smallTabHeight = PrimaryNavigationTabTokens.containerHeight
let horizontalTabTextPadding: CGFloat = 16
#endif
