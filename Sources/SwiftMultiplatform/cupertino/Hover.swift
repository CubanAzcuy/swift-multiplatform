#if canImport(UIKit)
import UIKit

// SwiftUI's `.hoverEffect` / `.hoverEffectDisabled`: the shape of the hovered node is handed to UIKit's
// `UIPointerInteraction`, which draws and moves the pointer as it does for its own views.

/// SwiftUI's `HoverEffect`.
public enum HoverEffect: Equatable { case automatic, highlight, lift }

/// What the pointer does over a place: nil `effect` comes from a `pointerHoverIcon` or a plain click.
struct HoverTarget {
    var rect: CGRect
    var icon: PointerIcon = .default
    var effect: HoverEffect?
    var shape: Shape?
}

protocol HoverEffectNode: ModifierNode { var effect: HoverEffect? { get }; var shape: Shape? { get }; var disabled: Bool { get } }

struct HoverEffectElement: ModifierNodeElement {
    let effect: HoverEffect?, shape: Shape?, disabled: Bool
    func create() -> HoverEffectNodeImpl { HoverEffectNodeImpl(effect, shape, disabled) }
    func update(_ node: HoverEffectNodeImpl) { node.effect = effect; node.shape = shape; node.disabled = disabled }
}
final class HoverEffectNodeImpl: ModifierNode, HoverEffectNode {
    var effect: HoverEffect?, shape: Shape?, disabled: Bool
    init(_ e: HoverEffect?, _ s: Shape?, _ d: Bool) { effect = e; shape = s; disabled = d }
}

public extension Modifier {
    /// SwiftUI's `.hoverEffect(_:isEnabled:)`. `shape` is what `contentShape(.hoverEffect, …)` is there.
    __consuming func hoverEffect(_ effect: HoverEffect = .automatic, isEnabled: Bool = true, in shape: Shape = .continuous(8)) -> Modifier {
        then(HoverEffectElement(effect: isEnabled ? effect : nil, shape: shape, disabled: false))
    }
    /// SwiftUI's `.hoverEffectDisabled(_:)`: no pointer effect here or inside.
    __consuming func hoverEffectDisabled(_ disabled: Bool = true) -> Modifier {
        then(HoverEffectElement(effect: nil, shape: nil, disabled: disabled))
    }
}

#if !os(tvOS)
extension UIPointerStyle {
    /// The style of a `hoverEffect`: UIKit takes the piece of `view` inside the shape.
    @MainActor static func hover(_ effect: HoverEffect, rect: CGRect, shape: Shape, in view: UIView) -> UIPointerStyle {
        let p = UIPreviewParameters()
        p.visiblePath = UIBezierPath(roundedRect: rect, cornerRadius: CGFloat(shape.radii(for: rect.size).x))
        let preview = UITargetedPreview(view: view, parameters: p, target: UIPreviewTarget(container: view, center: CGPoint(x: rect.midX, y: rect.midY)))
        return switch effect {
        case .automatic: UIPointerStyle(effect: .automatic(preview))
        case .highlight: UIPointerStyle(effect: .highlight(preview))
        case .lift: UIPointerStyle(effect: .lift(preview))
        }
    }
}
#endif
#endif
