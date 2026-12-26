/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: BlurScope and the progressive Modifier.blur, translated to Swift. The uniform Modifier.blur is in Modifier.swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What the progressive `Modifier.blur { }` is told.
public struct BlurScope {
    /// The size of the element, in points.
    public internal(set) var size: CGSize
    public let density: CGFloat
    public let fontScale: CGFloat
    public var blurRadiusSpec = BlurRadiusSpec.uniform(0)
    public var edgeTreatment = BlurredEdgeTreatment.Rectangle
    public var alpha: CGFloat = 1
}

public extension Modifier {
    __consuming func blur(_ blurRadiusSpec: BlurRadiusSpec, edgeTreatment: BlurredEdgeTreatment = .Rectangle, alpha: CGFloat = 1,
              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        blur(file: file, line: line, column: column) {
            $0.blurRadiusSpec = blurRadiusSpec
            $0.edgeTreatment = edgeTreatment
            $0.alpha = alpha
        }
    }

    /// The block is read in the draw phase: state it reads only redraws the layer.
    __consuming func blur(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ block: @escaping (inout BlurScope) -> Void) -> Modifier {
        graphicsLayer(file: file, line: line, column: column) { layer in
            let density = Density(density: layer.density)
            var scope = BlurScope(size: layer.size, density: density.density, fontScale: density.fontScale)
            block(&scope)
            let maskShape = scope.edgeTreatment.shape
            if scope.blurRadiusSpec == .uniform(0) {
                layer.renderEffect = nil
            } else {
                layer.renderEffect = scope.blurRadiusSpec.createRenderEffect(size: layer.size, density: density, edgeTreatment: maskShape == nil ? .decal : .clamp)
            }
            layer.alpha = scope.alpha
            layer.clip = maskShape != nil
            layer.shape = maskShape ?? .rectangle
        }
    }
}
#endif
