/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The companion functions of RippleTheme are in RippleThemeDefaults.
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// How strong the state layer and the pressed ripple are.
public struct RippleAlpha: Hashable {
    public var draggedAlpha, focusedAlpha, hoveredAlpha, pressedAlpha: Float
    public init(draggedAlpha: Float, focusedAlpha: Float, hoveredAlpha: Float, pressedAlpha: Float) {
        self.draggedAlpha = draggedAlpha; self.focusedAlpha = focusedAlpha; self.hoveredAlpha = hoveredAlpha; self.pressedAlpha = pressedAlpha
    }
}

/// Deprecated in Compose: Material 3 uses RippleConfiguration.
public protocol RippleTheme {
    func defaultColor() -> Color
    func rippleAlpha() -> RippleAlpha
}

public enum RippleThemeDefaults {
    public static func defaultRippleColor(contentColor: Color, lightTheme: Bool) -> Color {
        !lightTheme && contentColor.luminance() < 0.5 ? .white : contentColor
    }
    public static func defaultRippleAlpha(contentColor: Color, lightTheme: Bool) -> RippleAlpha {
        if !lightTheme { return RippleAlpha(draggedAlpha: 0.08, focusedAlpha: 0.12, hoveredAlpha: 0.04, pressedAlpha: 0.10) }
        return contentColor.luminance() > 0.5 ? RippleAlpha(draggedAlpha: 0.16, focusedAlpha: 0.24, hoveredAlpha: 0.08, pressedAlpha: 0.24)
            : RippleAlpha(draggedAlpha: 0.08, focusedAlpha: 0.12, hoveredAlpha: 0.04, pressedAlpha: 0.12)
    }
}

private struct DebugRippleTheme: RippleTheme {
    func defaultColor() -> Color { RippleThemeDefaults.defaultRippleColor(contentColor: .black, lightTheme: true) }
    func rippleAlpha() -> RippleAlpha { RippleThemeDefaults.defaultRippleAlpha(contentColor: .black, lightTheme: true) }
}

public let LocalRippleTheme: CompositionLocal<any RippleTheme> = staticCompositionLocalOf { DebugRippleTheme() as any RippleTheme }
#endif
