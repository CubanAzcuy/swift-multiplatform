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
            scope.item(label: { item.label }) { item.onClick(AndroidTextFieldSelection.MenuSession { state.close() }); state.close() }
        }
    }
}
#endif
