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
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's TransferableContent: what a ReceiveContentListener gets.
public final class TransferableContent {
    public let clipEntry: ClipEntry
    /// What kinds of things it has. A drag knows them before the things themselves.
    public let clipMetadata: ClipMetadata
    /// How it came.
    public let source: Source
    public let platformTransferableContent: PlatformTransferableContent?
    init(clipEntry: ClipEntry, clipMetadata: ClipMetadata, source: Source, platformTransferableContent: PlatformTransferableContent? = nil) {
        self.clipEntry = clipEntry; self.clipMetadata = clipMetadata; self.source = source; self.platformTransferableContent = platformTransferableContent
    }
    public enum Source: Equatable, Sendable, CustomStringConvertible {
        case keyboard, dragAndDrop, clipboard
        public static let Keyboard = Source.keyboard, DragAndDrop = Source.dragAndDrop, Clipboard = Source.clipboard
        public var description: String { switch self { case .keyboard: "Source.Keyboard"; case .dragAndDrop: "Source.DragAndDrop"; case .clipboard: "Source.Clipboard" } }
    }
}
#endif
