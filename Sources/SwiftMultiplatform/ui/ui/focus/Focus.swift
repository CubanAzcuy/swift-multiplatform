/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.ui.focus + ui.input.key: focus targets, requesters, properties, FocusManager,
// key events and keyboard shortcuts. Hardware keyboards drive it through ComposeView's presses.

public enum FocusDirection: Equatable {
    case next, previous, up, down, left, right, enter, exit
    public static let Next = FocusDirection.next, Previous = FocusDirection.previous
    public static let Up = FocusDirection.up, Down = FocusDirection.down
    public static let Left = FocusDirection.left, Right = FocusDirection.right
    public static let Enter = FocusDirection.enter, Exit = FocusDirection.exit
}

public struct FocusState: Equatable, CustomStringConvertible {
    public let isFocused: Bool
    public let hasFocus: Bool
    public let isCaptured: Bool
    public static let inactive = FocusState(isFocused: false, hasFocus: false, isCaptured: false)
    public var description: String { isCaptured ? "Captured" : isFocused ? "Active" : hasFocus ? "ActiveParent" : "Inactive" }
}

/// Compose's FocusTargetModifierNode.
public protocol FocusTargetModifierNode: ModifierNode {
    var focusState: FocusState { get }
    @discardableResult func requestFocus() -> Bool
}

/// Receives the focus state of the next focus target (Compose's FocusEventModifierNode).
public protocol FocusEventModifierNode: ModifierNode {
    func onFocusEvent(_ focusState: FocusState)
}

/// Compose's FocusProperties.
public final class FocusProperties {
    public var canFocus = true
    public var next: FocusRequester = .Default
    public var previous: FocusRequester = .Default
    public var up: FocusRequester = .Default
    public var down: FocusRequester = .Default
    public var left: FocusRequester = .Default
    public var right: FocusRequester = .Default
    public var start: FocusRequester = .Default
    public var end: FocusRequester = .Default
    public var enter: FocusRequester = .Default
    public var exit: FocusRequester = .Default
    init() {}
    func requester(_ d: FocusDirection) -> FocusRequester {
        switch d {
        case .next: return next
        case .previous: return previous
        case .up: return up
        case .down: return down
        case .left: return left
        case .right: return right
        case .enter: return enter
        case .exit: return exit
        }
    }
}

public protocol FocusPropertiesModifierNode: ModifierNode {
    func applyFocusProperties(_ properties: FocusProperties)
}

/// Compose's FocusRequester: `Modifier.focusRequester(r)`, then `r.requestFocus()`.
public final class FocusRequester {
    /// No custom destination (default focus search).
    public static let Default = FocusRequester(sentinel: true)
    /// Block focus movement in that direction.
    public static let Cancel = FocusRequester(sentinel: true)
    let isSentinel: Bool
    private var nodes: [Weak<FocusRequesterNode>] = []

    public init() { isSentinel = false }
    private init(sentinel: Bool) { isSentinel = sentinel }

    func attach(_ n: FocusRequesterNode) { nodes.removeAll { $0.value == nil || $0.value === n }; nodes.append(Weak(n)) }
    func detach(_ n: FocusRequesterNode) { nodes.removeAll { $0.value == nil || $0.value === n } }

    /// Focuses the first focus target at or below the element this requester is attached to.
    @discardableResult
    public func requestFocus() -> Bool {
        for n in nodes.compactMap(\.value) {
            if let t = n.firstTarget(), t.requestFocus() { return true }
        }
        return false
    }

    /// Clears focus from the target if it has it.
    @discardableResult
    public func freeFocus() -> Bool {
        for n in nodes.compactMap(\.value) {
            if let t = n.firstTarget(), t.focusState.hasFocus, let owner = t.focusOwner {
                owner.clearFocus(force: true)
                return true
            }
        }
        return false
    }

    /// Keeps focus on the target until `freeFocus` (text field with invalid input).
    @discardableResult
    public func captureFocus() -> Bool {
        for n in nodes.compactMap(\.value) {
            if let t = n.firstTarget(), t.focusState.isFocused { t.captured = true; t.focusOwner?.notifyAll(); return true }
        }
        return false
    }

    @discardableResult
    public func freeCapture() -> Bool {
        for n in nodes.compactMap(\.value) {
            if let t = n.firstTarget(), t.captured { t.captured = false; t.focusOwner?.notifyAll(); return true }
        }
        return false
    }
}

/// Compose's FocusManager.
public protocol FocusManager: AnyObject {
    func clearFocus(force: Bool)
    @discardableResult func moveFocus(_ direction: FocusDirection) -> Bool
}

public extension FocusManager {
    func clearFocus() { clearFocus(force: false) }
}

final class NoFocusManager: FocusManager {
    func clearFocus(force: Bool) {}
    func moveFocus(_ direction: FocusDirection) -> Bool { false }
}

public let LocalFocusManager = staticCompositionLocalOf { NoFocusManager() as FocusManager }

// MARK: - Nodes

class FocusTargetNode: ModifierNode, FocusTargetModifierNode {
    var captured = false
    #if os(Android) || os(Linux)
    var focusability = Focusability.always
    /// Set on the node a search starts from, which stands for a window.
    var virtualRoot: LayoutNode?
    #endif
    var onFocusChange: ((FocusState, FocusState) -> Void)?
    private var last = FocusState.inactive

    var focusOwner: FocusOwner? { (owner?.rootOwner as? FocusOwnerProvider)?.focusOwner }

    var focusState: FocusState {
        guard let owner = focusOwner, let focused = owner.focused else { return .inactive }
        if focused === self { return FocusState(isFocused: true, hasFocus: true, isCaptured: captured) }
        return FocusState(isFocused: false, hasFocus: owner.isAncestor(self, of: focused), isCaptured: false)
    }

    /// fetchFocusProperties: the modifiers between this target and the one above it, nearest first. Those of a target further up are its own.
    /// `focusBlocked` alone counts for everything inside.
    var properties: FocusProperties {
        let p = FocusProperties()
        guard let node = owner else { return p }
        var n: LayoutNode? = node, own = true
        while let x = n {
            var list = x.allModifierNodes
            if x === node, let i = list.firstIndex(where: { $0 === self }) { list = Array(list[..<i]) }
            for m in list.reversed() {
                if m is FocusTargetNode { own = false }
                if own { (m as? FocusPropertiesModifierNode)?.applyFocusProperties(p) }
                if let b = m as? FocusBlockNode, b.blocked() { p.canFocus = false; return p }
            }
            n = x.parent
        }
        return p
    }

    #if os(Android) || os(Linux)
    var canFocus: Bool { isAttached && searchProperties.canFocus }
    #else
    var canFocus: Bool { properties.canFocus && isAttached }
    #endif
    /// Whether the system's focus engine may stop here.
    var canFocusFromSystem: Bool { canFocus }

    @discardableResult
    func requestFocus() -> Bool {
        guard canFocus, let owner = focusOwner else { return false }
        return owner.setFocus(self)
    }

    func notifyIfChanged() {
        let s = focusState
        if s != last { let old = last; last = s; onFocusChange?(old, s) }
    }

    override func onDetach() {
        if let o = focusOwner, o.focused === self { o.focused = nil; o.notifyAll() }
    }
}

final class FocusRequesterNode: ModifierNode {
    var requester: FocusRequester
    init(_ r: FocusRequester) { requester = r }
    override func onAttach() { requester.attach(self) }
    override func onDetach() { requester.detach(self) }

    /// The first focus target after this node in its chain, else the first in its subtree.
    func firstTarget() -> FocusTargetNode? {
        guard let node = owner else { return nil }
        var after = false
        for m in node.allModifierNodes {
            if m === self { after = true; continue }
            if after, let t = m as? FocusTargetNode, t.canFocus { return t }
        }
        for c in node.children { if let t = FocusOwner.targets(in: c).first(where: { $0.canFocus }) { return t } }
        return nil
    }
}

final class FocusEventNode: ModifierNode, FocusEventModifierNode {
    var onEvent: (FocusState) -> Void
    let onlyChanges: Bool
    var last: FocusState?
    init(_ f: @escaping (FocusState) -> Void, onlyChanges: Bool) { onEvent = f; self.onlyChanges = onlyChanges }
    func onFocusEvent(_ focusState: FocusState) {
        if onlyChanges, last == focusState { return }
        last = focusState
        onEvent(focusState)
    }
}

final class FocusPropertiesNode: ModifierNode, FocusPropertiesModifierNode {
    var block: (FocusProperties) -> Void
    init(_ b: @escaping (FocusProperties) -> Void) { block = b }
    func applyFocusProperties(_ properties: FocusProperties) { block(properties) }
}

/// Nothing inside takes the focus while `blocked`: pages that are kept but not shown, for the Apple TV's focus engine. Not in Compose, where
/// `focusProperties` reach the next target only.
final class FocusBlockNode: ModifierNode {
    var blocked: () -> Bool
    init(_ b: @escaping () -> Bool) { blocked = b }
}
struct FocusBlockElement: ModifierNodeElement {
    let blocked: Lambda<() -> Bool>
    func create() -> FocusBlockNode { FocusBlockNode { [blocked] in blocked.fn() } }
    func update(_ node: FocusBlockNode) { node.blocked = { [blocked] in blocked.fn() } }
}
extension Modifier {
    func focusBlocked(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ blocked: @escaping () -> Bool) -> Modifier {
        then(FocusBlockElement(blocked: memoLambda(file, line, column, blocked)))
    }
}

// MARK: - Elements

struct FocusTargetElement: ModifierNodeElement {
    func create() -> FocusTargetNode { FocusTargetNode() }
    func update(_ node: FocusTargetNode) {}
}

#if os(Android) || os(Linux)
struct FocusGroupElement: ModifierNodeElement {
    func create() -> FocusTargetNode { let n = FocusTargetNode(); n.focusability = .never; return n }
    func update(_ node: FocusTargetNode) {}
}
#endif

struct FocusRequesterElement: ModifierNodeElement {
    let requester: FocusRequester
    static func == (a: Self, b: Self) -> Bool { a.requester === b.requester }
    func create() -> FocusRequesterNode { FocusRequesterNode(requester) }
    func update(_ node: FocusRequesterNode) {
        if node.requester !== requester { node.requester.detach(node); node.requester = requester; requester.attach(node) }
    }
}

struct FocusEventElement: ModifierNodeElement {
    let callback: Lambda<(FocusState) -> Void>
    let onlyChanges: Bool
    func create() -> FocusEventNode { FocusEventNode({ [callback] in callback.fn($0) }, onlyChanges: onlyChanges) }
    func update(_ node: FocusEventNode) { node.onEvent = { [callback] in callback.fn($0) } }
}

struct FocusPropertiesElement: ModifierNodeElement {
    let block: Lambda<(FocusProperties) -> Void>
    func create() -> FocusPropertiesNode { FocusPropertiesNode({ [block] in block.fn($0) }) }
    func update(_ node: FocusPropertiesNode) { node.block = { [block] in block.fn($0) } }
}

public extension Modifier {
    /// Makes this element a focus target (Compose's `focusTarget()`).
    func focusTarget() -> Modifier { then(FocusTargetElement()) }

    /// Compose's `focusable(enabled)`: a focus target that keyboards can reach.
    func focusable(_ enabled: Bool = true) -> Modifier {
        #if os(Android) || os(Linux)
        enabled ? focusTarget() : self
        #else
        enabled ? focusTarget() : focusProperties { $0.canFocus = false }.focusTarget()
        #endif
    }

    func focusRequester(_ requester: FocusRequester) -> Modifier { then(FocusRequesterElement(requester: requester)) }

    /// Called when the focus state of the next focus target (or of the children) changes.
    func onFocusChanged(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        _ onFocusChanged: @escaping (FocusState) -> Void) -> Modifier {
        then(FocusEventElement(callback: memoLambda(file, line, column, onFocusChanged), onlyChanges: true))
    }

    /// Called on every focus event, also without a change.
    func onFocusEvent(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                      _ onFocusEvent: @escaping (FocusState) -> Void) -> Modifier {
        then(FocusEventElement(callback: memoLambda(file, line, column, onFocusEvent), onlyChanges: false))
    }

    /// Compose's `focusProperties { canFocus = …; next = requester }`.
    func focusProperties(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         _ scope: @escaping (FocusProperties) -> Void) -> Modifier {
        then(FocusPropertiesElement(block: memoLambda(file, line, column, scope)))
    }

    /// Compose's `focusGroup()`: children are traversed together (the group itself isn't focusable).
    func focusGroup() -> Modifier {
        #if os(Android) || os(Linux)
        then(FocusGroupElement())
        #else
        focusProperties { $0.canFocus = false }.focusTarget()
        #endif
    }
}

// MARK: - Owner

protocol FocusOwnerProvider: AnyObject { var focusOwner: FocusOwner { get } }

/// ComposeView's focus state (Compose's FocusOwner): the focused target and focus search.
final class FocusOwner: FocusManager {
    weak var focused: FocusTargetNode?
    unowned let root: LayoutNode
    var overlays: () -> [LayoutNode] = { [] }
    var onFocusGained: () -> Void = {}
    /// T12: whether the current focus arrived from the keyboard or the system focus engine (Tab,
    /// arrows) rather than a touch tap or a programmatic request — only keyboard focus draws the
    /// system focus ring.
    private(set) var focusIsKeyboardDriven = false
    /// One-shot: set around a requestFocus that must count as keyboard focus; consumed by setFocus.
    var armKeyboardFocus = false

    /// Compose's InputMode: true from the first Tab or arrow until the next touch. Controls take the focus only then.
    private(set) var usesKeys = false
    func keysBegan() { usesKeys = true }
    /// A touch: what only the keyboard can focus lets go, text fields stay.
    func touched() {
        guard usesKeys else { return }
        usesKeys = false
        returnTo = []
        if let f = focused, !f.canFocus { clearFocus(force: true) }
    }

    /// Where the focus was before it went into a menu, dialog or sheet; it goes back there when that closes.
    private var returnTo: [Weak<FocusTargetNode>] = []
    private func remember(_ from: FocusTargetNode?, before to: FocusTargetNode) {
        guard let from, let a = from.owner, let b = to.owner else { return }
        func overlay(_ n: LayoutNode) -> LayoutNode? { overlays().last { n === $0 || n.isDescendant(of: $0) } }
        if let o = overlay(b), overlay(a) !== o { returnTo.append(Weak(from)) }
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

    init(root: LayoutNode) { self.root = root }
    #if canImport(UIKit)
    /// Counts the focus' moves; for what is composed after them (`MacListKeys`).
    let moved = mutableStateOf(0)
    /// The Mac list that was clicked last.
    weak var list: AnyObject?
    #endif
    #if os(Android) || os(Linux)
    /// What had the focus behind each popup or dialog that is open.
    var beneath: [Weak<FocusTargetNode>] = []
    #endif

    static func targets(in node: LayoutNode) -> [FocusTargetNode] {
        var out: [FocusTargetNode] = []
        func visit(_ n: LayoutNode) {
            for m in n.allModifierNodes { if let t = m as? FocusTargetNode { out.append(t) } }
            for c in n.drawOrder { visit(c) }
        }
        visit(node)
        return out
    }

    /// Focus targets in traversal order, inside the topmost focusable overlay (dialog) if any.
    var traversal: [FocusTargetNode] {
        if let top = overlays().last(where: { $0.overlay?.focusable == true }) { return Self.targets(in: top) }
        var all = Self.targets(in: root)
        for o in overlays() { all += Self.targets(in: o) }
        return all
    }

    func isAncestor(_ a: FocusTargetNode, of b: FocusTargetNode) -> Bool {
        guard let an = a.owner, let bn = b.owner else { return false }
        if an === bn {
            let list = an.allModifierNodes
            guard let ia = list.firstIndex(where: { $0 === a }), let ib = list.firstIndex(where: { $0 === b }) else { return false }
            return ia < ib
        }
        var n = bn.parent
        while let x = n { if x === an { return true }; n = x.parent }
        return false
    }

    @discardableResult
    func setFocus(_ t: FocusTargetNode) -> Bool {
        if let f = focused, f.captured, f !== t { return false }
        guard focused !== t else { return true }
        if usesKeys { remember(focused, before: t) }
        focused = t
        focusIsKeyboardDriven = armKeyboardFocus
        armKeyboardFocus = false
        onFocusGained()
        notifyAll()
        #if os(Android) || os(Linux)
        showFocused(t)
        #endif
        return true
    }

    func clearFocus(force: Bool) {
        if let f = focused, f.captured, !force { return }
        focused?.captured = false
        focused = nil
        focusIsKeyboardDriven = false
        notifyAll()
    }

    /// Last state delivered to each FocusEventModifierNode (Compose dispatches onFocusEvent only on change).
    private struct Delivered { weak var node: ModifierNode?; let state: FocusState }
    private var delivered: [ObjectIdentifier: Delivered] = [:]

    /// Delivers focus events to every focus-aware node whose state changed.
    func notifyAll() {
        var next: [ObjectIdentifier: Delivered] = [:]
        func visit(_ n: LayoutNode) {
            let list = n.allModifierNodes
            for (i, m) in list.enumerated() {
                if let t = m as? FocusTargetNode { t.notifyIfChanged() }
                if let e = m as? FocusEventModifierNode {
                    let state = stateSeen(by: list, from: i, in: n)
                    let id = ObjectIdentifier(m)
                    next[id] = Delivered(node: m, state: state)
                    if let d = delivered[id], d.node === m, d.state == state { continue }
                    e.onFocusEvent(state)
                }
            }
            for c in n.children { visit(c) }
        }
        visit(root)
        delivered = next
        #if canImport(UIKit)
        moved.value += 1
        #endif
        invalidateSemanticsAll()
    }

    private func invalidateSemanticsAll() { root.invalidateSemantics() }

    /// State of the next focus target after position `i` in the chain, else of the subtree.
    private func stateSeen(by list: [ModifierNode], from i: Int, in node: LayoutNode) -> FocusState {
        if let t = list[(i + 1)...].first(where: { $0 is FocusTargetNode }) as? FocusTargetNode { return t.focusState }
        guard let f = focused, let fn = f.owner else { return .inactive }
        // Of the targets between here and the focused one, the nearest to here counts: a group in between only "has" the focus.
        var n: LayoutNode? = fn, nearest = f
        while let x = n {
            if x === node { return nearest.focusState }
            if let t = x.allModifierNodes.first(where: { $0 is FocusTargetNode }) as? FocusTargetNode { nearest = t }
            n = x.parent
        }
        return .inactive
    }

    @discardableResult
    func moveFocus(_ direction: FocusDirection) -> Bool {
        #if os(Android) || os(Linux)
        return composeMoveFocus(direction)
        #else
        // Tab / arrows: this focus move is keyboard-driven (draws the system focus ring).
        armKeyboardFocus = true
        defer { armKeyboardFocus = false }
        if let f = focused {
            let custom = f.properties.requester(direction)
            if custom === FocusRequester.Cancel { return false }
            if !custom.isSentinel { return custom.requestFocus() }
            if f.captured { return false }
        }
        let list = traversal.filter { $0.canFocus }
        guard !list.isEmpty else { return false }
        switch direction {
        case .next, .previous:
            guard let f = focused, let i = list.firstIndex(where: { $0 === f }) else {
                return (direction == .next ? list.first : list.last)?.requestFocus() ?? false
            }
            let j = direction == .next ? (i + 1) % list.count : (i - 1 + list.count) % list.count
            return list[j].requestFocus()
        case .enter:
            guard let f = focused, let node = f.owner else { return list.first?.requestFocus() ?? false }
            return list.first(where: { $0 !== f && isAncestor(f, of: $0) || ($0.owner.map { $0.isDescendant(of: node) } ?? false) && $0 !== f })?.requestFocus() ?? false
        case .exit:
            guard let f = focused else { return false }
            if let parent = list.last(where: { isAncestor($0, of: f) }) { return parent.requestFocus() }
            clearFocus(force: false)
            return true
        case .up, .down, .left, .right:
            let from = focused?.owner?.frame ?? CGRect(x: 0, y: 0, width: 0, height: 0)
            var best: (FocusTargetNode, CGFloat)?
            for t in list where t !== focused {
                guard let r = t.owner?.frame, r.width > 0 || r.height > 0 else { continue }
                let major: CGFloat, minor: CGFloat
                switch direction {
                case .down: major = r.minY - from.maxY; minor = abs(r.midX - from.midX)
                case .up: major = from.minY - r.maxY; minor = abs(r.midX - from.midX)
                case .right: major = r.minX - from.maxX; minor = abs(r.midY - from.midY)
                default: major = from.minX - r.maxX; minor = abs(r.midY - from.midY)
                }
                guard major >= -1 || focused == nil else { continue }
                let score = 13 * major * major + minor * minor
                if best == nil || score < best!.1 { best = (t, score) }
            }
            return best?.0.requestFocus() ?? false
        }
        #endif
    }
}

extension LayoutNode {
    func isDescendant(of ancestor: LayoutNode) -> Bool {
        var n = parent
        while let x = n { if x === ancestor { return true }; n = x.parent }
        return false
    }
}

// MARK: - Keys

/// Compose's Key, from UIKit's HID usage.
public struct Key: Hashable, CustomStringConvertible {
    public let keyCode: Int
    public init(_ keyCode: Int) { self.keyCode = keyCode }
    init(_ hid: UIKeyboardHIDUsage) { keyCode = hid.rawValue }
    public var description: String { "Key(\(keyCode))" }

    public static let Tab = Key(.keyboardTab)
    public static let Enter = Key(.keyboardReturnOrEnter)
    public static let Escape = Key(.keyboardEscape)
    public static let Spacebar = Key(.keyboardSpacebar)
    public static let Backspace = Key(.keyboardDeleteOrBackspace)
    public static let Delete = Key(.keyboardDeleteForward)
    public static let DirectionUp = Key(.keyboardUpArrow)
    public static let DirectionDown = Key(.keyboardDownArrow)
    public static let DirectionLeft = Key(.keyboardLeftArrow)
    public static let DirectionRight = Key(.keyboardRightArrow)
    public static let PageUp = Key(.keyboardPageUp)
    public static let PageDown = Key(.keyboardPageDown)
    public static let MoveHome = Key(.keyboardHome)
    public static let MoveEnd = Key(.keyboardEnd)
    public static let A = Key(.keyboardA), C = Key(.keyboardC), V = Key(.keyboardV), X = Key(.keyboardX), Z = Key(.keyboardZ)
}

public enum KeyEventType: Equatable {
    case keyDown, keyUp, unknown
    public static let KeyDown = KeyEventType.keyDown, KeyUp = KeyEventType.keyUp
}

/// Compose's KeyEvent (from a UIPress).
public struct KeyEvent {
    public let key: Key
    public let type: KeyEventType
    public let characters: String
    public let isShiftPressed: Bool
    public let isCtrlPressed: Bool
    public let isAltPressed: Bool
    public let isMetaPressed: Bool
    public let nativeKeyEvent: UIKey?

    init(_ k: UIKey, type: KeyEventType) {
        key = Key(k.keyCode); self.type = type; characters = k.characters
        isShiftPressed = k.modifierFlags.contains(.shift); isCtrlPressed = k.modifierFlags.contains(.control)
        isAltPressed = k.modifierFlags.contains(.alternate); isMetaPressed = k.modifierFlags.contains(.command)
        nativeKeyEvent = k
    }
    public init(key: Key, type: KeyEventType, characters: String = "", shift: Bool = false, ctrl: Bool = false,
                alt: Bool = false, meta: Bool = false) {
        self.key = key; self.type = type; self.characters = characters; isShiftPressed = shift; isCtrlPressed = ctrl
        isAltPressed = alt; isMetaPressed = meta; nativeKeyEvent = nil
    }
    /// The character typed (Compose's `utf16CodePoint`).
    public var utf16CodePoint: Int { Int(characters.utf16.first ?? 0) }
}

/// Compose's KeyInputModifierNode.
public protocol KeyInputModifierNode: ModifierNode {
    func onKeyEvent(_ event: KeyEvent) -> Bool
    func onPreKeyEvent(_ event: KeyEvent) -> Bool
}
public extension KeyInputModifierNode {
    func onPreKeyEvent(_ event: KeyEvent) -> Bool { false }
}

final class KeyInputNode: ModifierNode, KeyInputModifierNode {
    var onEvent: ((KeyEvent) -> Bool)?
    var onPreEvent: ((KeyEvent) -> Bool)?
    func onKeyEvent(_ event: KeyEvent) -> Bool { onEvent?(event) ?? false }
    func onPreKeyEvent(_ event: KeyEvent) -> Bool { onPreEvent?(event) ?? false }
}

struct KeyInputElement: ModifierNodeElement {
    let onEvent: Lambda<(KeyEvent) -> Bool>?
    let onPreEvent: Lambda<(KeyEvent) -> Bool>?
    func create() -> KeyInputNode { let n = KeyInputNode(); update(n); return n }
    func update(_ node: KeyInputNode) {
        node.onEvent = onEvent.map { l in { l.fn($0) } }
        node.onPreEvent = onPreEvent.map { l in { l.fn($0) } }
    }
}

/// A hardware keyboard shortcut, also listed in the iPad ⌘ shortcut overlay and the Mac menu.
final class KeyboardShortcutNode: ModifierNode {
    var input: String
    var modifiers: UIKeyModifierFlags
    var title: String?
    var action: () -> Void
    init(input: String, modifiers: UIKeyModifierFlags, title: String?, action: @escaping () -> Void) {
        self.input = input; self.modifiers = modifiers; self.title = title; self.action = action
    }
}

struct KeyboardShortcutElement: ModifierNodeElement {
    let input: String
    let modifiers: UIKeyModifierFlags
    let title: String?
    let action: Lambda<() -> Void>
    static func == (a: Self, b: Self) -> Bool {
        a.input == b.input && a.modifiers == b.modifiers && a.title == b.title && a.action === b.action
    }
    func create() -> KeyboardShortcutNode {
        KeyboardShortcutNode(input: input, modifiers: modifiers, title: title, action: { [action] in action.fn() })
    }
    func update(_ node: KeyboardShortcutNode) {
        node.input = input; node.modifiers = modifiers; node.title = title
        node.action = { [action] in action.fn() }
    }
}

public extension Modifier {
    /// Compose's `onKeyEvent`: called when the focused element (or a descendant) gets a key; return true
    /// if handled. Bubbles from the focused element up.
    func onKeyEvent(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    _ onKeyEvent: @escaping (KeyEvent) -> Bool) -> Modifier {
        then(KeyInputElement(onEvent: memoLambda(file, line, column, onKeyEvent), onPreEvent: nil))
    }
    /// Compose's `onPreviewKeyEvent`: runs from the root down before `onKeyEvent`.
    func onPreviewKeyEvent(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           _ onPreviewKeyEvent: @escaping (KeyEvent) -> Bool) -> Modifier {
        then(KeyInputElement(onEvent: nil, onPreEvent: memoLambda(file, line, column, onPreviewKeyEvent)))
    }
    /// A keyboard shortcut while this element is on screen (`UIKeyCommand`: ⌘ overlay on iPad, menus on Mac).
    func keyboardShortcut(_ input: String, modifiers: UIKeyModifierFlags = .command, title: String? = nil,
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                          action: @escaping () -> Void) -> Modifier {
        then(KeyboardShortcutElement(input: input, modifiers: modifiers, title: title,
                                     action: memoLambda(file, line, column, action)))
    }
}

extension FocusOwner {
    /// Dispatches a key event: previews from the root to the focused element, then `onKeyEvent` from the
    /// focused element up. Unhandled Tab / arrows / Escape move or clear focus.
    func dispatchKey(_ e: KeyEvent) -> Bool {
        var path: [KeyInputModifierNode] = []
        if let f = focused, let fn = f.owner {
            var nodes: [LayoutNode] = []
            var n: LayoutNode? = fn
            while let x = n { nodes.insert(x, at: 0); n = x.parent }
            for ln in nodes {
                var after = false
                for m in ln.allModifierNodes {
                    if let k = m as? KeyInputModifierNode { path.append(k) }
                    // Key modifiers after the focused target count as well, up to the next target (lastLocalKeyInputNode).
                    if after, m is FocusTargetNode { path.removeLast(m is KeyInputModifierNode ? 1 : 0); break }
                    if ln === fn, m === f { after = true }
                }
            }
        }
        for k in path where k.onPreKeyEvent(e) { return true }
        for k in path.reversed() where k.onKeyEvent(e) { return true }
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

    func shortcuts() -> [KeyboardShortcutNode] {
        var out: [KeyboardShortcutNode] = []
        func visit(_ n: LayoutNode) {
            for m in n.allModifierNodes { if let s = m as? KeyboardShortcutNode { out.append(s) } }
            for c in n.children { visit(c) }
        }
        visit(root)
        for o in overlays() { visit(o) }
        return out
    }
}
#endif
