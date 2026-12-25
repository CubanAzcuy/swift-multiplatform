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
// Modified for SwiftMultiplatform: translated to Swift. On Apple's platforms popups and dialogs are in the app's own window: one that is
// secure makes the whole window so while it is open. On Android one with a policy of its own gets a window of its own.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's SecureFlagPolicy: whether a popup or dialog can be in screenshots and recordings. Android only.
public enum SecureFlagPolicy: Equatable {
    /// As the window it is in.
    case inherit
    /// Not while it is open.
    case secureOn
    /// It can. A window that is secure itself stays so.
    case secureOff
    public static let Inherit = SecureFlagPolicy.inherit, SecureOn = SecureFlagPolicy.secureOn, SecureOff = SecureFlagPolicy.secureOff
}

extension Modifier {
    /// `ownWindow`: it needs one for another reason too (a window token).
    func secureWindow(_ policy: SecureFlagPolicy, ownWindow: Bool = false) -> Modifier {
        var m = self
        #if os(Android)
        if policy != .inherit || ownWindow { m = m.then(OwnWindowElement()) }
        #endif
        return policy == .secureOn ? m.then(SecureElement()) : m
    }
}
#if os(Android)
private struct OwnWindowElement: ModifierNodeElement {
    func create() -> OwnWindowNode { OwnWindowNode() }
    func update(_ node: OwnWindowNode) {}
}
private final class OwnWindowNode: ModifierNode {
    private weak var view: ComposeView?
    override func onAttach() { view = owner?.rootOwner as? ComposeView; view?.ownWindowCount += 1 }
    override func onDetach() { view?.ownWindowCount -= 1 }
}
#endif
private struct SecureElement: ModifierNodeElement {
    func create() -> SecureNode { SecureNode() }
    func update(_ node: SecureNode) {}
}
private final class SecureNode: ModifierNode {
    private weak var view: ComposeView?
    override func onAttach() { view = owner?.rootOwner as? ComposeView; view?.secureOverlayCount += 1 }
    override func onDetach() { view?.secureOverlayCount -= 1 }
}
#endif
