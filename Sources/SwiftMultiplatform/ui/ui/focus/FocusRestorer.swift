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
// Modified for SwiftMultiplatform: translated to Swift. Rows of a loop share a key here, so the place among those with the same key is kept too.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose puts "pfc" before the key.
private let PrevFocusedChild = 0x706663

extension FocusTargetNode {
    private var restorationKey: Int { (owner?.compositeKeyHash ?? 0) &* 31 &+ PrevFocusedChild }
    private var registry: SaveableStateRegistry? { owner.flatMap { LocalSaveableStateRegistry.value(in: $0.compositionLocals) } }

    func saveFocusedChild() -> Bool {
        guard focusState.hasFocus, let child = activeChild, let hash = child.owner?.compositeKeyHash else { return false }
        let same = focusChildren.filter { $0.owner?.compositeKeyHash == hash }
        let saved = [hash, same.firstIndex { $0 === child } ?? 0]
        previouslyFocusedChild = saved
        focusRestorationEntry?()
        focusRestorationEntry = registry.map { r in
            let key = restorationKey, id = r.register(key) { saved }
            return { [weak r] in r?.unregister(key, id) }
        }
        return true
    }

    func restoreFocusedChild() -> Bool {
        if previouslyFocusedChild == nil, let d = registry?.consumeRestored(restorationKey) { previouslyFocusedChild = d as? [Int] }
        guard let saved = previouslyFocusedChild, saved.count == 2 else { return false }
        let same = focusChildren.filter { $0.isAttached && $0.owner?.compositeKeyHash == saved[0] }
        guard saved[1] < same.count else { return false }
        let child = same[saved[1]]
        return child.restoreFocusedChild() || child.canFocus && child.requestFocus()
    }

    /// Keeps the lazy list items around the focused target; nil when there are none.
    func pinFocusedChild() -> (() -> Void)? { focusOwner?.focused?.owner.flatMap { lazyPin($0) } }
}

public extension Modifier {
    /// Focus that comes back into the group goes to the child that had it last. Put it before the group's `focusGroup()`;
    /// a lazy list or a scrolling column is a group already and takes no second one.
    __consuming func focusRestorer(_ fallback: FocusRequester = .Default) -> Modifier { then(FocusRestorerElement(fallback: fallback)) }
}

final class FocusRestorerNode: ModifierNode, FocusPropertiesModifierNode, FocusRequesterModifierNode {
    var fallback: FocusRequester
    init(_ fallback: FocusRequester) { self.fallback = fallback }

    func applyFocusProperties(_ properties: FocusProperties) {
        properties.onEnter = { [weak self] scope in
            guard let self, !self.restoreFocusedChild(), self.fallback !== FocusRequester.Default else { return }
            if self.fallback === FocusRequester.Cancel { scope.cancelFocusChange() } else { self.fallback.requestFocus() }
        }
        properties.onExit = { [weak self] _ in self?.saveFocusedChild() }
    }
}

private struct FocusRestorerElement: ModifierNodeElement {
    let fallback: FocusRequester
    static func == (a: Self, b: Self) -> Bool { a.fallback === b.fallback }
    func create() -> FocusRestorerNode { FocusRestorerNode(fallback) }
    func update(_ node: FocusRestorerNode) { node.fallback = fallback }
}
#endif
