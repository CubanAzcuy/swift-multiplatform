#if canImport(UIKit)
import UIKit

// Context menus with UIKit's own presentation (long-press lift, blur, haptic; right-click on Mac): the
// ComposeView owns one UIContextMenuInteraction and asks the layout tree for the innermost
// `Modifier.contextMenu` under the touch. The preview is a snapshot of that node with rounded corners.

/// One entry of a context menu.
public indirect enum ContextMenuElement {
    case action(_ title: String, systemImage: String? = nil, destructive: Bool = false, disabled: Bool = false,
                checked: Bool = false, _ action: () -> Void)
    case submenu(_ title: String, systemImage: String? = nil, _ children: [ContextMenuElement])
    /// Inline group separated by dividers (optional header).
    case section(title: String? = nil, _ children: [ContextMenuElement])

    func uiElement() -> UIMenuElement {
        switch self {
        case let .action(title, image, destructive, disabled, checked, action):
            var attrs: UIMenuElement.Attributes = []
            if destructive { attrs.insert(.destructive) }
            if disabled { attrs.insert(.disabled) }
            return UIAction(title: title, image: image.flatMap { UIImage(systemName: $0) }, attributes: attrs,
                            state: checked ? .on : .off) { _ in action() }
        case let .submenu(title, image, children):
            return UIMenu(title: title, image: image.flatMap { UIImage(systemName: $0) }, children: children.map { $0.uiElement() })
        case let .section(title, children):
            return UIMenu(title: title ?? "", options: .displayInline, children: children.map { $0.uiElement() })
        }
    }
}

public extension Modifier {
    /// Long-press (touch) or secondary click (Mac, iPad pointer) shows a native context menu built from `items`.
    /// `previewCornerRadius` rounds the lifted preview (UIKit's default for cells is 10–13 pt).
    __consuming func contextMenu(enabled: Bool = true, title: String = "", previewCornerRadius: CGFloat = 12,
                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                     _ items: @escaping () -> [ContextMenuElement]) -> Modifier {
        let box = memoLambda(file, line, column, items)
        return then(ContextMenuElementNode(enabled: enabled, title: title, radius: previewCornerRadius, items: box))
    }
}

struct ContextMenuElementNode: ModifierNodeElement {
    let enabled: Bool, title: String, radius: CGFloat
    let items: LambdaBox<() -> [ContextMenuElement]>
    static func == (a: Self, b: Self) -> Bool { a.enabled == b.enabled && a.title == b.title && a.radius == b.radius && a.items === b.items }
    func create() -> ContextMenuNode { ContextMenuNode(self) }
    func update(_ node: ContextMenuNode) { node.spec = self }
}

final class ContextMenuNode: ModifierNode {
    var spec: ContextMenuElementNode
    init(_ s: ContextMenuElementNode) { spec = s }
}

extension LayoutNode {
    /// The innermost enabled context-menu node under `p0` (root coordinates) and its owner's frame.
    func contextMenuTarget(at p0: CGPoint) -> (ContextMenuNode, LayoutNode)? {
        if transformLayer?.props.clip == true, !frame.contains(p0) { return nil }
        let p = transformLayer.map { $0.untransform(p0) } ?? p0
        let inner = mapThroughLayers(p, upTo: modifier.elements.count)
        for ch in drawOrder.reversed() {
            if let t = ch.contextMenuTarget(at: inner) { return t }
        }
        let elems = modifier.elements
        for k in elems.indices.reversed() {
            if case .node = elems[k], let n = slots[k]?.custom?.firstNode(ContextMenuNode.self), n.spec.enabled,
               elementRect(k).contains(mapThroughLayers(p, upTo: k)) { return (n, self) }
        }
        return nil
    }
}

#if !os(tvOS)
final class ContextMenuBridge: NSObject, UIContextMenuInteractionDelegate {
    weak var view: ComposeView?
    private var current: (node: ContextMenuNode, rect: CGRect)?

    init(view: ComposeView) { self.view = view }

    func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                configurationForMenuAtLocation location: CGPoint) -> UIContextMenuConfiguration? {
        guard let view, let (node, owner) = target(in: view, at: location) else { return nil }
        current = (node, owner.frame)
        let spec = node.spec
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
            UIMenu(title: spec.title, children: spec.items.fn().map { $0.uiElement() })
        }
    }

    /// The popups and dialogs are asked first, from the top, as pointer hit testing does: the one under the finger keeps the page out.
    private func target(in view: ComposeView, at p: CGPoint) -> (ContextMenuNode, LayoutNode)? {
        for o in view.overlayNodes.reversed() {
            if let t = o.overlay?.touches, !t.contains(p) { continue }
            if let t = o.contextMenuTarget(at: p) { return t }
            if o.overlay?.kind != nil, o.frame.contains(p) { return nil }
        }
        return view.rootNode.contextMenuTarget(at: p)
    }

    /// Test hook: what a long-press at `p` would show (menu tree and whether a preview could be made).
    func describe(at p: CGPoint) -> String {
        let i = UIContextMenuInteraction(delegate: self)
        guard let config = contextMenuInteraction(i, configurationForMenuAtLocation: p) else { return "no menu" }
        _ = config
        guard let c = current else { return "no target" }
        func dump(_ e: ContextMenuElement, _ d: Int) -> String {
            let pad = String(repeating: "  ", count: d)
            switch e {
            case let .action(t, img, destr, dis, chk, _): return "\(pad)\(t) [\(img ?? "-")]\(destr ? " destructive" : "")\(dis ? " disabled" : "")\(chk ? " ✓" : "")"
            case let .submenu(t, _, ch): return "\(pad)\(t) ▸\n" + ch.map { dump($0, d + 1) }.joined(separator: "\n")
            case let .section(t, ch): return "\(pad)— \(t ?? "") —\n" + ch.map { dump($0, d + 1) }.joined(separator: "\n")
            }
        }
        let items = c.node.spec.items.fn().map { dump($0, 1) }.joined(separator: "\n")
        return "target \(c.rect.integral) preview \(preview() != nil)\n\(items)"
    }

    private func preview() -> UITargetedPreview? {
        guard let view, let c = current, !c.rect.isEmpty,
              let snap = view.resizableSnapshotView(from: c.rect, afterScreenUpdates: false, withCapInsets: .zero) else { return nil }
        snap.frame = CGRect(origin: .zero, size: c.rect.size)
        let params = UIPreviewParameters()
        params.visiblePath = UIBezierPath(roundedRect: snap.bounds, cornerRadius: c.node.spec.radius)
        params.backgroundColor = .clear
        let target = UIPreviewTarget(container: view, center: CGPoint(x: c.rect.midX, y: c.rect.midY))
        return UITargetedPreview(view: snap, parameters: params, target: target)
    }

    func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                configuration: UIContextMenuConfiguration,
                                highlightPreviewForItemWithIdentifier identifier: NSCopying) -> UITargetedPreview? { preview() }

    func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                configuration: UIContextMenuConfiguration,
                                dismissalPreviewForItemWithIdentifier identifier: NSCopying) -> UITargetedPreview? { preview() }
}
#endif
#endif
