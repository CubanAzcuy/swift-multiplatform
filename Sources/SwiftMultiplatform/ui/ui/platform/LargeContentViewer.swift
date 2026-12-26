#if canImport(UIKit)
import UIKit

// iOS Large Content Viewer: at accessibility text sizes, long-pressing a bar item shows it enlarged in the
// middle of the screen (UIKit does this for tab bars and bar buttons). Compose elements opt in with
// `Modifier.showsLargeContentViewer(title:image:)`; lifting the finger on the element clicks it.

public extension Modifier {
    /// Shows this element in the Large Content Viewer (title defaults to its text / content description).
    __consuming func showsLargeContentViewer(title: String? = nil, image: UIImage? = nil, scalesLargeContentImage: Bool = true) -> Modifier {
        semantics { $0.largeContent = LargeContent(title: title, image: image, scalesLargeContentImage: scalesLargeContentImage) }
    }
}

#if !os(tvOS)
final class LargeContentItem: NSObject, UILargeContentViewerItem {
    let showsLargeContentViewer = true
    let largeContentTitle: String?
    let largeContentImage: UIImage?
    let scalesLargeContentImage: Bool
    let largeContentImageInsets = UIEdgeInsets.zero
    let node: SemanticsNode            // strong: semantics nodes are rebuilt per query; the item is short-lived
    init(_ content: LargeContent, title: String?, node: SemanticsNode) {
        largeContentTitle = content.title ?? title
        largeContentImage = content.image
        scalesLargeContentImage = content.scalesLargeContentImage
        self.node = node
    }
}

final class LargeContentViewerBridge: NSObject, UILargeContentViewerInteractionDelegate {
    weak var view: ComposeView?
    init(_ view: ComposeView) { self.view = view }

    func largeContentViewerInteraction(_ interaction: UILargeContentViewerInteraction, itemAt point: CGPoint) -> UILargeContentViewerItem? {
        view?.largeContentItem(at: point)
    }

    func largeContentViewerInteraction(_ interaction: UILargeContentViewerInteraction, didEndOn item: UILargeContentViewerItem?,
                                       at point: CGPoint) {
        guard let item = item as? LargeContentItem, !item.node.config.isDisabled, item.node.shownBounds.contains(point) else { return }
        let node = item.node
        _ = node.config.onClick?.action?()
    }
}

private extension SemanticsNode {
    /// Where the element shows: its bounds through the graphicsLayers around it.
    var shownBounds: CGRect { layoutNode.map { $0.shownRect($0.semanticsRect(config), upTo: config.boundsElementIndex) } ?? boundsInRoot }
}

extension ComposeView {
    /// The deepest element at `point` (view coordinates) that shows the Large Content Viewer.
    func largeContentItem(at point: CGPoint) -> LargeContentItem? {
        func find(_ n: SemanticsNode) -> SemanticsNode? {
            for c in n.children.reversed() { if let f = find(c) { return f } }
            return n.config.largeContent != nil && n.shownBounds.contains(point) ? n : nil
        }
        func item(_ roots: [SemanticsNode]) -> LargeContentItem? {
            for r in roots.reversed() {
                guard let n = find(r), let content = n.config.largeContent else { continue }
                let title = n.config.text.isEmpty ? n.config.contentDescription : n.config.text.joined(separator: " ")
                return LargeContentItem(content, title: title, node: n)
            }
            return nil
        }
        // What lies over the content first; nothing behind a focusable popup or dialog is reached.
        for o in overlayNodes.reversed() {
            if let found = item(o.semanticsNodes()) { return found }
            if o.overlay?.focusable == true { return nil }
        }
        return item(semanticsRoots)
    }
}
#endif
#endif
