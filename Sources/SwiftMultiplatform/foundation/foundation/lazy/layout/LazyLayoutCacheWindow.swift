/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Sizes are in points; the factories are .window(ahead:behind:) and .window(aheadFraction:behindFraction:), as a protocol can't share its name with a function.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

/// Compose's LazyLayoutCacheWindow: how much of a list, beyond what shows, is prepared ahead and kept behind while it scrolls.
public protocol LazyLayoutCacheWindow {
    /// Whether the window is also filled before anything scrolled.
    var isNonScrollCachingEnabled: Bool { get }
    /// What to prepare in the direction of the scroll.
    func calculateAheadWindow(_ viewport: CGFloat) -> CGFloat
    /// What to keep of the items that scrolled away.
    func calculateBehindWindow(_ viewport: CGFloat) -> CGFloat
}

public extension LazyLayoutCacheWindow {
    var isNonScrollCachingEnabled: Bool { true }
    func calculateAheadWindow(_ viewport: CGFloat) -> CGFloat { 0 }
    func calculateBehindWindow(_ viewport: CGFloat) -> CGFloat { 0 }
}

public struct DpLazyLayoutCacheWindow: LazyLayoutCacheWindow, Equatable {
    let ahead: CGFloat, behind: CGFloat
    public let isNonScrollCachingEnabled: Bool
    public func calculateAheadWindow(_ viewport: CGFloat) -> CGFloat { ahead }
    public func calculateBehindWindow(_ viewport: CGFloat) -> CGFloat { behind }
}

public struct FractionLazyLayoutCacheWindow: LazyLayoutCacheWindow, Equatable {
    let aheadFraction: CGFloat, behindFraction: CGFloat
    public let isNonScrollCachingEnabled: Bool
    public func calculateAheadWindow(_ viewport: CGFloat) -> CGFloat { viewport * aheadFraction }
    public func calculateBehindWindow(_ viewport: CGFloat) -> CGFloat { viewport * behindFraction }
}

public extension LazyLayoutCacheWindow where Self == DpLazyLayoutCacheWindow {
    /// Compose's `LazyLayoutCacheWindow(ahead, behind)`.
    static func window(ahead: CGFloat = 0, behind: CGFloat = 0, isNonScrollCachingEnabled: Bool = true) -> DpLazyLayoutCacheWindow {
        DpLazyLayoutCacheWindow(ahead: ahead, behind: behind, isNonScrollCachingEnabled: isNonScrollCachingEnabled)
    }
}

public extension LazyLayoutCacheWindow where Self == FractionLazyLayoutCacheWindow {
    /// Compose's `LazyLayoutCacheWindow(aheadFraction, behindFraction)`: parts of the viewport.
    static func window(aheadFraction: CGFloat, behindFraction: CGFloat = 0, isNonScrollCachingEnabled: Bool = true) -> FractionLazyLayoutCacheWindow {
        FractionLazyLayoutCacheWindow(aheadFraction: aheadFraction, behindFraction: behindFraction, isNonScrollCachingEnabled: isNonScrollCachingEnabled)
    }
}

/// What a list has that was given none: about one item, but at least a tenth and at most half of the viewport.
final class DefaultLazyLayoutCacheWindow: LazyLayoutCacheWindow {
    private let itemSizeCalculator: () -> CGFloat
    init(_ itemSizeCalculator: @escaping () -> CGFloat) { self.itemSizeCalculator = itemSizeCalculator }
    var isNonScrollCachingEnabled: Bool { false }
    func calculateAheadWindow(_ viewport: CGFloat) -> CGFloat {
        let average = itemSizeCalculator()
        return average == 0 ? 0 : min(max(average, viewport * 0.1), viewport / 2)
    }
}

/// Kotlin's `==` of two windows: by value, or the same object.
func isSameWindow(_ a: LazyLayoutCacheWindow?, _ b: LazyLayoutCacheWindow?) -> Bool {
    guard let a, let b else { return a == nil && b == nil }
    func equal<T: Equatable>(_ x: T) -> Bool { x == b as? T }
    if let e = a as? any Equatable { return equal(e) }
    return type(of: a) is AnyObject.Type && (a as AnyObject) === (b as AnyObject)
}
#endif
