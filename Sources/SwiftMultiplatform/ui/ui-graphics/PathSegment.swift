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

    init(_ type: Kind, _ points: [Float] = [], _ weight: Float = 0) {
        self.type = type; self.points = points; self.weight = weight
    }
    public var description: String { "PathSegment(type=\(type), points=\(points), weight=\(weight))" }
}

public let DoneSegment = PathSegment(.done)
public let CloseSegment = PathSegment(.close)
#endif
