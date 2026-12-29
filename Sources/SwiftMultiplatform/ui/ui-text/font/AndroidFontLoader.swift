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
// Modified for SwiftMultiplatform: translated to Swift for every platform; Android's loading is asked of Kotlin by name (Bridge.string).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#if os(Linux)
#if canImport(SwiftMultiplatformSkia)
import SwiftMultiplatformSkia
#endif
import Glibc
#endif
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's PlatformFontLoader.
protocol PlatformFontLoader: AnyObject {
    func loadBlocking(_ font: Font) throws -> Typeface?
    @MainActor func awaitLoad(_ font: Font) async throws -> Typeface?
}

final class AndroidFontLoader: PlatformFontLoader {
    func loadBlocking(_ font: Font) throws -> Typeface? {
        if case .custom(let custom) = font.source { return try custom.typefaceLoader.loadBlocking(custom) }
        return exists(font) ? Typeface(own: font) : nil
    }

    @MainActor func awaitLoad(_ font: Font) async throws -> Typeface? {
        if case .custom(let custom) = font.source {
            let loader = UncheckedSendable(custom)
            return try await loader.value.typefaceLoader.awaitLoad(loader.value)
        }
#if os(Android)
        try await AndroidFontRequests.await(font) { id in "font:load:\(id)\t" + font.spec }
        return Typeface(own: font)
#else
        // A file is read away from the main thread; a name is only looked up.
        if case .file(let url) = font.source {
            let found = await Task.detached { isReadableFile(url.path) }.value
            guard found else { return nil }
        }
        return try loadBlocking(font)
#endif
    }

    private func exists(_ font: Font) -> Bool {
#if os(Android)
        return androidString?("font:has:" + font.spec) != nil
#elseif os(Linux)
        if case .file(let url) = font.source { return isReadableFile(url.path) }
        guard case .name(let name) = font.source else { return false }
        #if canImport(SwiftMultiplatformSkia)
        return sc_font_has(name)
        #else
        return true
        #endif
#else
        switch font.source {
        case .name(let name): return !name.hasPrefix(".") && UIFont(name: name, size: 12) != nil
        case .file(let url): return !FontResolver.shared.register(url).isEmpty
        case .resource, .custom: return false
        }
#endif
    }
}

#if os(Android) || os(Linux)
extension Font {
    /// What Kotlin's Bridge knows a face by: its name, file or resource, and the variation settings.
    var spec: String {
        var settings = variationSettings
        let weighted: Bool
        switch source { case .resource, .file: weighted = true; default: weighted = false }
        for axis in densityAxes { settings[axis]? *= TextLayouter.shared.fontScale }
        let name: String
        switch source {
        case .name(let n): name = n
        case .resource(let id): name = "res:\(id)"
        case .file(let url): name = url.path
        case .custom: name = ""
        }
        // PlatformFontVariationSettings: the Bold text setting moves the weight axis of a resource or a file too.
        if androidFontWeightAdjustment != 0, weighted {
            settings["wght"] = min(max((settings["wght"] ?? 400) + CGFloat(androidFontWeightAdjustment), 1), 1000)
        }
        return name + "\t" + settings.sorted { $0.key < $1.key }.map { "'\($0.key)' \($0.value)" }.joined(separator: ", ")
    }
}

/// Fonts Kotlin is loading; it answers through Bridge.fontLoaded.
enum AndroidFontRequests {
    nonisolated(unsafe) private static var waiting: [Int: (font: Font, continuation: CheckedContinuation<Void, Error>)] = [:]
    nonisolated(unsafe) private static var last = 0

    @MainActor static func await(_ font: Font, _ command: (Int) -> String) async throws {
        last += 1
        let id = last
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            waiting[id] = (font, continuation)
            if androidString?(command(id)) == nil { answered(id, "the request was not taken") }
        }
    }

    /// A downloadable font; the name Kotlin keeps it under.
    @MainActor static func google(_ font: Font, _ fields: String) async throws -> String {
        var id = 0
        try await self.await(font) { request in id = request; return "font:google:\(request)\t\(fields)" }
        return "loaded:\(id)"
    }

    /// `failure`: nil when the font is there.
    static func answered(_ id: Int, _ failure: String?) {
        guard let w = waiting.removeValue(forKey: id) else { return }
        if let failure { w.continuation.resume(throwing: FontLoadError(font: w.font, reason: failure)) }
        else { w.continuation.resume() }
    }
}
#endif
#if os(Linux)
/// Without Foundation: its file manager would be all that is needed of it here.
private func isReadableFile(_ path: String) -> Bool { access(path, R_OK) == 0 }
#elseif canImport(UIKit)
private func isReadableFile(_ path: String) -> Bool { FileManager.default.isReadableFile(atPath: path) }
#endif
#endif
