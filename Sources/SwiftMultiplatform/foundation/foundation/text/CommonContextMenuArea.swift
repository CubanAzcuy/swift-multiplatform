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
// Modified for SwiftMultiplatform: translated to Swift. Here: the rows of a right click's menu, for text fields and selection containers.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The rows of a right click's menu. An item that can't be used is left out rather than greyed.
func contextMenuRows(_ state: ContextMenuState, _ data: @escaping () -> TextContextMenuData) -> (ContextMenuScope) -> Void {
    { scope in
        for component in data().components {
            guard let item = component as? TextContextMenuItem else { scope.separator(); continue }
            scope.item(label: { item.label }, leadingIcon: contextMenuIcon(item)) { item.onClick(AndroidTextFieldSelection.MenuSession { state.close() }) }     // the item closes: Select all keeps it up
        }
    }
}

/// ContextMenuUi's IconBox: the item's drawable in the menu's icon colour; what Android hands over keeps its own colours.
private func contextMenuIcon(_ item: TextContextMenuItem) -> ((Color) -> Void)? {
#if os(Android)
    if let image = item.iconImage {
        return { _ in Image(bitmap: image, contentDescription: nil, modifier: Modifier.empty.size(ContextMenuSpec.iconSize)) }
    }
    guard let name = item.leadingIcon != 0 ? "id:\(item.leadingIcon)" : item.iconName else { return nil }
    return { tint in
        Image(painter: painterResource(name), contentDescription: nil, modifier: Modifier.empty.size(ContextMenuSpec.iconSize),
              colorFilter: ColorFilter.tint(tint))
    }
#else
    return nil
#endif
}

/// PlatformSelectionBehaviors' addPlatformTextContextMenuItems: what Android recognises in the selection around the
/// system's items (the first before them), then other apps' items.
func platformTextContextMenuItems(_ system: [TextContextMenuItem], text: String, selection: TextRange, editable: Bool) -> [TextContextMenuComponent] {
#if os(Android)
    guard !selection.collapsed, let answer = androidString?("menu:items:\(selection.min) \(selection.max) \(editable ? 1 : 0)\t\(text)") else { return system }
    var assists: [TextContextMenuItem] = [], others: [TextContextMenuItem] = []
    for line in answer.split(separator: "\n") {
        let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        guard f.count == 4, let index = Int(f[1]) else { continue }
        let assist = f[0] == "a"
        let item = TextContextMenuItem(key: assist ? AnyHashable(TextClassificationKey(index: index)) : AnyHashable(ProcessTextKey(index)),
                                       label: f[3]) { session in
            _ = androidString?("menu:run:\(f[0]) \(index)")
            session.close()
        }
        let picture = f[2].split(separator: " ").compactMap { Int($0) }
        if picture.count == 3 { item.iconImage = ImageBitmap(id: Int32(picture[0]), width: Int32(picture[1]), height: Int32(picture[2]), look: 8) }
        if assist { assists.append(item) } else { others.append(item) }
    }
    var result: [TextContextMenuComponent] = []
    if let first = assists.first { result += [first, TextContextMenuSeparator.shared] }
    result += system as [TextContextMenuComponent]
    result.append(TextContextMenuSeparator.shared)
    for item in assists.dropFirst() { result.append(item) }
    result.append(TextContextMenuSeparator.shared)
    for item in others { result.append(item) }
    return result
#else
    return system
#endif
}
#endif
