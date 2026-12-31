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

/// The looks of iOS 18's system materials (Apple's design files).
public enum CupertinoMaterials {
    public static func ultraThin(_ containerColor: Color) -> HazeBlurStyle {
        style(containerColor, "ultraThin", light: (Color(0xFF0D0D0D), Color(0xFFBFBFBF).copy(alpha: 0.44)), dark: (Color(0xFF9C9C9C), Color(0xFF252525).copy(alpha: 0.55)))
    }
    public static func thin(_ containerColor: Color) -> HazeBlurStyle {
        style(containerColor, "thin", light: (Color(0xFF333333), Color(0xFFA6A6A6).copy(alpha: 0.7)), dark: (Color(0xFF9C9C9C), Color(0xFF252525).copy(alpha: 0.7)))
    }
    public static func regular(_ containerColor: Color) -> HazeBlurStyle {
        style(containerColor, "regular", light: (Color(0xFF383838), Color(0xFFB3B3B3).copy(alpha: 0.82)), dark: (Color(0xFF8C8C8C), Color(0xFF252525).copy(alpha: 0.82)))
    }
    public static func thick(_ containerColor: Color) -> HazeBlurStyle {
        style(containerColor, "thick", light: (Color(0xFF5C5C5C), Color(0xFF999999).copy(alpha: 0.97)), dark: (Color(0xFF7C7C7C), Color(0xFF252525).copy(alpha: 0.9)))
    }

    private static func style(_ c: Color, _ name: String, light: (Color, Color), dark: (Color, Color)) -> HazeBlurStyle {
        let isDark = c.luminance() < 0.5, (background, foreground) = isDark ? dark : light
        return HazeBlurStyle(inputs: ["CupertinoMaterials", name, c.toArgb()]) {
            $0.blurRadius(24)
            $0.backgroundColor(c)
            $0.colorEffects([.tint(background, blendMode: isDark ? .overlay : .colorDodge), .tint(foreground)])
            $0.fallbackColorEffect(.tint(foreground.compositeOver(c)))
        }
    }
    #if os(Android) || os(Linux)
    public static func ultraThin() -> HazeBlurStyle { ultraThin(MaterialThemeValues.colorScheme.surface) }
    public static func thin() -> HazeBlurStyle { thin(MaterialThemeValues.colorScheme.surface) }
    public static func regular() -> HazeBlurStyle { regular(MaterialThemeValues.colorScheme.surface) }
    public static func thick() -> HazeBlurStyle { thick(MaterialThemeValues.colorScheme.surface) }
    #endif
}
#endif
