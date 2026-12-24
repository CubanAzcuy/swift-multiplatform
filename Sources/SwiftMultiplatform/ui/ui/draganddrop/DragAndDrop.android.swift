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
// Modified for SwiftMultiplatform: translated to Swift. A DragEvent's values are in the event itself.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Compose's DragAndDropTransferData: what a drag carries. `localState` stays in the app: its own targets find it in the event.
/// `flags` are Android's `View.DRAG_FLAG_…`, for one `DragAndDropTransferData.flagGlobal` to drag into other apps.
public struct DragAndDropTransferData {
    public var clipData: ClipData, localState: Any?, flags: Int
    public init(_ clipData: ClipData, localState: Any? = nil, flags: Int = 0) { self.clipData = clipData; self.localState = localState; self.flags = flags }
    /// Plain text, also into other apps: the same call works on every platform.
    public static func text(_ s: String, localObject: Any? = nil) -> DragAndDropTransferData {
        DragAndDropTransferData(.newPlainText("text", s), localState: localObject ?? s, flags: flagGlobal)
    }
    /// View.DRAG_FLAG_GLOBAL, DRAG_FLAG_GLOBAL_URI_READ, DRAG_FLAG_GLOBAL_URI_WRITE
    public static let flagGlobal = 256, flagGlobalUriRead = 1, flagGlobalUriWrite = 2
}

/// Compose's DragAndDropEvent.
public final class DragAndDropEvent {
    /// Where it is, in the content's coordinates.
    public let positionInRoot: CGPoint
    /// What kinds of things are carried; known from the start.
    public let clipDescription: ClipDescription?
    /// The things themselves. Android gives them only with the drop.
    public let clipData: ClipData?
    /// The `localState` of a drag that began in this app.
    public let localState: Any?
    init(_ positionInRoot: CGPoint, _ clipDescription: ClipDescription?, _ clipData: ClipData?, _ localState: Any?) {
        self.positionInRoot = positionInRoot; self.clipDescription = clipDescription; self.clipData = clipData; self.localState = localState
    }
    public func mimeTypes() -> Set<String> { Set(clipDescription?.mimeTypes ?? []) }
    /// As on Apple's platforms: what the app itself gave the drag.
    public var localObjects: [Any] { localState.map { [$0] } ?? [] }
}
#endif
