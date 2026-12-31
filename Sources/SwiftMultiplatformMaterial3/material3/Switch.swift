/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The thumb's node is a layout modifier with two animated values.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// An on/off switch. `thumbContent` is an icon in the thumb.
@_disfavoredOverload
public func Switch(checked: Bool, onCheckedChange: ((Bool) -> Void)?, modifier: Modifier = .empty, thumbContent: (() -> Void)? = nil, enabled: Bool = true, colors: SwitchColors? = nil,
                   interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, SameClosure(f: thumbContent), enabled, colors as Any, interactionSource as Any]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own
        let c = colors ?? SwitchDefaults.colors(), shape = SwitchTokens.trackShape(LocalMaterialShapes.current)
        // Content that draws nothing keeps the small thumb, which only measuring it tells.
        let drawn = remember(file: file, line: line, column: column) { mutableStateOf(Optional<Bool>.none) }, settled = remember(file: file, line: line, column: column &+ 2) { ThumbSettled() }
        let px = PixelGrid.scale, pressed = source.collectIsPressedAsState().value, hasContent = thumbContent != nil && drawn.value != false
        // In pixels, as Compose animates them.
        let size = (pressed ? SwitchTokens.pressedHandleWidth : hasContent || checked ? SwitchTokens.selectedHandleWidth : SwitchTokens.unselectedHandleWidth) * px
        let outline = SwitchTokens.trackOutlineWidth * px, most = (SwitchTokens.trackWidth - SwitchTokens.selectedHandleWidth - (SwitchTokens.trackHeight - SwitchTokens.selectedHandleWidth) / 2) * px
        let offset = pressed ? (checked ? most - outline : outline) : checked ? most : (SwitchTokens.trackHeight * px - size) / 2
        let spec = pressed || (thumbContent != nil && !settled.value) ? AnimationSpec.snap() : MotionSchemeKeyTokens.fastSpatial
        if drawn.value != nil { SideEffect { settled.value = true } }
        let sizeNow = animateFloatState(Float(size), animationSpec: spec, file: file, line: line, column: column)
        let offsetNow = animateFloatState(Float(offset), animationSpec: spec, file: file, line: line, column: column &+ 1)
        var m = modifier
        if let onCheckedChange {
            m = m.minimumInteractiveComponentSize(file: file, line: line, column: column)
                .toggleable(value: checked, interactionSource: source, indication: nil, enabled: enabled, role: .switch, file: file, line: line, column: column, onValueChange: onCheckedChange)
        }
        Box(m.wrapContentSize(.center).requiredSize(SwitchTokens.trackWidth, SwitchTokens.trackHeight)
            .border(SwitchTokens.trackOutlineWidth, c.border(enabled, checked), shape: shape).background(c.track(enabled, checked), shape: shape)
            .then(isInsetFocusRingTheme ? Modifier.empty.indication(source, ripple(focusRingShape: shape, enablePressIndication: false, enableFocusIndication: true, enableHoverIndication: false, enableDragIndication: false)) : .empty), file: file, line: line, column: column) {
            Box(Modifier.empty.align(.centerStart)
                .layout { measurable, k in
                    if thumbContent != nil {
                        let has = measurable.maxIntrinsicHeight(k.maxW) != 0 && measurable.maxIntrinsicWidth(k.maxH) != 0
                        if drawn.untrackedValue != has { drawn.value = has }
                    }
                    let s = CGFloat(sizeNow.value).rounded(.down) / px
                    let p = measurable.measure(Constraints(minW: s, maxW: s, minH: s, maxH: s))
                    return SwiftMultiplatform.layout(s, s) { _ in p.placeRelative(x: CGFloat(offsetNow.value).rounded(.down) / px, y: 0) }
                }
                .indication(source, ripple(bounded: false, radius: SwitchTokens.stateLayerSize / 2, enableFocusIndication: !isInsetFocusRingTheme))
                .background(c.thumb(enabled, checked), shape: SwitchTokens.handleShape(LocalMaterialShapes.current)), contentAlignment: .center) {
                if let thumbContent { CompositionLocalProvider(LocalContentColor.provides(c.icon(enabled, checked)), content: thumbContent) }
            }
        }
    }
}

private final class ThumbSettled { var value = false }

public struct SwitchColors: Equatable {
    public var checkedThumbColor, checkedTrackColor, checkedBorderColor, checkedIconColor,
        uncheckedThumbColor, uncheckedTrackColor, uncheckedBorderColor, uncheckedIconColor,
        disabledCheckedThumbColor, disabledCheckedTrackColor, disabledCheckedBorderColor, disabledCheckedIconColor,
        disabledUncheckedThumbColor, disabledUncheckedTrackColor, disabledUncheckedBorderColor, disabledUncheckedIconColor: Color
    public init(checkedThumbColor: Color, checkedTrackColor: Color, checkedBorderColor: Color, checkedIconColor: Color, uncheckedThumbColor: Color, uncheckedTrackColor: Color, uncheckedBorderColor: Color, uncheckedIconColor: Color, disabledCheckedThumbColor: Color, disabledCheckedTrackColor: Color, disabledCheckedBorderColor: Color, disabledCheckedIconColor: Color, disabledUncheckedThumbColor: Color, disabledUncheckedTrackColor: Color, disabledUncheckedBorderColor: Color, disabledUncheckedIconColor: Color) {
        self.checkedThumbColor = checkedThumbColor
        self.checkedTrackColor = checkedTrackColor
        self.checkedBorderColor = checkedBorderColor
        self.checkedIconColor = checkedIconColor
        self.uncheckedThumbColor = uncheckedThumbColor
        self.uncheckedTrackColor = uncheckedTrackColor
        self.uncheckedBorderColor = uncheckedBorderColor
        self.uncheckedIconColor = uncheckedIconColor
        self.disabledCheckedThumbColor = disabledCheckedThumbColor
        self.disabledCheckedTrackColor = disabledCheckedTrackColor
        self.disabledCheckedBorderColor = disabledCheckedBorderColor
        self.disabledCheckedIconColor = disabledCheckedIconColor
        self.disabledUncheckedThumbColor = disabledUncheckedThumbColor
        self.disabledUncheckedTrackColor = disabledUncheckedTrackColor
        self.disabledUncheckedBorderColor = disabledUncheckedBorderColor
        self.disabledUncheckedIconColor = disabledUncheckedIconColor
    }
    func thumb(_ enabled: Bool, _ on: Bool) -> Color { enabled ? (on ? checkedThumbColor : uncheckedThumbColor) : on ? disabledCheckedThumbColor : disabledUncheckedThumbColor }
    func track(_ enabled: Bool, _ on: Bool) -> Color { enabled ? (on ? checkedTrackColor : uncheckedTrackColor) : on ? disabledCheckedTrackColor : disabledUncheckedTrackColor }
    func border(_ enabled: Bool, _ on: Bool) -> Color { enabled ? (on ? checkedBorderColor : uncheckedBorderColor) : on ? disabledCheckedBorderColor : disabledUncheckedBorderColor }
    func icon(_ enabled: Bool, _ on: Bool) -> Color { enabled ? (on ? checkedIconColor : uncheckedIconColor) : on ? disabledCheckedIconColor : disabledUncheckedIconColor }
}

public enum SwitchDefaults {
    public static func colors(checkedThumbColor: Color? = nil,
                              checkedTrackColor: Color? = nil,
                              checkedBorderColor: Color? = nil,
                              checkedIconColor: Color? = nil,
                              uncheckedThumbColor: Color? = nil,
                              uncheckedTrackColor: Color? = nil,
                              uncheckedBorderColor: Color? = nil,
                              uncheckedIconColor: Color? = nil,
                              disabledCheckedThumbColor: Color? = nil,
                              disabledCheckedTrackColor: Color? = nil,
                              disabledCheckedBorderColor: Color? = nil,
                              disabledCheckedIconColor: Color? = nil,
                              disabledUncheckedThumbColor: Color? = nil,
                              disabledUncheckedTrackColor: Color? = nil,
                              disabledUncheckedBorderColor: Color? = nil,
                              disabledUncheckedIconColor: Color? = nil) -> SwitchColors {
        let c = LocalMaterialColorScheme.current
        return SwitchColors(checkedThumbColor: checkedThumbColor ?? SwitchTokens.selectedHandleColor(c),
                            checkedTrackColor: checkedTrackColor ?? SwitchTokens.selectedTrackColor(c),
                            checkedBorderColor: checkedBorderColor ?? .clear,
                            checkedIconColor: checkedIconColor ?? SwitchTokens.selectedIconColor(c),
                            uncheckedThumbColor: uncheckedThumbColor ?? SwitchTokens.unselectedHandleColor(c),
                            uncheckedTrackColor: uncheckedTrackColor ?? SwitchTokens.unselectedTrackColor(c),
                            uncheckedBorderColor: uncheckedBorderColor ?? SwitchTokens.unselectedFocusTrackOutlineColor(c),
                            uncheckedIconColor: uncheckedIconColor ?? SwitchTokens.unselectedIconColor(c),
                            disabledCheckedThumbColor: disabledCheckedThumbColor ?? SwitchTokens.disabledSelectedHandleColor(c).copy(alpha: SwitchTokens.disabledSelectedHandleOpacity).compositeOver(c.surface),
                            disabledCheckedTrackColor: disabledCheckedTrackColor ?? SwitchTokens.disabledSelectedTrackColor(c).copy(alpha: SwitchTokens.disabledTrackOpacity).compositeOver(c.surface),
                            disabledCheckedBorderColor: disabledCheckedBorderColor ?? .clear,
                            disabledCheckedIconColor: disabledCheckedIconColor ?? SwitchTokens.disabledSelectedIconColor(c).copy(alpha: SwitchTokens.disabledSelectedIconOpacity).compositeOver(c.surface),
                            disabledUncheckedThumbColor: disabledUncheckedThumbColor ?? SwitchTokens.disabledUnselectedHandleColor(c).copy(alpha: SwitchTokens.disabledUnselectedHandleOpacity).compositeOver(c.surface),
                            disabledUncheckedTrackColor: disabledUncheckedTrackColor ?? SwitchTokens.disabledUnselectedTrackColor(c).copy(alpha: SwitchTokens.disabledTrackOpacity).compositeOver(c.surface),
                            disabledUncheckedBorderColor: disabledUncheckedBorderColor ?? SwitchTokens.disabledUnselectedTrackOutlineColor(c).copy(alpha: SwitchTokens.disabledTrackOpacity).compositeOver(c.surface),
                            disabledUncheckedIconColor: disabledUncheckedIconColor ?? SwitchTokens.disabledUnselectedIconColor(c).copy(alpha: SwitchTokens.disabledUnselectedIconOpacity).compositeOver(c.surface))
    }
    public static let IconSize: CGFloat = 16
}
#endif
