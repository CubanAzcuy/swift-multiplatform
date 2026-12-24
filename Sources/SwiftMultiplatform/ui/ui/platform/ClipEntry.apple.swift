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
// Modified for SwiftMultiplatform: Apple's half: a ClipEntry has the pasteboard's NSItemProviders.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime

import UniformTypeIdentifiers

/// Compose's ClipEntry: what is on the clipboard.
public final class ClipEntry {
    public let itemProviders: [NSItemProvider]
    public init(_ itemProviders: [NSItemProvider]) { self.itemProviders = itemProviders }
    public var clipMetadata: ClipMetadata { ClipMetadata(itemProviders.flatMap(\.registeredTypeIdentifiers)) }
    /// Plain text: the same call works on every platform.
    public static func withPlainText(_ text: String) -> ClipEntry { ClipEntry([NSItemProvider(object: text as NSString)]) }
    /// The text of its items, a line each; nil when none has any.
    public func getPlainText() async -> String? {
        var all: [String] = []
        for p in itemProviders where p.canLoadObject(ofClass: NSString.self) {
            if let s = await withCheckedContinuation({ (c: CheckedContinuation<String?, Never>) in _ = p.loadObject(ofClass: NSString.self) { s, _ in c.resume(returning: s as? String) } }) { all.append(s) }
        }
        return all.isEmpty ? nil : all.joined(separator: "\n")
    }
}
/// Compose's ClipMetadata: what kinds of things a ClipEntry has.
public final class ClipMetadata {
    public let typeIdentifiers: [String]
    public init(_ typeIdentifiers: [String]) { self.typeIdentifiers = typeIdentifiers }
}
#endif
