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
final class ClickableFocusNode: FocusTargetNode, KeyInputModifierNode {
    var source: MutableInteractionSource?
    var click: () -> Void = {}
    var longClick: (() -> Void)?
    var doubleClick: (() -> Void)?
    var haptics: (() -> Void)?

    private var focusInteraction: FocusInteraction.Focus?
    private var presses: [Key: PressInteraction.Press] = [:]
    private var longJobs: [Key: Task<Void, Never>] = [:], longDone: Set<Key> = []
    private var firstClick: (key: Key, job: Task<Void, Never>)?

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
        firstClick?.job.cancel(); firstClick = nil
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
            if longClick != nil {
                longJobs[key] = Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    guard !Task.isCancelled, let self else { return }
                    self.longDone.insert(key); self.haptics?(); self.longClick?()
                }
            }
            return true
        }
        guard event.type == .keyUp, let p = presses.removeValue(forKey: key) else { return false }
        interactions?.emit(PressInteraction.Release(press: p))
        longJobs.removeValue(forKey: key)?.cancel()
        let wasLong = longDone.remove(key) != nil
        if wasLong { return true }
        guard doubleClick != nil else { click(); return true }
        if let first = firstClick, first.key == key {
            first.job.cancel(); firstClick = nil; doubleClick?()
        } else {
            firstClick = (key, Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 300_000_000)
                guard !Task.isCancelled, let self else { return }
                self.firstClick = nil; self.click()
            })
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
