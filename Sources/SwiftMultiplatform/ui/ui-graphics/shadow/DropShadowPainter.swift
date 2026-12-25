/*
 * Copyright 2024 The Android Open Source Project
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

/// A shadow of `shape` behind what is drawn over it, with a soft edge of `shadow.radius`.
public final class DropShadowPainter: Painter {
    private let shape: Shape, shadow: GraphicsShadow, context: ShadowContext
    private var alpha: Float = 1
    private var colorFilter: ColorFilter?

    public convenience init(_ shape: Shape, _ shadow: GraphicsShadow) { self.init(shape, shadow, context: ShadowContext()) }
    init(_ shape: Shape, _ shadow: GraphicsShadow, context: ShadowContext) {
        self.shape = shape; self.shadow = shadow; self.context = context
        super.init()
    }
    public override func onDraw(_ scope: DrawScope) {
        let renderer = context.renderer(shape, scope.size, scope.layoutDirection, shadow, inner: false)
        renderer.drawShadow(scope, at: CGPoint(x: scope.origin.x + shadow.offset.x, y: scope.origin.y + shadow.offset.y), shadow: shadow,
                            alpha: max(0, min(1, alpha * shadow.alpha)), colorFilter: colorFilter)
    }
    public override func applyAlpha(_ alpha: CGFloat) -> Bool { self.alpha = Float(alpha); return true }
    public override func applyColorFilter(_ colorFilter: ColorFilter?) -> Bool { self.colorFilter = colorFilter; return true }
}
#endif
