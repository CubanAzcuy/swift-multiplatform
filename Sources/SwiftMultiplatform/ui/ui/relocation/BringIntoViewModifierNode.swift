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
// Modified for SwiftMultiplatform: translated to Swift. Scroll containers are no such nodes here: the engine scrolls them together (BringIntoView.swift) up to the first of these.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A node that moves its content into view itself when something inside asks for it. What scrolls around it hears of it only when
/// `bringIntoView` of this node is called too.
public protocol BringIntoViewModifierNode: ModifierNode {
    /// `boundsProvider`: the part to show, in the coordinates of `childCoordinates`.
    @MainActor func bringIntoView(_ childCoordinates: LayoutCoordinates, boundsProvider: @escaping () -> CGRect?) async
}

public extension ModifierNode {
    /// Asks everything that scrolls around this node to show it, or the part `bounds` gives.
    @MainActor func bringIntoView(_ bounds: (() -> CGRect?)? = nil) async {
        guard isAttached else { return }
        let r = BringIntoViewRequesterNode(BringIntoViewRequester())
        r.around = self
        // Asked after the pending composition and layout: a caller may have just changed what the rectangle is of.
        if bounds != nil { _ = await r.clock?.awaitFrame() }
        guard isAttached else { return }
        await r.show(bounds?())
    }
}
#endif
