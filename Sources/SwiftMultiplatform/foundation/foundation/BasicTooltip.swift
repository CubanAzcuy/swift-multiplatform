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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's BasicTooltipBox: shows `tooltip` by `content` on a long press or under the mouse, without any look of its own.
/// Material's TooltipBox has one.
public func BasicTooltipBox(positionProvider: PopupPositionProvider, tooltip: @escaping () -> Void, state: BasicTooltipState, modifier: Modifier = .empty,
                            focusable: Bool = true, enableUserInput: Bool = true, propagateMinConstraints: Bool = false,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let anchor = enableUserInput ? modifier.handleGestures(state).anchorSemantics(composeString("m3c_tooltip_long_press_label", "Show tooltip"), state, scope) : modifier
    Box(anchor, propagateMinConstraints: propagateMinConstraints, file: file, line: line, column: column) {
        if state.isVisible {
            Popup(popupPositionProvider: positionProvider, onDismissRequest: { if state.isVisible { state.dismiss() } }, properties: PopupProperties(focusable: focusable)) {
                Box(Modifier.empty.semantics { $0.liveRegion = .assertive; $0.paneTitle = composeString("m3c_tooltip_pane_description", "Tooltip") }, content: tooltip)
            }
        }
        content()
    }
    DisposableEffect(ObjectIdentifier(state), file: file, line: line, column: column) { { state.onDispose() } }
}

private extension Modifier {
    __consuming func handleGestures(_ state: BasicTooltipState) -> Modifier {
        pointerInput(ObjectIdentifier(state), "press") { scope in
            try await scope.awaitEachGesture { scope in
                let down = try await scope.awaitFirstDown(pass: .initial)
                guard down.type == .touch || down.type == .stylus else { return }
                do { _ = try await scope.withTimeout(scope.viewConfiguration.longPressTimeoutMillis) { try await $0.waitForUpOrCancellation(pass: .initial) } } catch is PointerEventTimeoutCancellationException {
                    Task { @MainActor in await state.show(.userInput) }
                    // The finger's next event isn't a tap on what is there.
                    for c in try await scope.awaitPointerEvent(.initial).changes { c.consume() }
                }
            }
        }.pointerInput(ObjectIdentifier(state), "hover") { scope in
            try await scope.awaitPointerEventScope { scope in
                while true {
                    let e = try await scope.awaitPointerEvent()
                    guard e.changes.first?.type == .mouse else { continue }
                    if e.type == .enter { Task { @MainActor in await state.show(.userInput) } } else if e.type == .exit { state.dismiss() }
                }
            }
        }
    }
    __consuming func anchorSemantics(_ label: String, _ state: BasicTooltipState, _ scope: TaskScope) -> Modifier {
        semantics(mergeDescendants: true) { $0.onLongClick(label: label) { scope.launch { await state.show(.default) }; return true } }
    }
}

/// Compose's `rememberBasicTooltipState`. Tooltips with the same mutex show one at a time.
public func rememberBasicTooltipState(initialIsVisible: Bool = false, isPersistent: Bool = true, mutatorMutex: MutatorMutex = BasicTooltipDefaults.GlobalMutatorMutex,
                                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> BasicTooltipState {
    remember(isPersistent, ObjectIdentifier(mutatorMutex), file: file, line: line, column: column) {
        DefaultBasicTooltipState(initialIsVisible: initialIsVisible, isPersistent: isPersistent, mutatorMutex: mutatorMutex)
    }
}

/// Compose's BasicTooltipState: whether a tooltip shows. One that isn't persistent goes away after a while.
public protocol BasicTooltipState: AnyObject {
    var isVisible: Bool { get }
    var isPersistent: Bool { get }
    /// Shows it, and returns when it is gone.
    @MainActor func show(_ mutatePriority: MutatePriority) async
    func dismiss()
    /// The tooltip left the composition.
    func onDispose()
}

/// Compose's `BasicTooltipState(…)`.
public final class DefaultBasicTooltipState: BasicTooltipState {
    private let visible: MutableState<Bool>, mutatorMutex: MutatorMutex
    public let isPersistent: Bool
    private var job: CheckedContinuation<Void, Never>?
    public init(initialIsVisible: Bool = false, isPersistent: Bool = true, mutatorMutex: MutatorMutex = BasicTooltipDefaults.GlobalMutatorMutex) {
        visible = mutableStateOf(initialIsVisible); self.isPersistent = isPersistent; self.mutatorMutex = mutatorMutex
    }
    public var isVisible: Bool { visible.value }
    @MainActor public func show(_ mutatePriority: MutatePriority = .default) async {
        await mutatorMutex.mutate(mutatePriority) { [self] in
            visible.value = true
            // One that goes by itself waits the same way, so that disposing ends it too.
            let timeout: Task<Void, Never>? = isPersistent ? nil : Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(BasicTooltipDefaults.TooltipDuration) * 1_000_000)
                if !Task.isCancelled { self.finish() }
            }
            await withTaskCancellationHandler {
                await withCheckedContinuation { if Task.isCancelled { $0.resume() } else { job = $0 } }
            } onCancel: { Task { @MainActor in self.finish() } }
            timeout?.cancel()
            visible.value = false
        }
    }
    public func dismiss() { visible.value = false }
    public func onDispose() { finish() }
    private func finish() { let j = job; job = nil; j?.resume() }
}

public enum BasicTooltipDefaults {
    /// Shared by all tooltips, so that one shows at a time.
    public static let GlobalMutatorMutex = MutatorMutex()
    /// How long one that isn't persistent shows, in milliseconds.
    public static let TooltipDuration: Int64 = 1500
}
#endif
