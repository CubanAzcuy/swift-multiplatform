/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. A tooltip with an action takes the focus with TalkBack on, as in Compose; not yet when Tab is pressed.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

enum BasicTooltipDefaults { static let TooltipDuration: UInt64 = 1_500_000_000 }

/// The popup by its anchor, and what opens it: a long press, the mouse over it, or the keyboard's focus.
func BasicTooltipBox(positionProvider: PopupPositionProvider, tooltip: @escaping () -> Void, state: TooltipState, modifier: Modifier, onDismissRequest: (() -> Void)?, focusable: Bool, enableUserInput: Bool, hasAction: Bool,
                     file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let scope = rememberCoroutineScope(file: file, line: line, column: column), focused = remember(file: file, line: line, column: column) { mutableStateOf(false) }, parent = LocalParentSemantics.current
    // Tab from the anchor of a tooltip with an action makes the popup focusable, so that the keyboard reaches the action.
    let keyboard = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let focusable = focusable || keyboard.value || hasAction && LocalAccessibilityManager.current.isVoiceOverRunning
    let consumed = remember(file: file, line: line, column: column) { Ref(false) }
    Box(file: file, line: line, column: column) {
        if state.isVisible {
            Popup(popupPositionProvider: positionProvider, onDismissRequest: { if let onDismissRequest { onDismissRequest() } else if state.isVisible { state.dismiss(); keyboard.value = false } }, properties: PopupProperties(focusable: focusable, clippingEnabled: false)) {
                Box(Modifier.empty.semantics { $0.liveRegion = .assertive; $0.paneTitle = composeString("m3c_tooltip_pane_description", "Tooltip") }, content: tooltip)
            }
        }
        if enableUserInput {
            let press: (SemanticsPropertyReceiver) -> Void = { s in parent.properties?(s); s.onLongClick(label: composeString("m3c_tooltip_long_press_label", "Show tooltip")) { scope.launch { await state.show() }; return true } }
            let keys = modifier.tooltipGestures(state).onFocusChanged { f in
                if f.isFocused { focused.value = true; scope.launch { await state.show(.preventUserInput) } } else if focused.value, state.isVisible { focused.value = false; state.dismiss() }
            }.onPreviewKeyEvent { e in
                if !state.isVisible { keyboard.value = false; return false }
                if hasAction, e.type == .keyDown, e.key == .Tab { keyboard.value = true; return true }
                guard e.key == .Escape else { return false }
                focused.value = false; state.dismiss()
                return true
            }
            Box(keys.parentSemantics(consumed, file: file, line: line, column: column, press)) {
                CompositionLocalProvider(LocalParentSemantics.provides(ParentSemantics(properties: press, consumed: consumed)), content: content)
            }
        } else { Box(modifier, content: content) }
    }
    DisposableEffect(ObjectIdentifier(state), file: file, line: line, column: column) { { state.onDispose() } }
}

private extension Modifier {
    func tooltipGestures(_ state: TooltipState) -> Modifier {
        pointerInput(ObjectIdentifier(state), "press") { scope in
            try await scope.awaitEachGesture { scope in
                let down = try await scope.awaitFirstDown(pass: .initial)
                if down.type == .mouse { return }
                do { _ = try await scope.withTimeout(scope.viewConfiguration.longPressTimeoutMillis) { try await $0.waitForUpOrCancellation(pass: .initial) } } catch is PointerEventTimeoutCancellationException {
                    // It stays for its time, and for as long as the finger does.
                    let press = LongPress()
                    Task { @MainActor in
                        await state.show(.preventUserInput)
                        press.shown = true
                        if !press.held { state.dismiss() }
                    }
                    defer { press.held = false; if press.shown { Task { @MainActor in state.dismiss() } } }
                    try await scope.waitForUpOrCancellation(pass: .initial)?.consume()
                }
            }
        }.pointerInput(ObjectIdentifier(state), "hover") { scope in
            try await scope.awaitPointerEventScope { scope in
                while true {
                    let e = try await scope.awaitPointerEvent()
                    guard e.changes.first?.type == .mouse else { continue }
                    if e.type == .enter { Task { @MainActor in await state.show(.userInput) } } else if e.type == .exit, !state.isPersistent { Task { @MainActor in state.dismiss() } }
                }
            }
        }
    }
}
private final class LongPress { var held = true, shown = false }
#endif
