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
// Modified for SwiftMultiplatform: translated to Swift. ClipEntry and ClipMetadata are in the file of each platform.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's Clipboard: what was copied, on this device. `LocalClipboard` has it.
public protocol Clipboard {
    /// What is on the clipboard now; nil when it is empty.
    func getClipEntry() async -> ClipEntry?
    /// Puts it there; nil empties the clipboard.
    func setClipEntry(_ clipEntry: ClipEntry?) async
}

/// Any ClipboardManager as a Clipboard.
struct ClipboardOfManager: Clipboard {
    let manager: ClipboardManager
    func getClipEntry() async -> ClipEntry? { manager.getClip() }
    func setClipEntry(_ clipEntry: ClipEntry?) async { manager.setClip(clipEntry) }
}
#endif
