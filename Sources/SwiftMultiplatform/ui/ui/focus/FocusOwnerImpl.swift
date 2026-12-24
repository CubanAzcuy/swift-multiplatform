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
// Modified for SwiftMultiplatform: translated to Swift, with the focus properties of FocusProperties.kt, the custom enter and exit of FocusTransactions.kt and the key handling of AndroidComposeView. A popup or dialog is searched like a window of its own.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension Key {
    public static let DirectionCenter = Key(-23)

    /// Android's key code as a Key.
    static func android(_ code: Int32) -> Key {
        switch code {
        case 19: return .DirectionUp
        case 20: return .DirectionDown
        case 21: return .DirectionLeft
        case 22: return .DirectionRight
        case 23: return .DirectionCenter
        case 29: return .A
        case 31: return .C
        case 50: return .V
        case 52: return .X
        case 54: return .Z
        case 61: return .Tab
        case 62: return .Spacebar
        case 66, 160: return .Enter
        case 67: return .Backspace
        case 92: return .PageUp
        case 93: return .PageDown
        case 111: return .Escape
        case 112: return .Delete
        case 122: return .MoveHome
        case 123: return .MoveEnd
        default: return Key(0x10000 + Int(code))
        }
    }
}

extension FocusTargetNode {
    /// fetchFocusProperties: the modifiers between this target and the one above it, nearest first.
    var searchProperties: FocusProperties {
        let p = FocusProperties()
        guard virtualRoot == nil, let node = owner else { p.canFocus = false; return p }
        p.canFocus = focusability.canFocus
        var n: LayoutNode? = node
        while let x = n {
            var list = x.allModifierNodes
            if x === node, let i = list.firstIndex(where: { $0 === self }) { list = Array(list[..<i]) }
            for m in list.reversed() {
                if m is FocusTargetNode { return p }
                (m as? FocusPropertiesModifierNode)?.applyFocusProperties(p)
            }
            n = x.parent
        }
        return p
    }
}

extension FocusOwner {
    /// The front popup or dialog that takes the focus, else the content.
    private var frontWindow: LayoutNode? {
        overlays().last { o in
            guard let spec = o.overlay else { return false }
            if case .dialog = spec.kind { return true }
            return spec.focusable
        }
    }
    private func isInside(_ t: FocusTargetNode, _ window: LayoutNode) -> Bool {
        var n = t.owner
        while let x = n { if x === window { return true }; if x.isOverlay { return false }; n = x.parent }
        return window === root
    }
    private var searchRoot: FocusTargetNode {
        let t = FocusTargetNode()
        t.virtualRoot = frontWindow ?? root
        return t
    }

    /// Whether the target's element is still on screen's tree.
    private func isThere(_ t: FocusTargetNode) -> Bool {
        guard t.isAttached else { return false }
        var n = t.owner
        while let x = n { if x === root { return true }; n = x.parent }
        return false
    }

    /// Keys go to the front window: focus behind it waits there until the window is gone.
    func keepInFrontWindow() {
        if let f = focused, !isThere(f) { clearFocus(force: true) }
        let window = frontWindow ?? root
        if let f = focused, !isInside(f, window) {
            beneath.append(Weak(f))
            clearFocus(force: true)
        }
    }

    /// A popup or dialog closed.
    func restoreBeneath() {
        if let f = focused, !isThere(f) { clearFocus(force: true) }
        guard focused == nil else { return }
        let window = frontWindow ?? root
        while let last = beneath.last {
            guard let t = last.value, isThere(t) else { beneath.removeLast(); continue }
            if !isInside(t, window) { return }
            beneath.removeLast()
            if t.searchProperties.canFocus { setFocus(t) }
            return
        }
    }

    /// A lazy list took a row out: nothing in it may keep the focus.
    func releaseIfInside(_ node: LayoutNode) {
        guard let f = focused, let fn = f.owner, fn === node || fn.isDescendant(of: node) else { return }
        clearFocus(force: true)
        Self.targets(in: node).forEach { $0.notifyIfChanged() }     // the row is out of the tree already
        f.notifyIfChanged()
    }

    func inputModeChanged(_ mode: InputMode) {
        if mode == .touch, let f = focused, !f.searchProperties.canFocus { clearFocus(force: true) }
        if mode == .keyboard {
            // Lazy lists compose a line past each end for the search.
            func visit(_ n: LayoutNode) {
                if case .lazyColumn = n.kind { n.requestLayout() }
                for c in n.children { visit(c) }
            }
            visit(root)
        }
    }

    private func requester(_ direction: FocusDirection, of t: FocusTargetNode) -> FocusRequester {
        t.searchProperties.requester(direction)
    }

    /// nil when a custom destination cancelled the move.
    private func search(_ direction: FocusDirection, _ onFound: (FocusTargetNode) -> Bool) -> Bool? {
        keepInFrontWindow()
        let source = focused
        if let source {
            var custom = requester(direction, of: source)
            if (direction == .left || direction == .right) {
                let p = source.searchProperties, rtl = source.owner?.layoutDirection == .rtl
                let sided = (direction == .left) != rtl ? p.start : p.end
                if sided !== FocusRequester.Default { custom = sided }
            }
            if direction != .enter && direction != .exit {
                if custom === FocusRequester.Cancel { return nil }
                if !custom.isSentinel { return custom.requestFocus() }
            }
        }
        let top = searchRoot
        let found: (FocusTargetNode) -> Bool = { $0 === source ? false : onFound($0) }
        switch direction {
        case .next, .previous: return top.oneDimensionalFocusSearch(direction, found)
        case .up, .down, .left, .right: return top.twoDimensionalFocusSearch(direction, nil, found)
        case .enter:
            guard let source else { return false }
            return source.twoDimensionalFocusSearch(source.owner?.layoutDirection == .rtl ? .left : .right, nil, found)
        case .exit:
            var p = source?.focusParent
            while let t = p, !t.searchProperties.canFocus { p = t.focusParent }
            return p.map(found) ?? false
        }
    }

    /// Takes the focus for a search: the groups being left and entered may send it elsewhere.
    private func take(_ t: FocusTargetNode) -> Bool {
        func groups(_ t: FocusTargetNode?) -> [FocusTargetNode] {
            var out: [FocusTargetNode] = [], p = t?.focusParent
            while let x = p { out.append(x); p = x.focusParent }
            return out
        }
        let before = focused, old = groups(before), new = groups(t)
        for g in old where !new.contains(where: { $0 === g }) && g !== t {
            let p = g.searchProperties
            if let r = g.restorer, let had = before, isAncestor(g, of: had) { r.saved = had }
            if p.exit === FocusRequester.Cancel { return false }
            if !p.exit.isSentinel { return p.exit.requestFocus() }
        }
        for g in new.reversed() where g !== before && !old.contains(where: { $0 === g }) {
            let p = g.searchProperties
            if let r = g.restorer {
                if let s = r.saved, s !== t, s.isAttached, s.owner != nil, isAncestor(g, of: s), s.searchProperties.canFocus { return setFocus(s) }
                if r.saved == nil, r.fallback === FocusRequester.Cancel { return false }
                if r.saved == nil, !r.fallback.isSentinel, r.fallback.requestFocus() { return true }
            }
            if p.enter === FocusRequester.Cancel { return false }
            if !p.enter.isSentinel { return p.enter.requestFocus() }
        }
        return setFocus(t)
    }

    func composeMoveFocus(_ direction: FocusDirection, wrap: Bool = true) -> Bool {
        armKeyboardFocus = true
        defer { armKeyboardFocus = false }
        keepInFrontWindow()
        var took: Bool?
        let found = search(direction) { let ok = take($0); took = ok; return ok }
        guard let found else { return false }
        if found, took != false { return true }
        if (direction == .next || direction == .previous), wrap, focused != nil {
            // Round again from the start, unless the focus is held.
            if let f = focused, f.captured { return false }
            let held = focused
            clearFocus(force: false)
            if search(direction, { take($0) }) == true { return true }
            if let held { setFocus(held) }
        }
        return false
    }

    // MARK: Keys

    /// The key modifiers from the root to the focused element, outermost first.
    private func keyPath() -> [KeyInputModifierNode] {
        var chain: [LayoutNode] = []
        var n: LayoutNode? = focused?.owner ?? frontWindow ?? root
        while let x = n { chain.insert(x, at: 0); n = x.parent }
        return chain.flatMap { $0.allModifierNodes.compactMap { $0 as? KeyInputModifierNode } }
    }
    func previewKey(_ e: KeyEvent) -> Bool { keyPath().contains { $0.onPreKeyEvent(e) } }
    func bubbleKey(_ e: KeyEvent) -> Bool { keyPath().reversed().contains { $0.onKeyEvent(e) } }

    /// What AndroidComposeView does with a key nothing else wanted.
    func navigate(_ e: KeyEvent) -> Bool {
        guard e.type == .keyDown else { return false }
        let direction: FocusDirection
        switch e.key {
        case .Tab: direction = e.isShiftPressed ? .previous : .next
        case .DirectionRight: direction = .right
        case .DirectionLeft: direction = .left
        case .DirectionUp, .PageUp: direction = .up
        case .DirectionDown, .PageDown: direction = .down
        case .DirectionCenter, .Enter: direction = .enter
        case .Escape: direction = .exit
        default: return false
        }
        return composeMoveFocus(direction)
    }

    /// The focused element scrolls into sight.
    func showFocused(_ t: FocusTargetNode) {
        guard InputModeManager.shared.current == .keyboard else { return }
        Task { @MainActor [weak t] in
            guard let t, let node = t.owner else { return }
            let b = BringIntoViewRequesterNode(BringIntoViewRequester())
            b.owner = node
            b.around = t
            await b.bringIntoView(nil)
        }
    }
}
#endif
