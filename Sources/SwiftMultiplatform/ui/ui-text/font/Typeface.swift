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
// Modified for SwiftMultiplatform: translated to Swift: a final class, the loaded font object itself.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's Typeface: a loaded font, for `FontFamily(typeface)` (Compose's LoadedFontFamily) and for what an app's own
/// TypefaceLoader answers.
public final class Typeface: Hashable {
    public let fontFamily: FontFamily?
    /// The face of a family this was loaded for: its weight and style say what may be synthesized.
    let face: Font?
    /// The name, file or resource the platform draws it from.
    let own: Font?
#if canImport(UIKit)
    let native: CTFont?

    init(fontFamily: FontFamily? = nil, face: Font? = nil, own: Font? = nil, native: CTFont? = nil) {
        self.fontFamily = fontFamily; self.face = face; self.own = own; self.native = native
    }
    /// A font the app made itself; it is drawn at the size the text asks for.
    public convenience init(ctFont: CTFont) { self.init(native: ctFont) }
#else
    /// An android.graphics.Typeface's own weight and slant: it is drawn as it is (Compose's AndroidTypefaceWrapper).
    var asIs: (weight: FontWeight, italic: Bool)?
    init(fontFamily: FontFamily? = nil, face: Font? = nil, own: Font? = nil) {
        self.fontFamily = fontFamily; self.face = face; self.own = own
    }
#endif
    /// A font by name. On Android: a font resource, a file in the assets, a family Android knows, or a typeface the app's
    /// Kotlin registered with `Bridge.registerTypeface`.
    public convenience init(name: String) { self.init(own: Font(name)) }
    /// A font file.
    public convenience init(file: URL, variationSettings: FontVariation.Settings = .Empty) {
        self.init(own: Font(file: file, variationSettings: variationSettings))
    }
    /// An Android font resource (`R.font.…`).
    public convenience init(resId: Int) { self.init(own: Font(resId: resId, variationSettings: .Empty)) }

    /// The same typeface as a face of `font`'s weight and style.
    func of(_ font: Font, _ family: FontFamily?) -> Typeface {
#if canImport(UIKit)
        return Typeface(fontFamily: family, face: font, own: own, native: native)
#else
        let t = Typeface(fontFamily: family, face: font, own: own)
        t.asIs = asIs
        return t
#endif
    }

    public static func == (a: Typeface, b: Typeface) -> Bool {
#if canImport(UIKit)
        if a.native != b.native { return false }
#endif
        return a.face == b.face && a.own == b.own
    }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(face); hasher.combine(own)
#if canImport(UIKit)
        if let native { hasher.combine(CFHash(native)) }
#endif
    }
}
#endif
