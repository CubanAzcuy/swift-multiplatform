/*
 * State to colour and size mappings ported from microsoft-ui-xaml (https://github.com/microsoft/microsoft-ui-xaml),
 * the *_themeresources.xaml files of each control, ProgressBar.xaml/.cpp and ProgressRing's animated visual.
 *
 * Copyright (c) Microsoft Corporation. All rights reserved.
 * Licensed under the MIT License. See LICENSES/MIT-microsoft-ui-xaml.txt.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// WinUI's common visual states.
public enum FluentControlState: CaseIterable {
    case normal, pointerOver, pressed, disabled
    public init(enabled: Bool, hovered: Bool, pressed: Bool) {
        self = !enabled ? .disabled : pressed ? .pressed : hovered ? .pointerOver : .normal
    }
    func pick<T>(_ normal: T, _ pointerOver: T, _ pressed: T, _ disabled: T) -> T {
        switch self {
        case .normal: return normal
        case .pointerOver: return pointerOver
        case .pressed: return pressed
        case .disabled: return disabled
        }
    }
}

public enum FluentButtonKind { case standard, accent, subtle }

/// The outline is lit from one side: `borderTop` and `borderBottom` differ while the control stands out.
public struct FluentButtonColors: Equatable { public let fill: Color, ink: Color, borderTop: Color, borderBottom: Color }
public struct FluentToggleColors: Equatable { public let fill: Color, stroke: Color, knob: Color, strokeWidth: CGFloat }
public struct FluentCheckColors: Equatable { public let fill: Color, stroke: Color, glyph: Color, ink: Color }
public struct FluentSliderColors: Equatable { public let thumb: Color, value: Color, track: Color, outer: Color, innerScale: CGFloat }
public struct FluentTextBoxColors: Equatable { public let fill: Color, ink: Color, placeholder: Color, border: Color, bottom: Color, bottomWidth: CGFloat }

public extension FluentLook {
    func button(_ kind: FluentButtonKind, _ state: FluentControlState) -> FluentButtonColors {
        let c = colors
        if let s = contrast {
            let lit = state == .pointerOver || state == .pressed
            if kind == .accent {
                let fill = state.pick(s.highlight, s.highlightText, s.highlightText, s.buttonFace)
                let line = state.pick(s.highlightText, s.highlight, s.highlight, s.grayText)
                return FluentButtonColors(fill: fill, ink: state.pick(s.highlightText, s.highlight, s.highlight, s.grayText), borderTop: line, borderBottom: line)
            }
            let rest: Color = kind == .subtle ? .transparent : s.buttonFace
            let line: Color = state == .disabled ? s.grayText : lit ? s.highlight : kind == .subtle ? .transparent : s.buttonText
            return FluentButtonColors(fill: lit ? s.highlightText : rest, ink: state.pick(s.buttonText, s.highlight, s.highlight, s.grayText), borderTop: line, borderBottom: line)
        }
        switch kind {
        case .standard:
            let raised = state == .normal || state == .pointerOver
            // The stronger stroke is at the bottom in light themes and at the top in dark ones.
            return FluentButtonColors(fill: state.pick(c.controlFillDefault, c.controlFillSecondary, c.controlFillTertiary, c.controlFillDisabled),
                                      ink: state.pick(c.textPrimary, c.textPrimary, c.textSecondary, c.textDisabled),
                                      borderTop: raised && c.isDark ? c.controlStrokeSecondary : c.controlStrokeDefault,
                                      borderBottom: raised && !c.isDark ? c.controlStrokeSecondary : c.controlStrokeDefault)
        case .accent:
            let raised = state == .normal || state == .pointerOver
            return FluentButtonColors(fill: state.pick(c.accentDefault, c.accentSecondary, c.accentTertiary, c.accentDisabled),
                                      ink: state.pick(c.textOnAccentPrimary, c.textOnAccentPrimary, c.textOnAccentSecondary, c.textOnAccentDisabled),
                                      borderTop: raised ? c.controlStrokeOnAccentDefault : .transparent,
                                      borderBottom: raised ? c.controlStrokeOnAccentSecondary : .transparent)
        case .subtle:
            return FluentButtonColors(fill: state.pick(c.subtleFillTransparent, c.subtleFillSecondary, c.subtleFillTertiary, c.subtleFillTransparent),
                                      ink: state.pick(c.textPrimary, c.textPrimary, c.textSecondary, c.textDisabled),
                                      borderTop: .transparent, borderBottom: .transparent)
        }
    }

    func toggle(on: Bool, _ state: FluentControlState) -> FluentToggleColors {
        let c = colors
        if let s = contrast {
            let fill = on ? state.pick(s.highlight, s.buttonFace, s.buttonFace, s.window) : state.pick(s.buttonFace, s.highlightText, s.highlightText, s.window)
            let stroke = on ? state.pick(s.highlight, s.buttonText, s.buttonText, s.grayText) : state.pick(s.buttonText, s.highlight, s.highlight, s.grayText)
            let knob = on ? state.pick(s.highlightText, s.buttonText, s.buttonText, s.grayText) : state.pick(s.buttonText, s.highlight, s.highlight, s.grayText)
            return FluentToggleColors(fill: fill, stroke: stroke, knob: knob, strokeWidth: 1)
        }
        if on {
            let fill = state.pick(c.accentDefault, c.accentSecondary, c.accentTertiary, c.accentDisabled)
            return FluentToggleColors(fill: fill, stroke: fill, knob: state == .disabled ? c.textOnAccentDisabled : c.textOnAccentPrimary, strokeWidth: 0)
        }
        return FluentToggleColors(fill: state.pick(c.controlAltFillSecondary, c.controlAltFillTertiary, c.controlAltFillQuarternary, c.controlAltFillDisabled),
                                  stroke: state == .disabled ? c.controlStrongStrokeDisabled : c.controlStrongStrokeDefault,
                                  knob: state == .disabled ? c.textDisabled : c.textSecondary, strokeWidth: 1)
    }

    /// `on` is also a check box that is neither on nor off.
    func checkBox(on: Bool, _ state: FluentControlState) -> FluentCheckColors {
        let c = colors, ink = state == .disabled ? c.textDisabled : c.textPrimary
        if let s = contrast {
            if on {
                return FluentCheckColors(fill: state.pick(s.highlight, s.buttonText, s.buttonFace, s.grayText),
                                         stroke: state.pick(s.highlight, s.buttonText, s.buttonFace, s.grayText),
                                         glyph: state.pick(s.highlightText, s.buttonFace, s.buttonText, s.window), ink: ink)
            }
            return FluentCheckColors(fill: state.pick(s.buttonFace, s.highlightText, s.highlight, s.window),
                                     stroke: state.pick(s.buttonText, s.highlight, s.highlight, s.grayText),
                                     glyph: state.pick(s.buttonFace, s.highlight, s.highlightText, s.grayText), ink: ink)
        }
        let glyph = state.pick(c.textOnAccentPrimary, c.textOnAccentPrimary, c.textOnAccentSecondary, c.textOnAccentDisabled)
        if on {
            let fill = state.pick(c.accentDefault, c.accentSecondary, c.accentTertiary, c.accentDisabled)
            return FluentCheckColors(fill: fill, stroke: state == .disabled ? c.controlStrongStrokeDisabled : fill, glyph: glyph, ink: ink)
        }
        return FluentCheckColors(fill: state.pick(c.controlAltFillSecondary, c.controlAltFillTertiary, c.controlAltFillQuarternary, c.controlAltFillDisabled),
                                 stroke: state.pick(c.controlStrongStrokeDefault, c.controlStrongStrokeDefault, c.controlStrongStrokeDisabled, c.controlStrongStrokeDisabled),
                                 glyph: glyph, ink: ink)
    }

    /// `glyph` is the dot.
    func radio(selected: Bool, _ state: FluentControlState) -> FluentCheckColors {
        let c = colors, ink = state == .disabled ? c.textDisabled : c.textPrimary
        if let s = contrast {
            if selected {
                return FluentCheckColors(fill: state.pick(s.highlightText, s.buttonFace, s.buttonFace, s.window),
                                         stroke: state.pick(s.highlight, s.buttonText, s.buttonFace, s.grayText),
                                         glyph: state.pick(s.highlight, s.buttonText, s.buttonText, s.grayText), ink: ink)
            }
            return FluentCheckColors(fill: state.pick(s.buttonFace, s.highlightText, s.highlightText, s.window),
                                     stroke: state.pick(s.buttonText, s.highlight, s.highlightText, s.grayText),
                                     glyph: state.pick(s.highlight, s.buttonText, s.buttonText, s.grayText), ink: ink)
        }
        if selected {
            let fill = state.pick(c.accentDefault, c.accentSecondary, c.accentTertiary, c.accentDisabled)
            return FluentCheckColors(fill: fill, stroke: fill, glyph: c.textOnAccentPrimary, ink: ink)
        }
        return FluentCheckColors(fill: state.pick(c.controlAltFillSecondary, c.controlAltFillTertiary, c.controlAltFillQuarternary, c.controlAltFillDisabled),
                                 stroke: state.pick(c.controlStrongStrokeDefault, c.controlStrongStrokeDefault, c.controlStrongStrokeDisabled, c.controlStrongStrokeDisabled),
                                 glyph: c.textOnAccentPrimary, ink: ink)
    }

    func slider(_ state: FluentControlState) -> FluentSliderColors {
        let c = colors
        let scale: CGFloat = state.pick(0.86, 1.167, 0.71, 1.167)
        if let s = contrast {
            return FluentSliderColors(thumb: state.pick(s.highlight, s.highlight, s.hotlight, s.grayText),
                                      value: state == .disabled ? s.grayText : s.highlight,
                                      track: state == .disabled ? s.grayText : s.buttonText, outer: s.window, innerScale: scale)
        }
        let accent = state.pick(c.accentDefault, c.accentSecondary, c.accentTertiary, c.accentDisabled)
        return FluentSliderColors(thumb: accent, value: accent, track: state == .disabled ? c.controlStrongFillDisabled : c.controlStrongFillDefault,
                                  outer: c.controlSolidFillDefault, innerScale: scale)
    }

    func textBox(_ state: FluentControlState, focused: Bool) -> FluentTextBoxColors {
        let c = colors, off = state == .disabled, typing = focused && !off
        if let s = contrast {
            let line = off ? s.grayText : typing || state == .pointerOver ? s.highlight : s.buttonText
            return FluentTextBoxColors(fill: s.window, ink: off ? s.grayText : s.windowText, placeholder: off ? s.grayText : s.windowText,
                                       border: line, bottom: line, bottomWidth: typing ? 2 : 1)
        }
        let fill = off ? c.controlFillDisabled : typing ? c.controlFillInputActive : state == .normal ? c.controlFillDefault : c.controlFillSecondary
        return FluentTextBoxColors(fill: fill, ink: off ? c.textControlDisabled : c.textPrimary, placeholder: off ? c.textDisabled : c.textSecondary,
                                   border: c.controlStrokeDefault,
                                   bottom: off ? c.controlStrokeDefault : typing ? c.accentDefault : c.controlStrongStrokeDefault,
                                   bottomWidth: typing ? 2 : 1)
    }
}

/// The toggle switch's knob. Held down it widens towards the middle and stays against its end.
public func fluentToggleKnob(on: Bool, _ state: FluentControlState) -> CGRect {
    let width: CGFloat = state.pick(12, 14, 17, 12), height: CGFloat = state.pick(12, 14, 14, 12)
    let area = FluentMetrics.toggleKnobArea, travel = FluentMetrics.toggleWidth - area
    var x = (area - width) / 2
    if state == .pressed { x = on ? area - 3 - width : 3 }
    return CGRect(x: (on ? travel : 0) + x, y: (area - height) / 2, width: width, height: height)
}

/// The diameter of a radio button's dot, 0 for none.
public func fluentRadioDot(selected: Bool, _ state: FluentControlState) -> CGFloat {
    if selected { return state.pick(12, 14, 10, 14) }
    return state == .pressed ? 10 : 0
}

// MARK: Slider

/// Where `value` is in `range`, from 0 to 1.
public func fluentFraction(_ value: Double, in range: ClosedRange<Double>) -> Double {
    let span = range.upperBound - range.lowerBound
    return span > 0 ? min(max((value - range.lowerBound) / span, 0), 1) : 0
}

/// The nearest stop, counted from the range's start, kept inside the range. A step of 0 takes any value.
public func fluentSnapped(_ value: Double, in range: ClosedRange<Double>, step: Double) -> Double {
    let stopped = step > 0 ? range.lowerBound + ((value - range.lowerBound) / step).rounded() * step : value
    return min(max(stopped, range.lowerBound), range.upperBound)
}

/// The value under the pointer at `x` of a slider `width` wide. The thumb's centre runs from half a thumb to half a thumb before the end.
public func fluentSliderValue(atX x: CGFloat, width: CGFloat, in range: ClosedRange<Double>, step: Double, rightToLeft: Bool) -> Double {
    let run = width - FluentMetrics.sliderThumb
    if run <= 0 { return range.lowerBound }
    let along = Double(min(max((x - FluentMetrics.sliderThumb / 2) / run, 0), 1))
    return fluentSnapped(range.lowerBound + (range.upperBound - range.lowerBound) * (rightToLeft ? 1 - along : along), in: range, step: step)
}

public enum FluentSliderKey: CaseIterable { case increase, decrease, pageUp, pageDown, home, end }

/// The value after a key. Without a step, an arrow moves a hundredth and a page a tenth.
public func fluentSliderValue(_ value: Double, after key: FluentSliderKey, in range: ClosedRange<Double>, step: Double) -> Double {
    let span = range.upperBound - range.lowerBound
    let small = step > 0 ? step : span / 100, large = max(small, span / 10)
    switch key {
    case .increase: return fluentSnapped(value + small, in: range, step: step)
    case .decrease: return fluentSnapped(value - small, in: range, step: step)
    case .pageUp: return fluentSnapped(value + large, in: range, step: step)
    case .pageDown: return fluentSnapped(value - large, in: range, step: step)
    case .home: return range.lowerBound
    case .end: return range.upperBound
    }
}

// MARK: Progress

/// The two bars of an indeterminate ProgressBar, `seconds` into its 2 second loop, each as left edge and width.
public func fluentProgressBars(at seconds: Double, width: CGFloat) -> [(x: CGFloat, width: CGFloat)] {
    let short = width * 0.4, long = width * 0.6
    let curve = CubicBezierEasing(0.4, 0, 0.6, 1)
    let first = CGFloat(curve.transform(Float(min(max(seconds / 1.5, 0), 1))))
    let second = CGFloat(curve.transform(Float(min(max((seconds - 0.75) / 1.25, 0), 1))))
    return [(x: -short + (short * 3 + short) * first, width: short),
            (x: long * -1.5 + (long * 1.66 + long * 1.5) * second, width: long)]
}

/// The indeterminate ProgressRing's arc, `fraction` of the way through its 2 second loop. Degrees run clockwise from 3 o'clock.
public func fluentRingArc(at fraction: Double) -> (start: Double, sweep: Double) {
    let t = min(max(fraction, 0), 1)
    // The arc grows from nothing to half the ring, then shrinks from its tail, turning two and a half times.
    let head = min(t, 0.5), tail = max(t - 0.5, 0)
    return (start: -90 + 900 * t + 360 * tail, sweep: 360 * (head - tail))
}
#endif
