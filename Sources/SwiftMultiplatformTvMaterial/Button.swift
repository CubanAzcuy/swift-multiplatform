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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A filled button of Android TV's Material.
public func Button(onClick: @escaping () -> Void, modifier: Modifier = .empty, onLongClick: (() -> Void)? = nil, enabled: Bool = true, scale: ButtonScale? = nil, glow: ButtonGlow? = nil,
                   shape: ButtonShape? = nil, colors: ButtonColors? = nil, tonalElevation: CGFloat = Elevation.Level0, border: ButtonBorder? = nil, contentPadding: EdgeInsets = ButtonDefaults.ContentPadding,
                   interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, SameClosure(f: onLongClick), enabled, scale as Any, glow as Any, shape as Any, colors as Any, tonalElevation, border as Any,
                                              contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        ButtonImpl(onClick, modifier, onLongClick, enabled, scale ?? ButtonDefaults.scale(), glow ?? ButtonDefaults.glow(), shape ?? ButtonDefaults.shape(), colors ?? ButtonDefaults.colors(),
                   tonalElevation, border ?? ButtonDefaults.border(), contentPadding, interactionSource, file, line, column, content)
    }
}

/// A button that is an outline until it has the focus.
public func OutlinedButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, onLongClick: (() -> Void)? = nil, enabled: Bool = true, scale: ButtonScale? = nil, glow: ButtonGlow? = nil,
                           shape: ButtonShape? = nil, colors: ButtonColors? = nil, tonalElevation: CGFloat = Elevation.Level0, border: ButtonBorder? = nil,
                           contentPadding: EdgeInsets = OutlinedButtonDefaults.ContentPadding, interactionSource: MutableInteractionSource? = nil,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, SameClosure(f: onLongClick), enabled, scale as Any, glow as Any, shape as Any, colors as Any, tonalElevation, border as Any,
                                              contentPadding, interactionSource as Any, SameClosure(f: content)]) {
        ButtonImpl(onClick, modifier, onLongClick, enabled, scale ?? OutlinedButtonDefaults.scale(), glow ?? OutlinedButtonDefaults.glow(), shape ?? OutlinedButtonDefaults.shape(),
                   colors ?? OutlinedButtonDefaults.colors(), tonalElevation, border ?? OutlinedButtonDefaults.border(), contentPadding, interactionSource, file, line, column, content)
    }
}

private func ButtonImpl(_ onClick: @escaping () -> Void, _ modifier: Modifier, _ onLongClick: (() -> Void)?, _ enabled: Bool, _ scale: ButtonScale, _ glow: ButtonGlow, _ shape: ButtonShape,
                        _ colors: ButtonColors, _ tonalElevation: CGFloat, _ border: ButtonBorder, _ contentPadding: EdgeInsets, _ interactionSource: MutableInteractionSource?,
                        _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    Surface(onClick: onClick, modifier: modifier.semantics(file: file, line: line, column: column) { $0.role = .button }, onLongClick: onLongClick, enabled: enabled, tonalElevation: tonalElevation,
            shape: shape.toClickableSurfaceShape(), colors: colors.toClickableSurfaceColors(), scale: scale.toClickableSurfaceScale(), border: border.toClickableSurfaceBorder(),
            glow: glow.toClickableSurfaceGlow(), interactionSource: interactionSource, file: file, line: line, column: column) {
        ProvideTextStyle(MaterialThemeValues.typography.labelLarge) {
            Row(.defaultMinSize(minWidth: BaseButtonDefaults.MinWidth, minHeight: BaseButtonDefaults.MinHeight).padding(contentPadding), horizontalArrangement: .center, verticalAlignment: .center, content: content)
        }
    }
}
#endif
