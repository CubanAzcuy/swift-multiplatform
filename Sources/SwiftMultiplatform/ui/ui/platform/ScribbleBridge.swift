#if canImport(UIKit) && !os(tvOS)
import UIKit

// Scribble (Apple Pencil handwriting into text fields) for Compose text fields. The fields aren't UIViews, so
// ComposeView vends them through UIIndirectScribbleInteraction: each editable semantics node is an element;
// focusing one focuses the Compose field and hands Scribble the view's UITextInput responder, which already
// takes marked text, insertions and selection like the keyboard does.

final class ScribbleBridge: NSObject, UIIndirectScribbleInteractionDelegate {
    typealias ElementIdentifier = ObjectIdentifier
    unowned let view: ComposeView
    init(view: ComposeView) { self.view = view }

    func install(on v: UIView) { v.addInteraction(UIIndirectScribbleInteraction(delegate: self)) }

    /// Editable, enabled text fields (semantics), by layout node.
    /// The fields of this turn of the run loop: UIKit asks for each element's frame and focus in turn.
    private var kept: [ObjectIdentifier: SemanticsNode]?
    private func current() -> [ObjectIdentifier: SemanticsNode] {
        if let kept { return kept }
        let found = fields()
        kept = found
        DispatchQueue.main.async { [weak self] in self?.kept = nil }
        return found
    }

    func fields() -> [ObjectIdentifier: SemanticsNode] {
        var out: [ObjectIdentifier: SemanticsNode] = [:]
        func visit(_ n: SemanticsNode) {
            let c = n.config
            if c.editableText != nil, c.setText != nil, !c.isDisabled, c.requestFocus != nil, !c.isHiddenFromAccessibility { if let l = n.layoutNode { out[ObjectIdentifier(l)] = n } }
            n.children.forEach(visit)
        }
        // Nothing behind a dialog is written on.
        let overlays = view.overlayNodes
        if let top = overlays.lastIndex(where: { if case .dialog? = $0.overlay?.kind { return true }; return false }) {
            for o in overlays[top...] { o.semanticsNodes().forEach(visit) }
        } else {
            view.semanticsRoots.forEach(visit)
            for o in overlays { o.semanticsNodes().forEach(visit) }
        }
        return out
    }

    private func rect(_ n: SemanticsNode) -> CGRect { n.layoutNode.map { $0.shownRect($0.semanticsRect(n.config), upTo: n.config.boundsElementIndex) } ?? n.boundsInRoot }

    func indirectScribbleInteraction(_ interaction: UIInteraction, requestElementsIn rect: CGRect,
                                     completion: @escaping ([ElementIdentifier]) -> Void) {
        completion(current().filter { self.rect($0.value).intersects(rect) }.map(\.key))
    }

    func indirectScribbleInteraction(_ interaction: UIInteraction, isElementFocused elementIdentifier: ElementIdentifier) -> Bool {
        current()[elementIdentifier]?.config.focused == true
    }

    func indirectScribbleInteraction(_ interaction: UIInteraction, frameForElement elementIdentifier: ElementIdentifier) -> CGRect {
        current()[elementIdentifier].map(rect) ?? .zero
    }

    func indirectScribbleInteraction(_ interaction: UIInteraction, focusElementIfNeeded elementIdentifier: ElementIdentifier,
                                     referencePoint focusReferencePoint: CGPoint,
                                     completion: @escaping ((UIResponder & UITextInput)?) -> Void) {
        defer { kept = nil }
        guard let field = fields()[elementIdentifier] else { completion(nil); return }
        if field.config.focused != true { _ = field.config.requestFocus?.action?() }
        // onFocusChanged starts the field's input session synchronously.
        let host = view.textInputService.host
        completion(host.client != nil ? host : nil)
    }

    func indirectScribbleInteraction(_ interaction: UIInteraction, shouldDelayFocusForElement elementIdentifier: ElementIdentifier) -> Bool {
        false
    }
}
#endif
