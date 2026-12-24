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
// Modified for SwiftMultiplatform: translated to Swift. The list of pinned items is the count each slot of LazyListHost keeps.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What an item of a lazy list gives to its content as `LocalPinnableContainer`. It pins the item of the list outside too.
final class LazyLayoutPinnableItem: PinnableContainer {
    private weak var host: LazyListHost?
    private weak var root: LayoutNode?
    var parent: PinnableContainer?
    init(_ host: LazyListHost, _ root: LayoutNode) { self.host = host; self.root = root }

    private final class Handle: PinnedHandle {
        var release_: (() -> Void)?
        init(_ r: @escaping () -> Void) { release_ = r }
        func release() { let r = release_; release_ = nil; r?() }
    }
    func pin() -> PinnedHandle {
        let own = root.flatMap { host?.pin($0) }, outer = parent?.pin()
        return Handle { own?(); outer?.release() }
    }
}
#endif
