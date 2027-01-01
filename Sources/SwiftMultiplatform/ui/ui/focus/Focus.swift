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

// What Compose has in foundation (focusable, focusGroup) and what is ours: blocked pages for the Apple TV, keyboard shortcuts.

public extension Modifier {
    /// Compose's `focusable(enabled)`: a focus target that keyboards can reach.
    __consuming func focusable(_ enabled: Bool = true) -> Modifier { enabled ? focusTarget() : self }

    /// Compose's `focusGroup()`: children are traversed together (the group itself isn't focusable).
    __consuming func focusGroup() -> Modifier { then(FocusGroupElement()) }
}

private struct FocusGroupElement: ModifierNodeElement {
    func create() -> FocusTargetNode { let n = FocusTargetNode(); n.focusability = .never; return n }
    func update(_ node: FocusTargetNode) {}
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
    __consuming package func focusBlocked(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ blocked: @escaping () -> Bool) -> Modifier {
        then(FocusBlockElement(blocked: memoLambda(file, line, column, blocked)))
    }
}

extension LayoutNode {
    package func isDescendant(of ancestor: LayoutNode) -> Bool {
        var n = parent
        while let x = n { if x === ancestor { return true }; n = x.parent }
        return false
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
    /// A keyboard shortcut while this element is on screen (`UIKeyCommand`: ⌘ overlay on iPad, menus on Mac).
    __consuming func keyboardShortcut(_ input: String, modifiers: UIKeyModifierFlags = .command, title: String? = nil,
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                          action: @escaping () -> Void) -> Modifier {
        then(KeyboardShortcutElement(input: input, modifiers: modifiers, title: title,
                                     action: memoLambda(file, line, column, action)))
    }
}

extension FocusOwner {
    func shortcuts() -> [KeyboardShortcutNode] {
        var out: [KeyboardShortcutNode] = []
        func visit(_ n: LayoutNode) {
            for m in n.allModifierNodes { if let s = m as? KeyboardShortcutNode { out.append(s) } }
            for c in n.children where !c.isOverlay && c.isPlaced { visit(c) }
        }
        // What is in front first, and nothing behind a window that takes the focus.
        for o in overlays().reversed() { visit(o); if o.overlay?.focusable == true { return out } }
        visit(root)
        return out
    }

    #if os(Android) || os(Linux)
    /// What UIKit does with its UIKeyCommands: a shortcut the content declares hears its keys before the focused element.
    func runShortcut(for e: KeyEvent) -> Bool {
        guard e.type == .keyDown else { return false }
        var flags: UIKeyModifierFlags = []
        if e.isShiftPressed { flags.insert(.shift) }
        if e.isCtrlPressed { flags.insert(.control) }
        if e.isAltPressed { flags.insert(.alternate) }
        if e.isMetaPressed { flags.insert(.command) }
        // UIKit's names for the arrows are UIKit's only; Escape is its character there too.
        let input = e.key == .Escape ? "\u{1b}" : typedCharacters(e.key, shift: false, capsLock: false)
        guard !input.isEmpty, let s = shortcuts().first(where: {
            $0.input.lowercased() == input.lowercased() && $0.modifiers.intersection([.shift, .control, .alternate, .command]) == flags
        }) else { return false }
        s.action()
        return true
    }
    #endif
}
#endif
