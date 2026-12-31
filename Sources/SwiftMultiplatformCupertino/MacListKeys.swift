#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

/// Whether a list of a Mac window has the keys. Its selection is the accent then, and gray while a field or another list has them (macOS 27 look).
/// A click on a row takes them, also from a field, as AppKit's.
final class MacListKeys {
    let anchor = NodeAnchor()
    fileprivate weak var owner: FocusOwner?

    /// Read while composing: follows the focus.
    var isHere: Bool {
        guard let owner else { return true }
        _ = owner.moved.value
        guard let field = owner.focused?.owner else { return owner.list == nil || owner.list === self }
        guard let list = anchor.layoutNode else { return true }
        return field === list || field.isDescendant(of: list)
    }
    func take() {
        guard let owner else { return }
        if let field = owner.focused?.owner, let list = anchor.layoutNode, field !== list, !field.isDescendant(of: list) { owner.clearFocus(force: true) }
        guard owner.list !== self else { return }
        owner.list = self
        owner.moved.value += 1
    }
}
let LocalMacListKeys = staticCompositionLocalOf { Optional<MacListKeys>.none }

/// The keys of the list around `content`; `modifier` goes on the list. Nothing outside the macOS 27 look.
func rememberMacListKeys(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> MacListKeys? {
    guard Mac.isOn, Mac.is27 else { return nil }
    let keys = remember(file: file, line: line, column: column) { MacListKeys() }
    keys.owner = LocalFocusManager.current as? FocusOwner
    return keys
}
extension Modifier {
    __consuming func macListKeys(_ keys: MacListKeys?) -> Modifier { keys.map { then(NodeAnchor.Element(anchor: $0.anchor)) } ?? self }
}
#endif
