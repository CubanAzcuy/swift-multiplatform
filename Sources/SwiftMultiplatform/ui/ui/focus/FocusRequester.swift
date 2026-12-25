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
// Modified for SwiftMultiplatform: translated to Swift. createRefs() makes as many as asked for: Swift has no componentN().
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

private let FocusRequesterNotInitialized = """
   FocusWarning: FocusRequester is not initialized. Here are some possible fixes:
   1. Remember the FocusRequester: let focusRequester = remember { FocusRequester() }
   2. Did you forget to add a Modifier.focusRequester() ?
   3. Are you attempting to request focus during composition? Focus requests should be made in
   response to some event. Eg Modifier.clickable { focusRequester.requestFocus() }
"""
private let InvalidFocusRequesterInvocation = """
    Please check whether the focusRequester is FocusRequester.Cancel or FocusRequester.Default
    before invoking any functions on the focusRequester.
"""

/// `Modifier.focusRequester(r)`, then `r.requestFocus()`.
public final class FocusRequester {
    /// The usual focus search.
    public static let Default = FocusRequester()
    /// No way in that direction.
    public static let Cancel = FocusRequester()

    private var nodes: [Weak<FocusRequesterNode>] = []

    public init() {}

    /// `let r = FocusRequester.createRefs(3)`
    public static func createRefs(_ count: Int = 16) -> [FocusRequester] { (0..<count).map { _ in FocusRequester() } }

    func attach(_ n: FocusRequesterNode) { nodes.removeAll { $0.value == nil || $0.value === n }; nodes.append(Weak(n)) }
    func detach(_ n: FocusRequesterNode) { nodes.removeAll { $0.value == nil || $0.value === n } }
    private var attached: [FocusRequesterNode] {
        let live = nodes.compactMap(\.value)
        if live.isEmpty { print(FocusRequesterNotInitialized) }
        return live
    }

    /// Focuses the next focus target, or one inside it when it can't have the focus itself. False when nothing took it.
    @discardableResult public func requestFocus(_ focusDirection: FocusDirection = .enter) -> Bool {
        findFocusTarget { $0.requestFocus(focusDirection) }
    }
    /// Keeps the focus on the target until `freeFocus` (a text field with invalid input).
    @discardableResult public func captureFocus() -> Bool { attached.contains { $0.captureFocus() } }
    /// Lets go of a captured focus; the target stays focused.
    @discardableResult public func freeFocus() -> Bool { attached.contains { $0.freeFocus() } }
    /// Remembers which of the group's children has the focus.
    @discardableResult public func saveFocusedChild() -> Bool { attached.contains { $0.saveFocusedChild() } }
    /// Focuses the child remembered last.
    @discardableResult public func restoreFocusedChild() -> Bool { attached.reduce(false) { $1.restoreFocusedChild() || $0 } }

    func findFocusTarget(_ onFound: (FocusTargetNode) -> Bool) -> Bool {
        precondition(self !== FocusRequester.Default && self !== FocusRequester.Cancel, InvalidFocusRequesterInvocation)
        var success = false
        for n in attached where n.focusTargetsBelow.contains(where: onFound) { success = true }
        return success
    }
}
#endif
