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
// Modified for SwiftMultiplatform: translated to Swift: the Mesh, its specification and shaders are Kotlin's (the file of the same name), told one patch at a time in the frame.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android)

/// Draws the patches with android.graphics.Mesh (Android 14), and as before on a canvas over a bitmap, which has no hardware.
final class MeshGradientRendererV34Impl: BaseShaderMeshGradientRenderer {
    private static var nextID: Int32 = 1
    private let id: Int32
    private var sent = false
    private var fallback: DefaultMeshGradientRenderer?

    override init() { id = Self.nextID; Self.nextID += 1; super.init() }
    deinit { if sent { Freed.lock.lock(); Freed.meshes.append(id); Freed.lock.unlock() } }

    override func drawFallbackIfNeeded(_ scope: DrawScope, _ config: MeshGradientConfig) -> Bool {
        if scope.recorder.sink == nil { return false }
        let renderer = fallback ?? DefaultMeshGradientRenderer()
        fallback = renderer
        renderer.draw(scope, config)
        return true
    }

    override func drawPatches(_ scope: DrawScope, _ subdivisionsU: Int, _ subdivisionsV: Int, _ patchCount: Int, _ bounds: CGSize,
                              _ patches: (_ drawPatch: (Int, Bool, [Float], [Float], [Float], [Float], [Float], [Float]) -> Void) -> Void) {
        let r = scope.recorder
        sent = true
        r.with { dx, dy in
            let x = (scope.origin.x + dx) * r.scale, y = (scope.origin.y + dy) * r.scale
            patches { patch, bicubic, locations, colors, left, right, top, bottom in
                r.put(Op.mesh)
                for v in [id, Int32(subdivisionsU), Int32(subdivisionsV)] { r.put(v) }
                r.put(bounds.width); r.put(bounds.height); r.put(Int32(patchCount)); r.put(Int32(patch)); r.put(bicubic ? 1 : Int32(0))
                r.put(x); r.put(y); r.put(CGFloat(max(0, min(1, r.alphaMultiplier))))
                for list in [locations, colors, left, right, top, bottom] { for v in list { r.put(Int32(bitPattern: v.bitPattern)) } }
            }
        }
    }
}
#endif
#endif
