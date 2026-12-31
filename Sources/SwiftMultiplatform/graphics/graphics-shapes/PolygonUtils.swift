/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift, with Point.kt. A point is a SIMD2.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

package typealias PolygonPoint = SIMD2<Float>

func polygonDistance(_ x: Float, _ y: Float) -> Float { (x * x + y * y).squareRoot() }
func directionVector(_ x: Float, _ y: Float) -> PolygonPoint {
    let d = polygonDistance(x, y)
    precondition(d > 0, "Required distance greater than zero")
    return PolygonPoint(x / d, y / d)
}
func radialToCartesian(_ radius: Float, _ angle: Float) -> PolygonPoint { PolygonPoint(Float(cos(Double(angle))), Float(sin(Double(angle)))) * radius }
package let PolygonDistanceEpsilon: Float = 1e-4, PolygonAngleEpsilon: Float = 1e-6, PolygonPi = Float(Double.pi), PolygonTwoPi = 2 * Float(Double.pi)
func polygonAngle(_ x: Float, _ y: Float) -> Float { (Float(atan2(Double(y), Double(x))) + PolygonTwoPi).truncatingRemainder(dividingBy: PolygonTwoPi) }
func polygonInterpolate(_ a: Float, _ b: Float, _ f: Float) -> Float { (1 - f) * a + f * b }
func positiveModulo(_ n: Float, _ m: Float) -> Float { (n.truncatingRemainder(dividingBy: m) + m).truncatingRemainder(dividingBy: m) }

extension SIMD2 where Scalar == Float {
    var rotated90: Self { Self(-y, x) }
    package var distance: Float { (x * x + y * y).squareRoot() }
    func dot(_ o: Self) -> Float { x * o.x + y * o.y }
    func clockwise(_ o: Self) -> Bool { x * o.y - y * o.x > 0 }
    var direction: Self {
        let d = distance
        precondition(d > 0, "Can't get the direction of a 0-length vector")
        return self / d
    }
}

/// Where between the two ends `f` is smallest, assuming it has one valley.
func findMinimum(_ v0: Float, _ v1: Float, tolerance: Float = 1e-3, _ f: (Float) -> Float) -> Float {
    var a = v0, b = v1
    while b - a > tolerance {
        let c1 = (2 * a + b) / 3, c2 = (2 * b + a) / 3
        if f(c1) < f(c2) { b = c2 } else { a = c1 }
    }
    return (a + b) / 2
}
#endif
