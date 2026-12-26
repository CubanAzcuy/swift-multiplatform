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

enum ColorDarkTokens {
    public static let Background = PaletteTokens.Neutral10
    public static let Error = PaletteTokens.Error80
    public static let ErrorContainer = PaletteTokens.Error30
    public static let InverseOnSurface = PaletteTokens.Neutral20
    public static let InversePrimary = PaletteTokens.Primary40
    public static let InverseSurface = PaletteTokens.Neutral90
    public static let OnBackground = PaletteTokens.Neutral90
    public static let OnError = PaletteTokens.Error20
    public static let OnErrorContainer = PaletteTokens.Error90
    public static let OnPrimary = PaletteTokens.Primary20
    public static let OnPrimaryContainer = PaletteTokens.Primary90
    public static let OnSecondary = PaletteTokens.Secondary20
    public static let OnSecondaryContainer = PaletteTokens.Secondary90
    public static let OnSurface = PaletteTokens.Neutral90
    public static let OnSurfaceVariant = PaletteTokens.NeutralVariant80
    public static let OnTertiary = PaletteTokens.Tertiary20
    public static let OnTertiaryContainer = PaletteTokens.Tertiary90
    public static let Border = PaletteTokens.NeutralVariant60
    public static let BorderVariant = PaletteTokens.NeutralVariant30
    public static let Primary = PaletteTokens.Primary80
    public static let PrimaryContainer = PaletteTokens.Primary30
    public static let Scrim = PaletteTokens.Neutral0
    public static let Secondary = PaletteTokens.Secondary80
    public static let SecondaryContainer = PaletteTokens.Secondary30
    public static let Surface = PaletteTokens.Neutral10
    public static let SurfaceTint = Primary
    public static let SurfaceVariant = PaletteTokens.NeutralVariant30
    public static let Tertiary = PaletteTokens.Tertiary80
    public static let TertiaryContainer = PaletteTokens.Tertiary30
}
#endif
