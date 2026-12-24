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
// Modified for SwiftMultiplatform: translated to Swift. The child to restore is kept by its node, not by its composition key, so it is not restored after the group was composed again or saved.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Focus that comes back into the group goes to the child that had it last.
final class FocusRestorerNode: ModifierNode {
    var fallback: FocusRequester
    weak var saved: FocusTargetNode?
    init(_ fallback: FocusRequester) { self.fallback = fallback }
}

struct FocusRestorerElement: ModifierNodeElement {
    let fallback: FocusRequester
    static func == (a: Self, b: Self) -> Bool { a.fallback === b.fallback }
    func create() -> FocusRestorerNode { FocusRestorerNode(fallback) }
    func update(_ node: FocusRestorerNode) { node.fallback = fallback }
}

public extension Modifier {
    /// Compose's `focusRestorer(fallback)`: put it before the group's `focusGroup()`.
    func focusRestorer(_ fallback: FocusRequester = .Default) -> Modifier { then(FocusRestorerElement(fallback: fallback)) }
}

extension FocusTargetNode {
    var restorer: FocusRestorerNode? {
        guard let node = owner else { return nil }
        var found: FocusRestorerNode?
        for m in node.allModifierNodes {
            if m === self { return found }
            if m is FocusTargetNode { found = nil } else if let r = m as? FocusRestorerNode { found = r }
        }
        return nil
    }
}
#endif
