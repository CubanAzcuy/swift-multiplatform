/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: Apple's half: UIKit's system drag and drop. What is carried travels as NSItemProviders, between apps too.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime

import UniformTypeIdentifiers

/// Compose's DragAndDropTransferData: what a drag carries.
public struct DragAndDropTransferData {
    public var providers: [NSItemProvider]
    /// In-app payload (UIDragItem.localObject), available to targets in the same app without loading.
    public var localObject: Any?
    public init(_ providers: [NSItemProvider], localObject: Any? = nil) { self.providers = providers; self.localObject = localObject }
    public static func text(_ s: String, localObject: Any? = nil) -> DragAndDropTransferData {
        DragAndDropTransferData([NSItemProvider(object: s as NSString)], localObject: localObject ?? s)
    }
}

/// Compose's DragAndDropEvent.
public final class DragAndDropEvent {
    /// Position in the root (ComposeView) coordinate space.
    public let positionInRoot: CGPoint
#if !os(tvOS)          // nothing can be dragged on a TV: the modifiers stay and never fire
    public let session: UIDropSession
    init(_ p: CGPoint, _ s: UIDropSession) { positionInRoot = p; session = s }
    public var localObjects: [Any] { session.items.compactMap { $0.localObject } }
    public var itemProviders: [NSItemProvider] { session.items.map { $0.itemProvider } }
    public func hasItems(conformingTo type: UTType) -> Bool { session.hasItemsConforming(toTypeIdentifiers: [type.identifier]) }
    /// Loads plain strings from the session (async, as UIKit delivers them).
    public func loadStrings(_ completion: @escaping ([String]) -> Void) {
        _ = session.loadObjects(ofClass: NSString.self) { objs in completion(objs.compactMap { $0 as? String }) }
    }
#else
    init(_ p: CGPoint) { positionInRoot = p }
    public var localObjects: [Any] { [] }
    public var itemProviders: [NSItemProvider] { [] }
#endif
    /// As on Android: the kinds of what is carried ("text/plain").
    public func mimeTypes() -> Set<String> {
        var out = Set<String>()
        for t in itemProviders.flatMap(\.registeredTypeIdentifiers).compactMap({ UTType($0) }) {
            if let m = t.preferredMIMEType { out.insert(String(m.prefix { $0 != ";" })) }   // without ";charset=…", as Android says it
            if t.conforms(to: .plainText) { out.insert("text/plain") }
        }
        return out
    }
}
#endif
