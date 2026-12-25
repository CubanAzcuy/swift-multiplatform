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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What a mesh gradient's block sets its corners through. Positions and control points are fractions of the drawing's size.
public protocol MeshGradientScope: AnyObject {
    var rows: Int { get }
    var columns: Int { get }
    func setVertex(row: Int, column: Int, position: CGPoint, color: Color, leftControlPoint: CGPoint, topControlPoint: CGPoint,
                   rightControlPoint: CGPoint, bottomControlPoint: CGPoint)
}
public extension MeshGradientScope {
    func setVertex(row: Int, column: Int, position: CGPoint, color: Color, leftControlPoint: CGPoint = .Unspecified,
                   topControlPoint: CGPoint = .Unspecified, rightControlPoint: CGPoint = .Unspecified,
                   bottomControlPoint: CGPoint = .Unspecified) {
        setVertex(row: row, column: column, position: position, color: color, leftControlPoint: leftControlPoint,
                  topControlPoint: topControlPoint, rightControlPoint: rightControlPoint, bottomControlPoint: bottomControlPoint)
    }
}

/// A grid of `rows` × `columns` patches with a colour at every corner, their edges cubic curves.
public final class MeshGradientPainter: Painter {
    private let block: (MeshGradientScope) -> Void
    private let gradientConfig: MeshGradientConfig
    private let gradientRenderer = DefaultMeshGradientRenderer()

    public init(rows: Int, columns: Int, hasBicubicColor: Bool = false, _ block: @escaping (MeshGradientScope) -> Void) {
        self.block = block
        gradientConfig = MeshGradientConfig(rows, columns, hasBicubicColor)
        super.init()
    }
    public override func onDraw(_ scope: DrawScope) {
        gradientConfig.configure(block)
        gradientRenderer.draw(scope, gradientConfig)
    }
}
#endif
