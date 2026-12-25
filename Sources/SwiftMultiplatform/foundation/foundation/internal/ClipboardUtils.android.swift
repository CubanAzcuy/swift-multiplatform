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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

enum ClipboardUtils {
    static func readText(_ clipEntry: ClipEntry) -> String? { clipEntry.clipData.items.first?.text }
    static func readAnnotatedString(_ clipEntry: ClipEntry) -> AnnotatedString? {
        clipEntry.clipData.items.first.flatMap { i in i.text.map { AnnotatedString($0, clipSpans: i.spans) } }
    }
    static func toClipEntry(_ annotatedString: AnnotatedString?) -> ClipEntry? {
        guard let annotatedString else { return nil }
        var data = ClipData.newPlainText("plain text", annotatedString.text)
        data.items[0].spans = annotatedString.clipSpans
        return ClipEntry(data)
    }
    static func hasText(_ clipEntry: ClipEntry?) -> Bool { clipEntry?.clipData.description.hasMimeType("text/*") ?? false }
}
#endif
