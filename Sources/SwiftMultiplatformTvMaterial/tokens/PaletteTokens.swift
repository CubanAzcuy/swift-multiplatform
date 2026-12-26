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

enum PaletteTokens {
    public static let Black = Color(red: 0, green: 0, blue: 0)
    public static let Error0 = Color(red: 0, green: 0, blue: 0)
    public static let Error10 = Color(red: 65, green: 14, blue: 11)
    public static let Error100 = Color(red: 255, green: 255, blue: 255)
    public static let Error20 = Color(red: 96, green: 20, blue: 16)
    public static let Error30 = Color(red: 140, green: 29, blue: 24)
    public static let Error40 = Color(red: 179, green: 38, blue: 30)
    public static let Error50 = Color(red: 220, green: 54, blue: 46)
    public static let Error60 = Color(red: 228, green: 105, blue: 98)
    public static let Error70 = Color(red: 236, green: 146, blue: 142)
    public static let Error80 = Color(red: 242, green: 184, blue: 181)
    public static let Error90 = Color(red: 249, green: 222, blue: 220)
    public static let Error95 = Color(red: 252, green: 238, blue: 238)
    public static let Error99 = Color(red: 255, green: 251, blue: 249)
    public static let Neutral0 = Color(red: 0, green: 0, blue: 0)
    public static let Neutral10 = Color(red: 28, green: 27, blue: 31)
    public static let Neutral100 = Color(red: 255, green: 255, blue: 255)
    public static let Neutral20 = Color(red: 49, green: 48, blue: 51)
    public static let Neutral30 = Color(red: 72, green: 70, blue: 73)
    public static let Neutral40 = Color(red: 96, green: 93, blue: 98)
    public static let Neutral50 = Color(red: 120, green: 117, blue: 121)
    public static let Neutral60 = Color(red: 147, green: 144, blue: 148)
    public static let Neutral70 = Color(red: 174, green: 170, blue: 174)
    public static let Neutral80 = Color(red: 201, green: 197, blue: 202)
    public static let Neutral90 = Color(red: 230, green: 225, blue: 229)
    public static let Neutral95 = Color(red: 244, green: 239, blue: 244)
    public static let Neutral99 = Color(red: 255, green: 251, blue: 254)
    public static let NeutralVariant0 = Color(red: 0, green: 0, blue: 0)
    public static let NeutralVariant10 = Color(red: 29, green: 26, blue: 34)
    public static let NeutralVariant100 = Color(red: 255, green: 255, blue: 255)
    public static let NeutralVariant20 = Color(red: 50, green: 47, blue: 55)
    public static let NeutralVariant30 = Color(red: 73, green: 69, blue: 79)
    public static let NeutralVariant40 = Color(red: 96, green: 93, blue: 102)
    public static let NeutralVariant50 = Color(red: 121, green: 116, blue: 126)
    public static let NeutralVariant60 = Color(red: 147, green: 143, blue: 153)
    public static let NeutralVariant70 = Color(red: 174, green: 169, blue: 180)
    public static let NeutralVariant80 = Color(red: 202, green: 196, blue: 208)
    public static let NeutralVariant90 = Color(red: 231, green: 224, blue: 236)
    public static let NeutralVariant95 = Color(red: 245, green: 238, blue: 250)
    public static let NeutralVariant99 = Color(red: 255, green: 251, blue: 254)
    public static let Primary0 = Color(red: 0, green: 0, blue: 0)
    public static let Primary10 = Color(red: 33, green: 0, blue: 93)
    public static let Primary100 = Color(red: 255, green: 255, blue: 255)
    public static let Primary20 = Color(red: 56, green: 30, blue: 114)
    public static let Primary30 = Color(red: 79, green: 55, blue: 139)
    public static let Primary40 = Color(red: 103, green: 80, blue: 164)
    public static let Primary50 = Color(red: 127, green: 103, blue: 190)
    public static let Primary60 = Color(red: 154, green: 130, blue: 219)
    public static let Primary70 = Color(red: 182, green: 157, blue: 248)
    public static let Primary80 = Color(red: 208, green: 188, blue: 255)
    public static let Primary90 = Color(red: 234, green: 221, blue: 255)
    public static let Primary95 = Color(red: 246, green: 237, blue: 255)
    public static let Primary99 = Color(red: 255, green: 251, blue: 254)
    public static let Secondary0 = Color(red: 0, green: 0, blue: 0)
    public static let Secondary10 = Color(red: 29, green: 25, blue: 43)
    public static let Secondary100 = Color(red: 255, green: 255, blue: 255)
    public static let Secondary20 = Color(red: 51, green: 45, blue: 65)
    public static let Secondary30 = Color(red: 74, green: 68, blue: 88)
    public static let Secondary40 = Color(red: 98, green: 91, blue: 113)
    public static let Secondary50 = Color(red: 122, green: 114, blue: 137)
    public static let Secondary60 = Color(red: 149, green: 141, blue: 165)
    public static let Secondary70 = Color(red: 176, green: 167, blue: 192)
    public static let Secondary80 = Color(red: 204, green: 194, blue: 220)
    public static let Secondary90 = Color(red: 232, green: 222, blue: 248)
    public static let Secondary95 = Color(red: 246, green: 237, blue: 255)
    public static let Secondary99 = Color(red: 255, green: 251, blue: 254)
    public static let Tertiary0 = Color(red: 0, green: 0, blue: 0)
    public static let Tertiary10 = Color(red: 49, green: 17, blue: 29)
    public static let Tertiary100 = Color(red: 255, green: 255, blue: 255)
    public static let Tertiary20 = Color(red: 73, green: 37, blue: 50)
    public static let Tertiary30 = Color(red: 99, green: 59, blue: 72)
    public static let Tertiary40 = Color(red: 125, green: 82, blue: 96)
    public static let Tertiary50 = Color(red: 152, green: 105, blue: 119)
    public static let Tertiary60 = Color(red: 181, green: 131, blue: 146)
    public static let Tertiary70 = Color(red: 210, green: 157, blue: 172)
    public static let Tertiary80 = Color(red: 239, green: 184, blue: 200)
    public static let Tertiary90 = Color(red: 255, green: 216, blue: 228)
    public static let Tertiary95 = Color(red: 255, green: 236, blue: 241)
    public static let Tertiary99 = Color(red: 255, green: 251, blue: 250)
    public static let White = Color(red: 255, green: 255, blue: 255)
}
#endif
