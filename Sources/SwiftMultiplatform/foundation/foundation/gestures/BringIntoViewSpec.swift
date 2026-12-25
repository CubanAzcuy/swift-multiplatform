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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// How far a scroll container goes when something in it asks to be seen, or gets the focus. Provide your own through `LocalBringIntoViewSpec`.
public protocol BringIntoViewSpec {
    /// How far to scroll; 0 stays. `offset`: where the item begins, from the container's start; `size`: the item's; `containerSize`: what is visible of the container.
    func calculateScrollDistance(offset: CGFloat, size: CGFloat, containerSize: CGFloat) -> CGFloat
    /// How a scroll toward the item moves (Android and Linux).
    var scrollAnimationSpec: AnimationSpec { get }
}
public extension BringIntoViewSpec {
    var scrollAnimationSpec: AnimationSpec { .spring() }
    /// The least scroll that shows the whole item.
    func calculateScrollDistance(offset: CGFloat, size: CGFloat, containerSize: CGFloat) -> CGFloat {
        let trailing = offset + size
        if offset >= 0 && trailing <= containerSize { return 0 }        // already visible
        if offset < 0 && trailing > containerSize { return 0 }          // bigger than the viewport and covering it
        return abs(offset) < abs(trailing - containerSize) ? offset : trailing - containerSize
    }
}
struct DefaultBringIntoViewSpec: BringIntoViewSpec {}

/// Used by every scroll container below: `verticalScroll`, `horizontalScroll`, the lazy lists and grids. On an Android TV what has the focus stays at 30 % of the
/// container; everywhere else it moves as little as needed.
public let LocalBringIntoViewSpec: CompositionLocal<BringIntoViewSpec> = compositionLocalOf {
    #if os(Android)
    if androidIsTelevision { return PivotBringIntoViewSpec() }
    #endif
    return DefaultBringIntoViewSpec()
}
#endif
