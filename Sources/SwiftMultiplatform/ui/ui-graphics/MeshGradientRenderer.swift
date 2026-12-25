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
// Modified for SwiftMultiplatform: translated to Swift. With the choice MeshGradientRenderer.android.kt makes.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What draws a mesh gradient's patches.
protocol MeshGradientRenderer: AnyObject {
    func draw(_ scope: DrawScope, _ config: MeshGradientConfig)
}

/// Android 14 draws the patches as android.graphics.Mesh; before that, and on the other platforms, they are cut up here.
func makeMeshGradientRenderer() -> MeshGradientRenderer {
    #if os(Android)
    if android_get_device_api_level() >= 34 { return MeshGradientRendererV34Impl() }
    #endif
    return DefaultMeshGradientRenderer()
}
#endif
