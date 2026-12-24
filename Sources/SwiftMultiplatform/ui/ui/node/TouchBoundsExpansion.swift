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
// Modified for SwiftMultiplatform: translated to Swift, in points: one type for Compose's pixels and dp.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// How far outside a node's bounds a pen still reaches it (`PointerInputModifierNode.touchBoundsExpansion`).
public struct TouchBoundsExpansion: Equatable {
    public let start: CGFloat, top: CGFloat, end: CGFloat, bottom: CGFloat
    /// Whether start is on the right from right to left.
    public let isLayoutDirectionAware: Bool

    public init(start: CGFloat = 0, top: CGFloat = 0, end: CGFloat = 0, bottom: CGFloat = 0) { self.init(start, top, end, bottom, true) }
    private init(_ start: CGFloat, _ top: CGFloat, _ end: CGFloat, _ bottom: CGFloat, _ aware: Bool) {
        precondition(start >= 0 && top >= 0 && end >= 0 && bottom >= 0, "An expansion must be non-negative")
        self.start = start; self.top = top; self.end = end; self.bottom = bottom; isLayoutDirectionAware = aware
    }
    public static func Absolute(left: CGFloat = 0, top: CGFloat = 0, right: CGFloat = 0, bottom: CGFloat = 0) -> TouchBoundsExpansion {
        TouchBoundsExpansion(left, top, right, bottom, false)
    }
    public static let None = TouchBoundsExpansion()

    func computeLeft(_ layoutDirection: LayoutDirection) -> CGFloat { !isLayoutDirectionAware || layoutDirection == .ltr ? start : end }
    func computeRight(_ layoutDirection: LayoutDirection) -> CGFloat { !isLayoutDirectionAware || layoutDirection == .ltr ? end : start }
    func expanded(_ r: CGRect, _ layoutDirection: LayoutDirection) -> CGRect {
        let l = computeLeft(layoutDirection)
        return CGRect(x: r.minX - l, y: r.minY - top, width: r.width + l + computeRight(layoutDirection), height: r.height + top + bottom)
    }
}
public typealias DpTouchBoundsExpansion = TouchBoundsExpansion
#endif
