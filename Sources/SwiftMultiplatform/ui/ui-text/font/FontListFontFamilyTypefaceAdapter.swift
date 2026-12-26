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
// Modified for SwiftMultiplatform: translated to Swift: everything on the main thread, loads are tasks; loaded fonts are kept for good.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

final class FontListFontFamilyTypefaceAdapter {
    private let asyncTypefaceCache: AsyncTypefaceCache
    private let onError: ((Error) -> Void)?

    init(_ asyncTypefaceCache: AsyncTypefaceCache = AsyncTypefaceCache(), onError: ((Error) -> Void)? = nil) {
        self.asyncTypefaceCache = asyncTypefaceCache; self.onError = onError
    }

    @MainActor func preload(_ family: FontFamily, _ resourceLoader: any PlatformFontLoader) async throws {
        guard case .faces(let allFonts) = family.kind else { return }
        var asyncStyles: [(FontWeight, FontStyle)] = []
        for f in allFonts where f.loadingStrategy == .Async && !asyncStyles.contains(where: { $0 == (f.weight, f.style) }) {
            asyncStyles.append((f.weight, f.style))
        }
        var asyncLoads: [Font] = []
        for (fontWeight, fontStyle) in asyncStyles {
            let matched = FontMatcher().matchFont(allFonts, fontWeight, fontStyle)
            let (pending, _) = firstImmediatelyAvailable(matched, family, asyncTypefaceCache, resourceLoader)
            if let first = pending?.first, !asyncLoads.contains(first) { asyncLoads.append(first) }
        }
        // All at once, as Compose's preload: a family's faces take the time of the slowest, not of all of them.
        let loads = asyncLoads.map { font -> Task<Void, Error> in
            let asked = UncheckedSendable(font), cache = UncheckedSendable(asyncTypefaceCache), loader = UncheckedSendable(resourceLoader)
            return Task { @MainActor in
                var found: Typeface?
                do { found = try await cache.value.load(asked.value, loader.value) }
                catch { throw error as? FontLoadError ?? FontLoadError(font: asked.value, reason: "\(error)") }
                if found == nil { throw FontLoadError(font: asked.value, reason: "no font") }
            }
        }
        for load in loads { try await load.value }
        if !asyncLoads.isEmpty { FontLoads.arrived() }
    }

    func resolve(_ typefaceRequest: TypefaceRequest, _ platformFontLoader: any PlatformFontLoader,
                 _ onAsyncCompletion: @escaping (TypefaceResult.Immutable) -> Void) -> TypefaceResult? {
        guard let family = typefaceRequest.fontFamily, case .faces(let fonts) = family.kind, !fonts.isEmpty else { return nil }
        let matched = FontMatcher().matchFont(fonts, typefaceRequest.fontWeight, typefaceRequest.fontStyle)
        let (asyncFontsToLoad, typeface) = firstImmediatelyAvailable(matched, family, asyncTypefaceCache, platformFontLoader)
        guard let asyncFontsToLoad else { return TypefaceResult.Immutable(typeface) }
        let asyncLoader = AsyncFontListLoader(asyncFontsToLoad, typeface, family, asyncTypefaceCache, platformFontLoader,
                                              onError: onError, onCompletion: onAsyncCompletion)
        asyncLoader.start()
        return TypefaceResult.Async(asyncLoader)
    }
}

/// The first font of the list that can be drawn now (else a fallback, which has no face), and the Async ones before it
/// that are still to be loaded.
private func firstImmediatelyAvailable(_ fonts: [Font], _ family: FontFamily, _ asyncTypefaceCache: AsyncTypefaceCache,
                                       _ platformFontLoader: any PlatformFontLoader) -> ([Font]?, Typeface) {
    var asyncFontsToLoad: [Font]?
    let fallback = Typeface(fontFamily: family)
    for font in fonts {
        if font.loadingStrategy == .Blocking {
            let result = asyncTypefaceCache.runCachedBlocking(font) { try? platformFontLoader.loadBlocking(font) }
            return (asyncFontsToLoad, result?.of(font, family) ?? fallback)
        } else if font.loadingStrategy == .OptionalLocal {
            if let result = asyncTypefaceCache.runCachedBlocking(font, { try? platformFontLoader.loadBlocking(font) }) {
                return (asyncFontsToLoad, result.of(font, family))
            }
        } else if let cached = asyncTypefaceCache.get(font) {
            // A nil result is a permanent failure: the next one.
            if let result = cached.result { return (asyncFontsToLoad, result.of(font, family)) }
        } else {
            asyncFontsToLoad = (asyncFontsToLoad ?? []) + [font]
        }
    }
    return (asyncFontsToLoad, fallback)
}

/// Compose's AsyncFontListLoader: the fallback until the first of the fonts that loads.
final class AsyncFontListLoader {
    private let fontList: [Font]
    private let family: FontFamily
    private let asyncTypefaceCache: AsyncTypefaceCache
    private let platformFontLoader: any PlatformFontLoader
    private let onError: ((Error) -> Void)?
    private let onCompletion: (TypefaceResult.Immutable) -> Void
    private let state: MutableState<Typeface>
    var value: Typeface { state.value }
    var cacheable = true

    init(_ fontList: [Font], _ initialType: Typeface, _ family: FontFamily, _ asyncTypefaceCache: AsyncTypefaceCache,
         _ platformFontLoader: any PlatformFontLoader, onError: ((Error) -> Void)?,
         onCompletion: @escaping (TypefaceResult.Immutable) -> Void) {
        self.fontList = fontList; self.family = family; self.asyncTypefaceCache = asyncTypefaceCache
        self.platformFontLoader = platformFontLoader; self.onError = onError; self.onCompletion = onCompletion
        state = mutableStateOf(initialType)
    }

    func start() {
        let loader = UncheckedSendable(self)
        Task { @MainActor in await loader.value.load() }
    }

    @MainActor private func load() async {
        var arrived = false
        for font in fontList where font.loadingStrategy == .Async {
            do {
                if let typeface = try await asyncTypefaceCache.load(font, platformFontLoader) {
                    state.value = typeface.of(font, family)
                    arrived = true
                    break
                }
                onError?(FontLoadError(font: font, reason: "no font"))
            } catch {
                onError?(error as? FontLoadError ?? FontLoadError(font: font, reason: "\(error)"))
            }
        }
        cacheable = false
        onCompletion(TypefaceResult.Immutable(state.value))
        if arrived { FontLoads.arrived() }
    }
}

/// Hands a main thread object to a main actor task.
struct UncheckedSendable<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}

final class AsyncTypefaceCache {
    /// A nil result is a permanent failure.
    struct AsyncTypefaceResult { var result: Typeface? }
    private var results: [Font: AsyncTypefaceResult] = [:]
    private var waiting: [Font: [CheckedContinuation<UncheckedSendable<Result<Typeface?, Error>>, Never>]] = [:]

    func put(_ font: Font, _ result: Typeface?) { results[font] = AsyncTypefaceResult(result: result) }
    func get(_ font: Font) -> AsyncTypefaceResult? { results[font] }

    func runCachedBlocking(_ font: Font, _ block: () -> Typeface?) -> Typeface? {
        if let prior = results[font] { return prior.result }
        let result = block()
        put(font, result)
        return result
    }

    /// Compose's runCached with its timeout: one load of a font at a time, shared by all who ask.
    @MainActor func load(_ font: Font, _ platformFontLoader: any PlatformFontLoader) async throws -> Typeface? {
        if let prior = results[font] { return prior.result }
        let outcome = await withCheckedContinuation { continuation in
            if waiting[font] != nil { waiting[font]!.append(continuation); return }
            waiting[font] = [continuation]
            let cache = UncheckedSendable(self), asked = UncheckedSendable(font), loader = UncheckedSendable(platformFontLoader)
            let timeout = Task { @MainActor in
                try await Task.sleep(nanoseconds: UInt64(Font.MaximumAsyncTimeoutMillis) * 1_000_000)
                cache.value.finish(asked.value, .failure(FontLoadError(font: asked.value, reason: "timed out")))
            }
            Task { @MainActor in
                let result: Result<Typeface?, Error>
                do { result = .success(try await loader.value.awaitLoad(asked.value)) } catch { result = .failure(error) }
                timeout.cancel()
                cache.value.finish(asked.value, result)
            }
        }
        return try outcome.value.get()
    }

    private func finish(_ font: Font, _ outcome: Result<Typeface?, Error>) {
        guard let all = waiting.removeValue(forKey: font) else { return }
        results[font] = AsyncTypefaceResult(result: (try? outcome.get()) ?? nil)
        for c in all { c.resume(returning: UncheckedSendable(outcome)) }
    }
}
#endif
