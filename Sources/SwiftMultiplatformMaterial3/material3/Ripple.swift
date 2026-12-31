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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Material's ripple for `clickable` and `indication`. `bounded`: it stays inside the component; otherwise it is a circle around its
/// middle. Without a colour it takes LocalRippleConfiguration's, else the content colour of the place.
/// `focusRingShape`: of the inset focus ring, where the theme shows one (`LocalRippleThemeConfiguration`).
public func ripple(bounded: Bool = true, radius: CGFloat? = nil, color: Color? = nil, focusRingShape: Shape? = nil, enablePressIndication: Bool = true, enableFocusIndication: Bool = true,
                   enableHoverIndication: Bool = true, enableDragIndication: Bool = true) -> any Indication {
    RippleIndication(bounded: bounded, radius: radius, color: color, focusRingShape: focusRingShape, enabled: RippleEnabled(press: enablePressIndication, focus: enableFocusIndication,
                                                                                         hover: enableHoverIndication, drag: enableDragIndication))
}

public func ripple(color: @escaping ColorProducer, bounded: Bool = true, radius: CGFloat? = nil, focusRingShape: Shape? = nil, enablePressIndication: Bool = true, enableFocusIndication: Bool = true,
                   enableHoverIndication: Bool = true, enableDragIndication: Bool = true) -> any Indication {
    RippleIndication(bounded: bounded, radius: radius, color: nil, focusRingShape: focusRingShape, producer: ProducerBox(color), enabled: RippleEnabled(press: enablePressIndication,
                     focus: enableFocusIndication, hover: enableHoverIndication, drag: enableDragIndication))
}

public enum RippleDefaults {
    public static let RippleAlpha = SwiftMultiplatform.RippleAlpha(draggedAlpha: StateTokens.draggedStateLayerOpacity, focusedAlpha: StateTokens.focusStateLayerOpacity,
                                                                 hoveredAlpha: StateTokens.hoverStateLayerOpacity, pressedAlpha: StateTokens.pressedStateLayerOpacity)
    public static let OpacityFocusThemeConfiguration = RippleThemeConfiguration(focus: .opacity)
    public static let InsetFocusRingThemeConfiguration = RippleThemeConfiguration(focus: .insetRing(outerStrokeInset: 0, outerStrokeWidth: 2, innerStrokeInset: 1, innerStrokeWidth: 3))
    public static let ThemeConfiguration = OpacityFocusThemeConfiguration
}

/// How a theme's ripples show the focus.
public struct RippleThemeConfiguration: Hashable {
    public enum Focus: Hashable {
        /// A layer over the element.
        case opacity
        /// Two strokes inside its `focusRingShape`.
        case insetRing(outerStrokeInset: CGFloat, outerStrokeWidth: CGFloat, innerStrokeInset: CGFloat, innerStrokeWidth: CGFloat)
    }
    public var focus: Focus
    public init(focus: Focus) { self.focus = focus }
}

public let LocalRippleThemeConfiguration: CompositionLocal<RippleThemeConfiguration> = compositionLocalOf { RippleDefaults.ThemeConfiguration }

/// Whether the theme shows the focus as an inset ring.
var isInsetFocusRingTheme: Bool {
    if case .insetRing = LocalRippleThemeConfiguration.current.focus { return true }
    return false
}

/// Colour and strength of the ripples of a subtree.
public struct RippleConfiguration: Hashable {
    /// The colours of the inset focus ring; without them the colour scheme's secondary and onSecondary.
    public enum Focus: Hashable {
        case opacity
        case insetRing(outerStrokeColor: Color, innerStrokeColor: Color)
    }
    public var color: Color?
    public var focus: Focus?
    public var rippleAlpha: RippleAlpha?
    public init(color: Color? = nil, rippleAlpha: RippleAlpha? = nil) { self.color = color; self.rippleAlpha = rippleAlpha }
    public init(focus: Focus?, color: Color? = nil) { self.focus = focus; self.color = color }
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
    var focusRingShape: Shape?
    var producer: ProducerBox?
    var enabled = RippleEnabled()
    static func == (a: RippleIndication, b: RippleIndication) -> Bool {
        a.bounded == b.bounded && a.radius == b.radius && a.color == b.color && a.focusRingShape == b.focusRingShape && a.producer == b.producer && a.enabled == b.enabled
    }
    func hash(into h: inout Hasher) { h.combine(bounded); h.combine(radius); h.combine(color); h.combine(producer); h.combine(enabled) }
    func create(_ source: InteractionSource) -> IndicationNode {
        let theme = ThemeAwareRipple(self)
        let given = producer?.color
        let node = createRippleModifierNode(interactionSource: source, bounded: bounded, radius: radius, color: given.map { given in { let c = given(); return c.isSpecified ? c : theme.color() } } ?? { theme.color() },
                                            rippleAlpha: { theme.alpha() })
        theme.node = node as? CompositionLocalConsumerModifierNode
        (node as? RippleNode)?.themeRing = { theme.ring() }
        return node
    }
    var indicationKey: AnyHashable { AnyHashable(self) }
}

/// Compose's DelegatingThemeAwareRippleNode: the colours and the configurations are read at the ripple's node when it draws.
private final class ThemeAwareRipple {
    private let ripple: RippleIndication
    weak var node: CompositionLocalConsumerModifierNode?
    init(_ ripple: RippleIndication) { self.ripple = ripple }

    private func current<T>(_ local: CompositionLocal<T>) -> T { node?.currentValueOf(local) ?? local.defaultValue }

    func color() -> Color {
        ripple.color.specified ?? current(LocalRippleConfiguration)?.color.specified ?? current(LocalContentColor)
    }
    /// All zero where LocalRippleConfiguration is nil: no ripple there.
    func alpha() -> RippleAlpha {
        guard let configuration = current(LocalRippleConfiguration) else {
            return RippleAlpha(draggedAlpha: 0, focusedAlpha: 0, hoveredAlpha: 0, pressedAlpha: 0)
        }
        let a = configuration.rippleAlpha ?? RippleDefaults.RippleAlpha, on = ripple.enabled
        return RippleAlpha(draggedAlpha: on.drag ? a.draggedAlpha : 0, focusedAlpha: on.focus ? a.focusedAlpha : 0,
                           hoveredAlpha: on.hover ? a.hoveredAlpha : 0, pressedAlpha: on.press ? a.pressedAlpha : 0)
    }
    /// The inset focus ring, where the theme shows one.
    func ring() -> RippleFocusRing? {
        guard ripple.enabled.focus, let configuration = current(LocalRippleConfiguration),
              case let .insetRing(oi, ow, ii, iw) = current(LocalRippleThemeConfiguration).focus else { return nil }
        let motion = current(LocalMotionScheme)
        let shape = ripple.focusRingShape ?? ripple.radius.map { Shape.rounded($0) } ?? .rectangle
        return RippleFocusRing(shape: shape, outerStrokeInset: oi, outerStrokeWidth: ow, outerStrokeColor: { [self] in
            if case let .insetRing(outer, _) = current(LocalRippleConfiguration)?.focus { return outer }
            return current(LocalMaterialColorScheme).secondary
        }, innerStrokeInset: ii, innerStrokeWidth: iw, innerStrokeColor: { [self] in
            if case let .insetRing(_, inner) = current(LocalRippleConfiguration)?.focus { return inner }
            return current(LocalMaterialColorScheme).onSecondary
        }, focusingAnimationSpec: motion.fastSpatialSpec, unfocusingAnimationSpec: motion.fastEffectsSpec)
    }
}
#endif
