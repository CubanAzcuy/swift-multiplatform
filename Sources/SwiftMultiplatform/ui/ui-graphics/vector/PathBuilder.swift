/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's PathBuilder DSL.
public final class PathBuilder {
    public private(set) var nodes: [PathNode] = []
    public init() {}
    @discardableResult public func moveTo(_ x: CGFloat, _ y: CGFloat) -> PathBuilder { nodes.append(.moveTo(x, y)); return self }
    @discardableResult public func moveToRelative(_ dx: CGFloat, _ dy: CGFloat) -> PathBuilder { nodes.append(.relativeMoveTo(dx, dy)); return self }
    @discardableResult public func lineTo(_ x: CGFloat, _ y: CGFloat) -> PathBuilder { nodes.append(.lineTo(x, y)); return self }
    @discardableResult public func lineToRelative(_ dx: CGFloat, _ dy: CGFloat) -> PathBuilder { nodes.append(.relativeLineTo(dx, dy)); return self }
    @discardableResult public func horizontalLineTo(_ x: CGFloat) -> PathBuilder { nodes.append(.horizontalTo(x)); return self }
    @discardableResult public func horizontalLineToRelative(_ dx: CGFloat) -> PathBuilder { nodes.append(.relativeHorizontalTo(dx)); return self }
    @discardableResult public func verticalLineTo(_ y: CGFloat) -> PathBuilder { nodes.append(.verticalTo(y)); return self }
    @discardableResult public func verticalLineToRelative(_ dy: CGFloat) -> PathBuilder { nodes.append(.relativeVerticalTo(dy)); return self }
    @discardableResult public func curveTo(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x3: CGFloat, _ y3: CGFloat) -> PathBuilder {
        nodes.append(.curveTo(x1, y1, x2, y2, x3, y3)); return self
    }
    @discardableResult public func curveToRelative(_ dx1: CGFloat, _ dy1: CGFloat, _ dx2: CGFloat, _ dy2: CGFloat, _ dx3: CGFloat, _ dy3: CGFloat) -> PathBuilder {
        nodes.append(.relativeCurveTo(dx1, dy1, dx2, dy2, dx3, dy3)); return self
    }
    @discardableResult public func reflectiveCurveTo(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) -> PathBuilder {
        nodes.append(.reflectiveCurveTo(x1, y1, x2, y2)); return self
    }
    @discardableResult public func quadTo(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) -> PathBuilder {
        nodes.append(.quadTo(x1, y1, x2, y2)); return self
    }
    @discardableResult public func quadToRelative(_ dx1: CGFloat, _ dy1: CGFloat, _ dx2: CGFloat, _ dy2: CGFloat) -> PathBuilder {
        nodes.append(.relativeQuadTo(dx1, dy1, dx2, dy2)); return self
    }
    @discardableResult public func reflectiveQuadTo(_ x1: CGFloat, _ y1: CGFloat) -> PathBuilder { nodes.append(.reflectiveQuadTo(x1, y1)); return self }
    @discardableResult public func reflectiveQuadToRelative(_ dx1: CGFloat, _ dy1: CGFloat) -> PathBuilder {
        nodes.append(.relativeReflectiveQuadTo(dx1, dy1)); return self
    }
    @discardableResult public func reflectiveCurveToRelative(_ dx1: CGFloat, _ dy1: CGFloat, _ dx2: CGFloat, _ dy2: CGFloat) -> PathBuilder {
        nodes.append(.relativeReflectiveCurveTo(dx1, dy1, dx2, dy2)); return self
    }
    @discardableResult public func arcToRelative(_ a: CGFloat, _ b: CGFloat, _ theta: CGFloat, _ isMoreThanHalf: Bool,
                                                 _ isPositiveArc: Bool, _ dx1: CGFloat, _ dy1: CGFloat) -> PathBuilder {
        nodes.append(.relativeArcTo(horizontalEllipseRadius: a, verticalEllipseRadius: b, theta: theta,
                                    isMoreThanHalf: isMoreThanHalf, isPositiveArc: isPositiveArc, arcStartDx: dx1, arcStartDy: dy1))
        return self
    }
    @discardableResult public func arcTo(_ rx: CGFloat, _ ry: CGFloat, _ theta: CGFloat, _ isMoreThanHalf: Bool,
                                         _ isPositiveArc: Bool, _ x: CGFloat, _ y: CGFloat) -> PathBuilder {
        nodes.append(.arcTo(horizontalEllipseRadius: rx, verticalEllipseRadius: ry, theta: theta,
                            isMoreThanHalf: isMoreThanHalf, isPositiveArc: isPositiveArc, arcStartX: x, arcStartY: y))
        return self
    }
    @discardableResult public func close() -> PathBuilder { nodes.append(.close); return self }
}
#endif
