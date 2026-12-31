/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Not here yet: the styling fix behind a flag.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

@_disfavoredOverload
public func Checkbox(checked: Bool, onCheckedChange: ((Bool) -> Void)?, modifier: Modifier = .empty, enabled: Bool = true, colors: CheckboxColors? = nil,
                     interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, enabled, colors as Any, interactionSource as Any]) {
        TriStateCheckbox(state: checked ? .on : .off, onClick: onCheckedChange.map { f in { f(!checked) } }, modifier: modifier, enabled: enabled, colors: colors,
                         interactionSource: interactionSource, file: file, line: line, column: column)
    }
}

/// With your own strokes for the mark and the box's outline.
@_disfavoredOverload
public func Checkbox(checked: Bool, onCheckedChange: ((Bool) -> Void)?, checkmarkStroke: DrawStyle, outlineStroke: DrawStyle, modifier: Modifier = .empty,
                     enabled: Bool = true, colors: CheckboxColors? = nil, interactionSource: MutableInteractionSource? = nil,
                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    TriStateCheckbox(state: checked ? .on : .off, onClick: onCheckedChange.map { f in { f(!checked) } }, checkmarkStroke: checkmarkStroke,
                     outlineStroke: outlineStroke, modifier: modifier, enabled: enabled, colors: colors, interactionSource: interactionSource,
                     file: file, line: line, column: column)
}

@_disfavoredOverload
public func TriStateCheckbox(state: ToggleableState, onClick: (() -> Void)?, checkmarkStroke: DrawStyle, outlineStroke: DrawStyle, modifier: Modifier = .empty,
                             enabled: Bool = true, colors: CheckboxColors? = nil, interactionSource: MutableInteractionSource? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    CheckboxImpl(state, onClick, checkmarkStroke, outlineStroke, modifier, enabled, colors, interactionSource, file, line, column)
}

/// A checkbox for a group: on, off, or a dash when only some of the group are on.
@_disfavoredOverload
public func TriStateCheckbox(state: ToggleableState, onClick: (() -> Void)?, modifier: Modifier = .empty, enabled: Bool = true, colors: CheckboxColors? = nil,
                             interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    CheckboxImpl(state, onClick, nil, nil, modifier, enabled, colors, interactionSource, file, line, column)
}

private func CheckboxImpl(_ state: ToggleableState, _ onClick: (() -> Void)?, _ checkmarkStroke: DrawStyle?, _ outlineStroke: DrawStyle?,
                          _ modifier: Modifier, _ enabled: Bool, _ colors: CheckboxColors?, _ interactionSource: MutableInteractionSource?,
                          _ file: StaticString, _ line: UInt, _ column: UInt) {
    restartable(siteKey(file, line, column), [state, SameClosure(f: onClick), checkmarkStroke as Any, outlineStroke as Any, modifier, enabled, colors as Any, interactionSource as Any]) {
        let c = colors ?? CheckboxDefaults.colors()
        var m = modifier
        if let onClick {
            m = m.minimumInteractiveComponentSize(file: file, line: line, column: column)
                .triStateToggleable(state: state, interactionSource: interactionSource, indication: ripple(bounded: false, radius: CheckboxTokens.stateLayerSize / 2, focusRingShape: .rounded(percent: 25)), enabled: enabled, role: .checkbox,
                                    file: file, line: line, column: column, onClick: onClick)
        }
        let t = updateTransition(state, file: file, line: line, column: column), spring = MotionSchemeKeyTokens.defaultSpatial
        let drawn = t.animateFloat(transitionSpec: { $0.initialState != .off && $0.targetState == .off ? .snap(delayMillis: 100) : spring }, file: file, line: line, column: column) { $0 == .off ? 0 : 1 }
        let dash = t.animateFloat(transitionSpec: { $0.initialState == .off ? .snap() : $0.targetState == .off ? .snap(delayMillis: 100) : spring }, file: file, line: line, column: column &+ 1) { $0 == .indeterminate ? 1 : 0 }
        let colorSpec = state == .off ? MotionSchemeKeyTokens.fastEffects : MotionSchemeKeyTokens.defaultEffects
        // Disabled, the colours change at once.
        func animated(_ color: Color, _ i: UInt, always: Bool = false) -> MutableState<Color> {
            animateValueAsState(color, converter: .color, animationSpec: enabled || always ? colorSpec : .snap(), file: file, line: line, column: column &+ i)
        }
        let mark = animated(state == .off ? c.uncheckedCheckmarkColor : c.checkedCheckmarkColor, 2, always: true)
        // Only while enabled, as Compose: enabled again, the box has its colours at once.
        let box = enabled ? animated(c.box(true, state), 3) : nil, border = enabled ? animated(c.border(true, state), 4) : nil
        let paths = remember(file: file, line: line, column: column) { CheckDrawingCache() }
        let px = PixelGrid.scale, width = (CheckboxDefaults.StrokeWidth * px).rounded(.down) / px
        let outline = outlineStroke ?? .stroke(width: width), checkmark = checkmarkStroke ?? .styled(StrokeStyle(width: width, cap: .square))
        let stroke = outline.strokeStyle?.width ?? 0
        Canvas(m.padding(2).wrapContentSize(.center).requiredSize(20), file: file, line: line, column: column) { s in
            let fill = box?.value ?? c.box(false, state), edge = border?.value ?? c.border(false, state), w = s.size.width, radius: CGFloat = 2
            if fill == edge { s.drawRoundRect(fill, size: CGSize(width: w, height: w), cornerRadius: radius) } else {
                s.drawRoundRect(fill, topLeft: CGPoint(x: stroke, y: stroke), size: CGSize(width: w - stroke * 2, height: w - stroke * 2), cornerRadius: max(0, radius - stroke))
                s.drawRoundRect(edge, topLeft: CGPoint(x: stroke / 2, y: stroke / 2), size: CGSize(width: w - stroke, height: w - stroke), cornerRadius: radius - stroke / 2, style: outline)
            }
            paths.build(width: w, fraction: CGFloat(drawn.value), dash: CGFloat(dash.value))
            s.drawPath(paths.pathToDraw, color: mark.value, style: checkmark)
        }
    }
}

private final class CheckDrawingCache {
    var pathToDraw = Path()
    private let measure = PathMeasure()
    func build(width w: CGFloat, fraction: CGFloat, dash: CGFloat) {
        func toMiddle(_ v: CGFloat) -> CGFloat { v + (0.5 - v) * dash }
        let p = Path()
        p.moveTo(w * 0.2, w * toMiddle(0.5)); p.lineTo(w * toMiddle(0.4), w * toMiddle(0.7)); p.lineTo(w * 0.8, w * toMiddle(0.3))
        measure.setPath(p, forceClosed: false)
        pathToDraw = Path()
        _ = measure.getSegment(0, measure.length * fraction, pathToDraw, startWithMoveTo: true)
    }
}

public struct CheckboxColors: Equatable {
    public var checkedCheckmarkColor, uncheckedCheckmarkColor, checkedBoxColor, uncheckedBoxColor,
        disabledCheckedBoxColor, disabledUncheckedBoxColor, disabledIndeterminateBoxColor, checkedBorderColor,
        uncheckedBorderColor, disabledBorderColor, disabledUncheckedBorderColor, disabledIndeterminateBorderColor: Color
    /// Compose draws it only with `isCheckboxStylingFixEnabled`, which is off by default.
    public var disabledCheckmarkColor: Color = .clear

    /// The colours given replace these.
    public func copy(checkedCheckmarkColor: Color? = nil, uncheckedCheckmarkColor: Color? = nil, disabledCheckmarkColor: Color? = nil,
                     checkedBoxColor: Color? = nil, uncheckedBoxColor: Color? = nil, disabledCheckedBoxColor: Color? = nil,
                     disabledUncheckedBoxColor: Color? = nil, disabledIndeterminateBoxColor: Color? = nil, checkedBorderColor: Color? = nil,
                     uncheckedBorderColor: Color? = nil, disabledBorderColor: Color? = nil, disabledUncheckedBorderColor: Color? = nil,
                     disabledIndeterminateBorderColor: Color? = nil) -> CheckboxColors {
        var c = self
        c.checkedCheckmarkColor = checkedCheckmarkColor ?? c.checkedCheckmarkColor
        c.uncheckedCheckmarkColor = uncheckedCheckmarkColor ?? c.uncheckedCheckmarkColor
        c.disabledCheckmarkColor = disabledCheckmarkColor ?? c.disabledCheckmarkColor
        c.checkedBoxColor = checkedBoxColor ?? c.checkedBoxColor
        c.uncheckedBoxColor = uncheckedBoxColor ?? c.uncheckedBoxColor
        c.disabledCheckedBoxColor = disabledCheckedBoxColor ?? c.disabledCheckedBoxColor
        c.disabledUncheckedBoxColor = disabledUncheckedBoxColor ?? c.disabledUncheckedBoxColor
        c.disabledIndeterminateBoxColor = disabledIndeterminateBoxColor ?? c.disabledIndeterminateBoxColor
        c.checkedBorderColor = checkedBorderColor ?? c.checkedBorderColor
        c.uncheckedBorderColor = uncheckedBorderColor ?? c.uncheckedBorderColor
        c.disabledBorderColor = disabledBorderColor ?? c.disabledBorderColor
        c.disabledUncheckedBorderColor = disabledUncheckedBorderColor ?? c.disabledUncheckedBorderColor
        c.disabledIndeterminateBorderColor = disabledIndeterminateBorderColor ?? c.disabledIndeterminateBorderColor
        return c
    }
    func box(_ enabled: Bool, _ s: ToggleableState) -> Color {
        if enabled { return s == .off ? uncheckedBoxColor : checkedBoxColor }
        return s == .on ? disabledCheckedBoxColor : s == .off ? disabledUncheckedBoxColor : disabledIndeterminateBoxColor
    }
    func border(_ enabled: Bool, _ s: ToggleableState) -> Color {
        if enabled { return s == .off ? uncheckedBorderColor : checkedBorderColor }
        return s == .on ? disabledBorderColor : s == .off ? disabledUncheckedBorderColor : disabledIndeterminateBorderColor
    }
}

public enum CheckboxDefaults {
    public static let StrokeWidth: CGFloat = 2
    public static func colors(checkedColor: Color? = nil, uncheckedColor: Color? = nil, checkmarkColor: Color? = nil, disabledCheckedColor: Color? = nil, disabledUncheckedColor: Color? = nil,
                              disabledIndeterminateColor: Color? = nil) -> CheckboxColors {
        let c = LocalMaterialColorScheme.current
        var colors = CheckboxColors(checkedCheckmarkColor: checkmarkColor ?? CheckboxTokens.selectedIconColor(c),
                              uncheckedCheckmarkColor: .clear,
                              checkedBoxColor: checkedColor ?? CheckboxTokens.selectedContainerColor(c),
                              uncheckedBoxColor: .clear,
                              disabledCheckedBoxColor: disabledCheckedColor ?? CheckboxTokens.selectedDisabledContainerColor(c).copy(alpha: CheckboxTokens.selectedDisabledContainerOpacity),
                              disabledUncheckedBoxColor: .clear,
                              disabledIndeterminateBoxColor: disabledIndeterminateColor ?? CheckboxTokens.selectedDisabledContainerColor(c).copy(alpha: CheckboxTokens.selectedDisabledContainerOpacity),
                              checkedBorderColor: checkedColor ?? CheckboxTokens.selectedContainerColor(c),
                              uncheckedBorderColor: uncheckedColor ?? CheckboxTokens.unselectedOutlineColor(c),
                              disabledBorderColor: disabledCheckedColor ?? CheckboxTokens.selectedDisabledContainerColor(c).copy(alpha: CheckboxTokens.selectedDisabledContainerOpacity),
                              disabledUncheckedBorderColor: disabledUncheckedColor ?? CheckboxTokens.unselectedDisabledOutlineColor(c).copy(alpha: CheckboxTokens.unselectedDisabledContainerOpacity),
                              disabledIndeterminateBorderColor: disabledIndeterminateColor ?? CheckboxTokens.selectedDisabledContainerColor(c).copy(alpha: CheckboxTokens.selectedDisabledContainerOpacity))
        colors.disabledCheckmarkColor = checkmarkColor ?? CheckboxTokens.selectedDisabledIconColor(c)
        return colors
    }
}
#endif
