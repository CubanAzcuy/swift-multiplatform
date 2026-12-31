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

@usableFromInline enum PaletteTokens {
    @usableFromInline static let Black = Color(red: 0, green: 0, blue: 0)
    @usableFromInline static let Error0 = Color(red: 0, green: 0, blue: 0)
    @usableFromInline static let Error10 = Color(red: 65, green: 14, blue: 11)
    @usableFromInline static let Error100 = Color(red: 255, green: 255, blue: 255)
    @usableFromInline static let Error20 = Color(red: 96, green: 20, blue: 16)
    @usableFromInline static let Error30 = Color(red: 140, green: 29, blue: 24)
    @usableFromInline static let Error40 = Color(red: 179, green: 38, blue: 30)
    @usableFromInline static let Error50 = Color(red: 220, green: 54, blue: 46)
    @usableFromInline static let Error60 = Color(red: 228, green: 105, blue: 98)
    @usableFromInline static let Error70 = Color(red: 236, green: 146, blue: 142)
    @usableFromInline static let Error80 = Color(red: 242, green: 184, blue: 181)
    @usableFromInline static let Error90 = Color(red: 249, green: 222, blue: 220)
    @usableFromInline static let Error95 = Color(red: 252, green: 238, blue: 238)
    @usableFromInline static let Error99 = Color(red: 255, green: 251, blue: 249)
    @usableFromInline static let Neutral0 = Color(red: 0, green: 0, blue: 0)
    @usableFromInline static let Neutral10 = Color(red: 28, green: 27, blue: 31)
    @usableFromInline static let Neutral100 = Color(red: 255, green: 255, blue: 255)
    @usableFromInline static let Neutral20 = Color(red: 49, green: 48, blue: 51)
    @usableFromInline static let Neutral30 = Color(red: 72, green: 70, blue: 73)
    @usableFromInline static let Neutral40 = Color(red: 96, green: 93, blue: 98)
    @usableFromInline static let Neutral50 = Color(red: 120, green: 117, blue: 121)
    @usableFromInline static let Neutral60 = Color(red: 147, green: 144, blue: 148)
    @usableFromInline static let Neutral70 = Color(red: 174, green: 170, blue: 174)
    @usableFromInline static let Neutral80 = Color(red: 201, green: 197, blue: 202)
    @usableFromInline static let Neutral90 = Color(red: 230, green: 225, blue: 229)
    @usableFromInline static let Neutral95 = Color(red: 244, green: 239, blue: 244)
    @usableFromInline static let Neutral99 = Color(red: 255, green: 251, blue: 254)
    @usableFromInline static let NeutralVariant0 = Color(red: 0, green: 0, blue: 0)
    @usableFromInline static let NeutralVariant10 = Color(red: 29, green: 26, blue: 34)
    @usableFromInline static let NeutralVariant100 = Color(red: 255, green: 255, blue: 255)
    @usableFromInline static let NeutralVariant20 = Color(red: 50, green: 47, blue: 55)
    @usableFromInline static let NeutralVariant30 = Color(red: 73, green: 69, blue: 79)
    @usableFromInline static let NeutralVariant40 = Color(red: 96, green: 93, blue: 102)
    @usableFromInline static let NeutralVariant50 = Color(red: 121, green: 116, blue: 126)
    @usableFromInline static let NeutralVariant60 = Color(red: 147, green: 143, blue: 153)
    @usableFromInline static let NeutralVariant70 = Color(red: 174, green: 169, blue: 180)
    @usableFromInline static let NeutralVariant80 = Color(red: 202, green: 196, blue: 208)
    @usableFromInline static let NeutralVariant90 = Color(red: 231, green: 224, blue: 236)
    @usableFromInline static let NeutralVariant95 = Color(red: 245, green: 238, blue: 250)
    @usableFromInline static let NeutralVariant99 = Color(red: 255, green: 251, blue: 254)
    @usableFromInline static let Primary0 = Color(red: 0, green: 0, blue: 0)
    @usableFromInline static let Primary10 = Color(red: 33, green: 0, blue: 93)
    @usableFromInline static let Primary100 = Color(red: 255, green: 255, blue: 255)
    @usableFromInline static let Primary20 = Color(red: 56, green: 30, blue: 114)
    @usableFromInline static let Primary30 = Color(red: 79, green: 55, blue: 139)
    @usableFromInline static let Primary40 = Color(red: 103, green: 80, blue: 164)
    @usableFromInline static let Primary50 = Color(red: 127, green: 103, blue: 190)
    @usableFromInline static let Primary60 = Color(red: 154, green: 130, blue: 219)
    @usableFromInline static let Primary70 = Color(red: 182, green: 157, blue: 248)
    @usableFromInline static let Primary80 = Color(red: 208, green: 188, blue: 255)
    @usableFromInline static let Primary90 = Color(red: 234, green: 221, blue: 255)
    @usableFromInline static let Primary95 = Color(red: 246, green: 237, blue: 255)
    @usableFromInline static let Primary99 = Color(red: 255, green: 251, blue: 254)
    @usableFromInline static let Secondary0 = Color(red: 0, green: 0, blue: 0)
    @usableFromInline static let Secondary10 = Color(red: 29, green: 25, blue: 43)
    @usableFromInline static let Secondary100 = Color(red: 255, green: 255, blue: 255)
    @usableFromInline static let Secondary20 = Color(red: 51, green: 45, blue: 65)
    @usableFromInline static let Secondary30 = Color(red: 74, green: 68, blue: 88)
    @usableFromInline static let Secondary40 = Color(red: 98, green: 91, blue: 113)
    @usableFromInline static let Secondary50 = Color(red: 122, green: 114, blue: 137)
    @usableFromInline static let Secondary60 = Color(red: 149, green: 141, blue: 165)
    @usableFromInline static let Secondary70 = Color(red: 176, green: 167, blue: 192)
    @usableFromInline static let Secondary80 = Color(red: 204, green: 194, blue: 220)
    @usableFromInline static let Secondary90 = Color(red: 232, green: 222, blue: 248)
    @usableFromInline static let Secondary95 = Color(red: 246, green: 237, blue: 255)
    @usableFromInline static let Secondary99 = Color(red: 255, green: 251, blue: 254)
    @usableFromInline static let Tertiary0 = Color(red: 0, green: 0, blue: 0)
    @usableFromInline static let Tertiary10 = Color(red: 49, green: 17, blue: 29)
    @usableFromInline static let Tertiary100 = Color(red: 255, green: 255, blue: 255)
    @usableFromInline static let Tertiary20 = Color(red: 73, green: 37, blue: 50)
    @usableFromInline static let Tertiary30 = Color(red: 99, green: 59, blue: 72)
    @usableFromInline static let Tertiary40 = Color(red: 125, green: 82, blue: 96)
    @usableFromInline static let Tertiary50 = Color(red: 152, green: 105, blue: 119)
    @usableFromInline static let Tertiary60 = Color(red: 181, green: 131, blue: 146)
    @usableFromInline static let Tertiary70 = Color(red: 210, green: 157, blue: 172)
    @usableFromInline static let Tertiary80 = Color(red: 239, green: 184, blue: 200)
    @usableFromInline static let Tertiary90 = Color(red: 255, green: 216, blue: 228)
    @usableFromInline static let Tertiary95 = Color(red: 255, green: 236, blue: 241)
    @usableFromInline static let Tertiary99 = Color(red: 255, green: 251, blue: 250)
    @usableFromInline static let White = Color(red: 255, green: 255, blue: 255)
}
#endif
