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
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

func ContextMenuArea(state: ContextMenuState, onDismiss: @escaping () -> Void, contextMenuBuilderBlock: @escaping (ContextMenuScope) -> Void,
                     modifier: Modifier = .empty, enabled: Bool = true, onOpenGesture: @escaping () -> Void = {},
                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let finalModifier = enabled ? modifier.contextMenuGestures { onOpenGesture(); state.status = .open(offset: $0) } : modifier
    Box(finalModifier, propagateMinConstraints: true, file: file, line: line, column: column) {
        content()
        ContextMenu(state: state, onDismiss: onDismiss, contextMenuBuilderBlock: contextMenuBuilderBlock)
    }
}

func ContextMenu(state: ContextMenuState, onDismiss: @escaping () -> Void, modifier: Modifier = .empty,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, contextMenuBuilderBlock: @escaping (ContextMenuScope) -> Void) {
    guard case .open(let offset) = state.status else { return }
    let popupPositionProvider = remember(offset.x, offset.y, file: file, line: line, column: column) { ContextMenuPopupPositionProvider(offset) }
    ContextMenuPopup(popupPositionProvider: popupPositionProvider, onDismiss: onDismiss, modifier: modifier,
                     file: file, line: line, column: column &+ 1, contextMenuBuilderBlock: contextMenuBuilderBlock)
}
#endif
