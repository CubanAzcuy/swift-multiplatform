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

// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

struct AndroidClipboardManager: ClipboardManager, Equatable {
    weak var view: ComposeView?
    static func == (a: Self, b: Self) -> Bool { a.view === b.view }        // the root provides a new one each pass: unequal, everything below would run
    func setText(_ text: String) { _ = view?.clipboard(text) }
    func setText(_ annotatedString: AnnotatedString) {
        if annotatedString.spanStyles.isEmpty { setText(annotatedString.text) } else { setClip(ClipboardUtils.toClipEntry(annotatedString)) }
    }
    func getText() -> String? { view?.clipboard(nil) }
    func getAnnotatedText() -> AnnotatedString? { getClip().flatMap(ClipboardUtils.readAnnotatedString) }
    /// Asks for the description only: reading the content is told to the user, and may open a provider.
    func hasText() -> Bool {
        #if os(Android)
        let clipboard = javaActivity().call("getSystemService", .string("clipboard")).object
        return clipboard?.call("getPrimaryClipDescription").object?.call("hasMimeType", .string("text/*")).bool == true
        #else
        return getText()?.isEmpty == false
        #endif
    }
    func getClip() -> ClipEntry? { view?.clip(nil).flatMap(ClipData.init(encoded:)).map(ClipEntry.init) }
    func setClip(_ clipEntry: ClipEntry?) { _ = view?.clip(clipEntry?.clipData.encoded ?? "") }
}
struct AndroidClipboard: Clipboard, Equatable {
    let manager: AndroidClipboardManager
    func getClipEntry() async -> ClipEntry? { manager.getClip() }
    func setClipEntry(_ clipEntry: ClipEntry?) async { manager.setClip(clipEntry) }
}
#endif
