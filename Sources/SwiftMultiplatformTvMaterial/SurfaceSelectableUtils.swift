/*
 * Copyright 2025 The Android Open Source Project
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

extension Modifier {
    __consuming func tvSelectable(enabled: Bool, selected: Bool, onClick: @escaping () -> Void, onLongClick: (() -> Void)?, interactionSource: MutableInteractionSource,
                                  _ file: StaticString, _ line: UInt, _ column: UInt) -> Modifier {
        handleDPadEnter(enabled: enabled, interactionSource: interactionSource, onClick: onClick, onLongClick: onLongClick)
            .focusable(interactionSource: interactionSource, file: file, line: line, column: column)
            .semantics(mergeDescendants: true, file: file, line: line, column: column) {
                $0.selected = selected
                $0.onClick { onClick(); return true }
                $0.onLongClick { onLongClick?(); return onLongClick != nil }
                if !enabled { $0.disabled() }
            }
    }
}

extension SelectableSurfaceShape {
    func currentShape(enabled: Bool, focused: Bool, pressed: Bool, selected: Bool) -> Shape {
        if enabled && selected && pressed { return pressedSelectedShape }
        if enabled && selected && focused { return focusedSelectedShape }
        if enabled && selected { return selectedShape }
        if enabled && pressed { return pressedShape }
        if enabled && focused { return focusedShape }
        if enabled { return shape }
        if !enabled && selected && focused { return focusedSelectedDisabledShape }
        if !enabled && selected { return selectedDisabledShape }
        if !enabled && focused { return focusedDisabledShape }
        return disabledShape
    }
}

extension SelectableSurfaceColors {
    func currentContainerColor(enabled: Bool, focused: Bool, pressed: Bool, selected: Bool) -> Color {
        if enabled && selected && pressed { return pressedSelectedContainerColor }
        if enabled && selected && focused { return focusedSelectedContainerColor }
        if enabled && selected { return selectedContainerColor }
        if enabled && pressed { return pressedContainerColor }
        if enabled && focused { return focusedContainerColor }
        if enabled { return containerColor }
        return disabledContainerColor
    }
    func currentContentColor(enabled: Bool, focused: Bool, pressed: Bool, selected: Bool) -> Color {
        if enabled && selected && pressed { return pressedSelectedContentColor }
        if enabled && selected && focused { return focusedSelectedContentColor }
        if enabled && selected { return selectedContentColor }
        if enabled && pressed { return pressedContentColor }
        if enabled && focused { return focusedContentColor }
        if enabled { return contentColor }
        return disabledContentColor
    }
}

extension SelectableSurfaceScale {
    func currentScale(enabled: Bool, focused: Bool, pressed: Bool, selected: Bool) -> CGFloat {
        if enabled && selected && pressed { return pressedSelectedScale }
        if enabled && selected && focused { return focusedSelectedScale }
        if enabled && selected { return selectedScale }
        if enabled && pressed { return pressedScale }
        if enabled && focused { return focusedScale }
        if enabled { return scale }
        if !enabled && selected && focused { return focusedSelectedDisabledScale }
        if !enabled && selected { return selectedDisabledScale }
        if !enabled && focused { return focusedDisabledScale }
        return disabledScale
    }
}

extension SelectableSurfaceBorder {
    func currentBorder(enabled: Bool, focused: Bool, pressed: Bool, selected: Bool) -> Border {
        if enabled && selected && pressed { return pressedSelectedBorder }
        if enabled && selected && focused { return focusedSelectedBorder }
        if enabled && selected { return selectedBorder }
        if enabled && pressed { return pressedBorder }
        if enabled && focused { return focusedBorder }
        if enabled { return border }
        if !enabled && selected && focused { return focusedSelectedDisabledBorder }
        if !enabled && selected { return selectedDisabledBorder }
        if !enabled && focused { return focusedDisabledBorder }
        return disabledBorder
    }
}

extension SelectableSurfaceGlow {
    func currentGlow(enabled: Bool, focused: Bool, pressed: Bool, selected: Bool) -> Glow {
        if enabled && selected && pressed { return pressedSelectedGlow }
        if enabled && selected && focused { return focusedSelectedGlow }
        if enabled && selected { return selectedGlow }
        if enabled && pressed { return pressedGlow }
        if enabled && focused { return focusedGlow }
        if enabled { return glow }
        return Glow.None
    }
}
#endif
