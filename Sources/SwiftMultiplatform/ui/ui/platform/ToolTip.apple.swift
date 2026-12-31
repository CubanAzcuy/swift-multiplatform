#if canImport(UIKit)
import UIKit

// Tooltips: the node that holds one and what the host view shows of it (`Modifier.help` is in cupertino/MacExtras.swift).

struct HelpElement: ModifierNodeElement {
    let text: String
    func create() -> HelpNode { HelpNode(text) }
    func update(_ node: HelpNode) { node.text = text }
}
final class HelpNode: ModifierNode { var text: String; init(_ t: String) { text = t } }

extension LayoutNode {
    /// The innermost tooltip at `p` and its place.
    func help(at p: CGPoint) -> (text: String, rect: CGRect)? {
        if transformLayer?.props.clip == true, !frame.contains(p) { return nil }
        let inner = mapThroughLayers(p, upTo: modifier.elements.count)
        for ch in drawOrder.reversed() { if let r = ch.help(at: inner) { return r } }
        for k in modifier.elements.indices.reversed() where elementRect(k).contains(mapThroughLayers(p, upTo: k)) {
            for m in slots[k]?.custom?.flattened ?? [] { if let h = m as? HelpNode { return (h.text, elementRect(k)) } }
        }
        return nil
    }
}

#if targetEnvironment(macCatalyst)
final class ToolTipBridge: NSObject, UIToolTipInteractionDelegate {
    private weak var view: ComposeView?
    init(_ v: ComposeView) { view = v; super.init(); let i = UIToolTipInteraction(); i.delegate = self; v.addInteraction(i) }
    func toolTipInteraction(_ interaction: UIToolTipInteraction, configurationAt point: CGPoint) -> UIToolTipConfiguration? {
        guard let view else { return nil }
        for n in view.overlayNodes.reversed() + [view.rootNode] { if let h = n.help(at: point) { return UIToolTipConfiguration(toolTip: h.text, in: h.rect) } }
        return nil
    }
}
#endif
#endif
