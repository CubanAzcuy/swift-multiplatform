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
// Modified for SwiftMultiplatform: translated to Swift. Sizes are in pixels, as there.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

private let minSubdivision = 4
private let maxSubdivision = 64
private let targetPxPerSegment: CGFloat = 8

func meshGradientPointIndex(_ row: Int, _ col: Int, _ columns: Int) -> Int { row * (columns + 1) + col }

/// How many points each way a patch is cut into, from the largest patch.
func calculateMeshGradientSubdivisions(_ rows: Int, _ columns: Int, _ positions: [Float], _ size: CGSize) -> (Int, Int) {
    var maxW: CGFloat = 0, maxH: CGFloat = 0
    for patchIdx in 0..<rows * columns {
        let row = patchIdx / columns, column = patchIdx % columns
        func point(_ r: Int, _ c: Int) -> CGPoint {
            let i = meshGradientPointIndex(r, c, columns) * 2
            return CGPoint(x: CGFloat(positions[i]) * size.width, y: CGFloat(positions[i + 1]) * size.height)
        }
        let tl = point(row, column), tr = point(row, column + 1), bl = point(row + 1, column), br = point(row + 1, column + 1)
        func dist(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(b.x - a.x, b.y - a.y) }
        maxW = max(maxW, (dist(tl, tr) + dist(bl, br)) * 0.5)
        maxH = max(maxH, (dist(tl, bl) + dist(tr, br)) * 0.5)
    }
    func count(_ v: CGFloat) -> Int {
        v.isFinite ? min(maxSubdivision, max(minSubdivision, Int((v / targetPxPerSegment).rounded(.up)))) : maxSubdivision
    }
    return (count(maxW), count(maxH))
}
#endif
