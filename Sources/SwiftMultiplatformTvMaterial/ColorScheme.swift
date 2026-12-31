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
// Modified for SwiftMultiplatform: translated to Swift. Named MaterialColorScheme as in the phone's Material: ColorScheme is the basic theme's here. A value, so a changed scheme is another one.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Android TV's Material colours.
public struct MaterialColorScheme: Equatable {
    public var primary, onPrimary, primaryContainer, onPrimaryContainer, inversePrimary, secondary, onSecondary, secondaryContainer, onSecondaryContainer, tertiary, onTertiary,
        tertiaryContainer, onTertiaryContainer, background, onBackground, surface, onSurface, surfaceVariant, onSurfaceVariant, surfaceTint, inverseSurface,
        inverseOnSurface, error, onError, errorContainer, onErrorContainer, border, borderVariant, scrim: Color
    public init(primary: Color, onPrimary: Color, primaryContainer: Color, onPrimaryContainer: Color, inversePrimary: Color, secondary: Color, onSecondary: Color,
                secondaryContainer: Color, onSecondaryContainer: Color, tertiary: Color, onTertiary: Color, tertiaryContainer: Color, onTertiaryContainer: Color,
                background: Color, onBackground: Color, surface: Color, onSurface: Color, surfaceVariant: Color, onSurfaceVariant: Color, surfaceTint: Color,
                inverseSurface: Color, inverseOnSurface: Color, error: Color, onError: Color, errorContainer: Color, onErrorContainer: Color, border: Color,
                borderVariant: Color, scrim: Color) {
        self.primary = primary; self.onPrimary = onPrimary; self.primaryContainer = primaryContainer; self.onPrimaryContainer = onPrimaryContainer;
        self.inversePrimary = inversePrimary; self.secondary = secondary; self.onSecondary = onSecondary; self.secondaryContainer = secondaryContainer;
        self.onSecondaryContainer = onSecondaryContainer; self.tertiary = tertiary; self.onTertiary = onTertiary; self.tertiaryContainer = tertiaryContainer;
        self.onTertiaryContainer = onTertiaryContainer; self.background = background; self.onBackground = onBackground; self.surface = surface;
        self.onSurface = onSurface; self.surfaceVariant = surfaceVariant; self.onSurfaceVariant = onSurfaceVariant; self.surfaceTint = surfaceTint;
        self.inverseSurface = inverseSurface; self.inverseOnSurface = inverseOnSurface; self.error = error; self.onError = onError;
        self.errorContainer = errorContainer; self.onErrorContainer = onErrorContainer; self.border = border; self.borderVariant = borderVariant;
        self.scrim = scrim
    }
    /// The colours given replace these.
    public func copy(primary: Color? = nil, onPrimary: Color? = nil, primaryContainer: Color? = nil, onPrimaryContainer: Color? = nil, inversePrimary: Color? = nil,
                     secondary: Color? = nil, onSecondary: Color? = nil, secondaryContainer: Color? = nil, onSecondaryContainer: Color? = nil, tertiary: Color? = nil,
                     onTertiary: Color? = nil, tertiaryContainer: Color? = nil, onTertiaryContainer: Color? = nil, background: Color? = nil, onBackground: Color? = nil,
                     surface: Color? = nil, onSurface: Color? = nil, surfaceVariant: Color? = nil, onSurfaceVariant: Color? = nil, surfaceTint: Color? = nil,
                     inverseSurface: Color? = nil, inverseOnSurface: Color? = nil, error: Color? = nil, onError: Color? = nil, errorContainer: Color? = nil,
                     onErrorContainer: Color? = nil, border: Color? = nil, borderVariant: Color? = nil, scrim: Color? = nil) -> MaterialColorScheme {
        MaterialColorScheme(primary: primary ?? self.primary, onPrimary: onPrimary ?? self.onPrimary, primaryContainer: primaryContainer ?? self.primaryContainer,
                            onPrimaryContainer: onPrimaryContainer ?? self.onPrimaryContainer, inversePrimary: inversePrimary ?? self.inversePrimary,
                            secondary: secondary ?? self.secondary, onSecondary: onSecondary ?? self.onSecondary,
                            secondaryContainer: secondaryContainer ?? self.secondaryContainer, onSecondaryContainer: onSecondaryContainer ?? self.onSecondaryContainer,
                            tertiary: tertiary ?? self.tertiary, onTertiary: onTertiary ?? self.onTertiary,
                            tertiaryContainer: tertiaryContainer ?? self.tertiaryContainer, onTertiaryContainer: onTertiaryContainer ?? self.onTertiaryContainer,
                            background: background ?? self.background, onBackground: onBackground ?? self.onBackground, surface: surface ?? self.surface,
                            onSurface: onSurface ?? self.onSurface, surfaceVariant: surfaceVariant ?? self.surfaceVariant,
                            onSurfaceVariant: onSurfaceVariant ?? self.onSurfaceVariant, surfaceTint: surfaceTint ?? self.surfaceTint,
                            inverseSurface: inverseSurface ?? self.inverseSurface, inverseOnSurface: inverseOnSurface ?? self.inverseOnSurface,
                            error: error ?? self.error, onError: onError ?? self.onError, errorContainer: errorContainer ?? self.errorContainer,
                            onErrorContainer: onErrorContainer ?? self.onErrorContainer, border: border ?? self.border,
                            borderVariant: borderVariant ?? self.borderVariant, scrim: scrim ?? self.scrim)
    }
    func fromToken(_ value: ColorSchemeKeyTokens) -> Color {
        switch value {
        case .background: return background
        case .border: return border
        case .borderVariant: return borderVariant
        case .error: return error
        case .errorContainer: return errorContainer
        case .inverseOnSurface: return inverseOnSurface
        case .inversePrimary: return inversePrimary
        case .inverseSurface: return inverseSurface
        case .onBackground: return onBackground
        case .onError: return onError
        case .onErrorContainer: return onErrorContainer
        case .onPrimary: return onPrimary
        case .onPrimaryContainer: return onPrimaryContainer
        case .onSecondary: return onSecondary
        case .onSecondaryContainer: return onSecondaryContainer
        case .onSurface: return onSurface
        case .onSurfaceVariant: return onSurfaceVariant
        case .onTertiary: return onTertiary
        case .onTertiaryContainer: return onTertiaryContainer
        case .primary: return primary
        case .primaryContainer: return primaryContainer
        case .scrim: return scrim
        case .secondary: return secondary
        case .secondaryContainer: return secondaryContainer
        case .surface: return surface
        case .surfaceTint: return surfaceTint
        case .surfaceVariant: return surfaceVariant
        case .tertiary: return tertiary
        case .tertiaryContainer: return tertiaryContainer
        }
    }
    func applyTonalElevation(backgroundColor: Color, elevation: CGFloat) -> Color { backgroundColor == surface ? surfaceColorAtElevation(elevation) : backgroundColor }
    public func surfaceColorAtElevation(_ elevation: CGFloat) -> Color {
        if elevation == 0 { return surface }
        return surfaceTint.copy(alpha: Float((4.5 * log(elevation + 1) + 2) / 100)).compositeOver(surface)
    }
    /// The colour for what lies on `backgroundColor`; `Color.unspecified` when that isn't one of the scheme's.
    public func contentColorFor(_ backgroundColor: Color) -> Color {
        switch backgroundColor {
        case primary: return onPrimary
        case secondary: return onSecondary
        case tertiary: return onTertiary
        case background: return onBackground
        case error: return onError
        case surface: return onSurface
        case surfaceVariant: return onSurfaceVariant
        case primaryContainer: return onPrimaryContainer
        case secondaryContainer: return onSecondaryContainer
        case tertiaryContainer: return onTertiaryContainer
        case errorContainer: return onErrorContainer
        case inverseSurface: return inverseOnSurface
        default: return .unspecified
        }
    }
}

public func lightColorScheme(primary: Color = ColorLightTokens.Primary, onPrimary: Color = ColorLightTokens.OnPrimary,
                             primaryContainer: Color = ColorLightTokens.PrimaryContainer, onPrimaryContainer: Color = ColorLightTokens.OnPrimaryContainer,
                             inversePrimary: Color = ColorLightTokens.InversePrimary, secondary: Color = ColorLightTokens.Secondary,
                             onSecondary: Color = ColorLightTokens.OnSecondary, secondaryContainer: Color = ColorLightTokens.SecondaryContainer,
                             onSecondaryContainer: Color = ColorLightTokens.OnSecondaryContainer, tertiary: Color = ColorLightTokens.Tertiary,
                             onTertiary: Color = ColorLightTokens.OnTertiary, tertiaryContainer: Color = ColorLightTokens.TertiaryContainer,
                             onTertiaryContainer: Color = ColorLightTokens.OnTertiaryContainer, background: Color = ColorLightTokens.Background,
                             onBackground: Color = ColorLightTokens.OnBackground, surface: Color = ColorLightTokens.Surface,
                             onSurface: Color = ColorLightTokens.OnSurface, surfaceVariant: Color = ColorLightTokens.SurfaceVariant,
                             onSurfaceVariant: Color = ColorLightTokens.OnSurfaceVariant, surfaceTint: Color? = nil,
                             inverseSurface: Color = ColorLightTokens.InverseSurface, inverseOnSurface: Color = ColorLightTokens.InverseOnSurface,
                             error: Color = ColorLightTokens.Error, onError: Color = ColorLightTokens.OnError, errorContainer: Color = ColorLightTokens.ErrorContainer,
                             onErrorContainer: Color = ColorLightTokens.OnErrorContainer, border: Color = ColorLightTokens.Border,
                             borderVariant: Color = ColorLightTokens.BorderVariant, scrim: Color = ColorLightTokens.Scrim) -> MaterialColorScheme {
    MaterialColorScheme(primary: primary, onPrimary: onPrimary, primaryContainer: primaryContainer, onPrimaryContainer: onPrimaryContainer,
                        inversePrimary: inversePrimary, secondary: secondary, onSecondary: onSecondary, secondaryContainer: secondaryContainer,
                        onSecondaryContainer: onSecondaryContainer, tertiary: tertiary, onTertiary: onTertiary, tertiaryContainer: tertiaryContainer,
                        onTertiaryContainer: onTertiaryContainer, background: background, onBackground: onBackground, surface: surface, onSurface: onSurface,
                        surfaceVariant: surfaceVariant, onSurfaceVariant: onSurfaceVariant, surfaceTint: surfaceTint ?? primary, inverseSurface: inverseSurface,
                        inverseOnSurface: inverseOnSurface, error: error, onError: onError, errorContainer: errorContainer, onErrorContainer: onErrorContainer,
                        border: border, borderVariant: borderVariant, scrim: scrim)
}

public func darkColorScheme(primary: Color = ColorDarkTokens.Primary, onPrimary: Color = ColorDarkTokens.OnPrimary,
                             primaryContainer: Color = ColorDarkTokens.PrimaryContainer, onPrimaryContainer: Color = ColorDarkTokens.OnPrimaryContainer,
                             inversePrimary: Color = ColorDarkTokens.InversePrimary, secondary: Color = ColorDarkTokens.Secondary,
                             onSecondary: Color = ColorDarkTokens.OnSecondary, secondaryContainer: Color = ColorDarkTokens.SecondaryContainer,
                             onSecondaryContainer: Color = ColorDarkTokens.OnSecondaryContainer, tertiary: Color = ColorDarkTokens.Tertiary,
                             onTertiary: Color = ColorDarkTokens.OnTertiary, tertiaryContainer: Color = ColorDarkTokens.TertiaryContainer,
                             onTertiaryContainer: Color = ColorDarkTokens.OnTertiaryContainer, background: Color = ColorDarkTokens.Background,
                             onBackground: Color = ColorDarkTokens.OnBackground, surface: Color = ColorDarkTokens.Surface, onSurface: Color = ColorDarkTokens.OnSurface,
                             surfaceVariant: Color = ColorDarkTokens.SurfaceVariant, onSurfaceVariant: Color = ColorDarkTokens.OnSurfaceVariant,
                             surfaceTint: Color? = nil, inverseSurface: Color = ColorDarkTokens.InverseSurface,
                             inverseOnSurface: Color = ColorDarkTokens.InverseOnSurface, error: Color = ColorDarkTokens.Error, onError: Color = ColorDarkTokens.OnError,
                             errorContainer: Color = ColorDarkTokens.ErrorContainer, onErrorContainer: Color = ColorDarkTokens.OnErrorContainer,
                             border: Color = ColorDarkTokens.Border, borderVariant: Color = ColorDarkTokens.BorderVariant, scrim: Color = ColorDarkTokens.Scrim) -> MaterialColorScheme {
    MaterialColorScheme(primary: primary, onPrimary: onPrimary, primaryContainer: primaryContainer, onPrimaryContainer: onPrimaryContainer,
                        inversePrimary: inversePrimary, secondary: secondary, onSecondary: onSecondary, secondaryContainer: secondaryContainer,
                        onSecondaryContainer: onSecondaryContainer, tertiary: tertiary, onTertiary: onTertiary, tertiaryContainer: tertiaryContainer,
                        onTertiaryContainer: onTertiaryContainer, background: background, onBackground: onBackground, surface: surface, onSurface: onSurface,
                        surfaceVariant: surfaceVariant, onSurfaceVariant: onSurfaceVariant, surfaceTint: surfaceTint ?? primary, inverseSurface: inverseSurface,
                        inverseOnSurface: inverseOnSurface, error: error, onError: onError, errorContainer: errorContainer, onErrorContainer: onErrorContainer,
                        border: border, borderVariant: borderVariant, scrim: scrim)
}

public func contentColorFor(_ backgroundColor: Color) -> Color {
    let c = LocalMaterialColorScheme.current.contentColorFor(backgroundColor)
    return c.isSpecified ? c : LocalContentColor.current
}

let LocalMaterialColorScheme = staticCompositionLocalOf { lightColorScheme() }
let DisabledAlpha: Float = 0.38

extension ColorSchemeKeyTokens { var color: Color { LocalMaterialColorScheme.current.fromToken(self) } }
#endif
