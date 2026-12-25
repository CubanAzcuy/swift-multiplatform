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
// Modified for SwiftMultiplatform: translated to Swift. The colours and configurations are looked up while composing rather than while drawing.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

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
    var alpha = RippleDefaults.RippleAlpha
    /// The inset focus ring, where the theme shows one.
    var ring: Ring?
    struct Ring: Hashable {
        var outerInset, outerWidth, innerInset, innerWidth: CGFloat
        var outerColor, innerColor: Color
        var focusing, unfocusing: AnimationSpec
        static func == (a: Ring, b: Ring) -> Bool {
            a.outerInset == b.outerInset && a.outerWidth == b.outerWidth && a.innerInset == b.innerInset && a.innerWidth == b.innerWidth && a.outerColor == b.outerColor && a.innerColor == b.innerColor
        }
        func hash(into h: inout Hasher) { h.combine(outerColor); h.combine(innerColor); h.combine(outerWidth); h.combine(innerWidth) }
    }
    static func == (a: RippleIndication, b: RippleIndication) -> Bool {
        a.bounded == b.bounded && a.radius == b.radius && a.color == b.color && a.focusRingShape == b.focusRingShape && a.producer == b.producer && a.enabled == b.enabled && a.alpha == b.alpha && a.ring == b.ring && a.on == b.on
    }
    func hash(into h: inout Hasher) { h.combine(bounded); h.combine(radius); h.combine(color); h.combine(producer); h.combine(enabled); h.combine(alpha); h.combine(ring); h.combine(on) }
    /// False where LocalRippleConfiguration is nil.
    var on = true
    /// Drawing can't read composition locals, so they are looked up while composing.
    func resolved() -> RippleIndication {
        var r = self
        guard let configuration = LocalRippleConfiguration.current else { r.on = false; return r }
        r.alpha = configuration.rippleAlpha ?? RippleDefaults.RippleAlpha
        if producer == nil && color == nil { r.color = configuration.color ?? LocalContentColor.current }
        if enabled.focus, case let .insetRing(oi, ow, ii, iw) = LocalRippleThemeConfiguration.current.focus {
            let scheme = LocalMaterialColorScheme.current
            var outer = scheme.secondary, inner = scheme.onSecondary
            if case let .insetRing(o, i) = configuration.focus { outer = o; inner = i }
            r.ring = Ring(outerInset: oi, outerWidth: ow, innerInset: ii, innerWidth: iw, outerColor: outer, innerColor: inner,
                          focusing: MotionSchemeKeyTokens.fastSpatial, unfocusing: MotionSchemeKeyTokens.fastEffects)
        }
        return r
    }
    func create(_ source: InteractionSource) -> IndicationNode {
        guard on else { return IndicationNode(source: source) }
        let fixed = color ?? .black
        let a = RippleAlpha(draggedAlpha: enabled.drag ? alpha.draggedAlpha : 0, focusedAlpha: enabled.focus ? alpha.focusedAlpha : 0,
                            hoveredAlpha: enabled.hover ? alpha.hoveredAlpha : 0, pressedAlpha: enabled.press ? alpha.pressedAlpha : 0)
        let shape = focusRingShape ?? radius.map { Shape.rounded($0) } ?? .rectangle
        let focusRing = ring.map { r in
            RippleFocusRing(shape: shape, outerStrokeInset: r.outerInset, outerStrokeWidth: r.outerWidth, outerStrokeColor: { r.outerColor }, innerStrokeInset: r.innerInset, innerStrokeWidth: r.innerWidth,
                            innerStrokeColor: { r.innerColor }, focusingAnimationSpec: r.focusing, unfocusingAnimationSpec: r.unfocusing)
        }
        return createRippleModifierNode(interactionSource: source, bounded: bounded, radius: radius, color: producer?.color ?? { fixed }, rippleAlpha: { a }, focusRing: focusRing)
    }
    var indicationKey: AnyHashable { AnyHashable(self) }
}
#endif
