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
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// What a pane does when there is no room beside the others.
public enum AdaptStrategy: Equatable {
    case hide
    case reflow(under: ThreePaneScaffoldRole)
    case levitate(alignment: Alignment, scrim: (() -> Void)?, dragToResizeState: DragToResizeState? = nil)

    public static let Hide = AdaptStrategy.hide
    public static func Reflow(_ reflowUnder: ThreePaneScaffoldRole) -> AdaptStrategy { .reflow(under: reflowUnder) }
    public static func Levitate(alignment: Alignment = .center, scrim: (() -> Void)? = nil,
                                dragToResizeState: DragToResizeState? = nil) -> AdaptStrategy {
        .levitate(alignment: alignment, scrim: scrim, dragToResizeState: dragToResizeState)
    }

    public func onlyIf(_ condition: Bool) -> AdaptStrategy { condition ? self : .Hide }
    public func onlyIfSinglePane(_ scaffoldDirective: PaneScaffoldDirective) -> AdaptStrategy { onlyIf(scaffoldDirective.isSinglePaneLayout) }

    public static func == (a: AdaptStrategy, b: AdaptStrategy) -> Bool {
        switch (a, b) {
        case (.hide, .hide): return true
        case let (.reflow(x), .reflow(y)): return x == y
        case let (.levitate(x, s, d), .levitate(y, t, e)): return x == y && SameClosure(f: s) == SameClosure(f: t) && d === e
        default: return false
        }
    }
}
#endif
