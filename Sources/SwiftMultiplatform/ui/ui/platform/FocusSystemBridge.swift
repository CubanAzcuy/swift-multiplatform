#if canImport(UIKit)
import UIKit

// Bridges Compose focus to UIFocusSystem (tvOS remote, iPad / Mac keyboard focus engine, Catalyst):
// every Compose focus target is a UIFocusItem of its ComposeView. The system moving focus to an item focuses
// the target (Compose's requestFocus); Compose moving focus (Tab, arrows, FocusRequester) makes the item the
// preferred environment, so the system focus follows.

/// A Compose focus target as a UIFocusItem. Identity is stable per target (the focus engine compares items).
final class ComposeFocusItem: NSObject, UIFocusItem {
    weak var target: FocusTargetNode?
    weak var view: ComposeView?

    init(_ target: FocusTargetNode, view: ComposeView) { self.target = target; self.view = view }

    var canBecomeFocused: Bool { target?.canFocusFromSystem ?? false }
    var frame: CGRect { target?.remoteFrame ?? .zero }        // root coordinates = the view's coordinates
    var coordinateSpace: UICoordinateSpace { view ?? UIScreen.main.coordinateSpace }

    var parentFocusEnvironment: UIFocusEnvironment? { view }
    var focusItemContainer: UIFocusItemContainer? { nil }
    var preferredFocusEnvironments: [UIFocusEnvironment] { [] }
    func setNeedsFocusUpdate() { view?.setNeedsFocusUpdate() }
    func updateFocusIfNeeded() { view?.updateFocusIfNeeded() }
    func shouldUpdateFocus(in context: UIFocusUpdateContext) -> Bool { true }
    func didUpdateFocus(in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator) {}
    /// Compose draws its own focus indication (onFocusChanged / indication); no system halo.
    #if !os(tvOS)
    var focusEffect: UIFocusEffect? { nil }
    #endif
}

/// A place that stands for focus targets in it: `Callback.remoteArea`.
package protocol FocusArea: AnyObject { var frame: CGRect? { get } }

private extension FocusTargetNode {
    /// Where the focus engine looks for it: a whole bar stands for its selected part while the focus is elsewhere.
    var remoteFrame: CGRect? {
        #if os(tvOS)
        if let area = (self as? RemoteTargetNode)?.callback.remoteArea as? any FocusArea, let f = area.frame { return f }
        #endif
        return owner == nil ? nil : focusRect      // the target's place in the chain, or its own focus rect, as the focus search has it
    }
}

final class FocusSystemBridge {
    unowned let view: ComposeView
    private var items: [ObjectIdentifier: ComposeFocusItem] = [:]
    /// Set while applying a system focus change, so the resulting Compose change doesn't echo back.
    private var applyingSystemChange = false

    #if os(tvOS)
    private var failed: NSObjectProtocol?
    init(view: ComposeView) {
        self.view = view
        // The engine only looks straight ahead. Where it finds nothing, Compose's own search also takes what is off to the side.
        failed = NotificationCenter.default.addObserver(forName: UIFocusSystem.movementDidFailNotification, object: nil, queue: .main) { [weak self] n in
            guard let self, let c = n.userInfo?[UIFocusSystem.focusUpdateContextUserInfoKey] as? UIFocusUpdateContext,
                  let i = c.previouslyFocusedItem as? ComposeFocusItem, i.view === self.view, i.target === self.view.focusOwner.focused else { return }
            let h = c.focusHeading
            let d: FocusDirection? = h.contains(.up) ? .up : h.contains(.down) ? .down : h.contains(.left) ? .left : h.contains(.right) ? .right : nil
            // Not from inside the engine's own update: it would not follow.
            if let d { DispatchQueue.main.async { [weak self] in self?.view.focusOwner.moveFocus(d) } }
        }
    }
    deinit { if let failed { NotificationCenter.default.removeObserver(failed) } }
    #else
    init(view: ComposeView) { self.view = view }
    #endif

    func item(for t: FocusTargetNode) -> ComposeFocusItem {
        let id = ObjectIdentifier(t)
        if let i = items[id], i.target === t { return i }
        let i = ComposeFocusItem(t, view: view)
        items[id] = i
        return i
    }

    /// Focusable targets intersecting `rect` (view coordinates).
    func items(in rect: CGRect) -> [ComposeFocusItem] {
        let targets = view.focusOwner.traversal.filter { $0.canFocusFromSystem }
        var live = Set<ObjectIdentifier>()
        var out: [ComposeFocusItem] = []
        for t in targets {
            live.insert(ObjectIdentifier(t))
            guard let f = t.remoteFrame, f.width > 0 || f.height > 0, f.intersects(rect) else { continue }
            out.append(item(for: t))
        }
        items = items.filter { live.contains($0.key) && $0.value.target != nil }
        return out
    }

    /// The item of Compose's focused target (preferred focus environment).
    var focusedItem: ComposeFocusItem? { view.focusOwner.focused.map { item(for: $0) } }

    /// The focus engine moved focus (`next` / `previous` may belong to other views).
    func systemFocusMoved(to next: UIFocusItem?, from previous: UIFocusItem?) {
        applyingSystemChange = true
        // A group may have sent the focus elsewhere: the engine follows.
        defer { applyingSystemChange = false; if next is ComposeFocusItem { composeFocusChanged() } }
        if let n = next as? ComposeFocusItem, n.view === view, let t = n.target {
            // The system focus engine moves focus for hardware keyboards: count it as keyboard focus.
            view.focusOwner.keysBegan()
            view.focusOwner.armKeyboardFocus = true
            t.requestFocus()
            view.focusOwner.armKeyboardFocus = false
        } else if let p = previous as? ComposeFocusItem, p.view === view {
            view.focusOwner.clearFocus(force: false)
        }
    }

    /// Compose focus changed: let the focus engine follow (only where one is active for this view).
    func composeFocusChanged() {
        guard !applyingSystemChange, view.window != nil, let fs = UIFocusSystem.focusSystem(for: view) else { return }
        guard let item = focusedItem, fs.focusedItem !== item else { return }
        #if os(tvOS)
        // The engine ignores a request for one item while another that can have the focus has it; the view's own preference counts.
        view.setNeedsFocusUpdate()
        view.updateFocusIfNeeded()
        #else
        fs.requestFocusUpdate(to: item)
        fs.updateFocusIfNeeded()
        #endif
    }
}

extension ComposeView {
    public override func focusItems(in rect: CGRect) -> [UIFocusItem] {
        var out: [UIFocusItem] = focusSystemBridge.items(in: rect)
        out += super.focusItems(in: rect)
        return out
    }

    public override var preferredFocusEnvironments: [UIFocusEnvironment] {
        if let i = focusSystemBridge.focusedItem { return [i] }
        return super.preferredFocusEnvironments
    }

    public override func didUpdateFocus(in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator) {
        super.didUpdateFocus(in: context, with: coordinator)
        focusSystemBridge.systemFocusMoved(to: context.nextFocusedItem, from: context.previouslyFocusedItem)
    }
}
#endif
