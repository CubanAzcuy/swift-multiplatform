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
// Modified for SwiftMultiplatform: translated to Swift. The thumb moves and grows where it is laid out; Google composes the switch again for every frame of it.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// An on/off switch. `thumbContent` is an icon in the thumb.
public func Switch(checked: Bool, onCheckedChange: ((Bool) -> Void)?, modifier: Modifier = .empty, thumbContent: (() -> Void)? = nil, enabled: Bool = true, colors: SwitchColors? = nil,
                   interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, SameClosure(f: thumbContent), enabled, colors as Any, interactionSource as Any]) {
        let c = colors ?? SwitchDefaults.colors(), uncheckedDiameter = thumbContent == nil ? UncheckedThumbDiameter : ThumbDiameter
        let minBound = (SwitchHeight - uncheckedDiameter) / 2, maxBound = ThumbPathLength
        let offset = animateValueAsState(checked ? maxBound : minBound, converter: .cgFloat, animationSpec: .tween(durationMillis: 100), file: file, line: line, column: column)
        let shape = SwitchTokens.TrackShape.shape, thumbShape = SwitchTokens.HandleShape.shape
        var m = modifier
        if let onCheckedChange {
            m = m.toggleable(value: checked, interactionSource: interactionSource, indication: nil, enabled: enabled, role: .switch, file: file, line: line, column: column, onValueChange: onCheckedChange)
        }
        Box(m.wrapContentSize(.center).requiredSize(SwitchWidth, SwitchHeight).border(SwitchTokens.TrackOutlineWidth, c.border(enabled, checked), shape: shape).background(c.track(enabled, checked), shape: shape),
            file: file, line: line, column: column) {
            Box(.align(.centerStart).layout { measurable, _ in
                let size = uncheckedDiameter + (ThumbDiameter - uncheckedDiameter) * ((offset.value - minBound) / (maxBound - minBound))
                let p = measurable.measure(Constraints(minW: size, maxW: size, minH: size, maxH: size))
                return layout(p.width, p.height) { _ in p.place(x: PixelGrid.round(offset.value), y: 0) }
            }.background(c.thumb(enabled, checked), shape: thumbShape), contentAlignment: .center) {
                if let thumbContent { CompositionLocalProvider(LocalContentColor.provides(c.icon(enabled, checked)), content: thumbContent) }
            }
        }
    }
}

public enum SwitchDefaults {
    public static let IconSize: CGFloat = 12
    public static func colors(checkedThumbColor: Color? = nil, checkedTrackColor: Color? = nil, checkedBorderColor: Color? = nil, checkedIconColor: Color? = nil,
                              uncheckedThumbColor: Color? = nil, uncheckedTrackColor: Color? = nil, uncheckedBorderColor: Color? = nil, uncheckedIconColor: Color? = nil,
                              disabledCheckedThumbColor: Color? = nil, disabledCheckedTrackColor: Color? = nil, disabledCheckedBorderColor: Color? = nil,
                              disabledCheckedIconColor: Color? = nil, disabledUncheckedThumbColor: Color? = nil, disabledUncheckedTrackColor: Color? = nil,
                              disabledUncheckedBorderColor: Color? = nil, disabledUncheckedIconColor: Color? = nil) -> SwitchColors {
        let c = LocalMaterialColorScheme.current
        return SwitchColors(checkedThumbColor: checkedThumbColor.or(c.fromToken(SwitchTokens.SelectedHandleColor)),
                            checkedTrackColor: checkedTrackColor.or(c.fromToken(SwitchTokens.SelectedTrackColor)), checkedBorderColor: checkedBorderColor.or(.clear),
                            checkedIconColor: checkedIconColor.or(c.fromToken(SwitchTokens.SelectedIconColor)),
                            uncheckedThumbColor: uncheckedThumbColor.or(c.fromToken(SwitchTokens.UnselectedHandleColor)),
                            uncheckedTrackColor: uncheckedTrackColor.or(c.fromToken(SwitchTokens.UnselectedTrackColor)),
                            uncheckedBorderColor: uncheckedBorderColor.or(c.fromToken(SwitchTokens.UnselectedFocusTrackOutlineColor)),
                            uncheckedIconColor: uncheckedIconColor.or(c.fromToken(SwitchTokens.UnselectedIconColor)),
                            disabledCheckedThumbColor: disabledCheckedThumbColor.or(faded(SwitchTokens.DisabledSelectedHandleColor, SwitchTokens.DisabledSelectedHandleOpacity, c)),
                            disabledCheckedTrackColor: disabledCheckedTrackColor.or(faded(SwitchTokens.DisabledSelectedTrackColor, SwitchTokens.DisabledTrackOpacity, c)),
                            disabledCheckedBorderColor: disabledCheckedBorderColor.or(.clear),
                            disabledCheckedIconColor: disabledCheckedIconColor.or(faded(SwitchTokens.DisabledSelectedIconColor, SwitchTokens.DisabledSelectedIconOpacity, c)),
                            disabledUncheckedThumbColor: disabledUncheckedThumbColor.or(faded(SwitchTokens.DisabledUnselectedHandleColor, SwitchTokens.DisabledUnselectedHandleOpacity, c)),
                            disabledUncheckedTrackColor: disabledUncheckedTrackColor.or(faded(SwitchTokens.DisabledUnselectedTrackColor, SwitchTokens.DisabledTrackOpacity, c)),
                            disabledUncheckedBorderColor: disabledUncheckedBorderColor.or(faded(SwitchTokens.DisabledUnselectedTrackOutlineColor, SwitchTokens.DisabledTrackOpacity, c)),
                            disabledUncheckedIconColor: disabledUncheckedIconColor.or(faded(SwitchTokens.DisabledUnselectedIconColor, SwitchTokens.DisabledUnselectedIconOpacity, c)))
    }
    private static func faded(_ token: ColorSchemeKeyTokens, _ opacity: Float, _ c: MaterialColorScheme) -> Color { c.fromToken(token).copy(alpha: opacity).compositeOver(c.surface) }
}

/// The colours of a switch in its states.
public struct SwitchColors: Equatable {
    public let checkedThumbColor, checkedTrackColor, checkedBorderColor, checkedIconColor, uncheckedThumbColor, uncheckedTrackColor, uncheckedBorderColor, uncheckedIconColor,
        disabledCheckedThumbColor, disabledCheckedTrackColor, disabledCheckedBorderColor, disabledCheckedIconColor, disabledUncheckedThumbColor, disabledUncheckedTrackColor,
        disabledUncheckedBorderColor, disabledUncheckedIconColor: Color
    public init(checkedThumbColor: Color, checkedTrackColor: Color, checkedBorderColor: Color, checkedIconColor: Color, uncheckedThumbColor: Color, uncheckedTrackColor: Color,
                uncheckedBorderColor: Color, uncheckedIconColor: Color, disabledCheckedThumbColor: Color, disabledCheckedTrackColor: Color, disabledCheckedBorderColor: Color,
                disabledCheckedIconColor: Color, disabledUncheckedThumbColor: Color, disabledUncheckedTrackColor: Color, disabledUncheckedBorderColor: Color,
                disabledUncheckedIconColor: Color) {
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
    /// The colours given replace these; one that is `Color.unspecified` doesn't.
    public func copy(checkedThumbColor: Color? = nil, checkedTrackColor: Color? = nil, checkedBorderColor: Color? = nil, checkedIconColor: Color? = nil,
                     uncheckedThumbColor: Color? = nil, uncheckedTrackColor: Color? = nil, uncheckedBorderColor: Color? = nil, uncheckedIconColor: Color? = nil,
                     disabledCheckedThumbColor: Color? = nil, disabledCheckedTrackColor: Color? = nil, disabledCheckedBorderColor: Color? = nil,
                     disabledCheckedIconColor: Color? = nil, disabledUncheckedThumbColor: Color? = nil, disabledUncheckedTrackColor: Color? = nil,
                     disabledUncheckedBorderColor: Color? = nil, disabledUncheckedIconColor: Color? = nil) -> SwitchColors {
        SwitchColors(checkedThumbColor: checkedThumbColor.or(self.checkedThumbColor), checkedTrackColor: checkedTrackColor.or(self.checkedTrackColor),
                     checkedBorderColor: checkedBorderColor.or(self.checkedBorderColor), checkedIconColor: checkedIconColor.or(self.checkedIconColor),
                     uncheckedThumbColor: uncheckedThumbColor.or(self.uncheckedThumbColor), uncheckedTrackColor: uncheckedTrackColor.or(self.uncheckedTrackColor),
                     uncheckedBorderColor: uncheckedBorderColor.or(self.uncheckedBorderColor), uncheckedIconColor: uncheckedIconColor.or(self.uncheckedIconColor),
                     disabledCheckedThumbColor: disabledCheckedThumbColor.or(self.disabledCheckedThumbColor),
                     disabledCheckedTrackColor: disabledCheckedTrackColor.or(self.disabledCheckedTrackColor),
                     disabledCheckedBorderColor: disabledCheckedBorderColor.or(self.disabledCheckedBorderColor),
                     disabledCheckedIconColor: disabledCheckedIconColor.or(self.disabledCheckedIconColor),
                     disabledUncheckedThumbColor: disabledUncheckedThumbColor.or(self.disabledUncheckedThumbColor),
                     disabledUncheckedTrackColor: disabledUncheckedTrackColor.or(self.disabledUncheckedTrackColor),
                     disabledUncheckedBorderColor: disabledUncheckedBorderColor.or(self.disabledUncheckedBorderColor),
                     disabledUncheckedIconColor: disabledUncheckedIconColor.or(self.disabledUncheckedIconColor))
    }
    func thumb(_ enabled: Bool, _ on: Bool) -> Color { enabled ? (on ? checkedThumbColor : uncheckedThumbColor) : on ? disabledCheckedThumbColor : disabledUncheckedThumbColor }
    func track(_ enabled: Bool, _ on: Bool) -> Color { enabled ? (on ? checkedTrackColor : uncheckedTrackColor) : on ? disabledCheckedTrackColor : disabledUncheckedTrackColor }
    func border(_ enabled: Bool, _ on: Bool) -> Color { enabled ? (on ? checkedBorderColor : uncheckedBorderColor) : on ? disabledCheckedBorderColor : disabledUncheckedBorderColor }
    func icon(_ enabled: Bool, _ on: Bool) -> Color { enabled ? (on ? checkedIconColor : uncheckedIconColor) : on ? disabledCheckedIconColor : disabledUncheckedIconColor }
}

private let ThumbDiameter = SwitchTokens.SelectedHandleWidth, UncheckedThumbDiameter = SwitchTokens.UnselectedHandleWidth, SwitchWidth = SwitchTokens.TrackWidth, SwitchHeight = SwitchTokens.TrackHeight
private let ThumbPathLength = SwitchWidth - ThumbDiameter - (SwitchHeight - ThumbDiameter) / 2
#endif
