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
// Modified for SwiftMultiplatform: translated to Swift, in points. The layout node itself is internal, so this is a view of it.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The laid-out tree for tools: `view.layoutInfo` is its root.
public struct LayoutInfo {
    let node: LayoutNode
    public func getModifierInfo() -> [ModifierInfo] {
        node.modifier.elements.indices.map { k in
            let e = node.modifier.elements[k]
            var extra: Any?
            if case .node = e { extra = node.slots.indices.contains(k) ? node.slots[k]?.custom : nil }
            return ModifierInfo(modifier: Modifier.empty.adding(e), coordinates: node.coordinates(upTo: k), extra: extra)
        }
    }
    public var width: CGFloat { node.measuredSize.width }
    public var height: CGFloat { node.measuredSize.height }
    public var coordinates: LayoutCoordinates { node.coordinates(upTo: node.modifier.elements.count) }
    /// False too when something above isn't placed, as in Compose.
    public var isPlaced: Bool {
        var n = node
        while n.isPlaced { guard let p = n.parent else { return true }; n = p }
        return false
    }
    public var parentInfo: LayoutInfo? { node.parent.map(LayoutInfo.init) }
    public var children: [LayoutInfo] { node.children.map(LayoutInfo.init) }
    public var layoutDirection: LayoutDirection { node.layoutDirection }
    public var isAttached: Bool { node.rootOwner != nil }
    /// Compose's `LayoutInfo.view` (LayoutInfo.android.kt): the view the node is drawn in.
    #if os(Android) || os(Linux)
    public var view: ComposeView? { node.rootOwner as? ComposeView }
    #else
    public var view: UIView? { node.rootOwner as? UIView }
    #endif
}

public struct ModifierInfo: CustomStringConvertible {
    public let modifier: Modifier
    public let coordinates: LayoutCoordinates
    /// The modifier's node, when it has one.
    public let extra: Any?
    public var description: String { "ModifierInfo(\(modifier), \(coordinates), \(extra.map { "\($0)" } ?? "nil"))" }
}
public extension ComposeView { var layoutInfo: LayoutInfo { LayoutInfo(node: rootNode) } }
#endif
