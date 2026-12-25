/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift for every platform: weight and style are given to the constructor, the loader takes no Context.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's AndroidFont: a font an app loads itself, with its own TypefaceLoader. Use `Font(androidFont)` in a
/// FontFamily. It works on every platform here.
open class AndroidFont: Hashable {
    public let loadingStrategy: FontLoadingStrategy
    public let typefaceLoader: any TypefaceLoader
    public let variationSettings: FontVariation.Settings
    public let weight: FontWeight
    public let style: FontStyle

    public init(loadingStrategy: FontLoadingStrategy, typefaceLoader: any TypefaceLoader,
                variationSettings: FontVariation.Settings = .Empty, weight: FontWeight = .normal, style: FontStyle = .normal) {
        self.loadingStrategy = loadingStrategy; self.typefaceLoader = typefaceLoader
        self.variationSettings = variationSettings; self.weight = weight; self.style = style
    }

    /// Two fonts with the same identity share one load: override both to make equal descriptions one.
    open func isEqual(_ other: AndroidFont) -> Bool { self === other }
    open func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
    public static func == (a: AndroidFont, b: AndroidFont) -> Bool { a.isEqual(b) }
}

/// Compose's AndroidFont.TypefaceLoader.
public protocol TypefaceLoader {
    /// For Blocking and OptionalLocal fonts.
    func loadBlocking(_ font: AndroidFont) throws -> Typeface?
    /// For Async fonts.
    func awaitLoad(_ font: AndroidFont) async throws -> Typeface?
}
#endif
