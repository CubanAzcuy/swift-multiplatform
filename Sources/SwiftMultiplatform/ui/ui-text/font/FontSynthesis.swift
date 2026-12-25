/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. synthesizeTypeface answers the weight and slant to draw a face with.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Which of bold and italic may be made up where a font family has no such face.
public struct FontSynthesis: Hashable, CustomStringConvertible {
    public let value: Int
    private init(_ value: Int) { self.value = value }
    public static let None = FontSynthesis(0)
    public static let Weight = FontSynthesis(0x1)
    public static let Style = FontSynthesis(0x2)
    public static let All = FontSynthesis(0xffff)
    public static func valueOf(_ value: Int) -> FontSynthesis {
        precondition(value == 0 || value == 0x1 || value == 0x2 || value == 0xffff, "The given value=\(value) is not recognized by FontSynthesis.")
        return FontSynthesis(value)
    }
    public var description: String { self == .None ? "None" : self == .Weight ? "Weight" : self == .Style ? "Style" : self == .All ? "All" : "Invalid" }
    var isWeightOn: Bool { value & 0x1 != 0 }
    var isStyleOn: Bool { value & 0x2 != 0 }

    /// Bold is made up only for a request of 600 and above from a face below it.
    func synthesizesWeight(_ font: Font, _ requested: FontWeight) -> Bool {
        isWeightOn && font.weight != requested && requested.weight >= 600 && font.weight.weight < 600
    }
    func synthesizesStyle(_ font: Font, _ requested: FontStyle) -> Bool { isStyleOn && requested != font.style }
    /// The weight and slant to draw the face `font` with when these were asked for (FontSynthesis.android.kt).
    func synthesizeTypeface(_ font: Font, _ requestedWeight: FontWeight, _ requestedStyle: FontStyle) -> (weight: FontWeight, italic: Bool) {
        (synthesizesWeight(font, requestedWeight) ? requestedWeight : font.weight,
         (synthesizesStyle(font, requestedStyle) ? requestedStyle : font.style) == .italic)
    }
}
#endif
