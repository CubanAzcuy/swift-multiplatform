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
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

enum ColorLightTokens {
    public static let Background = PaletteTokens.Neutral99
    public static let Error = PaletteTokens.Error40
    public static let ErrorContainer = PaletteTokens.Error90
    public static let InverseOnSurface = PaletteTokens.Neutral95
    public static let InversePrimary = PaletteTokens.Primary80
    public static let InverseSurface = PaletteTokens.Neutral20
    public static let OnBackground = PaletteTokens.Neutral10
    public static let OnError = PaletteTokens.Error100
    public static let OnErrorContainer = PaletteTokens.Error10
    public static let OnPrimary = PaletteTokens.Primary100
    public static let OnPrimaryContainer = PaletteTokens.Primary10
    public static let OnSecondary = PaletteTokens.Secondary100
    public static let OnSecondaryContainer = PaletteTokens.Secondary10
    public static let OnSurface = PaletteTokens.Neutral10
    public static let OnSurfaceVariant = PaletteTokens.NeutralVariant30
    public static let OnTertiary = PaletteTokens.Tertiary100
    public static let OnTertiaryContainer = PaletteTokens.Tertiary10
    public static let Border = PaletteTokens.NeutralVariant50
    public static let BorderVariant = PaletteTokens.NeutralVariant80
    public static let Primary = PaletteTokens.Primary40
    public static let PrimaryContainer = PaletteTokens.Primary90
    public static let Scrim = PaletteTokens.Neutral0
    public static let Secondary = PaletteTokens.Secondary40
    public static let SecondaryContainer = PaletteTokens.Secondary90
    public static let Surface = PaletteTokens.Neutral99
    public static let SurfaceTint = Primary
    public static let SurfaceVariant = PaletteTokens.NeutralVariant90
    public static let Tertiary = PaletteTokens.Tertiary40
    public static let TertiaryContainer = PaletteTokens.Tertiary90
}
#endif
