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
// Modified for SwiftMultiplatform: translated to Swift. Android's colours are asked for by their framework names through Resources.android.kt.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

/// The colour of `android.R.color.<name>`, nil when this Android has none: then the baseline's.
/// Kept by name until the configuration changes (`forgetComposeStrings`): a theme asks for dozens in every composition.
nonisolated(unsafe) var systemColors: [String: Color?] = [:]    // the UI thread's
private func systemColor(_ name: String) -> Color? {
    if let c = systemColors[name] {
        if Composer.current != nil { _ = LocalConfiguration.current }     // still read, as `androidResource` does
        return c
    }
    let c = androidResource("color", "android:" + name).flatMap(Int32.init).map(androidColor)
    systemColors[name] = .some(c)
    return c
}
private func c(_ name: String, _ fallback: Color) -> Color { systemColor(name) ?? fallback }

/// Android 14 names a colour for each role; before it the schemes come from the five tonal palettes.
private var hasSchemeColors: Bool { systemColor("system_primary_light") != nil }

func dynamicTonalPalette() -> TonalPalette {
    TonalPalette(
        neutral100: c("system_neutral1_0", BaselineTonalPalette.neutral100),
        neutral99: c("system_neutral1_10", BaselineTonalPalette.neutral99),
        neutral98: c("system_neutral1_600", BaselineTonalPalette.neutral40).setLuminance(98),
        neutral96: c("system_neutral1_600", BaselineTonalPalette.neutral40).setLuminance(96),
        neutral95: c("system_neutral1_50", BaselineTonalPalette.neutral95),
        neutral94: c("system_neutral1_600", BaselineTonalPalette.neutral40).setLuminance(94),
        neutral92: c("system_neutral1_600", BaselineTonalPalette.neutral40).setLuminance(92),
        neutral90: c("system_neutral1_100", BaselineTonalPalette.neutral90),
        neutral87: c("system_neutral1_600", BaselineTonalPalette.neutral40).setLuminance(87),
        neutral80: c("system_neutral1_200", BaselineTonalPalette.neutral80),
        neutral70: c("system_neutral1_300", BaselineTonalPalette.neutral70),
        neutral60: c("system_neutral1_400", BaselineTonalPalette.neutral60),
        neutral50: c("system_neutral1_500", BaselineTonalPalette.neutral50),
        neutral40: c("system_neutral1_600", BaselineTonalPalette.neutral40),
        neutral30: c("system_neutral1_700", BaselineTonalPalette.neutral30),
        neutral24: c("system_neutral1_600", BaselineTonalPalette.neutral40).setLuminance(24),
        neutral22: c("system_neutral1_600", BaselineTonalPalette.neutral40).setLuminance(22),
        neutral20: c("system_neutral1_800", BaselineTonalPalette.neutral20),
        neutral17: c("system_neutral1_600", BaselineTonalPalette.neutral40).setLuminance(17),
        neutral12: c("system_neutral1_600", BaselineTonalPalette.neutral40).setLuminance(12),
        neutral10: c("system_neutral1_900", BaselineTonalPalette.neutral10),
        neutral6: c("system_neutral1_600", BaselineTonalPalette.neutral40).setLuminance(6),
        neutral4: c("system_neutral1_600", BaselineTonalPalette.neutral40).setLuminance(4),
        neutral0: c("system_neutral1_1000", BaselineTonalPalette.neutral0),
        neutralVariant100: c("system_neutral2_0", BaselineTonalPalette.neutralVariant100),
        neutralVariant99: c("system_neutral2_10", BaselineTonalPalette.neutralVariant99),
        neutralVariant98: c("system_neutral2_600", BaselineTonalPalette.neutralVariant40).setLuminance(98),
        neutralVariant96: c("system_neutral2_600", BaselineTonalPalette.neutralVariant40).setLuminance(96),
        neutralVariant95: c("system_neutral2_50", BaselineTonalPalette.neutralVariant95),
        neutralVariant94: c("system_neutral2_600", BaselineTonalPalette.neutralVariant40).setLuminance(94),
        neutralVariant92: c("system_neutral2_600", BaselineTonalPalette.neutralVariant40).setLuminance(92),
        neutralVariant90: c("system_neutral2_100", BaselineTonalPalette.neutralVariant90),
        neutralVariant87: c("system_neutral2_600", BaselineTonalPalette.neutralVariant40).setLuminance(87),
        neutralVariant80: c("system_neutral2_200", BaselineTonalPalette.neutralVariant80),
        neutralVariant70: c("system_neutral2_300", BaselineTonalPalette.neutralVariant70),
        neutralVariant60: c("system_neutral2_400", BaselineTonalPalette.neutralVariant60),
        neutralVariant50: c("system_neutral2_500", BaselineTonalPalette.neutralVariant50),
        neutralVariant40: c("system_neutral2_600", BaselineTonalPalette.neutralVariant40),
        neutralVariant30: c("system_neutral2_700", BaselineTonalPalette.neutralVariant30),
        neutralVariant24: c("system_neutral2_600", BaselineTonalPalette.neutralVariant40).setLuminance(24),
        neutralVariant22: c("system_neutral2_600", BaselineTonalPalette.neutralVariant40).setLuminance(22),
        neutralVariant20: c("system_neutral2_800", BaselineTonalPalette.neutralVariant20),
        neutralVariant17: c("system_neutral2_600", BaselineTonalPalette.neutralVariant40).setLuminance(17),
        neutralVariant12: c("system_neutral2_600", BaselineTonalPalette.neutralVariant40).setLuminance(12),
        neutralVariant10: c("system_neutral2_900", BaselineTonalPalette.neutralVariant10),
        neutralVariant6: c("system_neutral2_600", BaselineTonalPalette.neutralVariant40).setLuminance(6),
        neutralVariant4: c("system_neutral2_600", BaselineTonalPalette.neutralVariant40).setLuminance(4),
        neutralVariant0: c("system_neutral2_1000", BaselineTonalPalette.neutralVariant0),
        primary100: c("system_accent1_0", BaselineTonalPalette.primary100),
        primary99: c("system_accent1_10", BaselineTonalPalette.primary99),
        primary95: c("system_accent1_50", BaselineTonalPalette.primary95),
        primary90: c("system_accent1_100", BaselineTonalPalette.primary90),
        primary80: c("system_accent1_200", BaselineTonalPalette.primary80),
        primary70: c("system_accent1_300", BaselineTonalPalette.primary70),
        primary60: c("system_accent1_400", BaselineTonalPalette.primary60),
        primary50: c("system_accent1_500", BaselineTonalPalette.primary50),
        primary40: c("system_accent1_600", BaselineTonalPalette.primary40),
        primary30: c("system_accent1_700", BaselineTonalPalette.primary30),
        primary20: c("system_accent1_800", BaselineTonalPalette.primary20),
        primary10: c("system_accent1_900", BaselineTonalPalette.primary10),
        primary0: c("system_accent1_1000", BaselineTonalPalette.primary0),
        secondary100: c("system_accent2_0", BaselineTonalPalette.secondary100),
        secondary99: c("system_accent2_10", BaselineTonalPalette.secondary99),
        secondary95: c("system_accent2_50", BaselineTonalPalette.secondary95),
        secondary90: c("system_accent2_100", BaselineTonalPalette.secondary90),
        secondary80: c("system_accent2_200", BaselineTonalPalette.secondary80),
        secondary70: c("system_accent2_300", BaselineTonalPalette.secondary70),
        secondary60: c("system_accent2_400", BaselineTonalPalette.secondary60),
        secondary50: c("system_accent2_500", BaselineTonalPalette.secondary50),
        secondary40: c("system_accent2_600", BaselineTonalPalette.secondary40),
        secondary30: c("system_accent2_700", BaselineTonalPalette.secondary30),
        secondary20: c("system_accent2_800", BaselineTonalPalette.secondary20),
        secondary10: c("system_accent2_900", BaselineTonalPalette.secondary10),
        secondary0: c("system_accent2_1000", BaselineTonalPalette.secondary0),
        tertiary100: c("system_accent3_0", BaselineTonalPalette.tertiary100),
        tertiary99: c("system_accent3_10", BaselineTonalPalette.tertiary99),
        tertiary95: c("system_accent3_50", BaselineTonalPalette.tertiary95),
        tertiary90: c("system_accent3_100", BaselineTonalPalette.tertiary90),
        tertiary80: c("system_accent3_200", BaselineTonalPalette.tertiary80),
        tertiary70: c("system_accent3_300", BaselineTonalPalette.tertiary70),
        tertiary60: c("system_accent3_400", BaselineTonalPalette.tertiary60),
        tertiary50: c("system_accent3_500", BaselineTonalPalette.tertiary50),
        tertiary40: c("system_accent3_600", BaselineTonalPalette.tertiary40),
        tertiary30: c("system_accent3_700", BaselineTonalPalette.tertiary30),
        tertiary20: c("system_accent3_800", BaselineTonalPalette.tertiary20),
        tertiary10: c("system_accent3_900", BaselineTonalPalette.tertiary10),
        tertiary0: c("system_accent3_1000", BaselineTonalPalette.tertiary0))
}

/// The user's wallpaper colours (Material You), light. On Linux, made from the desktop's accent; the baseline's without one.
public func dynamicLightColorScheme() -> MaterialColorScheme {
#if os(Linux)
    if let accent = LinuxDesktop.shared.accentColor { return dynamicLightColorScheme31(desktopTonalPalette(accent)) }
#endif
    return hasSchemeColors ? dynamicLightColorScheme34() : dynamicLightColorScheme31(dynamicTonalPalette())
}
/// The user's wallpaper colours (Material You), dark.
public func dynamicDarkColorScheme() -> MaterialColorScheme {
#if os(Linux)
    if let accent = LinuxDesktop.shared.accentColor { return dynamicDarkColorScheme31(desktopTonalPalette(accent)) }
#endif
    return hasSchemeColors ? dynamicDarkColorScheme34() : dynamicDarkColorScheme31(dynamicTonalPalette())
}

extension Color {
    /// The same hue and chroma with another L*.
    func setLuminance(_ newLuminance: Float) -> Color {
        if newLuminance < 0.0001 || newLuminance > 99.9999 { return Color(CamUtils.argbFromLstar(Double(newLuminance))) }
        let cam = Cam.fromInt(toArgb())
        return Color(Cam.getInt(hue: cam.hue, chroma: cam.chroma, lstar: newLuminance))
    }
}

func dynamicLightColorScheme31(_ p: TonalPalette) -> MaterialColorScheme {
    lightColorScheme(
        primary: p.primary40, onPrimary: p.primary100, primaryContainer: p.primary90, onPrimaryContainer: p.primary10,
        inversePrimary: p.primary80, secondary: p.secondary40, onSecondary: p.secondary100, secondaryContainer: p.secondary90,
        onSecondaryContainer: p.secondary10, tertiary: p.tertiary40, onTertiary: p.tertiary100, tertiaryContainer: p.tertiary90,
        onTertiaryContainer: p.tertiary10, background: p.neutralVariant98, onBackground: p.neutralVariant10, surface: p.neutralVariant98,
        onSurface: p.neutralVariant10, surfaceVariant: p.neutralVariant90, onSurfaceVariant: p.neutralVariant30, surfaceTint: p.primary40,
        inverseSurface: p.neutralVariant20, inverseOnSurface: p.neutralVariant95, outline: p.neutralVariant50, outlineVariant: p.neutralVariant80,
        scrim: p.neutralVariant0, surfaceBright: p.neutralVariant98, surfaceContainer: p.neutralVariant94, surfaceContainerHigh: p.neutralVariant92,
        surfaceContainerHighest: p.neutralVariant90, surfaceContainerLow: p.neutralVariant96, surfaceContainerLowest: p.neutralVariant100, surfaceDim: p.neutralVariant87,
        primaryFixed: p.primary90, primaryFixedDim: p.primary80, onPrimaryFixed: p.primary10, onPrimaryFixedVariant: p.primary30,
        secondaryFixed: p.secondary90, secondaryFixedDim: p.secondary80, onSecondaryFixed: p.secondary10, onSecondaryFixedVariant: p.secondary30,
        tertiaryFixed: p.tertiary90, tertiaryFixedDim: p.tertiary80, onTertiaryFixed: p.tertiary10, onTertiaryFixedVariant: p.tertiary30)
}

func dynamicDarkColorScheme31(_ p: TonalPalette) -> MaterialColorScheme {
    darkColorScheme(
        primary: p.primary80, onPrimary: p.primary20, primaryContainer: p.primary30, onPrimaryContainer: p.primary90,
        inversePrimary: p.primary40, secondary: p.secondary80, onSecondary: p.secondary20, secondaryContainer: p.secondary30,
        onSecondaryContainer: p.secondary90, tertiary: p.tertiary80, onTertiary: p.tertiary20, tertiaryContainer: p.tertiary30,
        onTertiaryContainer: p.tertiary90, background: p.neutralVariant6, onBackground: p.neutralVariant90, surface: p.neutralVariant6,
        onSurface: p.neutralVariant90, surfaceVariant: p.neutralVariant30, onSurfaceVariant: p.neutralVariant80, surfaceTint: p.primary80,
        inverseSurface: p.neutralVariant90, inverseOnSurface: p.neutralVariant20, outline: p.neutralVariant60, outlineVariant: p.neutralVariant30,
        scrim: p.neutralVariant0, surfaceBright: p.neutralVariant24, surfaceContainer: p.neutralVariant12, surfaceContainerHigh: p.neutralVariant17,
        surfaceContainerHighest: p.neutralVariant22, surfaceContainerLow: p.neutralVariant10, surfaceContainerLowest: p.neutralVariant4, surfaceDim: p.neutralVariant6,
        primaryFixed: p.primary90, primaryFixedDim: p.primary80, onPrimaryFixed: p.primary10, onPrimaryFixedVariant: p.primary30,
        secondaryFixed: p.secondary90, secondaryFixedDim: p.secondary80, onSecondaryFixed: p.secondary10, onSecondaryFixedVariant: p.secondary30,
        tertiaryFixed: p.tertiary90, tertiaryFixedDim: p.tertiary80, onTertiaryFixed: p.tertiary10, onTertiaryFixedVariant: p.tertiary30)
}

func dynamicLightColorScheme34() -> MaterialColorScheme {
    let base = lightColorScheme()
    return lightColorScheme(
        primary: c("system_primary_light", base.primary), onPrimary: c("system_on_primary_light", base.onPrimary), primaryContainer: c("system_primary_container_light", base.primaryContainer),
        onPrimaryContainer: c("system_on_primary_container_light", base.onPrimaryContainer), inversePrimary: c("system_inverse_primary_light", base.inversePrimary), secondary: c("system_secondary_light", base.secondary),
        onSecondary: c("system_on_secondary_light", base.onSecondary), secondaryContainer: c("system_secondary_container_light", base.secondaryContainer), onSecondaryContainer: c("system_on_secondary_container_light", base.onSecondaryContainer),
        tertiary: c("system_tertiary_light", base.tertiary), onTertiary: c("system_on_tertiary_light", base.onTertiary), tertiaryContainer: c("system_tertiary_container_light", base.tertiaryContainer),
        onTertiaryContainer: c("system_on_tertiary_container_light", base.onTertiaryContainer), background: c("system_background_light", base.background), onBackground: c("system_on_background_light", base.onBackground),
        surface: c("system_surface_light", base.surface), onSurface: c("system_on_surface_light", base.onSurface), surfaceVariant: c("system_surface_variant_light", base.surfaceVariant),
        onSurfaceVariant: c("system_on_surface_variant_light", base.onSurfaceVariant), surfaceTint: c("system_surface_tint_light", base.surfaceTint), inverseSurface: c("system_inverse_surface_light", base.inverseSurface),
        inverseOnSurface: c("system_inverse_on_surface_light", base.inverseOnSurface), outline: c("system_outline_light", base.outline), outlineVariant: c("system_outline_variant_light", base.outlineVariant),
        surfaceBright: c("system_surface_bright_light", base.surfaceBright), surfaceContainer: c("system_surface_container_light", base.surfaceContainer), surfaceContainerHigh: c("system_surface_container_high_light", base.surfaceContainerHigh),
        surfaceContainerHighest: c("system_surface_container_highest_light", base.surfaceContainerHighest), surfaceContainerLow: c("system_surface_container_low_light", base.surfaceContainerLow), surfaceContainerLowest: c("system_surface_container_lowest_light", base.surfaceContainerLowest),
        surfaceDim: c("system_surface_dim_light", base.surfaceDim), primaryFixed: c("system_primary_fixed_light", base.primaryFixed), primaryFixedDim: c("system_primary_fixed_dim_light", base.primaryFixedDim),
        onPrimaryFixed: c("system_on_primary_fixed_light", base.onPrimaryFixed), onPrimaryFixedVariant: c("system_on_primary_fixed_variant_light", base.onPrimaryFixedVariant), secondaryFixed: c("system_secondary_fixed_light", base.secondaryFixed),
        secondaryFixedDim: c("system_secondary_fixed_dim_light", base.secondaryFixedDim), onSecondaryFixed: c("system_on_secondary_fixed_light", base.onSecondaryFixed), onSecondaryFixedVariant: c("system_on_secondary_fixed_variant_light", base.onSecondaryFixedVariant),
        tertiaryFixed: c("system_tertiary_fixed_light", base.tertiaryFixed), tertiaryFixedDim: c("system_tertiary_fixed_dim_light", base.tertiaryFixedDim), onTertiaryFixed: c("system_on_tertiary_fixed_light", base.onTertiaryFixed),
        onTertiaryFixedVariant: c("system_on_tertiary_fixed_variant_light", base.onTertiaryFixedVariant))
}

func dynamicDarkColorScheme34() -> MaterialColorScheme {
    let base = darkColorScheme()
    return darkColorScheme(
        primary: c("system_primary_dark", base.primary), onPrimary: c("system_on_primary_dark", base.onPrimary), primaryContainer: c("system_primary_container_dark", base.primaryContainer),
        onPrimaryContainer: c("system_on_primary_container_dark", base.onPrimaryContainer), inversePrimary: c("system_inverse_primary_dark", base.inversePrimary), secondary: c("system_secondary_dark", base.secondary),
        onSecondary: c("system_on_secondary_dark", base.onSecondary), secondaryContainer: c("system_secondary_container_dark", base.secondaryContainer), onSecondaryContainer: c("system_on_secondary_container_dark", base.onSecondaryContainer),
        tertiary: c("system_tertiary_dark", base.tertiary), onTertiary: c("system_on_tertiary_dark", base.onTertiary), tertiaryContainer: c("system_tertiary_container_dark", base.tertiaryContainer),
        onTertiaryContainer: c("system_on_tertiary_container_dark", base.onTertiaryContainer), background: c("system_background_dark", base.background), onBackground: c("system_on_background_dark", base.onBackground),
        surface: c("system_surface_dark", base.surface), onSurface: c("system_on_surface_dark", base.onSurface), surfaceVariant: c("system_surface_variant_dark", base.surfaceVariant),
        onSurfaceVariant: c("system_on_surface_variant_dark", base.onSurfaceVariant), surfaceTint: c("system_surface_tint_dark", base.surfaceTint), inverseSurface: c("system_inverse_surface_dark", base.inverseSurface),
        inverseOnSurface: c("system_inverse_on_surface_dark", base.inverseOnSurface), outline: c("system_outline_dark", base.outline), outlineVariant: c("system_outline_variant_dark", base.outlineVariant),
        surfaceBright: c("system_surface_bright_dark", base.surfaceBright), surfaceContainer: c("system_surface_container_dark", base.surfaceContainer), surfaceContainerHigh: c("system_surface_container_high_dark", base.surfaceContainerHigh),
        surfaceContainerHighest: c("system_surface_container_highest_dark", base.surfaceContainerHighest), surfaceContainerLow: c("system_surface_container_low_dark", base.surfaceContainerLow), surfaceContainerLowest: c("system_surface_container_lowest_dark", base.surfaceContainerLowest),
        surfaceDim: c("system_surface_dim_dark", base.surfaceDim), primaryFixed: c("system_primary_fixed_dark", base.primaryFixed), primaryFixedDim: c("system_primary_fixed_dim_dark", base.primaryFixedDim),
        onPrimaryFixed: c("system_on_primary_fixed_dark", base.onPrimaryFixed), onPrimaryFixedVariant: c("system_on_primary_fixed_variant_dark", base.onPrimaryFixedVariant), secondaryFixed: c("system_secondary_fixed_dark", base.secondaryFixed),
        secondaryFixedDim: c("system_secondary_fixed_dim_dark", base.secondaryFixedDim), onSecondaryFixed: c("system_on_secondary_fixed_dark", base.onSecondaryFixed), onSecondaryFixedVariant: c("system_on_secondary_fixed_variant_dark", base.onSecondaryFixedVariant),
        tertiaryFixed: c("system_tertiary_fixed_dark", base.tertiaryFixed), tertiaryFixedDim: c("system_tertiary_fixed_dim_dark", base.tertiaryFixedDim), onTertiaryFixed: c("system_on_tertiary_fixed_dark", base.onTertiaryFixed),
        onTertiaryFixedVariant: c("system_on_tertiary_fixed_variant_dark", base.onTertiaryFixedVariant))
}
#endif
