#if canImport(UIKit)
import UIKit
import simd
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// How a layout node draws concentric corners (the public API is in cupertino/Concentric.swift).

package struct ContainerShapeElement: ModifierNodeElement {
    package init(shape: Shape) { self.shape = shape }
    package let shape: Shape
    package func create() -> ContainerShapeNode { ContainerShapeNode(shape) }
    package func update(_ node: ContainerShapeNode) {
        guard node.shape != shape else { return }
        node.shape = shape
        node.refresh()
    }
}

package final class ContainerShapeNode: ModifierNode, GlobalPositionAwareModifierNode {
    package var shape: Shape
    private var size = CGSize.zero
    package init(_ shape: Shape) { self.shape = shape }

    /// Shapes inside that haven't moved aren't placed again, so they are told when the container's size changes.
    package func onGloballyPositioned(_ coordinates: LayoutCoordinates) {
        guard coordinates.size != size else { return }
        size = coordinates.size
        refresh()
    }

    package func refresh() { owner?.refreshConcentric() }
}

/// What a node last drew a concentric shape with.
package struct ConcentricUse { package var minimum: CGFloat; package var radii: SIMD4<Float> }

extension LayoutNode {
    /// `shape` as drawn by chain element `k`: concentric corners get their radii.
    package func resolved(_ shape: Shape, element k: Int) -> Shape {
        guard case let .concentric(minimum, _) = shape.kind else { return shape }
        let radii = concentricRadii(minimum: minimum, element: k)
        concentricUses[k] = ConcentricUse(minimum: minimum, radii: radii)
        return Shape(kind: .concentric(minimum: minimum, radii: radii))
    }

    /// Each corner: the container's radius there less the distance from the container's corner (the larger of the two
    /// insets), and never under `minimum`. (tl, tr, br, bl), physical.
    package func concentricRadii(minimum: CGFloat, element k: Int) -> SIMD4<Float> {
        let floor = SIMD4(repeating: Float(minimum))
        var node: LayoutNode? = self, end = k
        while let x = node {
            for j in stride(from: min(end, x.slots.count) - 1, through: 0, by: -1) {
                guard let container = x.slots[j]?.custom as? ContainerShapeNode else { continue }
                let outer = x.elementRect(j), inner = elementRect(k)
                let shape = x.resolved(container.shape, element: j)
                let r = simd_abs(shape.radii(for: outer.size, x.layoutDirection))
                let left = inner.minX - outer.minX, right = outer.maxX - inner.maxX
                let top = inner.minY - outer.minY, bottom = outer.maxY - inner.maxY
                let distance = simd_max(SIMD4(Float(max(left, top)), Float(max(right, top)),
                                              Float(max(right, bottom)), Float(max(left, bottom))), .zero)
                return simd_max(r - distance, floor)
            }
            node = x.parent
            end = node?.slots.count ?? 0
        }
        return floor
    }

    /// After layout: redraw if the corners drawn are no longer the ones the frames call for.
    package func checkConcentric() {
        var changed = false
        for (k, use) in concentricUses {
            let radii = concentricRadii(minimum: use.minimum, element: k)
            if simd_reduce_max(simd_abs(radii - use.radii)) > 0.01 { concentricUses[k]?.radii = radii; changed = true }
        }
        if changed { invalidateAllDrawing() }
    }

    package func refreshConcentric() {
        if !concentricUses.isEmpty { checkConcentric() }
        children.forEach { $0.refreshConcentric() }
    }
}

extension DrawScope {
    /// `shape` with concentric corners resolved, for `drawBehind` blocks that draw it themselves.
    package func resolved(_ shape: Shape) -> Shape {
        guard let e = recorder.element else { return shape }
        return e.node.resolved(shape, element: e.index)
    }
}
#endif
