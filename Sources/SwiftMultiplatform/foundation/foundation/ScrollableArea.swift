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
// Modified for SwiftMultiplatform: translated to Swift: runs in composition instead of in a node of its own.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// What `verticalScroll` and the lazy lists are made of, for a container that lays out its content itself: clips, scrolls the natural
    /// way (also from right to left) and shows the platform's overscroll. `state` counts the way the content goes.
    __consuming func scrollableArea(_ state: ScrollableState, orientation: Orientation, enabled: Bool = true, reverseScrolling: Bool = false,
                        flingBehavior: FlingBehavior? = nil, interactionSource: MutableInteractionSource? = nil,
                        bringIntoViewSpec: BringIntoViewSpec? = nil) -> Modifier {
        composed { m in
            m.area(state, orientation, rememberOverscrollEffect(), enabled, reverseScrolling, flingBehavior, interactionSource, bringIntoViewSpec)
        }
    }
    /// With an overscroll of your own, or none.
    __consuming func scrollableArea(_ state: ScrollableState, orientation: Orientation, overscrollEffect: OverscrollEffect?, enabled: Bool = true,
                        reverseScrolling: Bool = false, flingBehavior: FlingBehavior? = nil, interactionSource: MutableInteractionSource? = nil,
                        bringIntoViewSpec: BringIntoViewSpec? = nil) -> Modifier {
        composed { m in m.area(state, orientation, overscrollEffect, enabled, reverseScrolling, flingBehavior, interactionSource, bringIntoViewSpec) }
    }

    private __consuming func area(_ state: ScrollableState, _ orientation: Orientation, _ overscroll: OverscrollEffect?, _ enabled: Bool, _ reverseScrolling: Bool,
                      _ fling: FlingBehavior?, _ source: MutableInteractionSource?, _ spec: BringIntoViewSpec?) -> Modifier {
        // The finger goes the other way than the content's offset; once more from right to left.
        let reverse = !reverseScrolling != (orientation == .horizontal && LocalLayoutDirection.current == .rtl)
        return clipScrollableContainer(orientation).overscroll(overscroll, orientation: orientation)
            .scrollable(state, orientation: orientation, enabled: enabled, reverseDirection: reverse, flingBehavior: fling,
                        interactionSource: source, overscrollEffect: overscroll, bringIntoViewSpec: spec)
    }
}
#endif
