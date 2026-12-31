/*
 * Copyright 2023 The Android Open Source Project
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
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension Modifier {
    __consuming func tvSurfaceBorder(shape: Shape, border: Border) -> Modifier { then(SurfaceBorderElement(shape: shape, border: border)) }
}

private struct SurfaceBorderElement: ModifierNodeElement {
    let shape: Shape, border: Border
    func create() -> SurfaceBorderNode { SurfaceBorderNode(shape: shape, border: border) }
    func update(_ node: SurfaceBorderNode) { node.shape = shape; node.border = border; node.invalidateDraw() }
    func inspectableProperties(_ info: inout InspectorInfo) {
        info.name = "tvSurfaceBorder"
        info.properties.append(("shape", shape)); info.properties.append(("border", border))
    }
}

private final class SurfaceBorderNode: ModifierNode, DrawModifierNode {
    var shape: Shape, border: Border
    private let outlineCache = SurfaceShapeOutlineCache()
    init(shape: Shape, border: Border) { self.shape = shape; self.border = border }
    func draw(_ scope: ContentDrawScope) {
        scope.drawContent()
        let line = border.border, shape = border.shape == ShapeTokens.BorderDefaultShape ? self.shape : border.shape
        let direction = requireLayoutDirection(), cache = outlineCache
        scope.inset(-border.inset) { s in
            s.drawOutline(cache.updatedOutline(shape: shape, size: s.size, layoutDirection: direction), brush: line.brush, style: .styled(StrokeStyle(width: line.width, cap: .round)))
        }
    }
}
#endif
