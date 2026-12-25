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
// Modified for SwiftMultiplatform: translated to Swift, with Android's ClipData and ClipDescription as values (an item's Intent isn't kept).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Android's ClipDescription: what kinds of things a clip has.
public struct ClipDescription: Equatable, Sendable {
    public var label: String, mimeTypes: [String]
    public init(label: String, mimeTypes: [String]) { self.label = label; self.mimeTypes = mimeTypes }
    /// `mimeType` can be a pattern: "text/*".
    public func hasMimeType(_ mimeType: String) -> Bool { mimeTypes.contains { Self.compareMimeTypes($0, mimeType) } }
    static func compareMimeTypes(_ concrete: String, _ desired: String) -> Bool {
        if desired == "*/*" { return true }
        guard let slash = desired.firstIndex(of: "/") else { return concrete == desired }
        return desired[slash...] == "/*" ? concrete.hasPrefix(desired[...slash]) : concrete == desired
    }
}

/// Android's ClipData: things copied, or dragged.
public struct ClipData: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public var text: String?, htmlText: String?, uri: String?
        /// An Intent, as Android's `Intent.toUri(Intent.URI_INTENT_SCHEME)` writes it; extras that have no such form are lost.
        public var intent: String?
        /// The styles of `text` (Android has them as spans in it).
        var spans: [ClipSpan] = []
        public init(text: String? = nil, htmlText: String? = nil, uri: String? = nil, intent: String? = nil) { self.text = text; self.htmlText = htmlText; self.uri = uri; self.intent = intent }
    }
    public var description: ClipDescription, items: [Item]
    public init(_ description: ClipDescription, _ items: [Item]) { self.description = description; self.items = items }
    public static func newPlainText(_ label: String, _ text: String) -> ClipData { ClipData(.init(label: label, mimeTypes: ["text/plain"]), [Item(text: text)]) }
    public static func newHtmlText(_ label: String, _ text: String, _ htmlText: String) -> ClipData {
        ClipData(.init(label: label, mimeTypes: ["text/html"]), [Item(text: text, htmlText: htmlText)])
    }
    /// A `content:` URI with its kind; Android itself says "text/uri-list" for every other.
    public static func newUri(_ label: String, _ uri: String, mimeType: String? = nil) -> ClipData {
        ClipData(.init(label: label, mimeTypes: (mimeType.map { [$0] } ?? []) + ["text/uri-list"]), [Item(uri: uri)])
    }
    public static func newIntent(_ label: String, _ intent: String) -> ClipData {
        ClipData(.init(label: label, mimeTypes: ["text/vnd.android.intent"]), [Item(intent: intent)])
    }
    public static func newRawUri(_ label: String, _ uri: String) -> ClipData { ClipData(.init(label: label, mimeTypes: ["text/uri-list"]), [Item(uri: uri)]) }
    public func toClipEntry() -> ClipEntry { ClipEntry(self) }
}

/// Compose's ClipEntry: what is on the clipboard.
public final class ClipEntry {
    public let clipData: ClipData
    public init(_ clipData: ClipData) { self.clipData = clipData }
    public var clipMetadata: ClipMetadata { ClipMetadata(clipData.description) }
    /// Plain text: the same call works on every platform.
    public static func withPlainText(_ text: String) -> ClipEntry { ClipEntry(.newPlainText("plain text", text)) }
    public func getPlainText() async -> String? { readPlainText() }
}
/// Compose's ClipMetadata: what kinds of things a ClipEntry has.
public final class ClipMetadata {
    public let clipDescription: ClipDescription
    public init(_ clipDescription: ClipDescription) { self.clipDescription = clipDescription }
}

extension ClipData {
    // As one string for Kotlin (ClipDatas.android.kt): label, kinds and items apart by 1D, their parts by 1F, items by 1E.
    // Each part of an item begins with what it is.
    var encoded: String {
        func plain(_ s: String) -> String { String(String.UnicodeScalarView(s.unicodeScalars.filter { !(0x1D...0x1F).contains($0.value) })) }
        let list = items.map { i in ([i.text.map { "T" + plain($0) }, i.htmlText.map { "H" + plain($0) }, i.uri.map { "U" + plain($0) }, i.intent.map { "I" + plain($0) }].compactMap { $0 } + i.spans.map { "S\($0.start),\($0.end),\($0.value)" }).joined(separator: "\u{1F}") }
        return [plain(description.label), description.mimeTypes.joined(separator: "\u{1F}"), list.joined(separator: "\u{1E}")].joined(separator: "\u{1D}")
    }
    init?(encoded: String) {
        let p = encoded.unicodeScalars.split(separator: "\u{1D}", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
        guard p.count == 3 else { return nil }
        description = ClipDescription(label: p[0], mimeTypes: p[1].unicodeScalars.split(separator: "\u{1F}").map(String.init))
        items = p[2].isEmpty ? [] : p[2].unicodeScalars.split(separator: "\u{1E}", omittingEmptySubsequences: false).map { item in
            var i = Item()
            for part in item.split(separator: "\u{1F}") {
                let s = String(part.dropFirst())
                switch part.first { case "T": i.text = s; case "H": i.htmlText = s; case "U": i.uri = s; case "I": i.intent = s
                case "S":
                    let p = s.split(separator: ",", maxSplits: 2, omittingEmptySubsequences: false)
                    if p.count == 3, let from = Int(p[0]), let to = Int(p[1]) { i.spans.append(ClipSpan(start: from, end: to, value: String(p[2]))) }
                default: break }
            }
            return i
        }
    }
}
#endif
