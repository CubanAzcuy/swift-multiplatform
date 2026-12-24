/*
 * Copyright 2024 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. Not here yet: the inset focus ring (RippleThemeConfiguration, focusRingShape), and the colour is looked up while composing rather than while drawing.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Material's ripple for `clickable` and `indication`. `bounded`: it stays inside the component; otherwise it is a circle around its
/// middle. Without a colour it takes LocalRippleConfiguration's, else the content colour of the place.
public func ripple(bounded: Bool = true, radius: CGFloat? = nil, color: Color? = nil, enablePressIndication: Bool = true, enableFocusIndication: Bool = true,
                   enableHoverIndication: Bool = true, enableDragIndication: Bool = true) -> any Indication {
    RippleIndication(bounded: bounded, radius: radius, color: color, enabled: RippleEnabled(press: enablePressIndication, focus: enableFocusIndication,
                                                                                         hover: enableHoverIndication, drag: enableDragIndication))
}

public func ripple(color: @escaping ColorProducer, bounded: Bool = true, radius: CGFloat? = nil, enablePressIndication: Bool = true, enableFocusIndication: Bool = true,
                   enableHoverIndication: Bool = true, enableDragIndication: Bool = true) -> any Indication {
    RippleIndication(bounded: bounded, radius: radius, color: nil, producer: ProducerBox(color), enabled: RippleEnabled(press: enablePressIndication,
                     focus: enableFocusIndication, hover: enableHoverIndication, drag: enableDragIndication))
}

public enum RippleDefaults {
    public static let RippleAlpha = SwiftMultiplatform.RippleAlpha(draggedAlpha: StateTokens.draggedStateLayerOpacity, focusedAlpha: StateTokens.focusStateLayerOpacity,
                                                                 hoveredAlpha: StateTokens.hoverStateLayerOpacity, pressedAlpha: StateTokens.pressedStateLayerOpacity)
}

/// Colour and strength of the ripples of a subtree.
public struct RippleConfiguration: Hashable {
    public var color: Color?
    public var rippleAlpha: RippleAlpha?
    public init(color: Color? = nil, rippleAlpha: RippleAlpha? = nil) { self.color = color; self.rippleAlpha = rippleAlpha }
}

/// nil turns ripples off.
public let LocalRippleConfiguration: CompositionLocal<RippleConfiguration?> = compositionLocalOf { RippleConfiguration() as RippleConfiguration? }

struct RippleEnabled: Hashable { var press = true, focus = true, hover = true, drag = true }
final class ProducerBox: Hashable {
    let color: ColorProducer
    init(_ color: @escaping ColorProducer) { self.color = color }
    static func == (a: ProducerBox, b: ProducerBox) -> Bool { a === b }
    func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}

struct RippleIndication: Indication, Hashable {
    var bounded: Bool, radius: CGFloat?, color: Color?
    var producer: ProducerBox?
    var enabled = RippleEnabled()
    var alpha = RippleDefaults.RippleAlpha
    /// False where LocalRippleConfiguration is nil.
    var on = true
    /// Drawing can't read composition locals, so they are looked up while composing.
    func resolved() -> RippleIndication {
        var r = self
        guard let configuration = LocalRippleConfiguration.current else { r.on = false; return r }
        r.alpha = configuration.rippleAlpha ?? RippleDefaults.RippleAlpha
        if producer == nil && color == nil { r.color = configuration.color ?? LocalContentColor.current }
        return r
    }
    func create(_ source: InteractionSource) -> IndicationNode {
        guard on else { return IndicationNode(source: source) }
        let fixed = color ?? .black
        let a = RippleAlpha(draggedAlpha: enabled.drag ? alpha.draggedAlpha : 0, focusedAlpha: enabled.focus ? alpha.focusedAlpha : 0,
                            hoveredAlpha: enabled.hover ? alpha.hoveredAlpha : 0, pressedAlpha: enabled.press ? alpha.pressedAlpha : 0)
        return createRippleModifierNode(interactionSource: source, bounded: bounded, radius: radius, color: producer?.color ?? { fixed }, rippleAlpha: { a })
    }
    var indicationKey: AnyHashable { AnyHashable(self) }
}
#endif
