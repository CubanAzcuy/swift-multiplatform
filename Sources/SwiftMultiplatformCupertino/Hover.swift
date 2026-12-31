#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// SwiftUI's `.hoverEffect` / `.hoverEffectDisabled`: the shape of the hovered node is handed to UIKit's
// `UIPointerInteraction`, which draws and moves the pointer as it does for its own views.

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

#endif
