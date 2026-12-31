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

/// A sheet of material that does nothing when clicked.
public func Surface(_ modifier: Modifier = .empty, tonalElevation: CGFloat = 0, shape: Shape? = nil, colors: SurfaceColors? = nil, border: Border = .None, glow: Glow = .None,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, tonalElevation, shape as Any, colors as Any, border, glow, SameClosure(f: content)]) {
        let absoluteElevation = LocalAbsoluteTonalElevation.current + tonalElevation, shape = shape ?? SurfaceDefaults.shape, colors = colors ?? SurfaceDefaults.colors()
        var m = modifier.tvSurfaceGlow(shape: shape, glow: glow)
        if border != .None { m = m.tvSurfaceBorder(shape: shape, border: border) }
        m = m.background(calculateSurfaceColorAtElevation(color: colors.containerColor, elevation: absoluteElevation), shape: shape).clip(shape)
        CompositionLocalProvider(LocalContentColor.provides(colors.contentColor), LocalAbsoluteTonalElevation.provides(absoluteElevation), file: file, line: line, column: column) {
            Box(m, propagateMinConstraints: true, content: content)
        }
    }
}

/// A sheet of material the remote can click: it grows, changes colour and glows with the focus, as its `scale`, `colors`, `border` and `glow` say.
public func Surface(onClick: @escaping () -> Void, modifier: Modifier = .empty, onLongClick: (() -> Void)? = nil, enabled: Bool = true, tonalElevation: CGFloat = 0, shape: ClickableSurfaceShape? = nil,
                    colors: ClickableSurfaceColors? = nil, scale: ClickableSurfaceScale? = nil, border: ClickableSurfaceBorder? = nil, glow: ClickableSurfaceGlow? = nil,
                    interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, SameClosure(f: onLongClick), enabled, tonalElevation, shape as Any, colors as Any, scale as Any, border as Any, glow as Any,
                                              interactionSource as Any, SameClosure(f: content)]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own
        let focused = source.collectIsFocusedAsState().value, pressed = source.collectIsPressedAsState().value, colors = colors ?? ClickableSurfaceDefaults.colors()
        SurfaceImpl(modifier: modifier.tvClickable(enabled: enabled, onClick: onClick, onLongClick: onLongClick, interactionSource: source, file, line, column), selected: false, enabled: enabled,
                    focused: focused, pressed: pressed, shape: (shape ?? ClickableSurfaceDefaults.shape()).currentShape(enabled: enabled, focused: focused, pressed: pressed),
                    color: colors.currentContainerColor(enabled: enabled, focused: focused, pressed: pressed),
                    contentColor: colors.currentContentColor(enabled: enabled, focused: focused, pressed: pressed),
                    scale: (scale ?? ClickableSurfaceDefaults.scale()).currentScale(enabled: enabled, focused: focused, pressed: pressed),
                    border: (border ?? ClickableSurfaceDefaults.border()).currentBorder(enabled: enabled, focused: focused, pressed: pressed),
                    glow: (glow ?? ClickableSurfaceDefaults.glow()).currentGlow(enabled: enabled, focused: focused, pressed: pressed),
                    tonalElevation: tonalElevation, interactionSource: source, file, line, column, content)
    }
}

/// A sheet of material that is one of several choices.
public func Surface(selected: Bool, onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, onLongClick: (() -> Void)? = nil, tonalElevation: CGFloat = 0,
                    shape: SelectableSurfaceShape? = nil, colors: SelectableSurfaceColors? = nil, scale: SelectableSurfaceScale? = nil, border: SelectableSurfaceBorder? = nil,
                    glow: SelectableSurfaceGlow? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), modifier, enabled, SameClosure(f: onLongClick), tonalElevation, shape as Any, colors as Any, scale as Any, border as Any,
                                              glow as Any, interactionSource as Any, SameClosure(f: content)]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own
        let focused = source.collectIsFocusedAsState().value, pressed = source.collectIsPressedAsState().value, colors = colors ?? SelectableSurfaceDefaults.colors()
        SurfaceImpl(modifier: modifier.tvSelectable(enabled: enabled, selected: selected, onClick: onClick, onLongClick: onLongClick, interactionSource: source, file, line, column), selected: selected,
                    enabled: enabled, focused: focused, pressed: pressed, shape: (shape ?? SelectableSurfaceDefaults.shape()).currentShape(enabled: enabled, focused: focused, pressed: pressed, selected: selected),
                    color: colors.currentContainerColor(enabled: enabled, focused: focused, pressed: pressed, selected: selected),
                    contentColor: colors.currentContentColor(enabled: enabled, focused: focused, pressed: pressed, selected: selected),
                    scale: (scale ?? SelectableSurfaceDefaults.scale()).currentScale(enabled: enabled, focused: focused, pressed: pressed, selected: selected),
                    border: (border ?? SelectableSurfaceDefaults.border()).currentBorder(enabled: enabled, focused: focused, pressed: pressed, selected: selected),
                    glow: (glow ?? SelectableSurfaceDefaults.glow()).currentGlow(enabled: enabled, focused: focused, pressed: pressed, selected: selected),
                    tonalElevation: tonalElevation, interactionSource: source, file, line, column, content)
    }
}
#endif
