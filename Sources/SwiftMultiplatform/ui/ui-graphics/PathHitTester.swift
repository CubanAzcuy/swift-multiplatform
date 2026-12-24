/*
 * Copyright 2024 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift; a list of segments with their bounds in place of the interval tree.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Answers many "is this point inside the path" questions about one path, without reading it again each time.
/// As Compose's, a contour that is not closed is not closed for the test either.
public final class PathHitTester {
    private var path = Path()
    private var bounds = CGRect.zero
    private var segments: [(min: Float, max: Float, segment: PathSegment)] = []
    private var curves = [Float](repeating: 0, count: 20)
    private var roots = [Float](repeating: 0, count: 5)

    public init() {}
    public convenience init(_ path: Path) { self.init(); updatePath(path) }

    public func updatePath(_ path: Path, tolerance: Float = 0.5) {
        self.path = path
        bounds = path.getBounds()
        segments.removeAll(keepingCapacity: true)
        for segment in PathIterator(path, conicEvaluation: .asQuadratics, tolerance: tolerance) {
            switch segment.type {
            case .line, .quadratic, .cubic:
                let (lo, hi) = computeVerticalBounds(segment, &roots)
                segments.append((lo, hi, segment))
            default: break
            }
        }
    }

    public func contains(_ position: CGPoint) -> Bool {
        if path.isEmpty || !bounds.contains(position) { return false }
        let x = Float(position.x), y = Float(position.y)
        var winding = 0
        for s in segments where s.min <= y && s.max >= y {
            switch s.segment.type {
            case .line: winding += lineWinding(s.segment.points, x, y)
            case .quadratic: winding += quadraticWinding(s.segment.points, x, y, &curves, &roots)
            case .cubic: winding += cubicWinding(s.segment.points, x, y, &curves, &roots)
            default: break
            }
        }
        if path.fillType == .evenOdd { winding &= 1 }
        return winding != 0
    }
}
#endif
