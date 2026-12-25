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
// Modified for SwiftMultiplatform: with the renderers of DropShadowPainter.kt and InnerShadowPainter.kt. Apple: the mask is made on the processor (ShadowMask.swift); Android and Linux: the canvas blurs the shape as it is drawn.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// One shadow of one outline.
final class ShadowRenderer {
    let outline: Outline, shadow: GraphicsShadow, inner: Bool
    #if !(os(Android) || os(Linux))
    private var made: (scale: CGFloat, mask: ShadowMask?)?
    #endif
    init(_ outline: Outline, _ shadow: GraphicsShadow, inner: Bool) { self.outline = outline; self.shadow = shadow; self.inner = inner }

    /// The path, and for what Compose draws as a rounded rectangle (simple corners) its one radius.
    private var shapeParts: (path: Path, rect: CGRect, corner: CGFloat?) {
        let p = Path(); p.addOutline(outline)
        switch outline {
        case .rectangle(let r): return (p, r, 0)
        case let .rounded(r, tl, tr, br, bl): return (p, r, tl == tr && tr == br && br == bl ? tl : nil)
        case .generic(let g): return (p, g.getBounds(), nil)
        }
    }
    private static func roundRect(_ r: CGRect, _ corner: CGFloat) -> Path {
        let p = Path()
        if corner > 0 { p.addRoundRect(r, cornerRadius: min(corner, min(r.width, r.height) / 2)) } else { p.addRect(r) }
        return p
    }

    func drawShadow(_ scope: DrawScope, at o: CGPoint, shadow: GraphicsShadow, alpha: Float, colorFilter: ColorFilter?) {
        guard scope.size.width > 0, scope.size.height > 0 else { return }
        let (path, rect, corner) = shapeParts
        let radius = max(0, shadow.radius), spread = shadow.spread
        let brush = shadow.brush
        let color = shadow.color
        let r = scope.recorder
        let was = (r.blendMode, r.alphaMultiplier, r.colorFilter)
        defer { (r.blendMode, r.alphaMultiplier, r.colorFilter) = was }
        if let colorFilter { r.colorFilter = colorFilter }
        r.blendMode = shadow.blendMode
        let paint = brush ?? .solid(color)

        #if os(Android) || os(Linux)
        let layerAlpha = alpha * was.1
        r.alphaMultiplier = 1
        if !inner {
            // The shape that is blurred: a rounded rectangle grown by the spread, else the path filled and stroked.
            let drop = corner.map { Self.roundRect(rect.insetBy(dx: -spread, dy: -spread), $0) } ?? path
            let stroked = corner == nil && spread > 0
            if brush == nil && !stroked {
                r.maskBlur(radius) { r.addPath(drop.cgPath, origin: o, evenOdd: false, brush: .solid(color), alpha: layerAlpha, stroke: nil) }
                return
            }
            let mode = r.blendMode
            r.blendMode = .srcOver
            let end = r.beginLayer(alpha: CGFloat(layerAlpha * (brush == nil ? color.a : 1)), blendMode: mode)
            let opaque = brush == nil ? Brush.solid(color.copy(alpha: 1)) : .solid(Color(0, 0, 0))
            r.maskBlur(radius) {
                r.addPath(drop.cgPath, origin: o, evenOdd: false, brush: opaque, alpha: 1, stroke: nil)
                if stroked { r.addPath(drop.cgPath, origin: o, evenOdd: false, brush: opaque, alpha: 1, stroke: spread * 2) }
            }
            if let brush {      // the brush where the mask is (CompositeShaderBrush with SrcIn)
                let out = radius * 2 + max(0, spread)
                let area = rect.insetBy(dx: -out, dy: -out).offsetBy(dx: o.x, dy: o.y)
                r.blendMode = .srcIn
                r.addRect(area, brush: brush.placed(in: rect.offsetBy(dx: o.x, dy: o.y)), radii: .zero)
                r.blendMode = .srcOver
            }
            end()
        } else {
            let mode = r.blendMode
            let end = r.beginClipPath(path.cgPath, origin: o, difference: false)
            r.blendMode = .srcOver
            let endLayer = r.beginLayer(alpha: CGFloat(layerAlpha), blendMode: mode)
            r.addPath(path.cgPath, origin: o, evenOdd: false, brush: paint.placed(in: rect.offsetBy(dx: o.x, dy: o.y)), alpha: 1, stroke: nil)
            r.blendMode = .dstOut
            let at = CGPoint(x: o.x + shadow.offset.x, y: o.y + shadow.offset.y)
            let black = Brush.solid(Color(0, 0, 0))
            if let corner {
                let left = rect.minX + spread, top = rect.minY + spread
                let hole = CGRect(x: left, y: top, width: max(left, rect.maxX - spread) - left, height: max(top, rect.maxY - spread) - top)
                if hole.width > 0, hole.height > 0 {
                    r.maskBlur(radius) { r.addPath(Self.roundRect(hole, corner).cgPath, origin: at, evenOdd: false, brush: black, alpha: 1, stroke: nil) }
                }
            } else {
                r.maskBlur(radius, shrink: max(0, spread)) { r.addPath(path.cgPath, origin: at, evenOdd: false, brush: black, alpha: 1, stroke: nil) }
            }
            r.blendMode = .srcOver
            endLayer()
            end()
        }
        #else
        let scale = r.scale
        if made?.scale != scale {
            let shadowPath = inner ? path.cgPath : corner.map { Self.roundRect(rect.insetBy(dx: -spread, dy: -spread), $0).cgPath } ?? path.cgPath
            made = (scale, ShadowMask(shadowPath, inner: inner, corner: corner, rect: rect, radius: radius, spread: spread,
                                      offset: self.shadow.offset, scale: scale, device: r.atlas.device))
        }
        guard let mask = made?.mask else { return }
        r.addMask(mask.texture, rect: mask.rect.offsetBy(dx: o.x, dy: o.y), brush: paint.placed(in: rect.offsetBy(dx: o.x, dy: o.y)), alpha: alpha)
        #endif
    }
}
#endif
