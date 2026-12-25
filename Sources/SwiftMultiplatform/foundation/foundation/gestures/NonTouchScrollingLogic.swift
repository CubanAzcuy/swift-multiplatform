/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the host runs it for the wheel and the trackpad (there is no scroll node of its own for them), so this is what the two share.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

enum NonTouchScrollingLogic {
    /// OneDimensionalScrollValueAdapter.toScrollValue: the way with the larger part of an event takes it, the other gets nothing.
    static func component(_ delta: CGPoint, vertical: Bool) -> CGFloat {
        if abs(delta.y) >= abs(delta.x) { return vertical ? delta.y : 0 }
        return vertical ? 0 : delta.x
    }

    /// What a new scroll at `p` would move, going `delta` along `vertical`.
    @MainActor static func chain(at p: CGPoint, on root: LayoutNode, vertical: Bool, delta: CGFloat, clock: FrameClock?) -> ScrollChain? {
        let entries = root.scrollChain(at: p, vertical: vertical).drop { e in
            if case .scrollable(let s, _) = e { return delta > 0 ? !s.canScrollForward : !s.canScrollBackward }
            return true
        }
        guard let chain = ScrollChain(entries: Array(entries), vertical: vertical, clock: clock) else { return nil }
        chain.isNonTouch = true
        return chain
    }

    /// The Initial pass takes the events over while a scroll runs: its container has them before anything inside it, also
    /// those it can't use. True when what `chain` scrolls is under `p`.
    @MainActor static func takesOver(_ chain: ScrollChain, at p: CGPoint, on root: LayoutNode) -> Bool {
        root.scrollChain(at: p, vertical: chain.vertical).contains { $0.asScrollable === chain.target }
    }
}
#endif
#endif
