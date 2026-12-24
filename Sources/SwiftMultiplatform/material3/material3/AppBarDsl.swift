/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The label of the overflow button is not translated.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// What `AppBarRow` and `AppBarColumn` are filled with. Items that don't fit go to a menu.
public class AppBarScope {
    struct Item { let bar: () -> Void, menu: (AppBarMenuState) -> Void }
    var items: [Item] = []

    public func clickableItem(onClick: @escaping () -> Void, icon: @escaping () -> Void, label: String, enabled: Bool = true) {
        items.append(Item(bar: { labelled(label) { IconButton(onClick: onClick, enabled: enabled, content: icon) } },
                          menu: { state in DropdownMenuItem(text: { Text(label) }, onClick: { onClick(); state.dismiss() }, enabled: enabled) }))
    }
    public func toggleableItem(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, icon: @escaping () -> Void, label: String, enabled: Bool = true) {
        items.append(Item(bar: { labelled(label) { IconToggleButton(checked: checked, onCheckedChange: onCheckedChange, enabled: enabled, content: icon) } },
                          menu: { state in DropdownMenuItem(text: { Text(label) }, onClick: { onCheckedChange(!checked); state.dismiss() }, enabled: enabled) }))
    }
    public func customItem(appbarContent: @escaping () -> Void, menuContent: @escaping (AppBarMenuState) -> Void) { items.append(Item(bar: appbarContent, menu: menuContent)) }
}

/// The item's label comes up in a tooltip.
private func labelled(_ label: String, _ content: @escaping () -> Void) {
    TooltipBox(positionProvider: TooltipDefaults.rememberTooltipPositionProvider(.above), tooltip: { t in t.PlainTooltip { Text(label) } }, state: rememberTooltipState(), content: content)
}

public final class AppBarMenuState {
    private let showing = mutableStateOf(false)
    public init() {}
    public var isShowing: Bool { showing.value }
    public func dismiss() { showing.value = false }
    public func show() { showing.value = true }
}

/// The button that opens the menu with what didn't fit.
public func AppBarOverflowIndicator(_ menuState: AppBarMenuState, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: IconButtonColors? = nil,
                                    interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [menuState, modifier, enabled, shape as Any, colors as Any, interactionSource as Any]) {
        key(siteKey(file, line, column)) {
            labelled(composeString("m3c_floating_toolbar_more_options", "More options")) {
                IconButton(onClick: { if menuState.isShowing { menuState.dismiss() } else { menuState.show() } }, modifier: modifier, enabled: enabled, shape: shape, colors: colors, interactionSource: interactionSource) {
                    Icon(imageVector: MaterialIcons.moreVert, contentDescription: composeString("m3c_floating_toolbar_more_options", "More options"))
                }
            }
        }
    }
}

/// The items, then the menu's button if some of them don't fit.
func overflowLayout(_ vertical: Bool, _ modifier: Modifier, _ indicator: ((AppBarMenuState) -> Void)?, _ maxItemCount: Int, _ items: [AppBarScope.Item], _ file: StaticString, _ line: UInt, _ column: UInt) {
    let menu = remember(file: file, line: line, column: column) { AppBarMenuState() }, visible = remember(file: file, line: line, column: column) { mutableStateOf(0) }
    Layout(modifier, contents: [
        { for (i, item) in items.enumerated() { key(i) { item.bar() } } },
        {
            Box {
                if let indicator { indicator(menu) } else { AppBarOverflowIndicator(menu) }
                DropdownMenu(expanded: menu.isShowing, onDismissRequest: { menu.dismiss() }) {
                    for i in min(visible.value, items.count)..<items.count { key(i) { items[i].menu(menu) } }
                }
            }
        },
    ], file: file, line: line, column: column, measurePolicy: { _, m, c in measureOverflow(m[0], m[1], c, visible, maxItemCount, vertical) })
}

private func measureOverflow(_ content: [Measurable], _ overflow: [Measurable], _ c: Constraints, _ visible: MutableState<Int>, _ maxItemCount: Int, _ vertical: Bool) -> MeasureResult {
    var loose = c; loose.minW = 0; loose.minH = 0
    let reserved = overflow.map { vertical ? $0.maxIntrinsicHeight(c.maxW) : $0.maxIntrinsicWidth(c.maxH) }.max() ?? 0
    func along(_ p: Placeable) -> CGFloat { vertical ? p.height : p.width }
    var remaining = max(0, (vertical ? c.maxH : c.maxW) - reserved), space: CGFloat = 0, shown: [Placeable] = []
    for (i, m) in content.enumerated() {
        let p = m.measure(loose), last = i == content.count - 1
        if !last, i == maxItemCount - 1 { break }
        // The last one may have the menu button's place.
        guard along(p) <= remaining + 0.01 || last && along(p) <= remaining + reserved + 0.01 else { break }
        shown.append(p); space += along(p); remaining = max(0, remaining - along(p))
    }
    if visible.untrackedValue != shown.count { visible.value = shown.count }
    var more: [Placeable] = []
    if shown.count != content.count {
        if vertical { loose.maxH = remaining + reserved } else { loose.maxW = remaining + reserved }
        more = overflow.map { $0.measure(loose) }
    }
    space += more.map(along).max() ?? 0
    let across = (shown + more).map { vertical ? $0.width : $0.height }.max() ?? 0
    return layout(c.constrainWidth(vertical ? across : space), c.constrainHeight(vertical ? space : across)) { _ in
        var at: CGFloat = 0
        for p in shown { p.placeRelative(x: vertical ? 0 : at, y: vertical ? at : 0); at += along(p) }
        for p in more { p.placeRelative(x: vertical ? 0 : at, y: vertical ? at : 0) }
    }
}
#endif
