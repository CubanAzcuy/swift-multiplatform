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
package final class ClickableFocusNode: FocusTargetNode, KeyInputModifierNode, IndirectPointerInputModifierNode, CompositionLocalConsumerModifierNode {
    var source: MutableInteractionSource?
    var click: () -> Void = {}
    var longClick: (() -> Void)?
    var doubleClick: (() -> Void)?
    var haptics: (() -> Void)?

    private var focusInteraction: FocusInteraction.Focus?
    private var presses: [Key: PressInteraction.Press] = [:]
    private var longJobs: [Key: Task<Void, Never>] = [:], longDone: Set<Key> = []
    /// A key's first click that waits for a second (DoubleKeyClickState).
    private final class DoubleKeyClickState {
        var job: Task<Void, Never>?, done = false, doubleTapMinTimeMillisElapsed = false
    }
    private var doubleKeyClickStates: [Key: DoubleKeyClickState] = [:]

    package override init() {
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
    // The indirect pointer (ClickableNode and CombinedClickableNode.onIndirectPointerEvent): a tap on the pad presses and clicks.
    private var indirectDown: IndirectPointerInputChange?
    private var indirectPress: PressInteraction.Press?
    private var indirectDelay: Task<Void, Never>?, indirectLongJob: Task<Void, Never>?, indirectTapJob: Task<Void, Never>?
    private var indirectLongPressTriggered = false, indirectIsSecondTap = false, indirectIgnoreNextUp = false
    private var indirectFirstTapUpTime: Int64 = -1

    package func onIndirectPointerEvent(_ event: IndirectPointerEvent, pass: PointerEventPass) {
        if pass == .main {
            guard let down = indirectDown else {
                if let c = event.changes.first, event.changes.contains(where: \.changedToDownIgnoreConsumed) { indirectStart(c) }
                return
            }
            if indirectLongPressTriggered, !event.changes.allSatisfy(\.changedToUpIgnoreConsumed) { event.changes.forEach { $0.consume() }; return }
            if event.changes.allSatisfy({ indirectLongPressTriggered ? $0.changedToUpIgnoreConsumed : $0.changedToUp }) {
                let up = event.changes[0]
                up.consume()
                indirectUp(up.uptimeMillis, down)
            } else {
                let slop = currentValueOf(LocalViewConfiguration).touchSlop * PixelGrid.scale
                if event.changes.contains(where: { $0.isConsumed || hypot($0.position.x - down.position.x, $0.position.y - down.position.y) > slop }) {
                    indirectCancel()
                }
            }
        } else if pass == .final, let down = indirectDown, !indirectLongPressTriggered {
            if event.changes.contains(where: { $0.isConsumed && $0 !== down }) { indirectCancel() }
        }
    }
    package func onCancelIndirectPointerInput() { indirectCancel() }

    private func indirectStart(_ down: IndirectPointerInputChange) {
        down.consume()
        indirectDown = down
        let v = currentValueOf(LocalViewConfiguration)
        if indirectTapJob != nil {
            if down.uptimeMillis - indirectFirstTapUpTime < v.doubleTapMinTimeMillis { indirectIgnoreNextUp = true; return }
            indirectIsSecondTap = true
            indirectTapJob?.cancel(); indirectTapJob = nil
        }
        indirectLongPressTriggered = false
        let press = PressInteraction.Press(pressPosition: down.position)
        if owner?.delaysPressInteraction == true {
            indirectDelay = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 100_000_000)         // TapIndicationDelay
                guard !Task.isCancelled, let self else { return }
                self.indirectDelay = nil; self.indirectPress = press; self.interactions?.emit(press)
            }
        } else {
            indirectPress = press
            interactions?.emit(press)
        }
        if longClick != nil {
            let timeout = v.longPressTimeoutMillis
            indirectLongJob = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(timeout) * 1_000_000)
                guard !Task.isCancelled, let self else { return }
                self.longClick?(); self.haptics?()
                self.indirectLongPressTriggered = true
                self.indirectTapJob?.cancel(); self.indirectTapJob = nil; self.indirectLongJob = nil
            }
        }
    }
    private func indirectUp(_ uptime: Int64, _ down: IndirectPointerInputChange) {
        if !indirectIgnoreNextUp {
            if let job = indirectDelay {      // lifted before it showed: it shows now, and goes
                job.cancel(); indirectDelay = nil
                let press = PressInteraction.Press(pressPosition: down.position)
                interactions?.emit(press); interactions?.emit(PressInteraction.Release(press: press))
            } else if let p = indirectPress {
                interactions?.emit(PressInteraction.Release(press: p))
            }
            indirectPress = nil
            indirectFirstTapUpTime = uptime
            if !indirectLongPressTriggered {
                if indirectIsSecondTap { doubleClick?() }
                else if doubleClick != nil {
                    let timeout = currentValueOf(LocalViewConfiguration).doubleTapTimeoutMillis
                    indirectTapJob = Task { @MainActor [weak self] in
                        try? await Task.sleep(nanoseconds: UInt64(timeout) * 1_000_000)
                        guard !Task.isCancelled, let self else { return }
                        self.indirectTapJob = nil; self.click()
                    }
                } else { click() }
            }
        }
        indirectDown = nil; indirectIgnoreNextUp = false; indirectIsSecondTap = false
        indirectLongJob?.cancel(); indirectLongJob = nil; indirectLongPressTriggered = false
    }
    private func indirectCancel() {
        indirectDown = nil
        indirectDelay?.cancel(); indirectDelay = nil
        indirectLongJob?.cancel(); indirectLongJob = nil
        indirectTapJob?.cancel(); indirectTapJob = nil
        indirectIsSecondTap = false; indirectLongPressTriggered = false; indirectFirstTapUpTime = -1; indirectIgnoreNextUp = false
        if let p = indirectPress { indirectPress = nil; interactions?.emit(PressInteraction.Cancel(press: p)) }
    }

    package override func onDetach() { release(); indirectCancel(); super.onDetach() }
    package override func onReset() { release(); super.onReset() }

    package func onKeyEvent(_ event: KeyEvent) -> Bool {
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
    var haptics: (() -> Void)?
    static func == (a: Self, b: Self) -> Bool {
        a.callback === b.callback && a.source === b.source && (a.long == nil) == (b.long == nil) && (a.double == nil) == (b.double == nil)
    }
    func create() -> ClickableFocusNode { let n = ClickableFocusNode(); update(n); return n }
    func update(_ node: ClickableFocusNode) {
        node.source = source
        node.click = { [callback] in callback.fn() }
        node.longClick = long; node.doubleClick = double; node.haptics = haptics
    }
}
#endif
