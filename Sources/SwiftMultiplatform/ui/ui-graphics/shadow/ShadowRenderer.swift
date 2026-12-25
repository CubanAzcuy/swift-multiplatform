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
// Modified for SwiftMultiplatform: with the renderers of DropShadowPainter.kt and InnerShadowPainter.kt. Apple: a rectangle with one corner radius is blurred in the fragment shader (Shaders.swift), another outline as a mask made on the processor (ShadowMask.swift); Android and Linux: the canvas blurs the shape as it is drawn.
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
        case let .rounded(r, tl, tr, br, bl, oval): return (p, r, oval == nil && tl == tr && tr == br && br == bl ? tl : nil)
        case .generic(let g): return (p, g.cgPath.isEmpty ? .zero : g.cgPath.boundingBoxOfPath, nil)      // Apple's tight bounds, as before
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
                // Compose's brush spans the shadow's bitmap: the shape with the radius and the spread around it.
                let picture = rect.insetBy(dx: -(radius + spread), dy: -(radius + spread)).offsetBy(dx: o.x, dy: o.y)
                r.addRect(area, brush: brush.placed(in: picture), radii: .zero)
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
        // What Compose draws as a rounded rectangle needs no mask: its blur has a closed form.
        if let corner {
            Self.gaussian(scope, rect.offsetBy(dx: o.x, dy: o.y), corner: corner, cornerStyle: 0,
                          shadow: shadow, offset: self.shadow.offset, brush: paint.multipliedAlpha(alpha), inner: inner)
            return
        }
        let scale = r.scale
        if made?.scale != scale {
            let shadowPath = inner ? path.cgPath : corner.map { Self.roundRect(rect.insetBy(dx: -spread, dy: -spread), $0).cgPath } ?? path.cgPath
            // One too large for a texture is made with fewer pixels, which the blur hides.
            let longest = max(rect.width, rect.height) + 2 * (3 * radius + max(0, spread))
            made = (scale, ShadowMask(shadowPath, inner: inner, corner: corner, rect: rect, radius: radius, spread: spread,
                                      offset: self.shadow.offset, scale: longest * scale > 4096 ? 4000 / longest : scale, device: r.atlas.device))
        }
        guard let mask = made?.mask else { return }
        r.addMask(mask.texture, rect: mask.rect.offsetBy(dx: o.x, dy: o.y), brush: paint.placed(in: rect.offsetBy(dx: o.x, dy: o.y)), alpha: alpha)
        #endif
    }

    #if !(os(Android) || os(Linux))
    /// The radius of a shape that is a rectangle with the same circle in all four corners, else nil.
    static func simpleCorner(_ shape: Shape, _ size: CGSize, _ direction: LayoutDirection) -> CGFloat? {
        if shape.isFreeForm, shape.genericPath(size: size, layoutDirection: direction) != nil { return nil }
        let r = shape.radii(for: size, direction)
        return r.x >= 0 && r == SIMD4(repeating: r.x) ? CGFloat(r.x) : nil
    }

    /// Compose's shadows of such a shape, blurred by the fragment shader as BlurMaskFilter blurs. `frame`: the shape where it
    /// is drawn, a drop shadow's offset already in it; an inner shadow's `offset` moves its hole.
    static func gaussian(_ scope: DrawScope, _ frame: CGRect, corner: CGFloat, cornerStyle: Float, shadow: GraphicsShadow,
                         offset: DpOffset, brush: Brush, inner: Bool) {
        let r = scope.recorder, spread = shadow.spread, radius = max(0, shadow.radius)
        // BlurMaskFilter's deviation for a radius is in pixels.
        let sigma = radius > 0 ? (radius * r.scale * 0.57735 + 0.5) / r.scale : 0.001
        let corner = Swift.max(0, Swift.min(corner, Swift.min(frame.width, frame.height) / 2))
        let mode = r.blendMode
        r.blendMode = shadow.blendMode
        defer { r.blendMode = mode }
        if inner {
            guard frame.width > 0, frame.height > 0 else { return }
            r.addRect(frame, brush: brush, radii: SIMD4(Float(corner), Float(offset.x), Float(offset.y), 1), stroke: spread,
                      softEdge: -sigma, cornerStyle: cornerStyle)
            return
        }
        let width = frame.width + 2 * spread, height = frame.height + 2 * spread
        guard width > 0, height > 0 else { return }
        let box = CGRect(x: frame.minX - spread, y: frame.minY - spread, width: width, height: height)
        if radius == 0 {
            r.addRect(box, brush: brush, radii: SIMD4(repeating: Float(Swift.min(corner, Swift.min(width, height) / 2))), cornerStyle: cornerStyle)
        } else {
            // Compose's picture of the shadow ends `radius` beyond the grown shape.
            r.addRect(box.insetBy(dx: -radius, dy: -radius), brush: brush, radii: SIMD4(Float(corner), 0, 0, 0), stroke: radius,
                      softEdge: -sigma, cornerStyle: cornerStyle)
        }
    }
    #endif
}
#endif
