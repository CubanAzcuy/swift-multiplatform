/*
 * Copyright 2022 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// One piece of a path: `points` holds x and y in turn, the first one being where the piece starts.
public struct PathSegment: Hashable, CustomStringConvertible {
    /// Compose's `PathSegment.Type`; Swift takes that name for itself.
    public enum Kind: Hashable { case move, line, quadratic, conic, cubic, close, done }
    public let type: Kind
    public let points: [Float]
    /// Only a conic has one.
    public let weight: Float

    /// Compose's constructor: `points` must be as many as the type has, and only a conic has a weight.
    public init(type: Kind, points: [Float], weight: Float = 0) {
        let count: Int
        switch type { case .move: count = 1; case .line: count = 2; case .quadratic, .conic: count = 3; case .cubic: count = 4; case .close, .done: count = 0 }
        precondition(points.count == count * 2, "The number of points for \(type) must be \(count * 2) (got \(points.count))")
        precondition(type == .conic || weight == 0, "The weight for \(type) must be 0 (got \(weight))")
        self.init(type, points, weight)
    }

    init(_ type: Kind, _ points: [Float] = [], _ weight: Float = 0) {
        self.type = type; self.points = points; self.weight = weight
    }
    public var description: String { "PathSegment(type=\(type), points=\(points), weight=\(weight))" }
}

public let DoneSegment = PathSegment(.done)
public let CloseSegment = PathSegment(.close)
#endif
