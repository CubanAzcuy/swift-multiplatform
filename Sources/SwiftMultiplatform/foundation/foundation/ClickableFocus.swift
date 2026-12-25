/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: the focus and key half of Clickable.kt and Focusable.kt, translated to Swift; touches stay in the clickable modifiers. No click sound.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A clickable element's focus target: takes the focus from a keyboard (never in touch mode),
/// tells its interaction source, and clicks on Enter, numpad Enter, Space and the D-pad's centre.
final class ClickableFocusNode: FocusTargetNode, KeyInputModifierNode, CompositionLocalConsumerModifierNode {
    var source: MutableInteractionSource?
    var click: () -> Void = {}
    var longClick: (() -> Void)?
    var doubleClick: (() -> Void)?

    private var focusInteraction: FocusInteraction.Focus?
    private var presses: [Key: PressInteraction.Press] = [:]
    private var longJobs: [Key: Task<Void, Never>] = [:], longDone: Set<Key> = []
    /// A key's first click that waits for a second (DoubleKeyClickState).
    private final class DoubleKeyClickState {
        var job: Task<Void, Never>?, done = false, doubleTapMinTimeMillisElapsed = false
    }
    private var doubleKeyClickStates: [Key: DoubleKeyClickState] = [:]

    override init() {
        super.init()
        focusability = .systemDefined
        onFocusChange = { [weak self] old, new in if old.isFocused != new.isFocused { self?.changed(new.isFocused) } }
    }

    /// The source the element was given, else the one its indication draws from.
    private var interactions: MutableInteractionSource? {
        source ?? owner?.allModifierNodes.lazy.compactMap { $0 as? LazyIndicationNode }.first?.ensureSource()
    }

    private func changed(_ focused: Bool) {
        if focused {
            guard focusInteraction == nil else { return }
            let f = FocusInteraction.Focus(); focusInteraction = f; interactions?.emit(f)
        } else {
            release()
        }
    }
    private func release() {
        for p in presses.values { interactions?.emit(PressInteraction.Cancel(press: p)) }
        presses.removeAll()
        longJobs.values.forEach { $0.cancel() }; longJobs.removeAll(); longDone.removeAll()
        doubleKeyClickStates.values.forEach { $0.job?.cancel() }; doubleKeyClickStates.removeAll()
        if let f = focusInteraction { focusInteraction = nil; interactions?.emit(FocusInteraction.Unfocus(focus: f)) }
    }
    override func onDetach() { release(); super.onDetach() }
    override func onReset() { release(); super.onReset() }

    func onKeyEvent(_ event: KeyEvent) -> Bool {
        let key = event.key
        guard key == .Enter || key == .NumPadEnter || key == .Spacebar || key == .DirectionCenter else { return false }
        if event.type == .keyDown {
            if presses[key] != nil { return false }         // a repeat
            let size = nodeSize
            let p = PressInteraction.Press(pressPosition: CGPoint(x: size.width / 2, y: size.height / 2))
            presses[key] = p
            interactions?.emit(p)
            if longClick != nil, longJobs[key] == nil {
                let timeout = currentValueOf(LocalViewConfiguration).longPressTimeoutMillis
                longJobs[key] = Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: UInt64(timeout) * 1_000_000)
                    guard !Task.isCancelled, let self else { return }
                    self.longDone.insert(key); self.longClick?()
                }
            }
            // The second press: too soon after the first one it is no double click, and the first one counts.
            if let state = doubleKeyClickStates[key] {
                if !state.done {
                    state.job?.cancel()
                    if !state.doubleTapMinTimeMillisElapsed { click(); doubleKeyClickStates[key] = nil }
                } else {
                    doubleKeyClickStates[key] = nil
                }
            }
            return true
        }
        guard event.type == .keyUp, let p = presses.removeValue(forKey: key) else { return false }
        interactions?.emit(PressInteraction.Release(press: p))
        longJobs.removeValue(forKey: key)?.cancel()
        let wasLong = longDone.remove(key) != nil
        guard doubleClick != nil else { if !wasLong { click() }; return true }
        if doubleKeyClickStates[key] == nil {
            if wasLong { return true }
            let state = DoubleKeyClickState()
            doubleKeyClickStates[key] = state
            let v = currentValueOf(LocalViewConfiguration), least = v.doubleTapMinTimeMillis, timeout = v.doubleTapTimeoutMillis
            state.job = Task { @MainActor [weak self, weak state] in
                try? await Task.sleep(nanoseconds: UInt64(least) * 1_000_000)
                if Task.isCancelled { return }
                state?.doubleTapMinTimeMillisElapsed = true
                try? await Task.sleep(nanoseconds: UInt64(max(0, timeout - least)) * 1_000_000)
                guard !Task.isCancelled, let self else { return }
                state?.done = true
                self.click()
            }
        } else {
            if !wasLong { doubleClick?() }
            doubleKeyClickStates[key] = nil
        }
        return true
    }
}

struct ClickableFocusElement: ModifierNodeElement {
    let callback: Callback
    var source: MutableInteractionSource?
    var long: (() -> Void)?
    var double: (() -> Void)?
    static func == (a: Self, b: Self) -> Bool {
        a.callback === b.callback && a.source === b.source && (a.long == nil) == (b.long == nil) && (a.double == nil) == (b.double == nil)
    }
    func create() -> ClickableFocusNode { let n = ClickableFocusNode(); update(n); return n }
    func update(_ node: ClickableFocusNode) {
        node.source = source
        node.click = { [callback] in callback.fn() }
        node.longClick = long; node.doubleClick = double
    }
}
#endif
