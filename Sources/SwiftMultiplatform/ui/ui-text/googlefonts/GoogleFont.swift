/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the request is made by Kotlin's Bridge. Only Android has a fonts provider.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's GoogleFont (ui-text-google-fonts): a font of fonts.google.com by name, downloaded by Android's font
/// provider. On other platforms it does not load, and the text keeps its fallback.
public struct GoogleFont: Hashable {
    public let name: String
    public let bestEffort: Bool
    public init(_ name: String, bestEffort: Bool = true) {
        precondition(!name.isEmpty, "name cannot be empty")
        self.name = name; self.bestEffort = bestEffort
    }

    public struct Provider: Hashable {
        let providerAuthority: String
        let providerPackage: String
        let certificates: [[Data]]?
        let certificatesRes: Int
        public init(providerAuthority: String, providerPackage: String, certificates: [[Data]]) {
            self.providerAuthority = providerAuthority; self.providerPackage = providerPackage
            self.certificates = certificates; certificatesRes = 0
        }
        /// `certificates`: an array resource of the app.
        public init(providerAuthority: String, providerPackage: String, certificates: Int) {
            self.providerAuthority = providerAuthority; self.providerPackage = providerPackage
            self.certificates = nil; certificatesRes = certificates
        }
        /// Google Play services, with the certificates this library carries.
        public static let GooglePlayServices = Provider(providerAuthority: "com.google.android.gms.fonts",
                                                        providerPackage: "com.google.android.gms", certificates: 0)
    }
}

public extension Font {
    /// Compose's `Font(googleFont, fontProvider, weight, style, variationSettings)`. Always Async.
    init(googleFont: GoogleFont, fontProvider: GoogleFont.Provider, weight: FontWeight = .normal, style: FontStyle = .normal,
         variationSettings: FontVariation.Settings = .Empty) {
        self.init(GoogleFontImpl(name: googleFont.name, fontProvider: fontProvider, weight: weight, style: style,
                                 // In one order, so that equal requests are one.
                                 variationSettings: FontVariation.Settings(variationSettings.settings.sorted { $0.axisName < $1.axisName }),
                                 bestEffort: googleFont.bestEffort))
    }
    /// Compose's `Font(googleFont, weight, style, variationSettings)`: from Google Play services.
    init(googleFont: GoogleFont, weight: FontWeight = .normal, style: FontStyle = .normal,
         variationSettings: FontVariation.Settings? = nil) {
        self.init(googleFont: googleFont, fontProvider: .GooglePlayServices, weight: weight, style: style,
                  variationSettings: variationSettings ?? FontVariation.Settings(weight: weight, style: style))
    }
}

final class GoogleFontImpl: AndroidFont {
    let name: String
    let fontProvider: GoogleFont.Provider
    let bestEffort: Bool

    init(name: String, fontProvider: GoogleFont.Provider, weight: FontWeight, style: FontStyle,
         variationSettings: FontVariation.Settings, bestEffort: Bool) {
        self.name = name; self.fontProvider = fontProvider; self.bestEffort = bestEffort
        super.init(loadingStrategy: .Async, typefaceLoader: GoogleFontTypefaceLoader(), variationSettings: variationSettings,
                   weight: weight, style: style)
    }

    /// The font provider's query (name is not encoded or quoted per spec).
    var query: String {
        "name=\(name)&weight=\(weight.weight)&italic=\(style == .italic ? 1 : 0)&besteffort=\(bestEffort)"
    }

    override func isEqual(_ other: AndroidFont) -> Bool {
        guard let o = other as? GoogleFontImpl else { return false }
        return name == o.name && fontProvider == o.fontProvider && weight == o.weight && style == o.style
            && bestEffort == o.bestEffort && variationSettings == o.variationSettings
    }
    override func hash(into hasher: inout Hasher) {
        hasher.combine(name); hasher.combine(fontProvider); hasher.combine(weight); hasher.combine(style)
        hasher.combine(bestEffort); hasher.combine(variationSettings)
    }
}

struct GoogleFontTypefaceLoader: TypefaceLoader {
    func loadBlocking(_ font: AndroidFont) throws -> Typeface? {
        throw FontLoadError(font: Font(font), reason: "GoogleFont only supports async loading")
    }
    func awaitLoad(_ font: AndroidFont) async throws -> Typeface? {
        guard let google = font as? GoogleFontImpl else { return nil }
#if os(Android)
        let settings = google.variationSettings.settings.map { "'\($0.axisName)' \($0.value)" }.joined(separator: ", ")
        let certificates = google.fontProvider.certificates?
            .map { $0.map { $0.map { byte in (byte < 16 ? "0" : "") + String(byte, radix: 16) }.joined() }.joined(separator: ",") }.joined(separator: ";") ?? ""
        let fields = [google.fontProvider.providerAuthority, google.fontProvider.providerPackage, google.query,
                      String(google.fontProvider.certificatesRes), certificates, settings].joined(separator: "\t")
        // Kotlin keeps what it got under this name.
        let kept = try await AndroidFontRequests.google(Font(google), fields)
        return Typeface(name: kept)
#else
        throw FontLoadError(font: Font(google), reason: "downloadable fonts need Android's font provider")
#endif
    }
}
#endif
