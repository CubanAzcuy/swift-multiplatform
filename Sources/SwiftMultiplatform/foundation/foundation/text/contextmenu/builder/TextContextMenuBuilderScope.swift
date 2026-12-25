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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public final class TextContextMenuBuilderScope {
    private var components: [TextContextMenuComponent] = []
    private var filters: [(TextContextMenuComponent) -> Bool] = []
    init() {}

    func build() -> TextContextMenuData {
        var result: [TextContextMenuComponent] = []
        for c in components {
            // None at the start, and never two in a row.
            if c === TextContextMenuSeparator.shared { if let last = result.last, last !== c { result.append(c) }; continue }
            if filters.contains(where: { !$0(c) }) { continue }
            result.append(c)
        }
        if result.last === TextContextMenuSeparator.shared { result.removeLast() }
        return TextContextMenuData(components: result)
    }
    func addFilter(_ filter: @escaping (TextContextMenuComponent) -> Bool) { filters.append(filter) }
    func addComponent(_ component: TextContextMenuComponent) { components.append(component) }

    public func separator() { components.append(TextContextMenuSeparator.shared) }
    /// `onClick` gets the open menu: `{ menu in …; menu.close() }`.
    public func item(key: AnyHashable, label: String, leadingIcon: Int = 0, onClick: @escaping (TextContextMenuSession) -> Void) {
        addComponent(TextContextMenuItem(key: key, label: label, leadingIcon: leadingIcon, onClick: onClick))
    }
}
#endif
