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

@usableFromInline enum ColorDarkTokens {
    @usableFromInline static let Background = PaletteTokens.Neutral10
    @usableFromInline static let Error = PaletteTokens.Error80
    @usableFromInline static let ErrorContainer = PaletteTokens.Error30
    @usableFromInline static let InverseOnSurface = PaletteTokens.Neutral20
    @usableFromInline static let InversePrimary = PaletteTokens.Primary40
    @usableFromInline static let InverseSurface = PaletteTokens.Neutral90
    @usableFromInline static let OnBackground = PaletteTokens.Neutral90
    @usableFromInline static let OnError = PaletteTokens.Error20
    @usableFromInline static let OnErrorContainer = PaletteTokens.Error90
    @usableFromInline static let OnPrimary = PaletteTokens.Primary20
    @usableFromInline static let OnPrimaryContainer = PaletteTokens.Primary90
    @usableFromInline static let OnSecondary = PaletteTokens.Secondary20
    @usableFromInline static let OnSecondaryContainer = PaletteTokens.Secondary90
    @usableFromInline static let OnSurface = PaletteTokens.Neutral90
    @usableFromInline static let OnSurfaceVariant = PaletteTokens.NeutralVariant80
    @usableFromInline static let OnTertiary = PaletteTokens.Tertiary20
    @usableFromInline static let OnTertiaryContainer = PaletteTokens.Tertiary90
    @usableFromInline static let Border = PaletteTokens.NeutralVariant60
    @usableFromInline static let BorderVariant = PaletteTokens.NeutralVariant30
    @usableFromInline static let Primary = PaletteTokens.Primary80
    @usableFromInline static let PrimaryContainer = PaletteTokens.Primary30
    @usableFromInline static let Scrim = PaletteTokens.Neutral0
    @usableFromInline static let Secondary = PaletteTokens.Secondary80
    @usableFromInline static let SecondaryContainer = PaletteTokens.Secondary30
    @usableFromInline static let Surface = PaletteTokens.Neutral10
    @usableFromInline static let SurfaceTint = Primary
    @usableFromInline static let SurfaceVariant = PaletteTokens.NeutralVariant30
    @usableFromInline static let Tertiary = PaletteTokens.Tertiary80
    @usableFromInline static let TertiaryContainer = PaletteTokens.Tertiary30
}
#endif
