#if canImport(UIKit)
import UIKit

// The remote of an Apple TV: everything clickable is a stop for the focus, the select button presses what has it.
// The system's focus engine picks the next stop (FocusSystemBridge).

extension Modifier {
    __consuming func remoteTarget(_ callback: Callback, enabled: Bool) -> Modifier {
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

package final class RemoteTargetNode: FocusTargetNode {
    /// What has the focus is scrolled into view, a fifth of the height away from the ends of a list (measured on Apple's List; its rows of cards go to the edge).
    private let bringer = BringIntoViewRequesterNode(BringIntoViewRequester(), margin: 0.205)
    var callback: Callback {
        didSet { if oldValue !== callback { oldValue.setFocused(false); callback.setFocused(focusState.isFocused) } }
    }
    init(_ c: Callback) {
        callback = c
        super.init()
        bringer.around = self
        onFocusChange = { [weak self] _, now in
            guard let self else { return }
            self.callback.setFocused(now.isFocused)
            if !now.isFocused { self.dropHold() }
            if now.isFocused { let b = self.bringer; Task { @MainActor in await b.show(nil) } }
        }
    }
    package override func onAttach() { super.onAttach(); view?.remoteTargetsChanged() }
    /// A held select ends with what it pressed: the long click of a row that left must not run.
    private func dropHold() {
        guard let v = view, v.remotePressed === callback else { return }
        v.remoteHold?.cancel()
        v.remoteHold = nil
        v.remotePressed = nil
        callback.setPressed(false, cancelled: true, gated: false)
    }
    package override func onDetach() {
        dropHold()
        callback.setPressed(false, cancelled: true, gated: false)
        callback.setFocused(false)
        let v = view
        if let v, v.focusOwner.focused === self {
            v.remoteLost = true
            v.focusOwner.clearFocus(force: true)
        }
        super.onDetach()
        v?.remoteTargetsChanged()
    }
    private var view: ComposeView? { owner?.rootOwner as? ComposeView }
}

extension ComposeView {
    /// Something to focus came or went. The focus goes into what opened on top, and back to where it was when that closes.
    func remoteTargetsChanged() {
        guard !remoteUpdateQueued else { return }
        remoteUpdateQueued = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.remoteUpdateQueued = false
            let owner = self.focusOwner, top = self.overlayNodes.last { $0.overlay?.focusable == true }
            let lost = self.remoteLost && !self.remoteReturn.isEmpty       // the engine may already have gone to any other stop
            self.remoteLost = false
            if let f = owner.focused, !lost {
                if f.canFocus, top == nil || owner.traversal.contains(where: { $0 === f }) { return }
                self.remoteReturn.append((Weak(f), f.owner?.frame ?? .zero))
                owner.clearFocus(force: true)
            }
            let targets = owner.traversal.filter { $0.canFocus && ($0.owner?.frame.height ?? 0) > 0 }
            // The entry is where a dialog returns to: it stays while that stop can't be reached.
            if lost, !targets.isEmpty, let back = self.remoteReturn.last,
               top == nil || targets.contains(where: { $0 === back.node.value }) {
                self.remoteReturn.removeLast()
                func away(_ t: FocusTargetNode) -> CGFloat { let f = t.owner!.frame; return hypot(f.midX - back.frame.midX, f.midY - back.frame.midY) }
                (targets.first { $0 === back.node.value } ?? targets.min { away($0) < away($1) })?.requestFocus()
            } else if let first = targets.min(by: { a, b in
                let p = a.owner!.frame, q = b.owner!.frame
                return p.minY != q.minY ? p.minY < q.minY : p.minX < q.minX
            }), top != nil { first.requestFocus() }
            self.setNeedsFocusUpdate(); self.updateFocusIfNeeded()
        }
    }

    private var pressedTarget: RemoteTargetNode? { focusOwner.focused as? RemoteTargetNode }

    /// What holding select does: the long click of what has the focus or of what it stands in.
    private func longClick(from node: LayoutNode?) -> (() -> Bool)? {
        var n = node
        while let x = n {
            if let a = x.ownSemantics()?.onLongClick { return a.action }
            n = x.parent
        }
        return nil
    }

    /// Select presses what has the focus, Menu closes what is on top. False: the press goes on to the system.
    func remoteBegan(_ p: UIPress) -> Bool {
        switch p.type {
        case .select:
            guard let t = pressedTarget else { return false }
            t.callback.setPressed(true, gated: false)
            remotePressed = t.callback
            remoteHold?.cancel()
            remoteHold = longClick(from: t.owner).map { act in
                let work = DispatchWorkItem { [weak self] in
                    guard let self, let c = self.remotePressed else { return }
                    self.remotePressed = nil
                    c.setPressed(false, cancelled: true, gated: false)
                    _ = act()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
                return work
            }
            return true
        case .menu:
            menuTaken = dismissTopOverlay()
            if !menuTaken, backDispatcher.canGoBack {
                menuTaken = true
                DispatchQueue.main.async { [weak self] in _ = self?.backDispatcher.goBack(from: .remote) }      // the engine does not follow from inside a press
            }
            return menuTaken
        default:
            // The buttons that are Android's media and channel keys go to what has the focus, and to the system when nobody takes them.
            guard let key = remoteKey(p) else { return false }
            return focusOwner.dispatchKey(KeyEvent(key: key, type: .keyDown))
        }
    }

    private func remoteKey(_ p: UIPress) -> Key? {
        switch p.type {
        case .playPause: .MediaPlayPause
        case .pageUp: .ChannelUp
        case .pageDown: .ChannelDown
        default: nil
        }
    }

    func remoteEnded(_ p: UIPress, cancelled: Bool) -> Bool {
        if p.type == .menu { defer { menuTaken = false }; return menuTaken }
        if let key = remoteKey(p) { return focusOwner.dispatchKey(KeyEvent(key: key, type: .keyUp)) }
        guard p.type == .select else { return false }
        remoteHold?.cancel()
        remoteHold = nil
        // Held long enough: the release does nothing any more.
        guard let c = remotePressed else { return true }
        remotePressed = nil
        // Only where it went down: the focus may have moved on meanwhile.
        let here = pressedTarget?.callback === c && !cancelled
        c.setPressed(false, cancelled: !here, gated: false)
        if here { c() }
        return true
    }
}
#endif
#endif
