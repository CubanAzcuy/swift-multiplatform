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
// Modified for SwiftMultiplatform: translated to Swift.

/// A node of a `ComposeNode` that hears what happens to it.
public protocol ComposeNodeLifecycleCallback: AnyObject {
    /// Its content is reused for something else (`ReusableContent`): only a `ReusableComposeNode` lives to hear it.
    func onReuse()
    /// Its content was deactivated: the node is kept for reuse.
    func onDeactivate()
    /// It left the composition for good.
    func onRelease()
}

/// Whether any such node was ever made: until then nothing looks for one among what leaves a composition.
nonisolated(unsafe) var hasLifecycleNodes = false

/// A node's place in the order of what leaves.
final class LeavingNode: RememberObserver {
    private let node: ComposeNodeLifecycleCallback, released: Bool
    init(_ node: ComposeNodeLifecycleCallback, released: Bool) { self.node = node; self.released = released }
    func onRemembered() {}
    func deactivates(_ other: AnyObject) -> Bool { !released && node === other }
    func onForgotten() { released ? node.onRelease() : node.onDeactivate() }
}
