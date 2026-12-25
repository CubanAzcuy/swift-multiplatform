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
// Modified for SwiftMultiplatform: Apple's half: the items are NSItemProviders, whose kinds are uniform type identifiers.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime

import UniformTypeIdentifiers

/// Nothing more comes with content here.
public struct PlatformTransferableContent: Equatable {}

public extension TransferableContent {
    /// Goes through the items; those for which `predicate` is true are used up. Gives back the rest, nil when nothing is left.
    func consume(_ predicate: (NSItemProvider) -> Bool) -> TransferableContent? {
        let all = clipEntry.itemProviders, rest = all.filter { !predicate($0) }
        if rest.isEmpty { return nil }
        if rest.count == all.count { return self }
        return TransferableContent(clipEntry: ClipEntry(rest), clipMetadata: clipMetadata, source: source, platformTransferableContent: platformTransferableContent)
    }
    /// Whether some of it is of this kind.
    func hasMediaType(_ mediaType: MediaType) -> Bool {
        // A wildcard is told by the types' names: `UTType` may make a type of its own of one, which nothing conforms to.
        let wanted: UTType? = switch mediaType { case .Text: .text; case .Image: .image; case .All: .item; default: mediaType.representation.hasSuffix("/*") ? nil : UTType(mimeType: mediaType.representation) }
        return clipMetadata.typeIdentifiers.contains { id in
            if mediaType == .All { return true }
            guard let t = UTType(id) else { return false }
            if let wanted { return t.conforms(to: wanted) }
            let r = mediaType.representation
            return r.hasSuffix("/*") && t.preferredMIMEType?.hasPrefix(r.dropLast()) == true
        }
    }
}
#endif
