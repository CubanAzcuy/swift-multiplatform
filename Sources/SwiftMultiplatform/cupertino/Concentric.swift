#if canImport(UIKit)
import UIKit
import simd
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// SwiftUI's concentric corners (iOS 26): `.containerShape(_:)` and `.rect(corner: .containerConcentric)`.
//
// The radii depend on where the shape sits inside its container, which a `Shape` can't know. So the layout node that
// draws one works them out from the frames of the last layout when it records, and checks them again after each
// layout, redrawing only when they changed. Positions are compared with the container's, so scrolling both is free.

/// SwiftUI's `Edge.Corner.Style`, for the concentric case.
public struct ConcentricCorner: Equatable {
    var minimum: CGFloat
    /// Corners that share the centre of the container's, square where they are too far from them.
    public static let containerConcentric = ConcentricCorner(minimum: 0)
    /// As `.containerConcentric`, but never rounded less than `minimum`.
    public static func containerConcentric(minimum: CGFloat) -> ConcentricCorner { ConcentricCorner(minimum: minimum) }
}

public extension Shape {
    /// SwiftUI's `.rect(corner: .containerConcentric)` (continuous corners). The container is the nearest
    /// `containerShape` around the element; without one the corners have the minimum radius.
    static func rect(corner: ConcentricCorner) -> Shape { Shape(kind: .concentric(minimum: corner.minimum, radii: nil)) }
}

public extension Modifier {
    /// SwiftUI's `.containerShape(_:)`: what `.containerConcentric` corners inside this element follow. Draws and
    /// clips nothing.
    __consuming func containerShape(_ shape: Shape) -> Modifier { then(ContainerShapeElement(shape: shape)) }

    /// SwiftUI's `.background(_:in:)`.
    __consuming func background(_ color: Color, in shape: Shape) -> Modifier { background(color, shape: shape) }
}

private struct ContainerShapeElement: ModifierNodeElement {
    let shape: Shape
    func create() -> ContainerShapeNode { ContainerShapeNode(shape) }
    func update(_ node: ContainerShapeNode) {
        guard node.shape != shape else { return }
        node.shape = shape
        node.refresh()
    }
}

final class ContainerShapeNode: ModifierNode, GlobalPositionAwareModifierNode {
    var shape: Shape
    private var size = CGSize.zero
    init(_ shape: Shape) { self.shape = shape }

    /// Shapes inside that haven't moved aren't placed again, so they are told when the container's size changes.
    func onGloballyPositioned(_ coordinates: LayoutCoordinates) {
        guard coordinates.size != size else { return }
        size = coordinates.size
        refresh()
    }

    func refresh() { owner?.refreshConcentric() }
}

/// What a node last drew a concentric shape with.
struct ConcentricUse { var minimum: CGFloat; var radii: SIMD4<Float> }

extension LayoutNode {
    /// `shape` as drawn by chain element `k`: concentric corners get their radii.
    func resolved(_ shape: Shape, element k: Int) -> Shape {
        guard case let .concentric(minimum, _) = shape.kind else { return shape }
        let radii = concentricRadii(minimum: minimum, element: k)
        concentricUses[k] = ConcentricUse(minimum: minimum, radii: radii)
        return Shape(kind: .concentric(minimum: minimum, radii: radii))
    }

    /// Each corner: the container's radius there less the distance from the container's corner (the larger of the two
    /// insets), and never under `minimum`. (tl, tr, br, bl), physical.
    func concentricRadii(minimum: CGFloat, element k: Int) -> SIMD4<Float> {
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
    func checkConcentric() {
        var changed = false
        for (k, use) in concentricUses {
            let radii = concentricRadii(minimum: use.minimum, element: k)
            if simd_reduce_max(simd_abs(radii - use.radii)) > 0.01 { concentricUses[k]?.radii = radii; changed = true }
        }
        if changed { invalidateAllDrawing() }
    }

    func refreshConcentric() {
        if !concentricUses.isEmpty { checkConcentric() }
        children.forEach { $0.refreshConcentric() }
    }
}

extension DrawScope {
    /// `shape` with concentric corners resolved, for `drawBehind` blocks that draw it themselves.
    func resolved(_ shape: Shape) -> Shape {
        guard let e = recorder.element else { return shape }
        return e.node.resolved(shape, element: e.index)
    }
}
#endif
