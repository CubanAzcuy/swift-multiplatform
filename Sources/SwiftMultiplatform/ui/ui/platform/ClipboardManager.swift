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
// Modified for SwiftMultiplatform: translated to Swift. The text is a String; an AnnotatedString is copied without its styles.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's ClipboardManager: the clipboard's text at once, without waiting. `Clipboard` has everything else.
public protocol ClipboardManager {
    func setText(_ text: String)
    func getText() -> String?
    func hasText() -> Bool
    func getClip() -> ClipEntry?
    func setClip(_ clipEntry: ClipEntry?)
}
public extension ClipboardManager {
    func setText(_ annotatedString: AnnotatedString) { setText(annotatedString.text) }
    func hasText() -> Bool { getText()?.isEmpty == false }
    func getClip() -> ClipEntry? { nil }
    func setClip(_ clipEntry: ClipEntry?) {}
}
#endif
