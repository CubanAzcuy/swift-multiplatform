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
// Modified for SwiftMultiplatform: translated to Swift, with the key handling of AndroidComposeView. There is one owner for all windows: a popup or
// dialog is searched like a window of its own, and what had the focus behind it gets it back. The Mac, iPad and Apple TV have their own rules for keys here.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

protocol FocusOwnerProvider: AnyObject { var focusOwner: FocusOwner { get } }

/// ComposeView's focus state: the focused target, the focus search and the keys.
package final class FocusOwner: FocusManager {
    unowned let root: LayoutNode
    var overlays: () -> [LayoutNode] = { [] }
    var onFocusGained: () -> Void = {}
    #if os(Android) || os(Linux)
    /// Moves Android's focus on to the next view outside the content's; false when there is none.
    var leaveView: (FocusDirection) -> Bool = { _ in false }
    #endif
    init(root: LayoutNode) { self.root = root }

    // MARK: What has the focus

    private weak var activeFocusTargetNode: FocusTargetNode?
    package var focused: FocusTargetNode? { activeFocusTargetNode.flatMap { $0.isAttached ? $0 : nil } }
    var isFocusCaptured = false
    /// Who heard the last indirect pointer event, and the stand-ins for scroll containers.
    var indirectLastPath: [IndirectPointerInputModifierNode] = []
    private var indirectScrollNodes: [ObjectIdentifier: [Bool: IndirectScrollNode]] = [:]
    func indirectScrollNode(_ node: LayoutNode, _ vertical: Bool) -> IndirectScrollNode {
        if let n = indirectScrollNodes[ObjectIdentifier(node)]?[vertical], n.owner === node { return n }
        indirectScrollNodes = indirectScrollNodes.filter { $0.value.values.contains { $0.owner != nil } }
        let n = IndirectScrollNode(node, vertical)
        indirectScrollNodes[ObjectIdentifier(node), default: [:]][vertical] = n
        return n
    }
    /// Compose's focusable keeps the lazy list items around it composed while it has the focus.
    private var unpinFocused: (() -> Void)?
    /// The focused target and those around it, from the inside out, with what hears of them. Kept for when it has left the tree.
    private(set) var path: [FocusPathStep] = []

    private func setActive(_ t: FocusTargetNode?) {
        isFocusCaptured = false
        activeFocusTargetNode = t
        let old = unpinFocused
        unpinFocused = t?.owner.flatMap { lazyPin($0) }
        old?()
        path = []
        recordPath()
    }
    func recordPath() {
        guard let f = focused, isInTree(f) else { return }
        path = ([f] + f.focusAncestors).map(FocusPathStep.init)
    }
    func currentPath() -> [FocusPathStep] { recordPath(); return path }

    /// Whether the target's element is in the tree: movable content on its way is not.
    func isInTree(_ t: FocusTargetNode) -> Bool {
        guard t.isAttached else { return false }
        var n = t.owner
        while let x = n { if x === root { return true }; n = x.parent }
        return false
    }

    func focusGranted(to t: FocusTargetNode) {
        if usesKeys { remember(focused, before: t) }
        setActive(t)
        focusIsKeyboardDriven = armKeyboardFocus
        armKeyboardFocus = false
        onFocusGained()
    }
    /// After the callbacks of a change.
    func focusMoved() {
        #if canImport(UIKit)
        moved.value += 1
        #endif
        root.invalidateSemantics()
    }

    // What came with a composition (FocusInvalidationManager).
    var focusEventNodes: [Weak<ModifierNode>] = []
    var isInvalidationScheduled = false

    // MARK: Clearing

    package func clearFocus(force: Bool) { clearFocus(force: force, focusDirection: .exit) }
    @discardableResult package func clearFocus(force: Bool, focusDirection: FocusDirection) -> Bool {
        if !force, performCustomClearFocus(focusDirection) != .none { return false }
        return clearFocus(forced: force, refreshFocusEvents: true)
    }
    package func clearFocus(forced: Bool, refreshFocusEvents: Bool) -> Bool {
        guard activeFocusTargetNode != nil else { return true }
        let wasCaptured = isFocusCaptured
        if wasCaptured, !forced { return false }
        let steps = currentPath()
        setActive(nil)
        focusIsKeyboardDriven = false
        defer { focusMoved() }
        guard refreshFocusEvents else { return true }
        for (i, s) in steps.enumerated() { s.dispatch(i > 0 ? .activeParent : wasCaptured ? .captured : .active, .inactive, self) }
        return true
    }
    /// The root's `performCustomClearFocus`: may what has the focus let go of it? A target in another window doesn't make it leave its groups.
    func performCustomClearFocus(_ focusDirection: FocusDirection, inWindowOf other: FocusTargetNode? = nil) -> CustomDestinationResult {
        guard let f = focused else { return .none }
        if let other, other.window !== f.window { return isFocusCaptured ? .cancelled : .none }
        return (f.focusAncestors.last ?? f).performCustomClearFocus(focusDirection)
    }
    /// Lets go of the focus and gives it to the first target in that direction.
    @discardableResult func resetFocus(_ focusDirection: FocusDirection) -> Bool {
        clearFocus(force: false, focusDirection: focusDirection) && takeFocus(focusDirection)
    }
    func getFocusRect() -> CGRect? { focused?.focusRect }

    // MARK: Windows

    /// The front popup or dialog that takes the focus, else the content.
    private var searchRoots: [LayoutNode] {
        #if os(Android) || os(Linux)
        return [frontWindow ?? root]
        #else
        if let top = overlays().last(where: { $0.overlay?.focusable == true }) { return [top] }
        return [root] + overlays()
        #endif
    }
    private var rootFocusNode: FocusTargetNode {
        let t = FocusTargetNode()
        t.virtualRoots = searchRoots
        return t
    }

    static func targets(in node: LayoutNode) -> [FocusTargetNode] {
        var out: [FocusTargetNode] = []
        func visit(_ n: LayoutNode) {
            for m in n.allModifierNodes { if let t = m as? FocusTargetNode { out.append(t) } }
            for c in n.drawOrder { visit(c) }
        }
        visit(node)
        return out
    }
    /// Every focus target of the windows in front, whether or not it can have the focus.
    var traversal: [FocusTargetNode] { searchRoots.flatMap(Self.targets) }

    /// A lazy list took a row out: nothing in it may keep the focus.
    func releaseIfInside(_ node: LayoutNode) {
        guard let f = focused, let fn = f.owner, fn === node || fn.isDescendant(of: node) else { return }
        clearFocus(force: true)
    }

    #if os(Android) || os(Linux)
    /// What had the focus behind each popup or dialog that is open.
    private var beneath: [Weak<FocusTargetNode>] = []
    private var frontWindow: LayoutNode? {
        overlays().last { o in
            guard let spec = o.overlay else { return false }
            if case .dialog = spec.kind { return true }
            return spec.focusable
        }
    }

    /// Keys go to the front window: focus behind it waits there until the window is gone.
    func keepInFrontWindow() {
        if let f = focused, !isInTree(f) { clearFocus(force: true) }
        if let f = focused, f.window !== frontWindow ?? root {
            beneath.append(Weak(f))
            clearFocus(force: true)
        }
    }

    /// A popup or dialog closed.
    func restoreBeneath() {
        if let f = focused, !isInTree(f) { clearFocus(force: true) }
        guard focused == nil else { return }
        while let last = beneath.last {
            guard let t = last.value, isInTree(t) else { beneath.removeLast(); continue }
            if t.window !== frontWindow ?? root { return }
            beneath.removeLast()
            if t.canFocus { _ = t.performRequestFocus() }
            return
        }
    }

    func inputModeChanged(_ mode: InputMode) {
        if mode == .touch, let f = focused, !f.canFocus { clearFocus(force: true) }
    }
    #else
    func keepInFrontWindow() {}
    #endif

    // MARK: Moving

    @discardableResult package func moveFocus(_ focusDirection: FocusDirection) -> Bool { moveFocus(focusDirection, wrapAroundForOneDimensionalFocus: true) }
    /// `from`: where the search starts, if not from the focused target's own rectangle.
    package func moveFocus(_ focusDirection: FocusDirection, wrapAroundForOneDimensionalFocus: Bool, from: CGRect? = nil) -> Bool {
        keepInFrontWindow()
        // This move comes from the keyboard: it shows the ring.
        armKeyboardFocus = true
        defer { armKeyboardFocus = false }
        var requested = false
        let before = focused
        guard let found = focusSearch(focusDirection, from, { requested = $0.requestFocus(focusDirection); return requested }) else { return false }
        if found, before !== focused || requested { return true }
        guard focusDirection.is1dFocusSearch, wrapAroundForOneDimensionalFocus else { return false }
        return clearFocus(force: false, focusDirection: focusDirection) && takeFocus(focusDirection)
    }
    func takeFocus(_ focusDirection: FocusDirection, _ previouslyFocusedRect: CGRect? = nil) -> Bool {
        focusSearch(focusDirection, previouslyFocusedRect) { $0.requestFocus(focusDirection) } ?? false
    }
    /// nil when a custom destination cancelled the move.
    func focusSearch(_ focusDirection: FocusDirection, _ focusedRect: CGRect?, _ onFound: (FocusTargetNode) -> Bool) -> Bool? {
        let source = focused
        if let source {
            switch source.customFocusSearch(focusDirection) {
            case .cancel: return nil
            case .redirect: return focused.map(onFound)
            case .usual: break
            case .to(let r): return r.findFocusTarget(onFound)
            }
        }
        var asked = false
        let found = rootFocusNode.focusSearch(focusDirection, source, focusedRect) {
            if $0 === source { return false }
            asked = true
            return onFound($0)
        }
        #if os(tvOS)
        // A list may lie partly under what has the focus (the side menu): the list as a whole isn't further on then, its rows are.
        // Not when something was found and refused.
        if found == false, !asked, let source, [.left, .right, .up, .down].contains(focusDirection), let next = rootFocusNode.nearestStopBeneath(source, focusDirection) { return onFound(next) }
        #endif
        return found
    }

    /// The focused element scrolls into sight. Controls and text fields with rules of their own do it themselves.
    func showFocused(_ t: FocusTargetNode) {
        #if canImport(UIKit)   // elsewhere every gain of focus, as Compose
        guard InputModeManager.shared.current == .keyboard, type(of: t) == FocusTargetNode.self else { return }
        #endif
        Task { @MainActor [weak t] in
            guard let t, let node = t.owner else { return }
            let b = BringIntoViewRequesterNode(BringIntoViewRequester())
            b.owner = node
            b.around = t
            await b.show(nil)
        }
    }

    // MARK: Keys

    private var keysCurrentlyDown: Set<Key> = []
    /// A key let go that wasn't pressed here belongs to whatever had the focus before.
    private func validateKeyEvent(_ e: KeyEvent) -> Bool {
        switch e.type {
        case .keyDown: keysCurrentlyDown.insert(e.key)
        case .keyUp: return keysCurrentlyDown.remove(e.key) != nil
        case .unknown: break
        }
        return true
    }

    /// The key modifiers around the focused target and those right behind it, outermost first. Without a focus only the root's.
    private func keyPath() -> [KeyInputModifierNode] {
        guard let f = focused, let own = f.owner else { return (searchRoots.first ?? root).allModifierNodes.compactMap { $0 as? KeyInputModifierNode } }
        var out: [KeyInputModifierNode] = [], n: LayoutNode? = own
        while let x = n {
            var list = x.allModifierNodes
            if x === own, let i = list.firstIndex(where: { $0 === f }), let next = list[(i + 1)...].firstIndex(where: { $0 is FocusTargetNode }) { list.removeSubrange(next...) }
            out.insert(contentsOf: list.compactMap { $0 as? KeyInputModifierNode }, at: 0)
            n = x.isOverlay ? nil : x.parent
        }
        return out
    }
    /// Previews from the root in, what is focused itself, then `onKeyEvent` from the focus out. False: nobody wanted it.
    func dispatchKeyEvent(_ e: KeyEvent, onFocusedItem: () -> Bool = { false }) -> Bool {
        invalidateNodes()
        guard validateKeyEvent(e) else { return false }
        let path = keyPath()
        return path.contains { $0.onPreKeyEvent(e) } || onFocusedItem() || path.reversed().contains { $0.onKeyEvent(e) }
    }

    #if os(Android) || os(Linux)
    /// What AndroidComposeView does with a key nothing else wanted.
    func navigate(_ e: KeyEvent) -> Bool {
        guard e.type == .keyDown, let direction = Self.navigationDirection(e.key, shift: e.isShiftPressed) else { return false }
        // AndroidComposeView: at the end of the content Tab goes on to the view after it, and comes around only if there is none.
        guard direction.is1dFocusSearch else { return moveFocus(direction) }
        if moveFocus(direction, wrapAroundForOneDimensionalFocus: false) { return true }
        if leaveView(direction) { return true }
        return moveFocus(direction)
    }
    /// Compose's `KeyEvent.toFocusDirection`.
    static func navigationDirection(_ key: Key, shift: Bool) -> FocusDirection? {
        switch key {
        case .Tab: shift ? .previous : .next
        case .NavigateNext: .next
        case .NavigatePrevious: .previous
        case .DirectionRight: .right
        case .DirectionLeft: .left
        case .DirectionUp, .PageUp: .up
        case .DirectionDown, .PageDown: .down
        case .DirectionCenter, .Enter, .NumPadEnter: .enter
        case .Back, .Escape: .exit
        default: nil
        }
    }
    /// Android's FOCUS_* of a direction; 0 where it has none.
    static func androidDirection(_ d: FocusDirection) -> Int32 {
        switch d {
        case .up: 33
        case .down: 130
        case .left: 17
        case .right: 66
        case .next: 2
        case .previous: 1
        default: 0
        }
    }
    static func direction(android d: Int32) -> FocusDirection? {
        [33: .up, 130: .down, 17: .left, 66: .right, 2: .next, 1: .previous][d]
    }
    #else
    /// A key, then what the Mac and iPad do with it: Tab and the arrows move the focus, Escape ends it.
    func dispatchKey(_ e: KeyEvent) -> Bool {
        if interceptBeforeSoftKeyboard(e) || dispatchKeyEvent(e) { return true }
        guard e.type == .keyDown else { return false }
        switch e.key {
        case .Tab, .DirectionUp, .DirectionDown, .DirectionLeft, .DirectionRight: keysBegan()
        default: break
        }
        switch e.key {
        case .Tab: return moveFocus(e.isShiftPressed ? .previous : .next)
        case .DirectionUp: return focused != nil && moveFocus(.up)
        case .DirectionDown: return focused != nil && moveFocus(.down)
        case .DirectionLeft: return focused != nil && moveFocus(.left)
        case .DirectionRight: return focused != nil && moveFocus(.right)
        case .Escape:
            if focused != nil { clearFocus(force: false); return true }
            return false
        default: return false
        }
    }
    #endif

    // MARK: Keyboard or touch (Mac, iPad)

    /// Whether the focus arrived from the keyboard or the system's focus engine rather than a tap or a request: only then it has a ring.
    private(set) var focusIsKeyboardDriven = false
    /// Set around a requestFocus that must count as the keyboard's; used up by it.
    var armKeyboardFocus = false
    /// True from the first Tab or arrow until the next touch. Controls take the focus only then.
    private(set) var usesKeys = false
    func keysBegan() {
        usesKeys = true
        #if canImport(UIKit)
        InputModeManager.shared.set(.keyboard)
        #endif
    }
    /// A touch: what only the keyboard can focus lets go, text fields stay.
    func touched() {
        #if canImport(UIKit) && !os(tvOS)
        guard usesKeys || InputModeManager.shared.current == .keyboard else { return }      // keyboard mode an app asked for ends too
        #else
        guard usesKeys else { return }
        #endif
        usesKeys = false
        #if canImport(UIKit)
        InputModeManager.shared.set(.touch)
        #endif
        returnTo = []
        if let f = focused, !f.canFocus { clearFocus(force: true) }
    }

    /// Where the focus was before it went into a menu, dialog or sheet; it goes back there when that closes.
    private var returnTo: [Weak<FocusTargetNode>] = []
    private func remember(_ from: FocusTargetNode?, before to: FocusTargetNode) {
        guard let from, let w = to.window, w.isOverlay, from.window !== w else { return }
        returnTo.append(Weak(from))
    }
    func lost(_ t: FocusTargetNode) {
        guard focused === t, usesKeys, !returnTo.isEmpty else { return }
        // After the closing pass: what was covered may only now be reachable again.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.usesKeys, self.focused == nil else { return }
            while let back = self.returnTo.popLast() {
                guard let n = back.value, n.canFocus else { continue }
                self.armKeyboardFocus = true
                n.requestFocus()
                self.armKeyboardFocus = false
                return
            }
        }
    }

    #if canImport(UIKit)
    /// Counts the focus' moves; for what is composed after them (`MacListKeys`).
    package let moved = mutableStateOf(0)
    /// The Mac list that was clicked last.
    package weak var list: AnyObject?
    #endif
}
#endif
