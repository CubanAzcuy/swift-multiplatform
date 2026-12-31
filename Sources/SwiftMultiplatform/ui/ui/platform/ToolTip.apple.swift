#if canImport(UIKit)
import UIKit

// Tooltips: the node that holds one and what the host view shows of it (`Modifier.help` is in cupertino/MacExtras.swift).

package struct HelpElement: ModifierNodeElement {
    package init(text: String) { self.text = text }
    package let text: String
    package func create() -> HelpNode { HelpNode(text) }
    package func update(_ node: HelpNode) { node.text = text }
}
package final class HelpNode: ModifierNode { package var text: String; package init(_ t: String) { text = t } }

extension LayoutNode {
    /// The innermost tooltip at `p` and its place.
    package func help(at p: CGPoint) -> (text: String, rect: CGRect)? {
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
package final class ToolTipBridge: NSObject, UIToolTipInteractionDelegate {
    private weak var view: ComposeView?
    package init(_ v: ComposeView) { view = v; super.init(); let i = UIToolTipInteraction(); i.delegate = self; v.addInteraction(i) }
    package func toolTipInteraction(_ interaction: UIToolTipInteraction, configurationAt point: CGPoint) -> UIToolTipConfiguration? {
        guard let view else { return nil }
        for n in view.overlayNodes.reversed() + [view.rootNode] { if let h = n.help(at: point) { return UIToolTipConfiguration(toolTip: h.text, in: h.rect) } }
        return nil
    }
}
#endif
#endif
