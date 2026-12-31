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

/// A round button for an icon.
public func IconButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, onLongClick: (() -> Void)? = nil, enabled: Bool = true, scale: ButtonScale? = nil, glow: ButtonGlow? = nil,
                       shape: ButtonShape? = nil, colors: ButtonColors? = nil, border: ButtonBorder? = nil, interactionSource: MutableInteractionSource? = nil,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, SameClosure(f: onLongClick), enabled, scale as Any, glow as Any, shape as Any, colors as Any, border as Any,
                                              interactionSource as Any, SameClosure(f: content)]) {
        IconButtonImpl(onClick, modifier, IconButtonDefaults.MediumButtonSize, onLongClick, enabled, scale ?? IconButtonDefaults.scale(), glow ?? IconButtonDefaults.glow(), shape ?? IconButtonDefaults.shape(),
                       colors ?? IconButtonDefaults.colors(), border ?? IconButtonDefaults.border(), interactionSource, file, line, column, content)
    }
}

public func OutlinedIconButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, onLongClick: (() -> Void)? = nil, enabled: Bool = true, scale: ButtonScale? = nil, glow: ButtonGlow? = nil,
                               shape: ButtonShape? = nil, colors: ButtonColors? = nil, border: ButtonBorder? = nil, interactionSource: MutableInteractionSource? = nil,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, SameClosure(f: onLongClick), enabled, scale as Any, glow as Any, shape as Any, colors as Any, border as Any,
                                              interactionSource as Any, SameClosure(f: content)]) {
        IconButtonImpl(onClick, modifier, OutlinedIconButtonDefaults.MediumButtonSize, onLongClick, enabled, scale ?? OutlinedIconButtonDefaults.scale(), glow ?? OutlinedIconButtonDefaults.glow(),
                       shape ?? OutlinedIconButtonDefaults.shape(), colors ?? OutlinedIconButtonDefaults.colors(), border ?? OutlinedIconButtonDefaults.border(), interactionSource, file, line, column, content)
    }
}

private func IconButtonImpl(_ onClick: @escaping () -> Void, _ modifier: Modifier, _ size: CGFloat, _ onLongClick: (() -> Void)?, _ enabled: Bool, _ scale: ButtonScale, _ glow: ButtonGlow, _ shape: ButtonShape,
                            _ colors: ButtonColors, _ border: ButtonBorder, _ interactionSource: MutableInteractionSource?, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    Surface(onClick: onClick, modifier: modifier.semantics(file: file, line: line, column: column) { $0.role = .button }.size(size), onLongClick: onLongClick, enabled: enabled,
            shape: shape.toClickableSurfaceShape(), colors: colors.toClickableSurfaceColors(), scale: scale.toClickableSurfaceScale(), border: border.toClickableSurfaceBorder(),
            glow: glow.toClickableSurfaceGlow(), interactionSource: interactionSource, file: file, line: line, column: column) {
        Box(.fillMaxSize(), contentAlignment: .center, content: content)
    }
}
#endif
