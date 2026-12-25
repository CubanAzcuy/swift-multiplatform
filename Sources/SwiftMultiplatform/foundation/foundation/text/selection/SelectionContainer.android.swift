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
// Modified for SwiftMultiplatform: translated to Swift. The handles, floating menu and magnifier are Kotlin's; SelectionState is left out. The right click's menu is on the container itself, with no Box around it, so the caller's weight and alignment keep working.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The SelectionManager of the container around a text; nil outside one or inside DisableSelection.
public let LocalSelectionRegistrar = compositionLocalOf { nil as SelectionManager? }

/// Compose's `SelectionContainer(modifier) { content }`: the texts inside can be selected, across texts.
public func SelectionContainer(_ modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line,
                               column: UInt = #column, content: @escaping () -> Void) {
    selectionContainer(modifier, nil, file: file, line: line, column: column, content: content)
}

/// Compose's `SelectionContainer(state, modifier) { content }`.
public func SelectionContainer(state: SelectionState, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line,
                               column: UInt = #column, content: @escaping () -> Void) {
    selectionContainer(modifier, state, file: file, line: line, column: column, content: content)
}

private func selectionContainer(_ modifier: Modifier, _ state: SelectionState?, file: StaticString, line: UInt,
                                column: UInt, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, state.map(ObjectIdentifier.init) as Any, SameClosure(f: content)]) {
        // As Compose: the next selectable id is saved, so that ids stay the same through a restore.
        let registrar = rememberSaveable(saver: SelectionRegistrarImpl.Saver, file: file, line: line, column: column &+ 6) { SelectionRegistrarImpl() }
        let manager = remember(ObjectIdentifier(registrar), file: file, line: line, column: column) { SelectionManager(registrar) }
        let kept = rememberSelectionState(file: file, line: line, column: column &+ 7)
        let state = state ?? kept
        state.manager = manager
        manager.keep(in: state)
        manager.host = ComposeView.current
        manager.hapticFeedBack = LocalHapticFeedback.current
        manager.clipboard = LocalClipboardManager.current
        manager.handleColor = Int32(bitPattern: LocalTextSelectionColors.current.handleColor.toArgb())
        DisposableEffect(ObjectIdentifier(manager), file: file, line: line, column: column &+ 1) {
            { manager.onRelease(); manager.hasFocus = false }
        }
        let menu = remember(file: file, line: line, column: column &+ 4) { ContextMenuState() }
        let mod = manager.modifier(modifier.contextMenuGestures { if !manager.showDropdownMenu($0) { menu.status = .open(offset: $0) } }, file: file, line: line, column: column &+ 2)
        // SimpleLayout: as large as the largest child, all children at the top left.
        Layout(mod, file: file, line: line, column: column, content: {
            CompositionLocalProvider(LocalSelectionRegistrar.provides(manager), file: file, line: line, column: column &+ 3) { content() }
            ContextMenu(state: menu, onDismiss: { menu.close() }, file: file, line: line, column: column &+ 5,
                        contextMenuBuilderBlock: manager.contextMenuBuilder(menu))
        }) { (scope: MeasureScope, measurables: [Measurable], constraints: Constraints) -> MeasureResult in
            let placeables = measurables.map { $0.measure(constraints) }
            let width = placeables.map(\.width).max() ?? 0, height = placeables.map(\.height).max() ?? 0
            return scope.layout(width, height) { _ in for p in placeables { p.place(x: 0, y: 0) } }
        }
    }
}

/// Compose's `DisableSelection { content }`: texts inside aren't selectable.
public func DisableSelection(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: content)]) {
        CompositionLocalProvider(LocalSelectionRegistrar.provides(nil), file: file, line: line, column: column) { content() }
    }
}
#endif
