#if canImport(UIKit)
import UIKit

// The remote of an Apple TV: everything clickable is a stop for the focus, the select button presses what has it.
// The system's focus engine picks the next stop (FocusSystemBridge).

extension Modifier {
    func remoteTarget(_ callback: Callback, enabled: Bool) -> Modifier {
        #if os(tvOS)
        return enabled ? then(RemoteTargetElement(callback: callback)) : self
        #else
        return self
        #endif
    }
}

#if os(tvOS)
struct RemoteTargetElement: ModifierNodeElement {
    let callback: Callback
    func create() -> RemoteTargetNode { RemoteTargetNode(callback) }
    func update(_ node: RemoteTargetNode) { node.callback = callback }
}

final class RemoteTargetNode: FocusTargetNode {
    var callback: Callback {
        didSet { if oldValue !== callback { oldValue.setFocused(false); callback.setFocused(focusState.isFocused) } }
    }
    init(_ c: Callback) {
        callback = c
        super.init()
        onFocusChange = { [weak self] _, now in self?.callback.setFocused(now.isFocused) }
    }
    override func onAttach() { super.onAttach(); view?.remoteTargetsChanged() }
    override func onDetach() { callback.setPressed(false, cancelled: true); callback.setFocused(false); super.onDetach() }
    private var view: ComposeView? { owner?.rootOwner as? ComposeView }
}

extension ComposeView {
    /// Something to focus appeared: with nothing focused yet, the focus engine has to look again.
    func remoteTargetsChanged() {
        guard focusOwner.focused == nil, !remoteUpdateQueued else { return }
        remoteUpdateQueued = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.remoteUpdateQueued = false
            guard self.focusOwner.focused == nil else { return }
            self.setNeedsFocusUpdate(); self.updateFocusIfNeeded()
        }
    }

    private var pressedTarget: RemoteTargetNode? { focusOwner.focused as? RemoteTargetNode }

    /// Select presses what has the focus, Menu closes what is on top. False: the press goes on to the system.
    func remoteBegan(_ p: UIPress) -> Bool {
        switch p.type {
        case .select:
            guard let t = pressedTarget else { return false }
            t.callback.setPressed(true)
            return true
        case .menu: return dismissTopOverlay()
        default: return false
        }
    }

    func remoteEnded(_ p: UIPress, cancelled: Bool) -> Bool {
        guard p.type == .select, let t = pressedTarget else { return false }
        let was = t.callback.isPressed
        t.callback.setPressed(false, cancelled: cancelled)
        if was, !cancelled { t.callback() }
        return true
    }
}
#endif
#endif
