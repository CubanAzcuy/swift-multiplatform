#if canImport(UIKit)
import UIKit

// SwiftUI's `scrollDismissesKeyboard(_:)`. The keyboard belongs to the system: it follows a finger only for a real UIScrollView's pan, so a
// ComposeView keeps a hidden one whose pan runs beside its own. That view scrolls nothing.

/// SwiftUI's `ScrollDismissesKeyboardMode`.
public enum ScrollDismissesKeyboardMode: Hashable {
    /// A TextEditor's keyboard follows the finger; in lists, forms and scroll views it stays (SwiftUI, iOS 26.5).
    case automatic
    /// Goes as soon as the content is dragged.
    case immediately
    /// Follows the finger down once it reaches the keyboard, and comes back when it is let go upward.
    case interactively
    case never
}

struct KeyboardDismissElement: ModifierNodeElement {
    let mode: ScrollDismissesKeyboardMode
    func create() -> KeyboardDismissNode { KeyboardDismissNode(mode) }
    func update(_ n: KeyboardDismissNode) { n.mode = mode }
}
final class KeyboardDismissNode: ModifierNode {
    var mode: ScrollDismissesKeyboardMode
    init(_ m: ScrollDismissesKeyboardMode) { mode = m }
}

/// What `automatic` means in here (TextEditor).
package struct KeyboardFollowsElement: ModifierNodeElement {
    package init() {}
    package final class Node: ModifierNode {}
    package func create() -> Node { Node() }
    package func update(_ n: Node) {}
}

public extension Modifier {
    /// SwiftUI's `.scrollDismissesKeyboard(_:)`: how scrolling anything in here puts the keyboard away.
    __consuming func scrollDismissesKeyboard(_ mode: ScrollDismissesKeyboardMode) -> Modifier { then(KeyboardDismissElement(mode: mode)) }
}

#if !os(tvOS)
/// The hidden scroll view whose pan the system's keyboard follows.
final class KeyboardDragProxy: UIScrollView, UIGestureRecognizerDelegate {
    private weak var host: ComposeView?

    init(host: ComposeView) {
        self.host = host
        super.init(frame: host.bounds)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        keyboardDismissMode = .interactive
        alwaysBounceVertical = true
        scrollsToTop = false
        showsVerticalScrollIndicator = false; showsHorizontalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        backgroundColor = .clear
        isAccessibilityElement = false
        panGestureRecognizer.cancelsTouchesInView = false
        panGestureRecognizer.addTarget(self, action: #selector(panned(_:)))
        host.insertSubview(self, at: 0)
        host.addGestureRecognizer(panGestureRecognizer)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { false }
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard g === panGestureRecognizer, let host, host.isKeyboardUp else { return false }
        return host.keyboardDismissMode(at: host.panStart(panGestureRecognizer)) == .interactively
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    @objc private func panned(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .began, .changed: host?.keyboardFollowsFinger()
        default: contentOffset = .zero
        }
    }
}
#endif

extension ComposeView {
    var isKeyboardUp: Bool { keyboardInsets.imeTarget.untrackedValue > 0 }

    /// Never `.automatic`.
    func keyboardDismissMode(at p: CGPoint) -> ScrollDismissesKeyboardMode {
        let root = overlayNodes.last { $0.frame.contains(p) } ?? rootNode      // a dialog or popup is its own tree
        if let set = root.innermostNode(KeyboardDismissNode.self, at: p)?.0.mode, set != .automatic { return set }
        return root.innermostNode(KeyboardFollowsElement.Node.self, at: p) == nil ? .never : .interactively
    }

    /// A drag of a vertical scroll container began.
    func scrollBegan(at p: CGPoint) {
        #if !os(tvOS)
        guard isKeyboardUp else { return }
        switch keyboardDismissMode(at: p) {
        case .immediately: window?.endEditing(true)
        default: break
        }
        #endif
    }

    #if !os(tvOS)
    /// UIKit moves the keyboard with the finger without saying so: the inset is read from its layout guide.
    func keyboardFollowsFinger() {
        let top = keyboardLayoutGuide.layoutFrame.minY, overlap = Float(max(0, bounds.maxY - top)), h = windowInsets
        guard h.imeTarget.untrackedValue > 0, overlap > Float(safeAreaInsets.bottom), abs(overlap - h.imeAnimation.value) > 0.5,
              overlap < Float(h.imeTarget.untrackedValue) + 1 else { return }
        h.imeAnimation.snapTo(overlap)
    }
    #endif
}
#endif
