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
// Modified for SwiftMultiplatform: translated to Swift. The selection container's half; the text field has its floating toolbar.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The two items of a selection, as `SelectionManager.contextMenuBuilder`.
func contextMenuItem(_ scope: ContextMenuScope, _ state: ContextMenuState, _ label: @escaping () -> String, enabled: Bool, _ operation: @escaping () -> Void) {
    // An item that can't be used is left out rather than greyed.
    if enabled { scope.item(label: label) { operation(); state.close() } }
}
#endif
