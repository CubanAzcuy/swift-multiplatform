/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Colours are kept as they are given.
#if canImport(UIKit)
import UIKit
import simd
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

final class MeshGradientConfig {
    let rows: Int, columns: Int
    var hasBicubicColor: Bool
    private let gradientScopeImpl: MeshGradientScopeImpl
    var positions: [Float] { gradientScopeImpl.positions }
    var colors: [Color] { gradientScopeImpl.colors }
    var leftBezierOffsets: [Float] { gradientScopeImpl.leftBezierOffsets }
    var rightBezierOffsets: [Float] { gradientScopeImpl.rightBezierOffsets }
    var topBezierOffsets: [Float] { gradientScopeImpl.topBezierOffsets }
    var bottomBezierOffsets: [Float] { gradientScopeImpl.bottomBezierOffsets }

    init(_ rows: Int, _ columns: Int, _ hasBicubicColor: Bool = false) {
        precondition(rows > 0 && columns > 0, "Rows and Columns must be greater than 0. rows: \(rows), columns: \(columns)")
        self.rows = rows; self.columns = columns; self.hasBicubicColor = hasBicubicColor
        gradientScopeImpl = MeshGradientScopeImpl(rows, columns)
    }
    func configure(_ block: (MeshGradientScope) -> Void) {
        gradientScopeImpl.reset()
        block(gradientScopeImpl)
        inferBezierControlPointsIfRequired()
    }
    /// A control point not given lies a third of the way to the neighbour, along the line through both neighbours.
    private func inferBezierControlPointsIfRequired() {
        let columnsPlusOne = columns + 1
        let s = gradientScopeImpl
        func at(_ a: [Float], _ i: Int) -> CGPoint { CGPoint(x: CGFloat(a[i]), y: CGFloat(a[i + 1])) }
        func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }
        func third(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
            let d = distance(b, a)
            return d == 0 ? .zero : CGPoint(x: (b.x - a.x) / d * 0.33, y: (b.y - a.y) / d * 0.33)
        }
        func infer(_ a: inout [Float], _ i: Int, _ direction: CGPoint, _ length: CGFloat) {
            guard a[i].isNaN && a[i + 1].isNaN else { return }
            a[i] = Float(direction.x * length); a[i + 1] = Float(direction.y * length)
        }
        for row in 0...rows {
            for column in 0...columns {
                let index = (row * columnsPlusOne + column) * 2
                let current = at(s.positions, index)
                let left = at(s.positions, column > 0 ? index - 2 : index)
                let right = at(s.positions, column < columns ? index + 2 : index)
                let horizontal = third(left, right)
                infer(&s.leftBezierOffsets, index, horizontal, -distance(left, current))
                infer(&s.rightBezierOffsets, index, horizontal, distance(right, current))
                let top = at(s.positions, row > 0 ? index - 2 * columnsPlusOne : index)
                let bottom = at(s.positions, row < rows ? index + 2 * columnsPlusOne : index)
                let vertical = third(top, bottom)
                infer(&s.topBezierOffsets, index, vertical, -distance(top, current))
                infer(&s.bottomBezierOffsets, index, vertical, distance(bottom, current))
            }
        }
    }
}

private final class MeshGradientScopeImpl: MeshGradientScope {
    let rows: Int, columns: Int
    var positions: [Float] = [], leftBezierOffsets: [Float] = [], rightBezierOffsets: [Float] = []
    var topBezierOffsets: [Float] = [], bottomBezierOffsets: [Float] = []
    var colors: [Color] = []

    init(_ rows: Int, _ columns: Int) {
        self.rows = rows; self.columns = columns
        let n = (rows + 1) * (columns + 1)
        positions = [Float](repeating: 0, count: n * 2)
        colors = [Color](repeating: .clear, count: n)
        leftBezierOffsets = [Float](repeating: .nan, count: n * 2); rightBezierOffsets = [Float](repeating: .nan, count: n * 2)
        topBezierOffsets = [Float](repeating: .nan, count: n * 2); bottomBezierOffsets = [Float](repeating: .nan, count: n * 2)
    }
    /// In place: an animated mesh is configured again at every frame.
    func reset() {
        for i in positions.indices {
            positions[i] = 0
            leftBezierOffsets[i] = .nan; rightBezierOffsets[i] = .nan; topBezierOffsets[i] = .nan; bottomBezierOffsets[i] = .nan
        }
        for i in colors.indices { colors[i] = .clear }
    }
    func setVertex(row: Int, column: Int, position: CGPoint, color: Color, leftControlPoint: CGPoint, topControlPoint: CGPoint,
                   rightControlPoint: CGPoint, bottomControlPoint: CGPoint) {
        precondition(row >= 0 && row <= rows, "row (\(row)) must be in range 0..\(rows)")
        precondition(column >= 0 && column <= columns, "column (\(column)) must be in range 0..\(columns)")
        let index = (row * (columns + 1) + column) * 2
        func set(_ a: inout [Float], _ p: CGPoint) { a[index] = Float(p.x); a[index + 1] = Float(p.y) }
        set(&positions, position)
        colors[index / 2] = color
        set(&leftBezierOffsets, leftControlPoint)
        set(&rightBezierOffsets, rightControlPoint)
        set(&topBezierOffsets, topControlPoint)
        set(&bottomBezierOffsets, bottomControlPoint)
    }
}
#endif
