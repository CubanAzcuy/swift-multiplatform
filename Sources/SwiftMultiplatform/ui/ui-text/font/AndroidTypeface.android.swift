/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift: an android.graphics.Typeface comes as a JavaObject; Kotlin keeps it under a name (AndroidTypefaceWrapper is our Typeface itself).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android)
public extension Typeface {
    /// Compose's `Typeface(typeface)` (and AndroidTypefaceWrapper): an android.graphics.Typeface the app made, drawn as it is whatever
    /// weight or slant the text asks for. nil when the object is something else. Kotlin keeps the typeface from then on.
    convenience init?(_ typeface: JavaObject) {
        let words = JavaObject.call("dev.swiftmultiplatform.Bridge", "keepTypeface", .object(typeface)).string?.split(separator: "\t").map(String.init) ?? []
        guard words.count == 3, let weight = Int(words[1]) else { return nil }
        self.init(own: Font(words[0]))
        asIs = (FontWeight(weight), words[2] == "1")
    }
}
public extension FontFamily {
    /// Compose's `FontFamily(typeface)` of an android.graphics.Typeface.
    init?(_ typeface: JavaObject) {
        guard let t = Typeface(typeface) else { return nil }
        self.init(t)
    }
}
#endif
#endif
