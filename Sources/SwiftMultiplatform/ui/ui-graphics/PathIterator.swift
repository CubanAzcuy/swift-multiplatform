/*
 * Copyright 2022 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift; our paths hold no conics.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The segments of a path as it was when the iterator was made.
public struct PathIterator: IteratorProtocol, Sequence {
    public enum ConicEvaluation: Hashable { case asConic, asQuadratics }
    public let path: Path
    public let conicEvaluation: ConicEvaluation
    public let tolerance: Float
    private let segments: [PathSegment]
    private var index = 0

    public init(_ path: Path, conicEvaluation: ConicEvaluation = .asQuadratics, tolerance: Float = 0.25) {
        self.path = path; self.conicEvaluation = conicEvaluation; self.tolerance = tolerance
        var segments: [PathSegment] = [], at = CGPoint.zero, start = CGPoint.zero
        func floats(_ points: CGPoint...) -> [Float] { points.flatMap { [Float($0.x), Float($0.y)] } }
        path.cgPath.applyWithBlock { element in
            let p = element.pointee.points
            switch element.pointee.type {
            case .moveToPoint: at = p[0]; start = at; segments.append(PathSegment(.move, floats(at)))
            case .addLineToPoint: segments.append(PathSegment(.line, floats(at, p[0]))); at = p[0]
            case .addQuadCurveToPoint: segments.append(PathSegment(.quadratic, floats(at, p[0], p[1]))); at = p[1]
            case .addCurveToPoint: segments.append(PathSegment(.cubic, floats(at, p[0], p[1], p[2]))); at = p[2]
            case .closeSubpath: segments.append(CloseSegment); at = start
            @unknown default: break
            }
        }
        self.segments = segments
    }

    public func calculateSize(includeConvertedConics: Bool = true) -> Int { segments.count }
    public func hasNext() -> Bool { index < segments.count }
    /// Compose's `next(outPoints, offset)`: the points go into `outPoints` from `offset` (room for 8), and the type comes back.
    public mutating func next(_ outPoints: inout [Float], offset: Int = 0) -> PathSegment.Kind {
        precondition(outPoints.count - offset >= 8, "outPoints must have room for 8 values")
        let s = nextSegment()
        outPoints.replaceSubrange(offset ..< offset + s.points.count, with: s.points)
        return s.type
    }
    /// `DoneSegment` once the path is over (Compose's `next()`); `for` loops stop before it.
    public mutating func nextSegment() -> PathSegment { next() ?? DoneSegment }
    public mutating func next() -> PathSegment? {
        guard index < segments.count else { return nil }
        index += 1
        return segments[index - 1]
    }
}

public extension Path {
    func iterator() -> PathIterator { PathIterator(self) }
    func iterator(_ conicEvaluation: PathIterator.ConicEvaluation, tolerance: Float = 0.25) -> PathIterator {
        PathIterator(self, conicEvaluation: conicEvaluation, tolerance: tolerance)
    }
}
#endif
