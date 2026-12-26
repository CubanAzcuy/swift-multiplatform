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
// Modified for SwiftMultiplatform: translated to Swift; a change in what the block read measures the node again (our one call for measuring and placing).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Offsets and size from one block, read while measuring.
    __consuming func placement(_ block: @escaping (PlacementModifierScope) -> Void) -> Modifier { then(PlacementElement(block: block)) }

    __consuming func stylePlacement(_ styleResolver: StyleResolver) -> Modifier {
        placement { scope in
            styleResolver.resolve { values in
                values.ifSet(topProperty) { scope.top = $0 }
                values.ifSet(bottomProperty) { scope.bottom = $0 }
                values.ifSet(leftProperty) { scope.left = $0 }
                values.ifSet(rightProperty) { scope.right = $0 }
                values.ifSet(minHeightProperty) { scope.minHeight = $0 }
                values.ifSet(maxHeightProperty) { scope.maxHeight = $0 }
                values.ifSet(minWidthProperty) { scope.minWidth = $0 }
                values.ifSet(maxWidthProperty) { scope.maxWidth = $0 }
                values.ifSet(widthProperty) { scope.width = $0 }
                values.ifSet(heightProperty) { scope.height = $0 }
            }
        }
    }
}

public final class PlacementModifierScope {
    public var left: Dp = .Unspecified
    public var right: Dp = .Unspecified
    public var top: Dp = .Unspecified
    public var bottom: Dp = .Unspecified
    public var minWidth: Dp = .Unspecified
    public var maxWidth: Dp = .Unspecified
    public var minHeight: Dp = .Unspecified
    public var maxHeight: Dp = .Unspecified
    public var width = Breadth.None
    public var height = Breadth.None
}

/// Never equal to another, as in Compose.
struct PlacementElement: ModifierNodeElement {
    let block: (PlacementModifierScope) -> Void
    private let token = Token()
    private final class Token {}
    init(block: @escaping (PlacementModifierScope) -> Void) { self.block = block }
    static func == (a: PlacementElement, b: PlacementElement) -> Bool { a.token === b.token }
    func create() -> PlacementNode { PlacementNode(block) }
    func update(_ node: PlacementNode) {
        node.block = block
        node.invalidateMeasurement()
    }
    func inspectableProperties(_ info: inout InspectorInfo) { info.name = "placement" }
}

final class PlacementNode: ModifierNode, LayoutModifierNode, ObserverModifierNode {
    var block: (PlacementModifierScope) -> Void
    init(_ block: @escaping (PlacementModifierScope) -> Void) {
        self.block = block
        super.init()
    }

    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        let scope = PlacementModifierScope()
        observeReads { block(scope) }
        func px(_ v: Dp) -> CGFloat { v.isNaN ? 0 : v }
        let start = px(scope.left), end = px(scope.right), top = px(scope.top), bottom = px(scope.bottom)
        // Kotlin adds the two sides of an axis first, and an unspecified one makes the sum nothing.
        let horizontal = scope.left.isSpecified && scope.right.isSpecified ? PixelGrid.dimension(start + end) : 0
        let vertical = scope.top.isSpecified && scope.bottom.isSpecified ? PixelGrid.dimension(top + bottom) : 0
        func size(_ v: Dp) -> CGFloat? { v.isNaN ? nil : PixelGrid.dimension(v) }
        func fixed(_ b: Breadth) -> CGFloat? { if case .distance(let v) = b { return PixelGrid.dimension(v) } else { return nil } }
        func fraction(_ b: Breadth) -> CGFloat? { if case .fraction(let v) = b { return v } else { return nil } }
        // As Kotlin: both sides given fill the space only for a fraction on an unbounded axis.
        func axis(_ low: CGFloat, _ high: CGFloat, _ minSize: Dp, _ maxSize: Dp, _ breadth: Breadth, _ bounded: Bool,
                  _ both: Bool) -> (CGFloat, CGFloat) {
            var range = styleAxis(low, high, min: size(minSize), max: size(maxSize), fixed: fixed(breadth),
                                  fraction: fraction(breadth), bounded: bounded, both: false)
            if fraction(breadth) != nil && !bounded && both { range.0 = range.1 }
            return range
        }
        let width = axis(max(0, constraints.minWidth - horizontal), max(0, constraints.maxWidth + horizontal),
                         scope.minWidth, scope.maxWidth, scope.width, constraints.hasBoundedWidth,
                         scope.left.isSpecified && scope.right.isSpecified)
        let height = axis(max(0, constraints.minHeight - vertical), max(0, constraints.maxHeight + vertical),
                          scope.minHeight, scope.maxHeight, scope.height, constraints.hasBoundedHeight,
                          scope.top.isSpecified && scope.bottom.isSpecified)
        let placeable = measurable.measure(Constraints(minW: width.0, maxW: width.1, minH: height.0, maxH: height.1))
        let fromRight = scope.left.isUnspecified && scope.right.isSpecified && constraints.hasBoundedWidth
        let fromBottom = scope.bottom.isSpecified && scope.top.isUnspecified && constraints.hasBoundedHeight
        return layout(placeable.width + horizontal, placeable.height + vertical) { _ in
            let x = fromRight ? constraints.maxWidth - placeable.width - PixelGrid.dimension(end) : PixelGrid.dimension(start)
            let y = fromBottom ? constraints.maxHeight - placeable.height - PixelGrid.dimension(bottom) : PixelGrid.dimension(top)
            placeable.place(x: x, y: y)
        }
    }

    func onObservedReadsChanged() { invalidateMeasurement() }
}
#endif
