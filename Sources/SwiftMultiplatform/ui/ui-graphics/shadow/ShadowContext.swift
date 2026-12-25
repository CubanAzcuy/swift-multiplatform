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
// Modified for SwiftMultiplatform: with AndroidShadowContext: what a painter made for a shape at a size is kept and shared.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's ShadowContext: hands out the painters of drop and inner shadows, which share what they make.
public final class ShadowContext {
    private struct Key: Equatable { let shape: Shape, size: CGSize, direction: LayoutDirection, scale: CGFloat, shadow: GraphicsShadow, inner: Bool }
    private var cache: [(Key, ShadowRenderer)] = []
    private static let most = 64

    public init() {}

    public func createInnerShadowPainter(_ shape: Shape, _ shadow: GraphicsShadow) -> InnerShadowPainter {
        InnerShadowPainter(shape, shadow, context: self)
    }
    public func createDropShadowPainter(_ shape: Shape, _ shadow: GraphicsShadow) -> DropShadowPainter {
        DropShadowPainter(shape, shadow, context: self)
    }
    public func clearCache() { cache = [] }

    func renderer(_ shape: Shape, _ size: CGSize, _ direction: LayoutDirection, _ shadow: GraphicsShadow, inner: Bool) -> ShadowRenderer {
        var shadow = shadow
        if !inner { shadow.offset = .zero }     // a drop shadow is the same picture wherever it falls
        #if !(os(Android) || os(Linux))
        // Not part of the blurred mask: a shadow fading or changing colour keeps the one it has.
        shadow.color = .black; shadow.alpha = 1; shadow.brush = nil; shadow.blendMode = .srcOver
        #endif
        let key = Key(shape: shape, size: size, direction: direction, scale: PixelGrid.scale, shadow: shadow, inner: inner)
        if let i = cache.firstIndex(where: { $0.0 == key }) {
            let found = cache.remove(at: i)
            cache.append(found)
            return found.1
        }
        let made = ShadowRenderer(shape.createOutline(size: size, layoutDirection: direction), shadow, inner: inner)
        cache.append((key, made))
        if cache.count > Self.most { cache.removeFirst() }
        return made
    }
}
#endif
