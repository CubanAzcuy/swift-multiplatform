#if canImport(UIKit)
import UIKit

// What the pointer dispatcher and the host view know of hover effects. The modifiers are in cupertino/Hover.swift.

/// SwiftUI's `HoverEffect`.
public enum HoverEffect: Equatable { case automatic, highlight, lift }

/// What the pointer does over a place: nil `effect` comes from a `pointerHoverIcon` or a plain click.
struct HoverTarget {
    var rect: CGRect
    var icon: PointerIcon = .default
    var effect: HoverEffect?
    var shape: Shape?
}

package protocol HoverEffectNode: ModifierNode { var effect: HoverEffect? { get }; var shape: Shape? { get }; var disabled: Bool { get } }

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
