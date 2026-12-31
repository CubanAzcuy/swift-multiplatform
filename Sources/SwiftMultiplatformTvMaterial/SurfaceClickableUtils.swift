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
    /// Not `clickable`: a disabled surface can still have the focus on a television.
    __consuming func tvClickable(enabled: Bool, onClick: (() -> Void)?, onLongClick: (() -> Void)?, interactionSource: MutableInteractionSource, _ file: StaticString, _ line: UInt, _ column: UInt) -> Modifier {
        handleDPadEnter(enabled: enabled, interactionSource: interactionSource, onClick: onClick, onLongClick: onLongClick)
            .focusable(interactionSource: interactionSource, file: file, line: line, column: column)
            .semantics(mergeDescendants: true, file: file, line: line, column: column) {
                $0.onClick { onClick?(); return onClick != nil }
                $0.onLongClick { onLongClick?(); return onLongClick != nil }
                if !enabled { $0.disabled() }
            }
    }
}

extension ClickableSurfaceShape {
    func currentShape(enabled: Bool, focused: Bool, pressed: Bool) -> Shape {
        if pressed && enabled { return pressedShape }
        if focused && enabled { return focusedShape }
        if focused && !enabled { return focusedDisabledShape }
        if enabled { return shape }
        return disabledShape
    }
}

extension ClickableSurfaceColors {
    func currentContainerColor(enabled: Bool, focused: Bool, pressed: Bool) -> Color {
        if pressed && enabled { return pressedContainerColor }
        if focused && enabled { return focusedContainerColor }
        if enabled { return containerColor }
        return disabledContainerColor
    }
    func currentContentColor(enabled: Bool, focused: Bool, pressed: Bool) -> Color {
        if pressed && enabled { return pressedContentColor }
        if focused && enabled { return focusedContentColor }
        if enabled { return contentColor }
        return disabledContentColor
    }
}

extension ClickableSurfaceScale {
    func currentScale(enabled: Bool, focused: Bool, pressed: Bool) -> CGFloat {
        if pressed && enabled { return pressedScale }
        if focused && enabled { return focusedScale }
        if focused && !enabled { return focusedDisabledScale }
        if enabled { return scale }
        return disabledScale
    }
}

extension ClickableSurfaceBorder {
    func currentBorder(enabled: Bool, focused: Bool, pressed: Bool) -> Border {
        if pressed && enabled { return pressedBorder }
        if focused && enabled { return focusedBorder }
        if focused && !enabled { return focusedDisabledBorder }
        if enabled { return border }
        return disabledBorder
    }
}

extension ClickableSurfaceGlow {
    func currentGlow(enabled: Bool, focused: Bool, pressed: Bool) -> Glow {
        guard enabled else { return Glow.None }
        if pressed { return pressedGlow }
        if focused { return focusedGlow }
        return glow
    }
}
#endif
