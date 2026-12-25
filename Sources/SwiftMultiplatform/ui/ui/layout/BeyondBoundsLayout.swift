/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Protocols can't nest types: `BeyondBoundsScope` and `BeyondBoundsLayoutDirection` stand
// beside `BeyondBoundsLayout`. A lazy list is its own layout node, so it provides the layout without a modifier node of its own.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public let ModifierLocalBeyondBoundsLayout: ProvidableModifierLocal<BeyondBoundsLayout?> = modifierLocalOf { nil }

public protocol BeyondBoundsLayoutProviderModifierNode: ModifierNode {
    var beyondBoundsLayout: BeyondBoundsLayout { get }
}

/// A layout that can put more items in place than it shows, one by one, while `block` looks for one.
public protocol BeyondBoundsLayout: AnyObject {
    func layout<T>(_ direction: BeyondBoundsLayoutDirection, _ block: (BeyondBoundsScope) -> T?) -> T?
}

public struct BeyondBoundsScope {
    let more: () -> Bool
    public var hasMoreContent: Bool { more() }
}

public enum BeyondBoundsLayoutDirection: Equatable {
    case before, after, left, right, above, below
    public static let Before = Self.before, After = Self.after, Left = Self.left, Right = Self.right, Above = Self.above, Below = Self.below
}

public extension ModifierNode {
    /// Compose's findNearestBeyondBoundsLayoutAncestor: for a focus or keyboard component that wants more items composed.
    func findNearestBeyondBoundsLayoutAncestor() -> BeyondBoundsLayout? { owner?.findNearestBeyondBoundsLayoutAncestor() }
}

extension LayoutNode {
    /// The nearest layout around this node that can lay out beyond its bounds (Compose's findNearestBeyondBoundsLayoutAncestor).
    func findNearestBeyondBoundsLayoutAncestor() -> BeyondBoundsLayout? {
        var n = parent
        while let x = n {
            if let l = x.beyondBoundsLayout { return l }
            n = x.parent
        }
        return nil
    }
    /// The one this node provides itself.
    var beyondBoundsLayout: BeyondBoundsLayout? {
        if let h = lazyHost { return h }
        for m in allModifierNodes { if let p = m as? BeyondBoundsLayoutProviderModifierNode { return p.beyondBoundsLayout } }
        return nil
    }
}
#endif
