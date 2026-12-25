/*
 * Copyright 2018 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; colours are ARGB words.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A mesh of triangles with a colour and a texture coordinate at every corner (`canvas.drawVertices`).
public final class Vertices {
    public let vertexMode: VertexMode
    public let positions: [Float]
    public let textureCoordinates: [Float]
    public let colors: [Int32]
    public let indices: [Int16]

    public init(vertexMode: VertexMode, positions: [CGPoint], textureCoordinates: [CGPoint], colors: [Color], indices: [Int]) {
        precondition(textureCoordinates.count == positions.count, "positions and textureCoordinates lengths must match.")
        precondition(colors.count == positions.count, "positions and colors lengths must match.")
        precondition(!indices.contains { $0 < 0 || $0 >= positions.count }, "indices values must be valid indices in the positions list.")
        self.vertexMode = vertexMode
        self.positions = positions.flatMap { [Float($0.x), Float($0.y)] }
        self.textureCoordinates = textureCoordinates.flatMap { [Float($0.x), Float($0.y)] }
        self.colors = colors.map { Vertices.argb($0) }
        self.indices = indices.map { Int16(truncatingIfNeeded: $0) }
    }
    public init(vertexMode: VertexMode, positions: [Float], textureCoordinates: [Float], colors: [Int32], indices: [Int16]) {
        precondition(positions.count % 2 == 0, "positions length must be even")
        let vertexCount = positions.count / 2
        precondition(textureCoordinates.count == positions.count, "positions and textureCoordinates lengths must match.")
        precondition(colors.count == vertexCount, "positions and colors lengths must match.")
        precondition(!indices.contains { $0 < 0 || Int($0) >= vertexCount }, "indices values must be valid indices in the positions list.")
        self.vertexMode = vertexMode
        self.positions = positions
        self.textureCoordinates = textureCoordinates
        self.colors = colors
        self.indices = indices
    }
    static func argb(_ c: Color) -> Int32 {
        func byte(_ v: Float) -> UInt32 { UInt32(max(0, min(1, v)) * 255 + 0.5) }
        return Int32(bitPattern: byte(c.a) << 24 | byte(c.r) << 16 | byte(c.g) << 8 | byte(c.b))
    }
}
#endif
