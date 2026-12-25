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
// Modified for SwiftMultiplatform: translated to Swift: no coroutine context (createFontFamilyResolver takes the failure callback), one loader, the layouter's cache is cleared when a font arrives.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension FontFamily {
    /// Compose's FontFamily.Resolver: loads the fonts of a family.
    protocol Resolver: AnyObject {
        /// Loads every Async font of the family, so that text made afterwards has them from its first frame.
        func preload(_ fontFamily: FontFamily) async throws
        /// The typeface to draw with now; it changes once an Async font has arrived.
        func resolve(fontFamily: FontFamily?, fontWeight: FontWeight, fontStyle: FontStyle,
                     fontSynthesis: FontSynthesis) -> any ComposeState<Typeface>
    }
}

public extension FontFamily.Resolver {
    func resolve(_ fontFamily: FontFamily? = nil, fontWeight: FontWeight = .normal, fontStyle: FontStyle = .normal,
                 fontSynthesis: FontSynthesis = .All) -> any ComposeState<Typeface> {
        resolve(fontFamily: fontFamily, fontWeight: fontWeight, fontStyle: fontStyle, fontSynthesis: fontSynthesis)
    }
}

/// Compose's createFontFamilyResolver(context, coroutineContext). `onError` stands for the CoroutineExceptionHandler: it
/// hears of an Async font that could not be loaded (the text keeps its fallback).
public func createFontFamilyResolver(onError: ((Error) -> Void)? = nil) -> any FontFamily.Resolver {
    FontFamilyResolverImpl(AndroidFontLoader(), onError: onError)
}

/// Compose's LocalFontFamilyResolver.
public let LocalFontFamilyResolver = staticCompositionLocalOf { FontFamilyResolverImpl.shared as any FontFamily.Resolver }

/// Why a font did not load.
public struct FontLoadError: Error, CustomStringConvertible {
    public let font: Font
    public let reason: String
    public var description: String { "Unable to load font \(font): \(reason)" }
}

final class FontFamilyResolverImpl: FontFamily.Resolver {
    nonisolated(unsafe) static let shared = FontFamilyResolverImpl(AndroidFontLoader())
    let platformFontLoader: any PlatformFontLoader
    private let fontListFontFamilyTypefaceAdapter: FontListFontFamilyTypefaceAdapter
    private let platformFamilyTypefaceAdapter = PlatformFontFamilyTypefaceAdapter()
    private let typefaceRequestCache: TypefaceRequestCache

    init(_ platformFontLoader: any PlatformFontLoader, onError: ((Error) -> Void)? = nil,
         typefaceRequestCache: TypefaceRequestCache = GlobalTypefaceRequestCache,
         asyncTypefaceCache: AsyncTypefaceCache = GlobalAsyncTypefaceCache) {
        self.platformFontLoader = platformFontLoader
        self.typefaceRequestCache = typefaceRequestCache
        fontListFontFamilyTypefaceAdapter = FontListFontFamilyTypefaceAdapter(asyncTypefaceCache, onError: onError)
    }

    func preload(_ fontFamily: FontFamily) async throws {
        try await fontListFontFamilyTypefaceAdapter.preload(fontFamily, platformFontLoader)
    }

    func resolve(fontFamily: FontFamily?, fontWeight: FontWeight, fontStyle: FontStyle,
                 fontSynthesis: FontSynthesis) -> any ComposeState<Typeface> {
        resolve(TypefaceRequest(fontFamily: fontFamily, fontWeight: interceptFontWeight(fontWeight), fontStyle: fontStyle,
                                fontSynthesis: fontSynthesis))
    }

    /// The request as it stands: the weight has already been intercepted.
    func resolve(_ typefaceRequest: TypefaceRequest) -> TypefaceResult {
        typefaceRequestCache.runCached(typefaceRequest) { onAsyncCompletion in
            fontListFontFamilyTypefaceAdapter.resolve(typefaceRequest, platformFontLoader, onAsyncCompletion)
                ?? platformFamilyTypefaceAdapter.resolve(typefaceRequest)
        }
    }

    /// PlatformResolveInterceptor: Android's "Bold text" setting.
    private func interceptFontWeight(_ weight: FontWeight) -> FontWeight {
#if os(Android) || os(Linux)
        return resolvedFontWeight(weight)
#else
        return weight
#endif
    }
}

nonisolated(unsafe) let GlobalTypefaceRequestCache = TypefaceRequestCache()
nonisolated(unsafe) let GlobalAsyncTypefaceCache = AsyncTypefaceCache()

struct TypefaceRequest: Hashable {
    var fontFamily: FontFamily?
    var fontWeight: FontWeight
    var fontStyle: FontStyle
    var fontSynthesis: FontSynthesis
}

/// A typeface, and whether it is still on its way.
class TypefaceResult: ComposeState {
    var value: Typeface { fatalError() }
    var cacheable: Bool { true }

    final class Immutable: TypefaceResult {
        private let typeface: Typeface
        private let keeps: Bool
        init(_ typeface: Typeface, cacheable: Bool = true) { self.typeface = typeface; keeps = cacheable }
        override var value: Typeface { typeface }
        override var cacheable: Bool { keeps }
    }

    final class Async: TypefaceResult {
        let current: AsyncFontListLoader
        init(_ current: AsyncFontListLoader) { self.current = current }
        override var value: Typeface { current.value }
        override var cacheable: Bool { current.cacheable }
    }
}

final class TypefaceRequestCache {
    private var resultCache: [TypefaceRequest: TypefaceResult] = [:]
    var size: Int { resultCache.count }

    func runCached(_ typefaceRequest: TypefaceRequest,
                   _ resolveTypeface: (@escaping (TypefaceResult.Immutable) -> Void) -> TypefaceResult) -> TypefaceResult {
        if let cached = resultCache[typefaceRequest] {
            if cached.cacheable { return cached }
            resultCache[typefaceRequest] = nil
        }
        let current = resolveTypeface { [weak self] final in
            self?.put(typefaceRequest, final.cacheable ? final : nil)
        }
        if resultCache[typefaceRequest] == nil && current.cacheable { put(typefaceRequest, current) }
        return current
    }

    private func put(_ request: TypefaceRequest, _ result: TypefaceResult?) {
        // Few requests are alive at once; an app that makes many starts afresh.
        if resultCache.count >= 64 { resultCache.removeAll() }
        resultCache[request] = result
    }
}

/// What the layout asks of families that need the resolver, and how text learns that a font has arrived.
enum FontLoads {
    /// Set by the first font that is not loaded as before, so that other apps pay one test.
    nonisolated(unsafe) static var used = false
    nonisolated(unsafe) static let generation = mutableStateOf(0)

    /// Read by whoever lays `families` out: it is laid out again when a font arrives.
    static func observe(_ family: FontFamily?, _ spans: [AnnotatedString.Range<SpanStyle>] = []) {
        if family?.needsResolver == true || spans.contains(where: { $0.item.fontFamily?.needsResolver == true }) {
            _ = generation.value
        }
    }

    /// A composable's text is asked of the resolver in LocalFontFamilyResolver first, so that its failure callback hears.
    static func compose(_ text: AnnotatedString, _ style: TextStyle) {
        if style.fontFamily?.needsResolver == true || text.spanStyles.contains(where: { $0.item.fontFamily?.needsResolver == true }) {
            resolve(text, style, with: LocalFontFamilyResolver.current)
        }
    }

    /// Starts the loads of `text`'s families through `resolver`.
    static func resolve(_ text: AnnotatedString, _ style: TextStyle, with resolver: any FontFamily.Resolver) {
        let weight = style.role.weight, slant: FontStyle = style.role.italic ? .italic : .normal
        if let family = style.fontFamily, family.needsResolver {
            _ = resolver.resolve(family, fontWeight: weight, fontStyle: slant).value
        }
        for span in text.spanStyles {
            guard let family = span.item.fontFamily ?? style.fontFamily, family.needsResolver else { continue }
            _ = resolver.resolve(family, fontWeight: span.item.fontWeight ?? weight, fontStyle: span.item.fontStyle ?? slant).value
        }
    }

    /// The face to draw `family` with now, or nil for the platform's default in its place. `weight` has been intercepted.
    static func typeface(_ family: FontFamily, _ weight: FontWeight, italic: Bool) -> Typeface? {
        let t = FontFamilyResolverImpl.shared.resolve(TypefaceRequest(fontFamily: family, fontWeight: weight,
                                                                     fontStyle: italic ? .italic : .normal, fontSynthesis: .All)).value
        return t.face == nil ? nil : t
    }

    static func arrived() {
        TextLayouter.shared.clear()
        generation.value += 1
    }
}

extension FontFamily {
    /// Whether a face of it is loaded other than by name or file while the text is laid out.
    var needsResolver: Bool {
        guard case .faces(let faces) = kind else { return false }
        return faces.contains { $0.needsResolver }
    }
}

extension Font {
    var needsResolver: Bool {
        if case .custom = source { return true }
        return loadingStrategy != .Blocking
    }
}
#endif
