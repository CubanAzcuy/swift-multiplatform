/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The animated colours are read while drawing. While disabled the colours change at once, as Google's.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public func Checkbox(checked: Bool, onCheckedChange: ((Bool) -> Void)?, modifier: Modifier = .empty, enabled: Bool = true, colors: CheckboxColors? = nil,
                     interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, enabled, colors as Any, interactionSource as Any]) {
        TriStateCheckbox(state: checked ? .on : .off, onClick: onCheckedChange.map { f in { f(!checked) } }, modifier: modifier, enabled: enabled, colors: colors,
                         interactionSource: interactionSource, file: file, line: line, column: column)
    }
}

/// A checkbox for a group: on, off, or a dash when only some of the group are on.
public func TriStateCheckbox(state: ToggleableState, onClick: (() -> Void)?, modifier: Modifier = .empty, enabled: Bool = true, colors: CheckboxColors? = nil,
                             interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [state, SameClosure(f: onClick), modifier, enabled, colors as Any, interactionSource as Any]) {
        let c = colors ?? CheckboxDefaults.colors()
        var m = modifier
        if let onClick {
            m = m.triStateToggleable(state: state, interactionSource: interactionSource, indication: nil, enabled: enabled, role: .checkbox, file: file, line: line, column: column, onClick: onClick)
        }
        let t = updateTransition(state, file: file, line: line, column: column)
        let drawn = t.animateFloat(transitionSpec: { $0.initialState == .off ? .tween(durationMillis: CheckAnimationDuration) : $0.targetState == .off ? .snap(delayMillis: BoxOutDuration) : .spring() },
                                   file: file, line: line, column: column) { $0 == .off ? 0 : 1 }
        let dash = t.animateFloat(transitionSpec: { $0.initialState == .off ? .snap() : $0.targetState == .off ? .snap(delayMillis: BoxOutDuration) : .tween(durationMillis: CheckAnimationDuration) },
                                  file: file, line: line, column: column &+ 1) { $0 == .indeterminate ? 1 : 0 }
        let spec = AnimationSpec.tween(durationMillis: state == .off ? BoxOutDuration : BoxInDuration)
        let mark = animateValueAsState(state == .off ? c.uncheckedCheckmarkColor : c.checkedCheckmarkColor, converter: .color, animationSpec: spec, file: file, line: line, column: column &+ 2)
        let box = enabled ? animateValueAsState(c.box(true, state), converter: .color, animationSpec: spec, file: file, line: line, column: column &+ 3) : nil
        let border = enabled ? animateValueAsState(c.border(true, state), converter: .color, animationSpec: spec, file: file, line: line, column: column &+ 4) : nil
        let cache = remember(file: file, line: line, column: column) { CheckDrawingCache() }
        Canvas(m.padding(CheckboxDefaultPadding).wrapContentSize(.center).requiredSize(CheckboxSize), file: file, line: line, column: column) { s in
            let stroke = (StrokeWidth * s.density).rounded(.down) / s.density
            drawBox(s, box?.value ?? c.box(false, state), border?.value ?? c.border(false, state), radius: RadiusSize, strokeWidth: stroke)
            s.drawPath(cache.path(width: s.size.width, checkFraction: CGFloat(drawn.value), crossCenterGravitation: CGFloat(dash.value)), color: mark.value,
                       style: .styled(StrokeStyle(width: stroke, cap: .square)))
        }
    }
}

public enum CheckboxDefaults {
    public static func colors(checkedColor: Color? = nil, uncheckedColor: Color? = nil, checkmarkColor: Color? = nil, disabledCheckedColor: Color? = nil, disabledUncheckedColor: Color? = nil,
                              disabledIndeterminateColor: Color? = nil) -> CheckboxColors {
        let c = LocalMaterialColorScheme.current, disabled = c.fromToken(CheckboxTokens.SelectedDisabledContainerColor).copy(alpha: CheckboxTokens.SelectedDisabledContainerOpacity)
        let checked = checkedColor.or(c.fromToken(CheckboxTokens.SelectedContainerColor)), disabledChecked = disabledCheckedColor.or(disabled), disabledDash = disabledIndeterminateColor.or(disabled)
        let disabledOutline = c.fromToken(CheckboxTokens.UnselectedDisabledOutlineColor).copy(alpha: CheckboxTokens.UnselectedDisabledContainerOpacity)
        return CheckboxColors(checkedCheckmarkColor: checkmarkColor.or(c.fromToken(CheckboxTokens.SelectedIconColor)), uncheckedCheckmarkColor: .clear, checkedBoxColor: checked, uncheckedBoxColor: .clear,
                              disabledCheckedBoxColor: disabledChecked, disabledUncheckedBoxColor: .clear, disabledIndeterminateBoxColor: disabledDash, checkedBorderColor: checked,
                              uncheckedBorderColor: uncheckedColor.or(c.fromToken(CheckboxTokens.UnselectedOutlineColor)), disabledBorderColor: disabledChecked,
                              disabledUncheckedBorderColor: disabledUncheckedColor.or(disabledOutline), disabledIndeterminateBorderColor: disabledDash)
    }
}

extension Optional where Wrapped == Color {
    /// A colour left out, or `Color.unspecified`, means the other one.
    func or(_ other: Color) -> Color { flatMap { $0.isSpecified ? $0 : nil } ?? other }
}

private func drawBox(_ s: DrawScope, _ box: Color, _ border: Color, radius: CGFloat, strokeWidth: CGFloat) {
    let half = strokeWidth / 2, w = s.size.width
    if box == border { return s.drawRoundRect(box, size: CGSize(width: w, height: w), cornerRadius: radius) }
    s.drawRoundRect(box, topLeft: CGPoint(x: strokeWidth, y: strokeWidth), size: CGSize(width: w - strokeWidth * 2, height: w - strokeWidth * 2), cornerRadius: max(0, radius - strokeWidth))
    s.drawRoundRect(border, topLeft: CGPoint(x: half, y: half), size: CGSize(width: w - strokeWidth, height: w - strokeWidth), cornerRadius: radius - half, style: .stroke(width: strokeWidth))
}

private final class CheckDrawingCache {
    private let measure = PathMeasure()
    func path(width w: CGFloat, checkFraction: CGFloat, crossCenterGravitation g: CGFloat) -> Path {
        let p = Path(), out = Path()
        p.moveTo(w * 0.2, w * lerp(0.5, 0.5, g)); p.lineTo(w * lerp(0.4, 0.5, g), w * lerp(0.7, 0.5, g)); p.lineTo(w * 0.8, w * lerp(0.3, 0.5, g))
        measure.setPath(p, forceClosed: false)
        _ = measure.getSegment(0, measure.length * checkFraction, out, startWithMoveTo: true)
        return out
    }
}

/// The colours of a checkbox in its states.
public struct CheckboxColors: Equatable {
    public let checkedCheckmarkColor, uncheckedCheckmarkColor, checkedBoxColor, uncheckedBoxColor, disabledCheckedBoxColor, disabledUncheckedBoxColor, disabledIndeterminateBoxColor,
        checkedBorderColor, uncheckedBorderColor, disabledBorderColor, disabledUncheckedBorderColor, disabledIndeterminateBorderColor: Color
    public init(checkedCheckmarkColor: Color, uncheckedCheckmarkColor: Color, checkedBoxColor: Color, uncheckedBoxColor: Color, disabledCheckedBoxColor: Color,
                disabledUncheckedBoxColor: Color, disabledIndeterminateBoxColor: Color, checkedBorderColor: Color, uncheckedBorderColor: Color, disabledBorderColor: Color,
                disabledUncheckedBorderColor: Color, disabledIndeterminateBorderColor: Color) {
        self.checkedCheckmarkColor = checkedCheckmarkColor
        self.uncheckedCheckmarkColor = uncheckedCheckmarkColor
        self.checkedBoxColor = checkedBoxColor
        self.uncheckedBoxColor = uncheckedBoxColor
        self.disabledCheckedBoxColor = disabledCheckedBoxColor
        self.disabledUncheckedBoxColor = disabledUncheckedBoxColor
        self.disabledIndeterminateBoxColor = disabledIndeterminateBoxColor
        self.checkedBorderColor = checkedBorderColor
        self.uncheckedBorderColor = uncheckedBorderColor
        self.disabledBorderColor = disabledBorderColor
        self.disabledUncheckedBorderColor = disabledUncheckedBorderColor
        self.disabledIndeterminateBorderColor = disabledIndeterminateBorderColor
    }
    /// The colours given replace these; one that is `Color.unspecified` doesn't.
    public func copy(checkedCheckmarkColor: Color? = nil, uncheckedCheckmarkColor: Color? = nil, checkedBoxColor: Color? = nil, uncheckedBoxColor: Color? = nil,
                     disabledCheckedBoxColor: Color? = nil, disabledUncheckedBoxColor: Color? = nil, disabledIndeterminateBoxColor: Color? = nil, checkedBorderColor: Color? = nil,
                     uncheckedBorderColor: Color? = nil, disabledBorderColor: Color? = nil, disabledUncheckedBorderColor: Color? = nil,
                     disabledIndeterminateBorderColor: Color? = nil) -> CheckboxColors {
        CheckboxColors(checkedCheckmarkColor: checkedCheckmarkColor.or(self.checkedCheckmarkColor),
                       uncheckedCheckmarkColor: uncheckedCheckmarkColor.or(self.uncheckedCheckmarkColor), checkedBoxColor: checkedBoxColor.or(self.checkedBoxColor),
                       uncheckedBoxColor: uncheckedBoxColor.or(self.uncheckedBoxColor), disabledCheckedBoxColor: disabledCheckedBoxColor.or(self.disabledCheckedBoxColor),
                       disabledUncheckedBoxColor: disabledUncheckedBoxColor.or(self.disabledUncheckedBoxColor),
                       disabledIndeterminateBoxColor: disabledIndeterminateBoxColor.or(self.disabledIndeterminateBoxColor),
                       checkedBorderColor: checkedBorderColor.or(self.checkedBorderColor), uncheckedBorderColor: uncheckedBorderColor.or(self.uncheckedBorderColor),
                       disabledBorderColor: disabledBorderColor.or(self.disabledBorderColor),
                       disabledUncheckedBorderColor: disabledUncheckedBorderColor.or(self.disabledUncheckedBorderColor),
                       disabledIndeterminateBorderColor: disabledIndeterminateBorderColor.or(self.disabledIndeterminateBorderColor))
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

private let BoxInDuration = 50, BoxOutDuration = 100, CheckAnimationDuration = 100
private let CheckboxDefaultPadding: CGFloat = 2, CheckboxSize: CGFloat = 20, StrokeWidth: CGFloat = 2, RadiusSize: CGFloat = 2
#endif
