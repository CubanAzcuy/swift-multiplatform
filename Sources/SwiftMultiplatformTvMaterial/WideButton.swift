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
// Modified for SwiftMultiplatform: translated to Swift. The background and the content are measured to the button's size in the same pass; Google writes the size into a state and composes twice.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A wide button with content of your own.
public func WideButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, onLongClick: (() -> Void)? = nil, enabled: Bool = true, interactionSource: MutableInteractionSource? = nil,
                       background: (() -> Void)? = nil, scale: ButtonScale? = nil, glow: ButtonGlow? = nil, shape: ButtonShape? = nil, contentColor: WideButtonContentColor? = nil,
                       tonalElevation: CGFloat = Elevation.Level0, border: ButtonBorder? = nil, contentPadding: EdgeInsets? = nil,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    WideButtonImpl(onClick, modifier, onLongClick, enabled, interactionSource, background, scale, glow, shape, contentColor, tonalElevation, border, contentPadding, BaseWideButtonDefaults.MinHeight,
                   file, line, column, content)
}

/// A wide button with a title, and an icon and a second line if you like.
public func WideButton(onClick: @escaping () -> Void, title: @escaping () -> Void, modifier: Modifier = .empty, onLongClick: (() -> Void)? = nil, enabled: Bool = true, icon: (() -> Void)? = nil,
                       subtitle: (() -> Void)? = nil, interactionSource: MutableInteractionSource? = nil, background: (() -> Void)? = nil, scale: ButtonScale? = nil, glow: ButtonGlow? = nil,
                       shape: ButtonShape? = nil, contentColor: WideButtonContentColor? = nil, tonalElevation: CGFloat = Elevation.Level0, border: ButtonBorder? = nil, contentPadding: EdgeInsets? = nil,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    WideButtonImpl(onClick, modifier, onLongClick, enabled, interactionSource, background, scale, glow, shape, contentColor, tonalElevation, border, contentPadding,
                   subtitle == nil ? BaseWideButtonDefaults.MinHeight : BaseWideButtonDefaults.MinHeightWithSubtitle, file, line, column) {
        if let icon {
            icon()
            Spacer(.padding(end: BaseWideButtonDefaults.HorizontalContentGap))
        }
        Column {
            ProvideTextStyle(MaterialThemeValues.typography.titleMedium) { Box(.padding(vertical: BaseWideButtonDefaults.VerticalContentGap), content: title) }
            if let subtitle {
                ProvideTextStyle(MaterialThemeValues.typography.bodySmall.copy(color: LocalContentColor.current.copy(alpha: BaseWideButtonDefaults.SubtitleAlpha)), content: subtitle)
            }
        }
    }
}

private func WideButtonImpl(_ onClick: @escaping () -> Void, _ modifier: Modifier, _ onLongClick: (() -> Void)?, _ enabled: Bool, _ interactionSource: MutableInteractionSource?, _ background: (() -> Void)?,
                            _ scale: ButtonScale?, _ glow: ButtonGlow?, _ shape: ButtonShape?, _ contentColor: WideButtonContentColor?, _ tonalElevation: CGFloat, _ border: ButtonBorder?,
                            _ contentPadding: EdgeInsets?, _ minHeight: CGFloat, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, SameClosure(f: onLongClick), enabled, interactionSource as Any, SameClosure(f: background), scale as Any, glow as Any, shape as Any,
                                              contentColor as Any, tonalElevation, border as Any, contentPadding as Any, minHeight, SameClosure(f: content)]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own
        let border = border ?? WideButtonDefaults.border(), color = contentColor ?? WideButtonDefaults.contentColor(), padding = contentPadding ?? WideButtonDefaults.ContentPadding
        Surface(onClick: onClick, modifier: modifier.semantics(file: file, line: line, column: column) { $0.role = .button }, onLongClick: onLongClick, enabled: enabled, tonalElevation: tonalElevation,
                shape: (shape ?? WideButtonDefaults.shape()).toClickableSurfaceShape(), colors: color.toClickableSurfaceColors(), scale: (scale ?? WideButtonDefaults.scale()).toClickableSurfaceScale(),
                border: border.toClickableSurfaceBorder(), glow: (glow ?? WideButtonDefaults.glow()).toClickableSurfaceGlow(), interactionSource: source, file: file, line: line, column: column) {
            ProvideTextStyle(MaterialThemeValues.typography.labelLarge) {
                Layout(.defaultMinSize(minWidth: BaseWideButtonDefaults.MinWidth, minHeight: minHeight), content: {
                    Box { if let background { background() } else { WideButtonDefaults.Background(enabled: enabled, interactionSource: source) } }
                    Row(.padding(padding), verticalAlignment: .center, content: content)
                }, measurePolicy: { measurables, constraints in
                    let w = constraints.minW, h = constraints.minH, fixed = Constraints(minW: w, maxW: w, minH: h, maxH: h)
                    let parts = measurables.map { $0.measure(fixed) }
                    return layout(w, h) { _ in for p in parts { p.place(x: 0, y: 0) } }
                })
            }
        }
    }
}
#endif
