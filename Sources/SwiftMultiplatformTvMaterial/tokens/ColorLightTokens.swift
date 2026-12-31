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

@usableFromInline enum ColorLightTokens {
    @usableFromInline static let Background = PaletteTokens.Neutral99
    @usableFromInline static let Error = PaletteTokens.Error40
    @usableFromInline static let ErrorContainer = PaletteTokens.Error90
    @usableFromInline static let InverseOnSurface = PaletteTokens.Neutral95
    @usableFromInline static let InversePrimary = PaletteTokens.Primary80
    @usableFromInline static let InverseSurface = PaletteTokens.Neutral20
    @usableFromInline static let OnBackground = PaletteTokens.Neutral10
    @usableFromInline static let OnError = PaletteTokens.Error100
    @usableFromInline static let OnErrorContainer = PaletteTokens.Error10
    @usableFromInline static let OnPrimary = PaletteTokens.Primary100
    @usableFromInline static let OnPrimaryContainer = PaletteTokens.Primary10
    @usableFromInline static let OnSecondary = PaletteTokens.Secondary100
    @usableFromInline static let OnSecondaryContainer = PaletteTokens.Secondary10
    @usableFromInline static let OnSurface = PaletteTokens.Neutral10
    @usableFromInline static let OnSurfaceVariant = PaletteTokens.NeutralVariant30
    @usableFromInline static let OnTertiary = PaletteTokens.Tertiary100
    @usableFromInline static let OnTertiaryContainer = PaletteTokens.Tertiary10
    @usableFromInline static let Border = PaletteTokens.NeutralVariant50
    @usableFromInline static let BorderVariant = PaletteTokens.NeutralVariant80
    @usableFromInline static let Primary = PaletteTokens.Primary40
    @usableFromInline static let PrimaryContainer = PaletteTokens.Primary90
    @usableFromInline static let Scrim = PaletteTokens.Neutral0
    @usableFromInline static let Secondary = PaletteTokens.Secondary40
    @usableFromInline static let SecondaryContainer = PaletteTokens.Secondary90
    @usableFromInline static let Surface = PaletteTokens.Neutral99
    @usableFromInline static let SurfaceTint = Primary
    @usableFromInline static let SurfaceVariant = PaletteTokens.NeutralVariant90
    @usableFromInline static let Tertiary = PaletteTokens.Tertiary40
    @usableFromInline static let TertiaryContainer = PaletteTokens.Tertiary90
}
#endif
