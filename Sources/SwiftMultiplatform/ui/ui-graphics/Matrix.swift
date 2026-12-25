/*
 * Copyright 2018 The Android Open Source Project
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

/// Compose's 4x4 `Matrix`: row vectors, the translation in the last row. A value here, so copies do not share `values`.
public struct Matrix: Equatable, CustomStringConvertible {
    public var values: [Float]

    public init(_ values: [Float] = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]) { self.values = values }

    public static let ScaleX = 0, SkewY = 1, Perspective0 = 3, SkewX = 4, ScaleY = 5, Perspective1 = 7
    public static let ScaleZ = 10, TranslateX = 12, TranslateY = 13, TranslateZ = 14, Perspective2 = 15

    public subscript(row: Int, column: Int) -> Float {
        get { values[row * 4 + column] }
        set { values[row * 4 + column] = newValue }
    }

    public func map(_ point: CGPoint) -> CGPoint {
        if values.count < 16 { return point }
        let x = Float(point.x), y = Float(point.y)
        let z = self[0, 3] * x + self[1, 3] * y + self[3, 3]
        let inverseZ = 1 / z
        let pZ = inverseZ.isFinite ? inverseZ : 0
        return CGPoint(x: CGFloat(pZ * (self[0, 0] * x + self[1, 0] * y + self[3, 0])),
                       y: CGFloat(pZ * (self[0, 1] * x + self[1, 1] * y + self[3, 1])))
    }

    /// The bounds of the mapped corners.
    public func map(_ rect: CGRect) -> CGRect {
        if values.count < 16 { return rect }
        let a = map(CGPoint(x: rect.minX, y: rect.minY)), b = map(CGPoint(x: rect.minX, y: rect.maxY))
        let c = map(CGPoint(x: rect.maxX, y: rect.minY)), d = map(CGPoint(x: rect.maxX, y: rect.maxY))
        let l = min(a.x, b.x, c.x, d.x), t = min(a.y, b.y, c.y, d.y)
        return CGRect(x: l, y: t, width: max(a.x, b.x, c.x, d.x) - l, height: max(a.y, b.y, c.y, d.y) - t)
    }

    private func dot(_ row: Int, _ m: Matrix, _ column: Int) -> Float {
        self[row, 0] * m[0, column] + self[row, 1] * m[1, column] + self[row, 2] * m[2, column] + self[row, 3] * m[3, column]
    }

    public static func *= (a: inout Matrix, m: Matrix) {
        if a.values.count < 16 || m.values.count < 16 { return }
        let source = a
        for row in 0..<4 { for column in 0..<4 { a[row, column] = source.dot(row, m, column) } }
    }

    public var description: String {
        (0..<4).map { row in (0..<4).map { "\(self[row, $0])" }.joined(separator: " ") + "|" }.joined(separator: "\n")
    }

    public mutating func invert() {
        if values.count < 16 { return }
        let a00 = self[0, 0], a01 = self[0, 1], a02 = self[0, 2], a03 = self[0, 3]
        let a10 = self[1, 0], a11 = self[1, 1], a12 = self[1, 2], a13 = self[1, 3]
        let a20 = self[2, 0], a21 = self[2, 1], a22 = self[2, 2], a23 = self[2, 3]
        let a30 = self[3, 0], a31 = self[3, 1], a32 = self[3, 2], a33 = self[3, 3]
        let b00 = a00 * a11 - a01 * a10, b01 = a00 * a12 - a02 * a10, b02 = a00 * a13 - a03 * a10
        let b03 = a01 * a12 - a02 * a11, b04 = a01 * a13 - a03 * a11, b05 = a02 * a13 - a03 * a12
        let b06 = a20 * a31 - a21 * a30, b07 = a20 * a32 - a22 * a30, b08 = a20 * a33 - a23 * a30
        let b09 = a21 * a32 - a22 * a31, b10 = a21 * a33 - a23 * a31, b11 = a22 * a33 - a23 * a32
        let det = b00 * b11 - b01 * b10 + b02 * b09 + b03 * b08 - b04 * b07 + b05 * b06
        if det == 0 { return }
        let invDet = 1 / det
        self[0, 0] = (a11 * b11 - a12 * b10 + a13 * b09) * invDet
        self[0, 1] = (-a01 * b11 + a02 * b10 - a03 * b09) * invDet
        self[0, 2] = (a31 * b05 - a32 * b04 + a33 * b03) * invDet
        self[0, 3] = (-a21 * b05 + a22 * b04 - a23 * b03) * invDet
        self[1, 0] = (-a10 * b11 + a12 * b08 - a13 * b07) * invDet
        self[1, 1] = (a00 * b11 - a02 * b08 + a03 * b07) * invDet
        self[1, 2] = (-a30 * b05 + a32 * b02 - a33 * b01) * invDet
        self[1, 3] = (a20 * b05 - a22 * b02 + a23 * b01) * invDet
        self[2, 0] = (a10 * b10 - a11 * b08 + a13 * b06) * invDet
        self[2, 1] = (-a00 * b10 + a01 * b08 - a03 * b06) * invDet
        self[2, 2] = (a30 * b04 - a31 * b02 + a33 * b00) * invDet
        self[2, 3] = (-a20 * b04 + a21 * b02 - a23 * b00) * invDet
        self[3, 0] = (-a10 * b09 + a11 * b07 - a12 * b06) * invDet
        self[3, 1] = (a00 * b09 - a01 * b07 + a02 * b06) * invDet
        self[3, 2] = (-a30 * b03 + a31 * b01 - a32 * b00) * invDet
        self[3, 3] = (a20 * b03 - a21 * b01 + a22 * b00) * invDet
    }

    public mutating func reset() { self = Matrix() }
    public mutating func setFrom(_ matrix: Matrix) {
        if values.count < 16 || matrix.values.count < 16 { return }
        self = matrix
    }

    private static func sinCos(_ degrees: Float) -> (Float, Float) {
        let r = Double(degrees) * (Double.pi / 180)
        return (Float(sin(r)), Float(cos(r)))
    }

    public mutating func rotateX(_ degrees: Float) {
        if values.count < 16 { return }
        let (s, c) = Self.sinCos(degrees)
        for row in 0..<4 {
            let a1 = self[row, 1], a2 = self[row, 2]
            self[row, 1] = a1 * c - a2 * s
            self[row, 2] = a1 * s + a2 * c
        }
    }
    public mutating func rotateY(_ degrees: Float) {
        if values.count < 16 { return }
        let (s, c) = Self.sinCos(degrees)
        for row in 0..<4 {
            let a0 = self[row, 0], a2 = self[row, 2]
            self[row, 0] = a0 * c + a2 * s
            self[row, 2] = -a0 * s + a2 * c
        }
    }
    public mutating func rotateZ(_ degrees: Float) {
        if values.count < 16 { return }
        let (s, c) = Self.sinCos(degrees)
        for column in 0..<4 {
            let a0 = self[0, column], a1 = self[1, column]
            self[0, column] = c * a0 + s * a1
            self[1, column] = -s * a0 + c * a1
        }
    }

    public mutating func scale(x: Float = 1, y: Float = 1, z: Float = 1) {
        if values.count < 16 { return }
        for column in 0..<4 { self[0, column] *= x; self[1, column] *= y; self[2, column] *= z }
    }

    public mutating func translate(x: Float = 0, y: Float = 0, z: Float = 0) {
        if values.count < 16 { return }
        for column in 0..<4 {
            self[3, column] = self[0, column] * x + self[1, column] * y + self[2, column] * z + self[3, column]
        }
    }

    public mutating func resetToPivotedTransform(pivotX: Float = 0, pivotY: Float = 0, translationX: Float = 0,
                                                 translationY: Float = 0, translationZ: Float = 0, rotationX: Float = 0,
                                                 rotationY: Float = 0, rotationZ: Float = 0, scaleX: Float = 1,
                                                 scaleY: Float = 1, scaleZ: Float = 1) {
        if values.count < 16 { return }
        let (rsx, rcx) = Self.sinCos(rotationX)
        var v11 = rcx, v12 = rsx, v21 = -rsx, v22 = rcx
        let v31 = translationY * rcx - translationZ * rsx
        var v32 = translationY * rsx + translationZ * rcx
        let (rsy, rcy) = Self.sinCos(rotationY)
        var v00 = rcy, v02 = -rsy, v10 = v12 * rsy
        v12 *= rcy
        var v20 = v22 * rsy
        v22 *= rcy
        let v30 = translationX * rcy + v32 * rsy
        v32 = -translationX * rsy + v32 * rcy
        let (rsz, rcz) = Self.sinCos(rotationZ)
        let a10 = v10
        v10 = -rsz * v00 + rcz * v10
        v00 = rcz * v00 + rsz * a10
        var v01 = rsz * v11
        v11 *= rcz
        let a12 = v12
        v12 = -rsz * v02 + rcz * a12
        v02 = rcz * v02 + rsz * a12
        v00 *= scaleX; v01 *= scaleX; v02 *= scaleX
        v10 *= scaleY; v11 *= scaleY; v12 *= scaleY
        v20 *= scaleZ; v21 *= scaleZ; v22 *= scaleZ
        values.replaceSubrange(0..<16, with: [
            v00, v01, v02, 0,
            v10, v11, v12, 0,
            v20, v21, v22, 0,
            -pivotX * v00 - pivotY * v10 + v30 + pivotX,
            -pivotX * v01 - pivotY * v11 + v31 + pivotY,
            -pivotX * v02 - pivotY * v12 + v32,
            1,
        ])
    }

    public func isIdentity() -> Bool { values == Matrix().values }

    /// Whether points are divided by something: what a flat transform cannot do.
    var hasPerspective: Bool { values.count >= 16 && (values[3] != 0 || values[7] != 0 || values[15] != 1) }

    /// The flat part, which is what paths take here: perspective is dropped.
    var affine: CGAffineTransform {
        CGAffineTransform(a: CGFloat(self[0, 0]), b: CGFloat(self[0, 1]), c: CGFloat(self[1, 0]), d: CGFloat(self[1, 1]),
                          tx: CGFloat(self[3, 0]), ty: CGFloat(self[3, 1]))
    }
}

public extension GraphicsCanvas {
    /// As Compose's `concat(matrix)`, the perspective too (an android.graphics.Matrix of it: what concerns z is left out).
    /// What is drawn afterwards is seen through it until the canvas is restored.
    func concat(_ matrix: Matrix) {
        if matrix.hasPerspective, project(matrix) { return }
        concat(matrix.affine)
    }
}
public extension Path {
    func transform(_ matrix: Matrix) { transform(matrix.affine) }
}
public extension DrawTransform {
    mutating func transform(_ matrix: Matrix) {
        if matrix.hasPerspective, let end = recorder.beginProjected(matrix, at: origin) { ends.append(end); return }
        transform(matrix.affine)
    }
}
#endif
