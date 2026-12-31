/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. So far the colours and the two default schemes; named
// MaterialColorScheme because ColorScheme is the iOS-style theme here.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

public struct MaterialColorScheme: Equatable {
    public var primary: Color
    public var onPrimary: Color
    public var primaryContainer: Color
    public var onPrimaryContainer: Color
    public var inversePrimary: Color
    public var secondary: Color
    public var onSecondary: Color
    public var secondaryContainer: Color
    public var onSecondaryContainer: Color
    public var tertiary: Color
    public var onTertiary: Color
    public var tertiaryContainer: Color
    public var onTertiaryContainer: Color
    public var background: Color
    public var onBackground: Color
    public var surface: Color
    public var onSurface: Color
    public var surfaceVariant: Color
    public var onSurfaceVariant: Color
    public var surfaceTint: Color
    public var inverseSurface: Color
    public var inverseOnSurface: Color
    public var error: Color
    public var onError: Color
    public var errorContainer: Color
    public var onErrorContainer: Color
    public var outline: Color
    public var outlineVariant: Color
    public var scrim: Color
    public var surfaceBright: Color
    public var surfaceContainer: Color
    public var surfaceContainerHigh: Color
    public var surfaceContainerHighest: Color
    public var surfaceContainerLow: Color
    public var surfaceContainerLowest: Color
    public var surfaceDim: Color
    public var primaryFixed: Color
    public var primaryFixedDim: Color
    public var onPrimaryFixed: Color
    public var onPrimaryFixedVariant: Color
    public var secondaryFixed: Color
    public var secondaryFixedDim: Color
    public var onSecondaryFixed: Color
    public var onSecondaryFixedVariant: Color
    public var tertiaryFixed: Color
    public var tertiaryFixedDim: Color
    public var onTertiaryFixed: Color
    public var onTertiaryFixedVariant: Color
}

@_disfavoredOverload
public func lightColorScheme(
    primary: Color? = nil,
    onPrimary: Color? = nil,
    primaryContainer: Color? = nil,
    onPrimaryContainer: Color? = nil,
    inversePrimary: Color? = nil,
    secondary: Color? = nil,
    onSecondary: Color? = nil,
    secondaryContainer: Color? = nil,
    onSecondaryContainer: Color? = nil,
    tertiary: Color? = nil,
    onTertiary: Color? = nil,
    tertiaryContainer: Color? = nil,
    onTertiaryContainer: Color? = nil,
    background: Color? = nil,
    onBackground: Color? = nil,
    surface: Color? = nil,
    onSurface: Color? = nil,
    surfaceVariant: Color? = nil,
    onSurfaceVariant: Color? = nil,
    surfaceTint: Color? = nil,
    inverseSurface: Color? = nil,
    inverseOnSurface: Color? = nil,
    error: Color? = nil,
    onError: Color? = nil,
    errorContainer: Color? = nil,
    onErrorContainer: Color? = nil,
    outline: Color? = nil,
    outlineVariant: Color? = nil,
    scrim: Color? = nil,
    surfaceBright: Color? = nil,
    surfaceContainer: Color? = nil,
    surfaceContainerHigh: Color? = nil,
    surfaceContainerHighest: Color? = nil,
    surfaceContainerLow: Color? = nil,
    surfaceContainerLowest: Color? = nil,
    surfaceDim: Color? = nil,
    primaryFixed: Color? = nil,
    primaryFixedDim: Color? = nil,
    onPrimaryFixed: Color? = nil,
    onPrimaryFixedVariant: Color? = nil,
    secondaryFixed: Color? = nil,
    secondaryFixedDim: Color? = nil,
    onSecondaryFixed: Color? = nil,
    onSecondaryFixedVariant: Color? = nil,
    tertiaryFixed: Color? = nil,
    tertiaryFixedDim: Color? = nil,
    onTertiaryFixed: Color? = nil,
    onTertiaryFixedVariant: Color? = nil
) -> MaterialColorScheme {
    MaterialColorScheme(
        primary: primary ?? ColorLightTokens.primary,
        onPrimary: onPrimary ?? ColorLightTokens.onPrimary,
        primaryContainer: primaryContainer ?? ColorLightTokens.primaryContainer,
        onPrimaryContainer: onPrimaryContainer ?? ColorLightTokens.onPrimaryContainer,
        inversePrimary: inversePrimary ?? ColorLightTokens.inversePrimary,
        secondary: secondary ?? ColorLightTokens.secondary,
        onSecondary: onSecondary ?? ColorLightTokens.onSecondary,
        secondaryContainer: secondaryContainer ?? ColorLightTokens.secondaryContainer,
        onSecondaryContainer: onSecondaryContainer ?? ColorLightTokens.onSecondaryContainer,
        tertiary: tertiary ?? ColorLightTokens.tertiary,
        onTertiary: onTertiary ?? ColorLightTokens.onTertiary,
        tertiaryContainer: tertiaryContainer ?? ColorLightTokens.tertiaryContainer,
        onTertiaryContainer: onTertiaryContainer ?? ColorLightTokens.onTertiaryContainer,
        background: background ?? ColorLightTokens.background,
        onBackground: onBackground ?? ColorLightTokens.onBackground,
        surface: surface ?? ColorLightTokens.surface,
        onSurface: onSurface ?? ColorLightTokens.onSurface,
        surfaceVariant: surfaceVariant ?? ColorLightTokens.surfaceVariant,
        onSurfaceVariant: onSurfaceVariant ?? ColorLightTokens.onSurfaceVariant,
        surfaceTint: surfaceTint ?? primary ?? ColorLightTokens.primary,
        inverseSurface: inverseSurface ?? ColorLightTokens.inverseSurface,
        inverseOnSurface: inverseOnSurface ?? ColorLightTokens.inverseOnSurface,
        error: error ?? ColorLightTokens.error,
        onError: onError ?? ColorLightTokens.onError,
        errorContainer: errorContainer ?? ColorLightTokens.errorContainer,
        onErrorContainer: onErrorContainer ?? ColorLightTokens.onErrorContainer,
        outline: outline ?? ColorLightTokens.outline,
        outlineVariant: outlineVariant ?? ColorLightTokens.outlineVariant,
        scrim: scrim ?? ColorLightTokens.scrim,
        surfaceBright: surfaceBright ?? ColorLightTokens.surfaceBright,
        surfaceContainer: surfaceContainer ?? ColorLightTokens.surfaceContainer,
        surfaceContainerHigh: surfaceContainerHigh ?? ColorLightTokens.surfaceContainerHigh,
        surfaceContainerHighest: surfaceContainerHighest ?? ColorLightTokens.surfaceContainerHighest,
        surfaceContainerLow: surfaceContainerLow ?? ColorLightTokens.surfaceContainerLow,
        surfaceContainerLowest: surfaceContainerLowest ?? ColorLightTokens.surfaceContainerLowest,
        surfaceDim: surfaceDim ?? ColorLightTokens.surfaceDim,
        primaryFixed: primaryFixed ?? ColorLightTokens.primaryFixed,
        primaryFixedDim: primaryFixedDim ?? ColorLightTokens.primaryFixedDim,
        onPrimaryFixed: onPrimaryFixed ?? ColorLightTokens.onPrimaryFixed,
        onPrimaryFixedVariant: onPrimaryFixedVariant ?? ColorLightTokens.onPrimaryFixedVariant,
        secondaryFixed: secondaryFixed ?? ColorLightTokens.secondaryFixed,
        secondaryFixedDim: secondaryFixedDim ?? ColorLightTokens.secondaryFixedDim,
        onSecondaryFixed: onSecondaryFixed ?? ColorLightTokens.onSecondaryFixed,
        onSecondaryFixedVariant: onSecondaryFixedVariant ?? ColorLightTokens.onSecondaryFixedVariant,
        tertiaryFixed: tertiaryFixed ?? ColorLightTokens.tertiaryFixed,
        tertiaryFixedDim: tertiaryFixedDim ?? ColorLightTokens.tertiaryFixedDim,
        onTertiaryFixed: onTertiaryFixed ?? ColorLightTokens.onTertiaryFixed,
        onTertiaryFixedVariant: onTertiaryFixedVariant ?? ColorLightTokens.onTertiaryFixedVariant
    )
}

@_disfavoredOverload
public func darkColorScheme(
    primary: Color? = nil,
    onPrimary: Color? = nil,
    primaryContainer: Color? = nil,
    onPrimaryContainer: Color? = nil,
    inversePrimary: Color? = nil,
    secondary: Color? = nil,
    onSecondary: Color? = nil,
    secondaryContainer: Color? = nil,
    onSecondaryContainer: Color? = nil,
    tertiary: Color? = nil,
    onTertiary: Color? = nil,
    tertiaryContainer: Color? = nil,
    onTertiaryContainer: Color? = nil,
    background: Color? = nil,
    onBackground: Color? = nil,
    surface: Color? = nil,
    onSurface: Color? = nil,
    surfaceVariant: Color? = nil,
    onSurfaceVariant: Color? = nil,
    surfaceTint: Color? = nil,
    inverseSurface: Color? = nil,
    inverseOnSurface: Color? = nil,
    error: Color? = nil,
    onError: Color? = nil,
    errorContainer: Color? = nil,
    onErrorContainer: Color? = nil,
    outline: Color? = nil,
    outlineVariant: Color? = nil,
    scrim: Color? = nil,
    surfaceBright: Color? = nil,
    surfaceContainer: Color? = nil,
    surfaceContainerHigh: Color? = nil,
    surfaceContainerHighest: Color? = nil,
    surfaceContainerLow: Color? = nil,
    surfaceContainerLowest: Color? = nil,
    surfaceDim: Color? = nil,
    primaryFixed: Color? = nil,
    primaryFixedDim: Color? = nil,
    onPrimaryFixed: Color? = nil,
    onPrimaryFixedVariant: Color? = nil,
    secondaryFixed: Color? = nil,
    secondaryFixedDim: Color? = nil,
    onSecondaryFixed: Color? = nil,
    onSecondaryFixedVariant: Color? = nil,
    tertiaryFixed: Color? = nil,
    tertiaryFixedDim: Color? = nil,
    onTertiaryFixed: Color? = nil,
    onTertiaryFixedVariant: Color? = nil
) -> MaterialColorScheme {
    MaterialColorScheme(
        primary: primary ?? ColorDarkTokens.primary,
        onPrimary: onPrimary ?? ColorDarkTokens.onPrimary,
        primaryContainer: primaryContainer ?? ColorDarkTokens.primaryContainer,
        onPrimaryContainer: onPrimaryContainer ?? ColorDarkTokens.onPrimaryContainer,
        inversePrimary: inversePrimary ?? ColorDarkTokens.inversePrimary,
        secondary: secondary ?? ColorDarkTokens.secondary,
        onSecondary: onSecondary ?? ColorDarkTokens.onSecondary,
        secondaryContainer: secondaryContainer ?? ColorDarkTokens.secondaryContainer,
        onSecondaryContainer: onSecondaryContainer ?? ColorDarkTokens.onSecondaryContainer,
        tertiary: tertiary ?? ColorDarkTokens.tertiary,
        onTertiary: onTertiary ?? ColorDarkTokens.onTertiary,
        tertiaryContainer: tertiaryContainer ?? ColorDarkTokens.tertiaryContainer,
        onTertiaryContainer: onTertiaryContainer ?? ColorDarkTokens.onTertiaryContainer,
        background: background ?? ColorDarkTokens.background,
        onBackground: onBackground ?? ColorDarkTokens.onBackground,
        surface: surface ?? ColorDarkTokens.surface,
        onSurface: onSurface ?? ColorDarkTokens.onSurface,
        surfaceVariant: surfaceVariant ?? ColorDarkTokens.surfaceVariant,
        onSurfaceVariant: onSurfaceVariant ?? ColorDarkTokens.onSurfaceVariant,
        surfaceTint: surfaceTint ?? primary ?? ColorDarkTokens.primary,
        inverseSurface: inverseSurface ?? ColorDarkTokens.inverseSurface,
        inverseOnSurface: inverseOnSurface ?? ColorDarkTokens.inverseOnSurface,
        error: error ?? ColorDarkTokens.error,
        onError: onError ?? ColorDarkTokens.onError,
        errorContainer: errorContainer ?? ColorDarkTokens.errorContainer,
        onErrorContainer: onErrorContainer ?? ColorDarkTokens.onErrorContainer,
        outline: outline ?? ColorDarkTokens.outline,
        outlineVariant: outlineVariant ?? ColorDarkTokens.outlineVariant,
        scrim: scrim ?? ColorDarkTokens.scrim,
        surfaceBright: surfaceBright ?? ColorDarkTokens.surfaceBright,
        surfaceContainer: surfaceContainer ?? ColorDarkTokens.surfaceContainer,
        surfaceContainerHigh: surfaceContainerHigh ?? ColorDarkTokens.surfaceContainerHigh,
        surfaceContainerHighest: surfaceContainerHighest ?? ColorDarkTokens.surfaceContainerHighest,
        surfaceContainerLow: surfaceContainerLow ?? ColorDarkTokens.surfaceContainerLow,
        surfaceContainerLowest: surfaceContainerLowest ?? ColorDarkTokens.surfaceContainerLowest,
        surfaceDim: surfaceDim ?? ColorDarkTokens.surfaceDim,
        primaryFixed: primaryFixed ?? ColorDarkTokens.primaryFixed,
        primaryFixedDim: primaryFixedDim ?? ColorDarkTokens.primaryFixedDim,
        onPrimaryFixed: onPrimaryFixed ?? ColorDarkTokens.onPrimaryFixed,
        onPrimaryFixedVariant: onPrimaryFixedVariant ?? ColorDarkTokens.onPrimaryFixedVariant,
        secondaryFixed: secondaryFixed ?? ColorDarkTokens.secondaryFixed,
        secondaryFixedDim: secondaryFixedDim ?? ColorDarkTokens.secondaryFixedDim,
        onSecondaryFixed: onSecondaryFixed ?? ColorDarkTokens.onSecondaryFixed,
        onSecondaryFixedVariant: onSecondaryFixedVariant ?? ColorDarkTokens.onSecondaryFixedVariant,
        tertiaryFixed: tertiaryFixed ?? ColorDarkTokens.tertiaryFixed,
        tertiaryFixedDim: tertiaryFixedDim ?? ColorDarkTokens.tertiaryFixedDim,
        onTertiaryFixed: onTertiaryFixed ?? ColorDarkTokens.onTertiaryFixed,
        onTertiaryFixedVariant: onTertiaryFixedVariant ?? ColorDarkTokens.onTertiaryFixedVariant
    )
}

extension MaterialColorScheme {
    /// The colour for text and icons on `background`, nil when that isn't one of the theme's colours.
    public func contentColorFor(_ background: Color) -> Color? {
        switch background {
        case primary: return onPrimary
        case secondary: return onSecondary
        case tertiary: return onTertiary
        case self.background: return onBackground
        case error: return onError
        case primaryContainer: return onPrimaryContainer
        case secondaryContainer: return onSecondaryContainer
        case tertiaryContainer: return onTertiaryContainer
        case errorContainer: return onErrorContainer
        case inverseSurface: return inverseOnSurface
        case surface: return onSurface
        case surfaceVariant: return onSurfaceVariant
        case surfaceBright, surfaceContainer, surfaceContainerHigh, surfaceContainerHighest, surfaceContainerLow, surfaceContainerLowest, surfaceDim: return onSurface
        case primaryFixed, primaryFixedDim: return onPrimaryFixed
        case secondaryFixed, secondaryFixedDim: return onSecondaryFixed
        case tertiaryFixed, tertiaryFixedDim: return onTertiaryFixed
        default: return nil
        }
    }
    /// The surface colour with more of the tint the higher it is.
    public func surfaceColorAtElevation(_ elevation: CGFloat) -> Color {
        guard elevation > 0 else { return surface }
        return surfaceTint.copy(alpha: Float((4.5 * log(elevation + 1) + 2) / 100)).compositeOver(surface)
    }
}
/// The theme's content colour for `background`, or the current one.
@_disfavoredOverload
public func contentColorFor(_ background: Color) -> Color { LocalMaterialColorScheme.current.contentColorFor(background) ?? LocalContentColor.current }

/// The light colours of Material 3 Expressive.
public func expressiveLightColorScheme() -> MaterialColorScheme {
    lightColorScheme(onPrimaryContainer: PaletteTokens.primary30, onSecondaryContainer: PaletteTokens.secondary30,
                     onTertiaryContainer: PaletteTokens.tertiary30, onErrorContainer: PaletteTokens.error30)
}

/// Whether surfaces are tinted by their tonal elevation.
public let LocalTonalElevationEnabled = staticCompositionLocalOf { true }

let LocalMaterialColorScheme = staticCompositionLocalOf { lightColorScheme() }
#endif
