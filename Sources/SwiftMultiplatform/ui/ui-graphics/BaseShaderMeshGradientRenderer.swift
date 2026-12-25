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
// Modified for SwiftMultiplatform: translated to Swift: the triangles' points (buildVertexAndIndexBuffer) are made by MeshGradientRendererV34Impl in Kotlin.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android)

/// Hands every patch's corners, colours and bezier offsets to a renderer whose shaders do the rest.
class BaseShaderMeshGradientRenderer: MeshGradientRenderer {
    private var baseMeshColorsOkLab: [Float] = []
    private var cachedBaseMeshColors: [Color] = []
    private var patchPointsLocation = [Float](repeating: 0, count: 8)
    private var patchAndNeighborsColors = [Float](repeating: 0, count: 64)
    private var patchPointsLBO = [Float](repeating: 0, count: 8), patchPointsRBO = [Float](repeating: 0, count: 8)
    private var patchPointsTBO = [Float](repeating: 0, count: 8), patchPointsBBO = [Float](repeating: 0, count: 8)

    func drawFallbackIfNeeded(_ scope: DrawScope, _ config: MeshGradientConfig) -> Bool { false }

    /// Before the patches of one drawing: how finely each is cut, their number and the drawing's size in pixels.
    func drawPatches(_ scope: DrawScope, _ subdivisionsU: Int, _ subdivisionsV: Int, _ patchCount: Int, _ bounds: CGSize,
                     _ patches: (_ drawPatch: (Int, Bool, [Float], [Float], [Float], [Float], [Float], [Float]) -> Void) -> Void) {
        fatalError("abstract")
    }

    func draw(_ scope: DrawScope, _ config: MeshGradientConfig) {
        if drawFallbackIfNeeded(scope, config) { return }
        let px = CGSize(width: scope.size.width * scope.recorder.scale, height: scope.size.height * scope.recorder.scale)
        guard px.width > 0, px.height > 0 else { return }
        let (subdivisionsU, subdivisionsV) = calculateMeshGradientSubdivisions(config.rows, config.columns, config.positions, px)
        let colorsArraySize = (config.rows + 1) * (config.columns + 1) * 4
        if baseMeshColorsOkLab.count != colorsArraySize {
            baseMeshColorsOkLab = [Float](repeating: 0, count: colorsArraySize)
            cachedBaseMeshColors = []
        }
        convertBaseMeshColorsToOkLab(config.colors)
        let numberOfPatches = config.rows * config.columns
        drawPatches(scope, subdivisionsU, subdivisionsV, numberOfPatches, px) { drawPatch in
            for patchIdx in 0..<numberOfPatches {
                readLocationDataOfPatchPoints(patchIdx, config.columns, config.positions, px, &patchPointsLocation)
                readColorDataOfPatchPointsAndNeighbors(patchIdx, config.rows, config.columns)
                readLocationDataOfPatchPoints(patchIdx, config.columns, config.leftBezierOffsets, px, &patchPointsLBO)
                readLocationDataOfPatchPoints(patchIdx, config.columns, config.rightBezierOffsets, px, &patchPointsRBO)
                readLocationDataOfPatchPoints(patchIdx, config.columns, config.topBezierOffsets, px, &patchPointsTBO)
                readLocationDataOfPatchPoints(patchIdx, config.columns, config.bottomBezierOffsets, px, &patchPointsBBO)
                drawPatch(patchIdx, config.hasBicubicColor, patchPointsLocation, patchAndNeighborsColors, patchPointsLBO,
                          patchPointsRBO, patchPointsTBO, patchPointsBBO)
            }
        }
    }

    private func convertBaseMeshColorsToOkLab(_ input: [Color]) {
        let cached = cachedBaseMeshColors.count == input.count
        for i in input.indices {
            if cached && cachedBaseMeshColors[i] == input[i] { continue }
            let color = input[i].toOklab()
            baseMeshColorsOkLab[i * 4] = color.0
            baseMeshColorsOkLab[i * 4 + 1] = color.1
            baseMeshColorsOkLab[i * 4 + 2] = color.2
            baseMeshColorsOkLab[i * 4 + 3] = input[i].a
        }
        cachedBaseMeshColors = input
    }

    private func readLocationDataOfPatchPoints(_ patchIdx: Int, _ columns: Int, _ inArray: [Float], _ size: CGSize, _ outArray: inout [Float]) {
        let patchRow = patchIdx / columns, patchCol = patchIdx % columns
        let strideWidth = columns + 1
        let top = (patchRow * strideWidth + patchCol) * 2, bottom = top + strideWidth * 2
        let w = Float(size.width), h = Float(size.height)
        outArray[0] = inArray[top] * w; outArray[1] = inArray[top + 1] * h
        outArray[2] = inArray[top + 2] * w; outArray[3] = inArray[top + 3] * h
        outArray[4] = inArray[bottom] * w; outArray[5] = inArray[bottom + 1] * h
        outArray[6] = inArray[bottom + 2] * w; outArray[7] = inArray[bottom + 3] * h
    }

    private func readColorDataOfPatchPointsAndNeighbors(_ patchIdx: Int, _ rows: Int, _ columns: Int) {
        let patchRow = patchIdx / columns, patchCol = patchIdx % columns
        for r in 0..<4 {
            for c in 0..<4 {
                let row = min(max(patchRow - 1 + r, 0), rows), col = min(max(patchCol - 1 + c, 0), columns)
                let writeIndex = (r * 4 + c) * 4, readIndex = (row * (columns + 1) + col) * 4
                for k in 0..<4 { patchAndNeighborsColors[writeIndex + k] = baseMeshColorsOkLab[readIndex + k] }
            }
        }
    }
}
#endif
#endif
