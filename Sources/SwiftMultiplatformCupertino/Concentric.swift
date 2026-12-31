#if canImport(UIKit)
import UIKit
import simd
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform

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

#endif
