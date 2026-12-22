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

    var canBecomeFocused: Bool { target?.canFocus ?? false }
    var frame: CGRect { target?.owner?.frame ?? .zero }        // root coordinates = the view's coordinates
    var coordinateSpace: UICoordinateSpace { view ?? UIScreen.main.coordinateSpace }

    var parentFocusEnvironment: UIFocusEnvironment? { view }
    var focusItemContainer: UIFocusItemContainer? { nil }
    var preferredFocusEnvironments: [UIFocusEnvironment] { [] }
    func setNeedsFocusUpdate() { view?.setNeedsFocusUpdate() }
    func updateFocusIfNeeded() { view?.updateFocusIfNeeded() }
    func shouldUpdateFocus(in context: UIFocusUpdateContext) -> Bool { true }
    func didUpdateFocus(in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator) {}
    /// Compose draws its own focus indication (onFocusChanged / indication); no system halo.
    @available(iOS 15.0, tvOS 15.0, *)
    var focusEffect: UIFocusEffect? { nil }
}

final class FocusSystemBridge {
    unowned let view: ComposeView
    private var items: [ObjectIdentifier: ComposeFocusItem] = [:]
    /// Set while applying a system focus change, so the resulting Compose change doesn't echo back.
    private var applyingSystemChange = false

    init(view: ComposeView) { self.view = view }

    func item(for t: FocusTargetNode) -> ComposeFocusItem {
        let id = ObjectIdentifier(t)
        if let i = items[id], i.target === t { return i }
        let i = ComposeFocusItem(t, view: view)
        items[id] = i
        return i
    }

    /// Focusable targets intersecting `rect` (view coordinates).
    func items(in rect: CGRect) -> [ComposeFocusItem] {
        let targets = view.focusOwner.traversal.filter { $0.canFocus }
        var live = Set<ObjectIdentifier>()
        var out: [ComposeFocusItem] = []
        for t in targets {
            live.insert(ObjectIdentifier(t))
            guard let f = t.owner?.frame, f.width > 0 || f.height > 0, f.intersects(rect) else { continue }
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
        defer { applyingSystemChange = false }
        if let n = next as? ComposeFocusItem, n.view === view, let t = n.target {
            // The system focus engine moves focus for hardware keyboards: count it as keyboard focus.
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
        fs.requestFocusUpdate(to: item)
        fs.updateFocusIfNeeded()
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
