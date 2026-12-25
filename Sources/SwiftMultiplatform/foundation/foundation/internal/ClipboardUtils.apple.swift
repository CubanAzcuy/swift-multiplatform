/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: Apple's half: the text goes beside its styles, which only our own apps read.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
import UniformTypeIdentifiers

enum ClipboardUtils {
    /// Lines of "start,end,SpanStyle".
    static let spansType = "dev.swiftmultiplatform.span-styles"
    static func data(_ spans: [ClipSpan]) -> Data { Data(spans.map { "\($0.start),\($0.end),\($0.value)" }.joined(separator: "\n").utf8) }
    static func spans(_ data: Data) -> [ClipSpan] {
        String(decoding: data, as: UTF8.self).split(separator: "\n").compactMap { line in
            let p = line.split(separator: ",", maxSplits: 2, omittingEmptySubsequences: false)
            guard p.count == 3, let s = Int(p[0]), let e = Int(p[1]) else { return nil }
            return ClipSpan(start: s, end: e, value: String(p[2]))
        }
    }

    static func readText(_ clipEntry: ClipEntry) async -> String? { await clipEntry.getPlainText() }
    static func readAnnotatedString(_ clipEntry: ClipEntry) async -> AnnotatedString? {
        guard let text = await clipEntry.getPlainText() else { return nil }
        guard clipEntry.itemProviders.count == 1, let p = clipEntry.itemProviders.first, p.hasItemConformingToTypeIdentifier(spansType) else { return AnnotatedString(text) }
        let data = await withCheckedContinuation { (c: CheckedContinuation<Data?, Never>) in
            _ = p.loadDataRepresentation(forTypeIdentifier: spansType) { d, _ in c.resume(returning: d) }
        }
        return AnnotatedString(text, clipSpans: data.map(spans) ?? [])
    }
    static func toClipEntry(_ annotatedString: AnnotatedString?) -> ClipEntry? {
        guard let annotatedString else { return nil }
        let p = NSItemProvider(object: annotatedString.text as NSString)
        if !annotatedString.spanStyles.isEmpty {
            let data = data(annotatedString.clipSpans)
            p.registerDataRepresentation(forTypeIdentifier: spansType, visibility: .all) { done in done(data, nil); return nil }
        }
        return ClipEntry([p])
    }
    static func hasText(_ clipEntry: ClipEntry?) -> Bool { clipEntry?.itemProviders.contains { $0.canLoadObject(ofClass: NSString.self) } ?? false }
}
#endif
