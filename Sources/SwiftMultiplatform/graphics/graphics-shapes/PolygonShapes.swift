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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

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
    /// A pill with inner and outer radii along its outline, as a star has along its circle.
    static func pillStar(width: Float = 2, height: Float = 1, numVerticesPerRadius: Int = 8, innerRadiusRatio: Float = 0.5,
                         rounding: CornerRounding = .Unrounded, innerRounding: CornerRounding? = nil, perVertexRounding: [CornerRounding]? = nil,
                         vertexSpacing: Float = 0.5, startLocation: Float = 0, centerX: Float = 0, centerY: Float = 0) -> RoundedPolygon {
        precondition(width > 0 && height > 0, "Pill shapes must have positive width and height")
        precondition(innerRadiusRatio > 0 && innerRadiusRatio <= 1, "innerRadius must be between 0 and 1")
        let each = perVertexRounding ?? innerRounding.map { inner in (0..<numVerticesPerRadius).flatMap { _ in [rounding, inner] } }
        return RoundedPolygon(vertices: pillStarVertices(numVerticesPerRadius, width, height, innerRadiusRatio, vertexSpacing, startLocation, centerX, centerY),
                              rounding: rounding, perVertexRounding: each, centerX: centerX, centerY: centerY)
    }
}

/// The perimeter of the pill is walked at even steps, inner and outer vertices in turn, each placed by the section it falls in.
private func pillStarVertices(_ numVerticesPerRadius: Int, _ width: Float, _ height: Float, _ innerRadius: Float, _ vertexSpacing: Float,
                              _ startLocation: Float, _ centerX: Float, _ centerY: Float) -> [Float] {
    let endcapRadius = min(width, height)
    let vSegLen = max(0, height - width), hSegLen = max(0, width - height)
    let vSegHalf = vSegLen / 2, hSegHalf = hSegLen / 2
    let circlePerimeter = 2 * PolygonPi * endcapRadius * (innerRadius + (1 - innerRadius) * vertexSpacing)
    let perimeter = 2 * hSegLen + 2 * vSegLen + circlePerimeter
    var sections = [Float](repeating: 0, count: 11)
    sections[1] = vSegLen / 2
    sections[2] = sections[1] + circlePerimeter / 4
    sections[3] = sections[2] + hSegLen
    sections[4] = sections[3] + circlePerimeter / 4
    sections[5] = sections[4] + vSegLen
    sections[6] = sections[5] + circlePerimeter / 4
    sections[7] = sections[6] + hSegLen
    sections[8] = sections[7] + circlePerimeter / 4
    sections[9] = sections[8] + vSegLen / 2
    sections[10] = perimeter
    let tPerVertex = perimeter / Float(2 * numVerticesPerRadius)
    var inner = false, section = 0
    var secStart: Float = 0, secEnd = sections[1]
    var t = startLocation * perimeter
    var result: [Float] = []
    result.reserveCapacity(numVerticesPerRadius * 4)
    let rectBR = PolygonPoint(hSegHalf, vSegHalf), rectBL = PolygonPoint(-hSegHalf, vSegHalf)
    let rectTL = PolygonPoint(-hSegHalf, -vSegHalf), rectTR = PolygonPoint(hSegHalf, -vSegHalf)
    for _ in 0..<numVerticesPerRadius * 2 {
        let boundedT = t.truncatingRemainder(dividingBy: perimeter)
        if boundedT < secStart { section = 0 }
        while boundedT >= sections[(section + 1) % sections.count] {
            section = (section + 1) % sections.count
            secStart = sections[section]
            secEnd = sections[(section + 1) % sections.count]
        }
        let proportion = (boundedT - secStart) / (secEnd - secStart)
        let radius = inner ? endcapRadius * innerRadius : endcapRadius
        let quarter = proportion * PolygonPi / 2
        let vertex: PolygonPoint
        switch section {
        case 0: vertex = PolygonPoint(radius, proportion * vSegHalf)
        case 1: vertex = radialToCartesian(radius, quarter) + rectBR
        case 2: vertex = PolygonPoint(hSegHalf - proportion * hSegLen, radius)
        case 3: vertex = radialToCartesian(radius, PolygonPi / 2 + quarter) + rectBL
        case 4: vertex = PolygonPoint(-radius, vSegHalf - proportion * vSegLen)
        case 5: vertex = radialToCartesian(radius, PolygonPi + quarter) + rectTL
        case 6: vertex = PolygonPoint(-hSegHalf + proportion * hSegLen, -radius)
        case 7: vertex = radialToCartesian(radius, PolygonPi * 1.5 + quarter) + rectTR
        default: vertex = PolygonPoint(radius, -vSegHalf + proportion * vSegHalf)
        }
        result.append(vertex.x + centerX)
        result.append(vertex.y + centerY)
        t += tPerVertex
        inner.toggle()
    }
    return result
}
#endif
