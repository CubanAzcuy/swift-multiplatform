// Copyright 2024, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform
#if os(Android) || os(Linux)
import SwiftMultiplatformMaterial3
#endif

/// Frosted looks in the colour of a container, from hardly to nearly covering.
public enum HazeMaterials {
    public static func ultraThin(_ containerColor: Color) -> HazeBlurStyle { hazeMaterial(containerColor, lightAlpha: 0.35, darkAlpha: 0.55) }
    public static func thin(_ containerColor: Color) -> HazeBlurStyle { hazeMaterial(containerColor, lightAlpha: 0.6, darkAlpha: 0.65) }
    public static func regular(_ containerColor: Color) -> HazeBlurStyle { hazeMaterial(containerColor, lightAlpha: 0.73, darkAlpha: 0.8) }
    public static func thick(_ containerColor: Color) -> HazeBlurStyle { hazeMaterial(containerColor, lightAlpha: 0.83, darkAlpha: 0.9) }
    public static func ultraThick(_ containerColor: Color) -> HazeBlurStyle { hazeMaterial(containerColor, lightAlpha: 0.92, darkAlpha: 0.97) }

    private static func hazeMaterial(_ c: Color, lightAlpha: Float, darkAlpha: Float) -> HazeBlurStyle {
        HazeBlurStyle(inputs: ["HazeMaterials", c.toArgb(), lightAlpha, darkAlpha]) {
            $0.blurRadius(24)
            $0.backgroundColor(c)
            $0.colorEffects([.tint(c.copy(alpha: c.luminance() >= 0.5 ? lightAlpha : darkAlpha))])
        }
    }
    #if os(Android) || os(Linux)
    public static func ultraThin() -> HazeBlurStyle { ultraThin(MaterialThemeValues.colorScheme.surface) }
    public static func thin() -> HazeBlurStyle { thin(MaterialThemeValues.colorScheme.surface) }
    public static func regular() -> HazeBlurStyle { regular(MaterialThemeValues.colorScheme.surface) }
    public static func thick() -> HazeBlurStyle { thick(MaterialThemeValues.colorScheme.surface) }
    public static func ultraThick() -> HazeBlurStyle { ultraThick(MaterialThemeValues.colorScheme.surface) }
    #endif
}
#endif
