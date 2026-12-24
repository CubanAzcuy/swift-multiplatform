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
// Modified for SwiftMultiplatform: translated to Swift. Not here yet: pillStar.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

public extension RoundedPolygon {
    static func circle(numVertices: Int = 8, radius: Float = 1, centerX: Float = 0, centerY: Float = 0) -> RoundedPolygon {
        precondition(numVertices >= 3, "Circle must have at least three vertices")
        return RoundedPolygon(numVertices: numVertices, radius: radius / Float(cos(Double(PolygonPi / Float(numVertices)))), centerX: centerX, centerY: centerY, rounding: CornerRounding(radius: radius))
    }
    static func rectangle(width: Float = 2, height: Float = 2, rounding: CornerRounding = .Unrounded, perVertexRounding: [CornerRounding]? = nil, centerX: Float = 0, centerY: Float = 0) -> RoundedPolygon {
        let l = centerX - width / 2, t = centerY - height / 2, r = centerX + width / 2, b = centerY + height / 2
        return RoundedPolygon(vertices: [r, b, l, b, l, t, r, t], rounding: rounding, perVertexRounding: perVertexRounding, centerX: centerX, centerY: centerY)
    }
    static func star(numVerticesPerRadius: Int, radius: Float = 1, innerRadius: Float = 0.5, rounding: CornerRounding = .Unrounded, innerRounding: CornerRounding? = nil,
                     perVertexRounding: [CornerRounding]? = nil, centerX: Float = 0, centerY: Float = 0) -> RoundedPolygon {
        precondition(radius > 0 && innerRadius > 0, "Star radii must both be greater than 0")
        precondition(innerRadius < radius, "innerRadius must be less than radius")
        let step = PolygonPi / Float(numVerticesPerRadius), center = PolygonPoint(centerX, centerY)
        let v = (0..<numVerticesPerRadius).flatMap { i -> [Float] in
            let a = radialToCartesian(radius, step * 2 * Float(i)) + center, b = radialToCartesian(innerRadius, step * Float(2 * i + 1)) + center
            return [a.x, a.y, b.x, b.y]
        }
        let each = perVertexRounding ?? innerRounding.map { inner in (0..<numVerticesPerRadius).flatMap { _ in [rounding, inner] } }
        return RoundedPolygon(vertices: v, rounding: rounding, perVertexRounding: each, centerX: centerX, centerY: centerY)
    }
    static func pill(width: Float = 2, height: Float = 1, smoothing: Float = 0, centerX: Float = 0, centerY: Float = 0) -> RoundedPolygon {
        precondition(width > 0 && height > 0, "Pill shapes must have positive width and height")
        let w = width / 2, h = height / 2
        return RoundedPolygon(vertices: [w + centerX, h + centerY, -w + centerX, h + centerY, -w + centerX, -h + centerY, w + centerX, -h + centerY],
                              rounding: CornerRounding(radius: min(w, h), smoothing: smoothing), centerX: centerX, centerY: centerY)
    }
}
#endif
