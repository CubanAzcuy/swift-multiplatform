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

/// What Android's keyboard sends with content.
public struct PlatformTransferableContent: Equatable {
    public let linkUri: String?, extras: [String: String]
}

public extension TransferableContent {
    /// Goes through the items; those for which `predicate` is true are used up. Gives back the rest, nil when nothing is left.
    func consume(_ predicate: (ClipData.Item) -> Bool) -> TransferableContent? {
        let clip = clipEntry.clipData, rest = clip.items.filter { !predicate($0) }
        if rest.isEmpty { return nil }
        if rest.count == clip.items.count { return self }
        return TransferableContent(clipEntry: ClipEntry(ClipData(clipMetadata.clipDescription, rest)), clipMetadata: clipMetadata, source: source,
                                   platformTransferableContent: platformTransferableContent)
    }
    /// Whether some of it is of this kind.
    func hasMediaType(_ mediaType: MediaType) -> Bool { clipMetadata.clipDescription.hasMimeType(mediaType.representation) }
}

extension ClipEntry {
    /// The text of all items, a line each; nil when none has any.
    func readPlainText() -> String? {
        let t = clipData.items.compactMap(\.text)
        return t.isEmpty ? nil : t.joined(separator: "\n")
    }
}
#endif
