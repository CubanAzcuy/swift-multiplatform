/*
 * Copyright 2024 The Android Open Source Project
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
import SwiftMultiplatformFoundation
import SwiftMultiplatform

/// The tones of the five colours a scheme is made of. The baseline's unspecified tones are clear.
struct TonalPalette {
    let neutral100, neutral99, neutral98, neutral96, neutral95, neutral94, neutral92, neutral90, neutral87, neutral80, neutral70, neutral60, neutral50, neutral40, neutral30, neutral24, neutral22, neutral20, neutral17, neutral12, neutral10, neutral6, neutral4, neutral0: Color
    let neutralVariant100, neutralVariant99, neutralVariant98, neutralVariant96, neutralVariant95, neutralVariant94, neutralVariant92, neutralVariant90, neutralVariant87, neutralVariant80, neutralVariant70, neutralVariant60, neutralVariant50, neutralVariant40, neutralVariant30, neutralVariant24, neutralVariant22, neutralVariant20, neutralVariant17, neutralVariant12, neutralVariant10, neutralVariant6, neutralVariant4, neutralVariant0: Color
    let primary100, primary99, primary95, primary90, primary80, primary70, primary60, primary50, primary40, primary30, primary20, primary10, primary0: Color
    let secondary100, secondary99, secondary95, secondary90, secondary80, secondary70, secondary60, secondary50, secondary40, secondary30, secondary20, secondary10, secondary0: Color
    let tertiary100, tertiary99, tertiary95, tertiary90, tertiary80, tertiary70, tertiary60, tertiary50, tertiary40, tertiary30, tertiary20, tertiary10, tertiary0: Color
}

let BaselineTonalPalette = TonalPalette(
    neutral100: PaletteTokens.neutral100, neutral99: PaletteTokens.neutral99, neutral98: PaletteTokens.neutral98, neutral96: PaletteTokens.neutral96, neutral95: PaletteTokens.neutral95, neutral94: PaletteTokens.neutral94, neutral92: PaletteTokens.neutral92, neutral90: PaletteTokens.neutral90, neutral87: PaletteTokens.neutral87, neutral80: PaletteTokens.neutral80, neutral70: PaletteTokens.neutral70, neutral60: PaletteTokens.neutral60, neutral50: PaletteTokens.neutral50, neutral40: PaletteTokens.neutral40, neutral30: PaletteTokens.neutral30, neutral24: PaletteTokens.neutral24, neutral22: PaletteTokens.neutral22, neutral20: PaletteTokens.neutral20, neutral17: PaletteTokens.neutral17, neutral12: PaletteTokens.neutral12, neutral10: PaletteTokens.neutral10, neutral6: PaletteTokens.neutral6, neutral4: PaletteTokens.neutral4, neutral0: PaletteTokens.neutral0,
    neutralVariant100: PaletteTokens.neutralVariant100, neutralVariant99: PaletteTokens.neutralVariant99, neutralVariant98: .clear, neutralVariant96: .clear, neutralVariant95: PaletteTokens.neutralVariant95, neutralVariant94: .clear, neutralVariant92: .clear, neutralVariant90: PaletteTokens.neutralVariant90, neutralVariant87: .clear, neutralVariant80: PaletteTokens.neutralVariant80, neutralVariant70: PaletteTokens.neutralVariant70, neutralVariant60: PaletteTokens.neutralVariant60, neutralVariant50: PaletteTokens.neutralVariant50, neutralVariant40: PaletteTokens.neutralVariant40, neutralVariant30: PaletteTokens.neutralVariant30, neutralVariant24: .clear, neutralVariant22: .clear, neutralVariant20: PaletteTokens.neutralVariant20, neutralVariant17: .clear, neutralVariant12: .clear, neutralVariant10: PaletteTokens.neutralVariant10, neutralVariant6: .clear, neutralVariant4: .clear, neutralVariant0: PaletteTokens.neutralVariant0,
    primary100: PaletteTokens.primary100, primary99: PaletteTokens.primary99, primary95: PaletteTokens.primary95, primary90: PaletteTokens.primary90, primary80: PaletteTokens.primary80, primary70: PaletteTokens.primary70, primary60: PaletteTokens.primary60, primary50: PaletteTokens.primary50, primary40: PaletteTokens.primary40, primary30: PaletteTokens.primary30, primary20: PaletteTokens.primary20, primary10: PaletteTokens.primary10, primary0: PaletteTokens.primary0,
    secondary100: PaletteTokens.secondary100, secondary99: PaletteTokens.secondary99, secondary95: PaletteTokens.secondary95, secondary90: PaletteTokens.secondary90, secondary80: PaletteTokens.secondary80, secondary70: PaletteTokens.secondary70, secondary60: PaletteTokens.secondary60, secondary50: PaletteTokens.secondary50, secondary40: PaletteTokens.secondary40, secondary30: PaletteTokens.secondary30, secondary20: PaletteTokens.secondary20, secondary10: PaletteTokens.secondary10, secondary0: PaletteTokens.secondary0,
    tertiary100: PaletteTokens.tertiary100, tertiary99: PaletteTokens.tertiary99, tertiary95: PaletteTokens.tertiary95, tertiary90: PaletteTokens.tertiary90, tertiary80: PaletteTokens.tertiary80, tertiary70: PaletteTokens.tertiary70, tertiary60: PaletteTokens.tertiary60, tertiary50: PaletteTokens.tertiary50, tertiary40: PaletteTokens.tertiary40, tertiary30: PaletteTokens.tertiary30, tertiary20: PaletteTokens.tertiary20, tertiary10: PaletteTokens.tertiary10, tertiary0: PaletteTokens.tertiary0)
#endif
