/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import simd
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Line end shape (Compose's StrokeCap).
public enum StrokeCap: Equatable { case butt, round, square }

// MARK: - DrawScope (Compose's DrawScope / ContentDrawScope / CacheDrawScope)

public enum DrawStyle: Equatable {
    case fill
    case stroke(width: CGFloat)
    /// Compose's `Stroke(width, miter, cap, join, pathEffect)`; build it with `Stroke(...)`.
    case styled(StrokeStyle)

    /// Full stroke parameters, nil for fill.
    var strokeStyle: StrokeStyle? {
        switch self {
        case .fill: return nil
        case .stroke(let w): return StrokeStyle(width: w)
        case .styled(let s): return s
        }
    }
}

/// How a whole text is filled, beyond its colour: the style's brush and draw style, or a drawText call's.
struct TextPaint: Equatable {
    var brush: Brush? = nil
    var alpha: CGFloat? = nil
    var drawStyle: DrawStyle? = nil

    init(brush: Brush? = nil, alpha: CGFloat? = nil, drawStyle: DrawStyle? = nil) {
        self.brush = brush; self.alpha = alpha; self.drawStyle = drawStyle
    }
    init(_ style: TextStyle) { brush = style.brush; alpha = style.alpha; drawStyle = style.drawStyle }
}

/// Compose's ClipOp.
public enum ClipOp: Equatable {
    case intersect, difference
    public static let Intersect = ClipOp.intersect
    public static let Difference = ClipOp.difference
}

/// Compose's PointMode for drawPoints.
public enum PointMode: Equatable {
    case points, lines, polygon
    public static let Points = PointMode.points
    public static let Lines = PointMode.lines
    public static let Polygon = PointMode.polygon
}

/// Immediate-mode drawing API used by drawBehind / drawWithContent / Canvas. Commands are recorded
/// into the owning layer and replayed on the GPU until something they read changes.
public class DrawScope {
    var recorder: Recorder
    /// Origin of this scope in layer points.
    var origin: CGPoint
    public internal(set) var size: CGSize
    /// What `drawContext` was given to say instead.
    var ownDensity: CGFloat?, ownDirection: LayoutDirection?
    /// The saves of `drawContext.canvas`.
    var canvasState: CanvasState?
    /// The GraphicsLayer whose `record` this scope is.
    var recordingLayer: GraphicsLayer?

    init(recorder: Recorder, origin: CGPoint, size: CGSize) {
        self.recorder = recorder
        self.origin = origin
        self.size = size
    }

    public var center: CGPoint { CGPoint(x: size.width / 2, y: size.height / 2) }
    /// Compose's `Stroke.HairlineWidth`: a line without a width is one physical pixel wide.
    public static let DefaultLineWidth: CGFloat = 0
    /// Pixels per point. Drawing coordinates are points.
    public var density: CGFloat { ownDensity ?? recorder.givenDensity ?? recorder.scale }
    public var layoutDirection: LayoutDirection { ownDirection ?? recorder.givenDirection ?? recorder.node?.layoutDirection ?? .ltr }

    /// Compose's `alpha` and `colorFilter` of a draw call, for everything `draw` records.
    func faded(_ alpha: CGFloat, _ colorFilter: ColorFilter?, _ draw: () -> Void) {
        if alpha == 1 && colorFilter == nil { draw(); return }
        let savedAlpha = recorder.alphaMultiplier, savedFilter = recorder.colorFilter
        recorder.alphaMultiplier = savedAlpha * Float(alpha)
        if let colorFilter { recorder.colorFilter = colorFilter.inside(savedFilter) }
        draw()
        recorder.alphaMultiplier = savedAlpha
        recorder.colorFilter = savedFilter
    }

    /// The whole drawing: a gradient belongs to it.
    var area: CGRect { CGRect(origin: origin, size: size) }
    private func addRect(_ rect: CGRect, brush: Brush, radius: CGFloat, stroke: CGFloat) {
        let brush = brush.placed(in: area)
        if brush.needsLayer {
            drawLayered(brush, bounds: rect.offsetBy(dx: -origin.x, dy: -origin.y).insetBy(dx: -stroke, dy: -stroke)) {
                addRect(rect, brush: $0, radius: radius, stroke: stroke)
            }
            return
        }
        // The recorder draws an outline inside the rectangle, as a border; here its middle is on the edge, as in Compose.
        let out = stroke / 2, r = radius > 0 ? radius + out : 0
        recorder.addRect(rect.insetBy(dx: -out, dy: -out), brush: brush, radii: SIMD4(repeating: Float(r)), stroke: stroke)
    }
    /// A filled round rect with four circular radii that fit it: drawn as `Modifier.background` draws one, with no path.
    func fillRounded(_ rect: CGRect, _ brush: Brush, radii: SIMD4<Float>, blendMode: BlendMode) {
        let saved = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = saved }
        let brush = brush.placed(in: area)
        if brush.needsLayer {
            drawLayered(brush, bounds: rect) { fillRounded(rect, $0, radii: radii, blendMode: .srcOver) }
            return
        }
        recorder.addRect(layerRect(rect.origin, rect.size), brush: brush, radii: radii)
    }
    /// An outline inside the edge, as a border's: what the system's own controls have.
    func drawInnerStroke(_ color: Color, topLeft: CGPoint = .zero, size: CGSize, cornerRadius: CGFloat, width: CGFloat) {
        drawInnerStroke(.solid(color), topLeft: topLeft, size: size, cornerRadius: cornerRadius, width: width)
    }
    func drawInnerStroke(_ brush: Brush, topLeft: CGPoint = .zero, size: CGSize, cornerRadius: CGFloat, width: CGFloat) {
        recorder.addRect(layerRect(topLeft, size), brush: brush.placed(in: area), radii: SIMD4(repeating: Float(min(cornerRadius, size.width / 2, size.height / 2))), stroke: width)
    }
    /// Compose's default `size` of a draw call: what is left of the scope beyond `topLeft`.
    private func rest(_ topLeft: CGPoint) -> CGSize { CGSize(width: size.width - topLeft.x, height: size.height - topLeft.y) }
    private func layerRect(_ topLeft: CGPoint, _ s: CGSize) -> CGRect {
        CGRect(x: origin.x + topLeft.x, y: origin.y + topLeft.y, width: s.width, height: s.height)
    }

    public func drawRect(_ color: Color, topLeft: CGPoint = .zero, size: CGSize? = nil, alpha: CGFloat = 1, style: DrawStyle = .fill,
                         colorFilter: ColorFilter? = nil, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        drawRect(.solid(color), topLeft: topLeft, size: size, alpha: alpha, style: style, colorFilter: colorFilter)
    }

    public func drawRect(_ brush: Brush, topLeft: CGPoint = .zero, size: CGSize? = nil, alpha: CGFloat = 1, style: DrawStyle = .fill,
                         colorFilter: ColorFilter? = nil, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        faded(alpha, colorFilter) {
            if !style.isSimple { drawCGPath(CGPath(rect: CGRect(origin: topLeft, size: size ?? rest(topLeft)), transform: nil), evenOdd: false, brush: brush, alpha: 1, style: style); return }
            addRect(layerRect(topLeft, size ?? rest(topLeft)), brush: brush, radius: 0, stroke: style.strokeWidth)
        }
    }

#if canImport(UIKit)
    /// iOS 26 Liquid Glass over whatever is drawn beneath (`glassEffect`): backdrop refraction, blur and rim.
    /// Falls back to a frosted fill where no backdrop can be read (inside an offscreen layer or a stencil clip).
    public func drawGlass(_ spec: GlassSpec, topLeft: CGPoint = .zero, size: CGSize? = nil) {
        var g = LiquidGlass.apply(to: spec)
        g.rect = layerRect(topLeft, size ?? rest(topLeft))
        for i in g.more.indices { g.more[i].rect = layerRect(g.more[i].rect.origin, g.more[i].rect.size) }
        recorder.addGlass(g)
    }

    /// A capsule `grow` points larger than `rect` whose edge fades over `soft` points: a shadow without a layer of its own.
    func drawSoftEdge(_ color: Color, grow: CGFloat, soft: CGFloat, around rect: CGRect) {
        let r = rect.insetBy(dx: -grow, dy: -grow)
        recorder.addRect(layerRect(r.origin, r.size), brush: .solid(color), radii: SIMD4(repeating: Float(r.height / 2)), softEdge: soft)
    }
    /// A round rectangle whose edge fades from full at `soft / 2` inside to nothing at `soft` outside.
    func drawRoundShadow(_ color: Color, rect: CGRect, radius: CGFloat, soft: CGFloat) {
        recorder.addRect(layerRect(rect.origin, rect.size), brush: .solid(color), radii: SIMD4(repeating: Float(radius)), softEdge: soft)
    }
#endif
    /// A capsule with iOS' continuous corners (UISwitch, UISlider, UISegmentedControl).
    func drawCapsule(_ color: Color, topLeft: CGPoint = .zero, size: CGSize) {
        recorder.addRect(layerRect(topLeft, size), brush: .solid(color),
                         radii: SIMD4(repeating: Float(min(size.width, size.height) / 2)), cornerStyle: 1)
    }

    /// A rounded rectangle with iOS' continuous corners (list cards).
    /// With its own radius for each corner (tl, tr, br, bl).
    func drawContinuousRect(_ color: Color, topLeft: CGPoint, size: CGSize, radii: SIMD4<Float>) {
        recorder.addRect(layerRect(topLeft, size), brush: .solid(color), radii: simd_clamp(radii, .zero, SIMD4(repeating: Float(min(size.width, size.height) / 2))), cornerStyle: 1)
    }
    /// The outline of `drawContinuousRect`, `width` thick, inside its edge.
    func drawContinuousRing(_ color: Color, topLeft: CGPoint, size: CGSize, radii: SIMD4<Float>, width: CGFloat) {
        recorder.addRect(layerRect(topLeft, size), brush: .solid(color), radii: simd_clamp(radii, .zero, SIMD4(repeating: Float(min(size.width, size.height) / 2))), stroke: width, cornerStyle: 1)
    }
    func drawContinuousRect(_ color: Color, topLeft: CGPoint, size: CGSize, cornerRadius: CGFloat) {
        recorder.addRect(layerRect(topLeft, size), brush: .solid(color),
                         radii: SIMD4(repeating: Float(min(cornerRadius, size.width / 2, size.height / 2))), cornerStyle: 1)
    }

    public func drawRoundRect(_ color: Color, topLeft: CGPoint = .zero, size: CGSize? = nil,
                              cornerRadius: CGFloat, alpha: CGFloat = 1, style: DrawStyle = .fill, colorFilter: ColorFilter? = nil,
                              blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        drawRoundRect(.solid(color), topLeft: topLeft, size: size, cornerRadius: cornerRadius, alpha: alpha, style: style, colorFilter: colorFilter)
    }

    public func drawRoundRect(_ brush: Brush, topLeft: CGPoint = .zero, size: CGSize? = nil,
                              cornerRadius: CGFloat, alpha: CGFloat = 1, style: DrawStyle = .fill, colorFilter: ColorFilter? = nil,
                              blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        faded(alpha, colorFilter) {
            if !style.isSimple {
                let r = CGRect(origin: topLeft, size: size ?? rest(topLeft)), c = max(0, min(cornerRadius, r.width / 2, r.height / 2))
                drawCGPath(CGPath(roundedRect: r, cornerWidth: c, cornerHeight: c, transform: nil), evenOdd: false, brush: brush, alpha: 1, style: style); return
            }
            addRect(layerRect(topLeft, size ?? rest(topLeft)), brush: brush, radius: cornerRadius, stroke: style.strokeWidth)
        }
    }

    /// Compose's `drawCircle(brush, radius, center, alpha, style, blendMode)`.
    public func drawCircle(_ brush: Brush, radius: CGFloat? = nil, center: CGPoint? = nil, alpha: CGFloat = 1,
                           style: DrawStyle = .fill, colorFilter: ColorFilter? = nil, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        let r = radius ?? min(size.width, size.height) / 2
        let c = center ?? self.center
        if !style.isSimple { drawOval(brush, topLeft: CGPoint(x: c.x - r, y: c.y - r), size: CGSize(width: 2 * r, height: 2 * r), alpha: alpha, style: style, colorFilter: colorFilter); return }
        faded(alpha, colorFilter) {
            addRect(layerRect(CGPoint(x: c.x - r, y: c.y - r), CGSize(width: 2 * r, height: 2 * r)), brush: brush, radius: r, stroke: style.strokeWidth)
        }
    }

    public func drawCircle(_ color: Color, radius: CGFloat? = nil, center: CGPoint? = nil, alpha: CGFloat = 1, style: DrawStyle = .fill,
                           colorFilter: ColorFilter? = nil, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        let r = radius ?? min(size.width, size.height) / 2
        let c = center ?? self.center
        if !style.isSimple { drawOval(.solid(color), topLeft: CGPoint(x: c.x - r, y: c.y - r), size: CGSize(width: 2 * r, height: 2 * r), alpha: alpha, style: style, colorFilter: colorFilter); return }
        faded(alpha, colorFilter) {
            addRect(layerRect(CGPoint(x: c.x - r, y: c.y - r), CGSize(width: 2 * r, height: 2 * r)), brush: .solid(color), radius: r, stroke: style.strokeWidth)
        }
    }

    /// Line centered on start→end, `strokeWidth` wide, with Compose's caps
    /// (butt: ends at the points; round/square: extends by half the width).
    public func drawLine(_ color: Color, start: CGPoint, end: CGPoint, strokeWidth: CGFloat = DrawScope.DefaultLineWidth, cap: StrokeCap = .butt,
                         pathEffect: PathEffect? = nil, alpha: CGFloat = 1, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        drawLine(.solid(color), start: start, end: end, strokeWidth: strokeWidth, cap: cap, pathEffect: pathEffect, alpha: alpha)
    }

    public func drawLine(_ brush: Brush, start: CGPoint, end: CGPoint, strokeWidth: CGFloat = DrawScope.DefaultLineWidth, cap: StrokeCap = .butt,
                         pathEffect: PathEffect? = nil, alpha: CGFloat = 1, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        #if os(Android) || os(Linux)
        // Skia's own, as Compose gives it every line: a turned box thinner than a pixel, or one pixel wide for width 0, covers other pixels.
        let isHairline = strokeWidth * recorder.scale < 1
        #else
        let isHairline = false
        #endif
        if pathEffect != nil || alpha != 1 || brush.needsLayer || isHairline {
            let p = CGMutablePath(); p.move(to: start); p.addLine(to: end)
            drawCGPath(p, evenOdd: false, brush: brush, alpha: alpha,
                       style: .styled(StrokeStyle(width: strokeWidth, cap: cap, pathEffect: pathEffect)))
            return
        }
        let dx = end.x - start.x, dy = end.y - start.y
        let length = (dx * dx + dy * dy).squareRoot()
        let w = strokeWidth > 0 ? strokeWidth : 1 / recorder.scale      // Android's hairline, one pixel
        guard length > 0 || cap != .butt else { return }
        let extend = cap == .butt ? 0 : w / 2
        let radius = cap == .round ? Float(w / 2) : 0
        let along = CGAffineTransform(translationX: origin.x + start.x, y: origin.y + start.y).rotated(by: length > 0 ? atan2(dy, dx) : 0)
        withTransform({ t in
            t = t.translatedBy(x: origin.x + start.x, y: origin.y + start.y).rotated(by: length > 0 ? atan2(dy, dx) : 0)
        }) {
            recorder.addRect(CGRect(x: -extend, y: -w / 2, width: length + 2 * extend, height: w),
                             brush: brush.placed(in: area).seen(through: along), radii: SIMD4(repeating: radius))
        }
    }

    public func drawText(_ string: String, topLeft: CGPoint = .zero, size fontSize: CGFloat = 17,
                         role: FontRole = .regular, color: Color = .white) {
        recorder.addText(string, origin: CGPoint(x: origin.x + topLeft.x, y: origin.y + topLeft.y),
                         role: role, size: fontSize, color: color)
    }

    // MARK: Images

    /// Compose's `drawImage(image, topLeft, alpha, colorFilter)`.
    public func drawImage(_ image: ImageBitmap, topLeft: CGPoint = .zero, alpha: CGFloat = 1,
                          colorFilter: ColorFilter? = nil, filterQuality: FilterQuality = .low, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        drawImage(image, srcOffset: .zero, srcSize: CGSize(width: image.width, height: image.height),
                  dstOffset: topLeft, dstSize: CGSize(width: CGFloat(image.width) / image.density,
                                                      height: CGFloat(image.height) / image.density),
                  alpha: alpha, colorFilter: colorFilter, filterQuality: filterQuality)
    }

    /// Compose's `drawImage(image, srcOffset, srcSize, dstOffset, dstSize, ...)`: src in image pixels,
    /// dst in points.
    public func drawImage(_ image: ImageBitmap, srcOffset: CGPoint, srcSize: CGSize, dstOffset: CGPoint = .zero,
                          dstSize: CGSize? = nil, alpha: CGFloat = 1, colorFilter: ColorFilter? = nil,
                          filterQuality: FilterQuality = .low, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
#if canImport(UIKit)
        guard let tex = TextureCache.shared.texture(for: image, device: recorder.atlas.device) else { return }
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let uv = SIMD4(Float(srcOffset.x / w), Float(srcOffset.y / h),
                       Float((srcOffset.x + srcSize.width) / w), Float((srcOffset.y + srcSize.height) / h))
        let dst = dstSize ?? srcSize
        recorder.addImage(tex, rect: layerRect(dstOffset, dst), uv: uv, alpha: Float(alpha), colorFilter: colorFilter,
                          nearest: filterQuality == .none)
#else
        recorder.addImage(image, src: CGRect(origin: srcOffset, size: srcSize), dst: layerRect(dstOffset, dstSize ?? CGSize(width: srcSize.width / image.density, height: srcSize.height / image.density)),
                          alpha: Float(alpha), colorFilter: colorFilter, nearest: filterQuality == .none)
#endif
    }

    // MARK: Paths

    public func drawPath(_ path: Path, color: Color, alpha: CGFloat = 1, style: DrawStyle = .fill, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        drawPath(path, brush: .solid(color), alpha: alpha, style: style)
    }

    public func drawPath(_ path: Path, brush: Brush, alpha: CGFloat = 1, style: DrawStyle = .fill, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        drawCGPath(path.cgPath, evenOdd: path.fillType == .evenOdd, brush: brush, alpha: alpha, style: style)
    }

    func drawCGPath(_ path: CGPath, evenOdd: Bool, brush: Brush, alpha: CGFloat, style: DrawStyle) {
        guard !path.isEmpty else { return }
        if brush.needsLayer {
            let out = -(style.strokeStyle.map { $0.width * max($0.miter, 1.5) / 2 } ?? 0) - 1
            drawLayered(brush.multipliedAlpha(Float(alpha)).placed(in: area), bounds: path.boundingBox.insetBy(dx: out, dy: out)) {
                drawCGPath(path, evenOdd: evenOdd, brush: $0, alpha: 1, style: style)
            }
            return
        }
#if os(Android) || os(Linux)
        var stroke: CGFloat?, cap: Int32 = 0
        switch style { case .fill: break; case .stroke(let w): stroke = w; case .styled(let st): stroke = st.width; cap = st.cap == .round ? 1 : st.cap == .square ? 2 : 0 }
        recorder.putStroke(style)
        defer { recorder.endStroke(style) }
        recorder.addPath(path, origin: origin, evenOdd: evenOdd, brush: brush.placed(in: CGRect(origin: .zero, size: size)), alpha: Float(alpha), stroke: stroke, cap: cap)
#else
        // Rasterize at the resolution the path is shown at (device scale × DrawScope transform scale).
        let t = recorder.transform
        let tScale = max(abs(t.a * t.d - t.b * t.c).squareRoot(), 0.01)
        guard let m = PathMasks.shared.mask(path, evenOdd: evenOdd, stroke: style.strokeStyle,
                                            scale: recorder.scale * tScale, device: recorder.atlas.device) else { return }
        recorder.addMask(m.texture, rect: m.rect.offsetBy(dx: origin.x, dy: origin.y), brush: brush.placed(in: area), alpha: Float(alpha))
#endif
    }

    // MARK: Ovals, arcs, points

    public func drawOval(_ color: Color, topLeft: CGPoint = .zero, size: CGSize? = nil, alpha: CGFloat = 1,
                         style: DrawStyle = .fill, colorFilter: ColorFilter? = nil, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        drawOval(.solid(color), topLeft: topLeft, size: size, alpha: alpha, style: style, colorFilter: colorFilter)
    }

    public func drawOval(_ brush: Brush, topLeft: CGPoint = .zero, size: CGSize? = nil, alpha: CGFloat = 1,
                         style: DrawStyle = .fill, colorFilter: ColorFilter? = nil, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        let r = CGRect(origin: topLeft, size: size ?? rest(topLeft))
        faded(1, colorFilter) {
            if r.width == r.height, style.isSimple {   // circle: exact SDF
                let b = brush.multipliedAlpha(Float(alpha))
                addRect(layerRect(r.origin, r.size), brush: b, radius: r.width / 2, stroke: style.strokeWidth)
                return
            }
            drawCGPath(CGPath(ellipseIn: r, transform: nil), evenOdd: false, brush: brush, alpha: alpha, style: style)
        }
    }

    /// Compose's `drawArc`: angles in degrees clockwise from 3 o'clock; `useCenter` closes a wedge.
    public func drawArc(_ color: Color, startAngle: CGFloat, sweepAngle: CGFloat, useCenter: Bool,
                        topLeft: CGPoint = .zero, size: CGSize? = nil, alpha: CGFloat = 1, style: DrawStyle = .fill, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        drawArc(.solid(color), startAngle: startAngle, sweepAngle: sweepAngle, useCenter: useCenter,
                topLeft: topLeft, size: size, alpha: alpha, style: style)
    }

    public func drawArc(_ brush: Brush, startAngle: CGFloat, sweepAngle: CGFloat, useCenter: Bool,
                        topLeft: CGPoint = .zero, size: CGSize? = nil, alpha: CGFloat = 1, style: DrawStyle = .fill, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        let r = CGRect(origin: topLeft, size: size ?? rest(topLeft))
        let sweep = max(-360, min(360, sweepAngle))
        #if os(Android) || os(Linux)
        // Android's own arc: it draws nothing for no angle, not even the caps.
        if brush.needsLayer {
            let out = -(style.strokeStyle.map { $0.width } ?? 0) - 1
            drawLayered(brush.multipliedAlpha(Float(alpha)).placed(in: area), bounds: r.insetBy(dx: out, dy: out)) {
                drawArc($0, startAngle: startAngle, sweepAngle: sweepAngle, useCenter: useCenter, topLeft: topLeft, size: size, style: style)
            }
            return
        }
        var stroke: CGFloat?, cap: Int32 = 0
        switch style { case .fill: break; case .stroke(let w): stroke = w; case .styled(let st): stroke = st.width; cap = st.cap == .round ? 1 : st.cap == .square ? 2 : 0 }
        recorder.putStroke(style)
        defer { recorder.endStroke(style) }
        recorder.addArc(layerRect(r.origin, r.size), start: startAngle, sweep: sweep, useCenter: useCenter, brush: brush.placed(in: area), alpha: Float(alpha), stroke: stroke, cap: cap)
        #else
        let p = CGMutablePath()
        if useCenter { p.move(to: CGPoint(x: r.midX, y: r.midY)) }
        let arc = Path.arcPath(r, startAngle, sweep)
        if useCenter {
            p.addLine(to: Path.firstPoint(arc))
            var first = true
            arc.applyWithBlock { e in
                let pts = e.pointee.points
                defer { first = false }
                switch e.pointee.type {
                case .moveToPoint: if !first { p.move(to: pts[0]) }
                case .addLineToPoint: p.addLine(to: pts[0])
                case .addQuadCurveToPoint: p.addQuadCurve(to: pts[1], control: pts[0])
                case .addCurveToPoint: p.addCurve(to: pts[2], control1: pts[0], control2: pts[1])
                default: break
                }
            }
            p.closeSubpath()
        } else {
            p.addPath(arc)
            if case .fill = style { p.closeSubpath() }   // a filled arc without center is a chord segment
        }
        drawCGPath(p, evenOdd: false, brush: brush, alpha: alpha, style: style)
        #endif
    }

    /// Compose's `drawPoints(points, pointMode, color, strokeWidth, cap, pathEffect, alpha)`.
    public func drawPoints(_ points: [CGPoint], pointMode: PointMode, color: Color, strokeWidth: CGFloat = DrawScope.DefaultLineWidth,
                           cap: StrokeCap = .butt, pathEffect: PathEffect? = nil, alpha: CGFloat = 1, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        guard !points.isEmpty else { return }
        let c = color.copy(alpha: color.a * Float(alpha))
        switch pointMode {
        case .points:
            let w = max(strokeWidth, 1 / recorder.scale)
            for p in points {   // a zero-length line with the cap: round = dot, square/butt = square
                recorder.addRect(layerRect(CGPoint(x: p.x - w / 2, y: p.y - w / 2), CGSize(width: w, height: w)),
                                 brush: .solid(c), radii: SIMD4(repeating: cap == .round ? Float(w / 2) : 0))
            }
        case .lines:
            if pathEffect == nil {
                var i = 0
                while i + 1 < points.count { drawLine(c, start: points[i], end: points[i + 1], strokeWidth: strokeWidth, cap: cap); i += 2 }
            } else {
                let p = CGMutablePath()
                var i = 0
                while i + 1 < points.count { p.move(to: points[i]); p.addLine(to: points[i + 1]); i += 2 }
                drawCGPath(p, evenOdd: false, brush: .solid(c), alpha: 1,
                           style: .styled(StrokeStyle(width: strokeWidth, cap: cap, pathEffect: pathEffect)))
            }
        case .polygon:      // separate segments with their caps, as Android's drawLines
            for i in points.indices.dropLast() {
                drawLine(c, start: points[i], end: points[i + 1], strokeWidth: strokeWidth, cap: cap, pathEffect: pathEffect)
            }
        }
    }

    // MARK: Text layouts

    /// Compose's `drawText(textLayoutResult, color, topLeft, alpha, ...)`.
    public func drawText(_ textLayoutResult: TextLayoutResult, color: Color? = nil, topLeft: CGPoint = .zero,
                         alpha: CGFloat = 1, shadow: Shadow? = nil, textDecoration: TextDecoration? = nil,
                         drawStyle: DrawStyle? = nil, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        let l = repainted(textLayoutResult, shadow, textDecoration)
        let asked = color.flatMap { $0.isSpecified ? $0 : nil }      // .unspecified is the style's colour
        let c = asked ?? l.layoutInput.style.color ?? Color(0, 0, 0, 1)
        var paint = TextPaint(l.layoutInput.style)
        if asked != nil { paint.brush = nil; paint.alpha = nil }      // a colour asked for here takes the style's brush's place
        if let drawStyle { paint.drawStyle = drawStyle }
        let clip = l.layoutInput.overflow != .visible && l.hasVisualOverflow ? l.size : nil
        recorder.addTextLayout(l, origin: CGPoint(x: origin.x + topLeft.x, y: origin.y + topLeft.y), color: c,
                               alpha: Float(alpha), clipSize: clip, paint: paint)
    }

    /// Compose's `drawText(textLayoutResult, brush, topLeft, alpha, ...)`; `alpha` nil: the style's.
    public func drawText(_ textLayoutResult: TextLayoutResult, brush: Brush, topLeft: CGPoint = .zero,
                         alpha: CGFloat? = nil, shadow: Shadow? = nil, textDecoration: TextDecoration? = nil,
                         drawStyle: DrawStyle? = nil, blendMode: BlendMode = .srcOver) {
        let savedBlend = recorder.blendMode; if blendMode != .srcOver { recorder.blendMode = blendMode }
        defer { recorder.blendMode = savedBlend }
        let l = repainted(textLayoutResult, shadow, textDecoration), style = l.layoutInput.style
        let fill = TextForegroundStyle.from(brush, alpha ?? style.alpha)
        let paint = TextPaint(brush: fill.brush, alpha: fill.alpha, drawStyle: drawStyle ?? style.drawStyle)
        let clip = l.layoutInput.overflow != .visible && l.hasVisualOverflow ? l.size : nil
        recorder.addTextLayout(l, origin: CGPoint(x: origin.x + topLeft.x, y: origin.y + topLeft.y),
                               color: fill.color ?? Color(0, 0, 0, 1), alpha: 1, clipSize: clip, paint: paint)
    }

    /// A shadow or decoration asked for while drawing: the text is laid out with it (from the cache the next time).
    private func repainted(_ layout: TextLayoutResult, _ shadow: Shadow?, _ textDecoration: TextDecoration?) -> TextLayoutResult {
        if shadow == nil && textDecoration == nil { return layout }
        var input = layout.layoutInput
        if let shadow { input.style.shadow = shadow }
        if let textDecoration { input.style.textDecoration = textDecoration }
        return TextLayouter.shared.layout(input)
    }

    /// Compose's `drawText(textMeasurer, text, topLeft, style, overflow, softWrap, maxLines, size)`.
    public func drawText(_ textMeasurer: TextMeasurer, text: AnnotatedString, topLeft: CGPoint = .zero,
                         style: TextStyle = .Default, overflow: TextOverflow = .clip, softWrap: Bool = true,
                         maxLines: Int = .max, placeholders: [AnnotatedString.Range<Placeholder>] = [], size: CGSize? = nil,
                         blendMode: BlendMode = .srcOver) {
        let maxW = size?.width ?? max(0, self.size.width - topLeft.x)
        let maxH = size?.height ?? max(0, self.size.height - topLeft.y)
        let l = textMeasurer.measure(text, style: style, overflow: overflow, softWrap: softWrap, maxLines: maxLines,
                                     constraints: Constraints(minW: size?.width ?? 0, maxW: maxW, minH: size?.height ?? 0, maxH: maxH),
                                     layoutDirection: layoutDirection, placeholders: placeholders)
        drawText(l, topLeft: topLeft, blendMode: blendMode)
    }
    public func drawText(_ textMeasurer: TextMeasurer, text: String, topLeft: CGPoint = .zero,
                         style: TextStyle = .Default, overflow: TextOverflow = .clip, softWrap: Bool = true,
                         maxLines: Int = .max, size: CGSize? = nil, blendMode: BlendMode = .srcOver) {
        drawText(textMeasurer, text: AnnotatedString(text), topLeft: topLeft, style: style, overflow: overflow,
                 softWrap: softWrap, maxLines: maxLines, size: size, blendMode: blendMode)
    }

    // MARK: Clipping

    /// Compose's `clipRect(left, top, right, bottom, clipOp) { }`. The rect is mapped through the
    /// current transform. Turned, skewed or cut out, it is clipped as a path.
    public func clipRect(left: CGFloat = 0, top: CGFloat = 0, right: CGFloat? = nil, bottom: CGFloat? = nil,
                         clipOp: ClipOp = .intersect, _ block: () -> Void) {
        // The box of a turned rectangle would show its corners.
        if clipOp == .difference || turned {
            let p = Path()
            p.addRect(CGRect(x: left, y: top, width: (right ?? size.width) - left, height: (bottom ?? size.height) - top))
            if let end = beginClipPath(p, clipOp: clipOp) { block(); end(); return }
            if clipOp == .difference { block(); return }   // not recording a layer: a box cannot cut out
        }
        let r = CGRect(x: origin.x + left, y: origin.y + top,
                       width: (right ?? size.width) - left, height: (bottom ?? size.height) - top)
        let b = r.applying(recorder.transform)
        var c = SIMD4<Float>(Float(b.minX), Float(b.minY), Float(b.maxX), Float(b.maxY))
        let saved = recorder.clip
        if saved.z >= saved.x {
            c = SIMD4(max(c.x, saved.x), max(c.y, saved.y), min(c.z, saved.z), min(c.w, saved.w))
            if c.z < c.x { c.z = c.x }   // empty, but still "a clip"
            if c.w < c.y { c.w = c.y }
        }
        recorder.clip = c
        block()
        recorder.clip = saved
    }

    /// Whether the transform turns or skews: a rectangle is then no rectangle on the layer (a quarter turn still is).
    var turned: Bool {
        let t = recorder.transform
        return (abs(t.b) > 1e-6 || abs(t.c) > 1e-6) && (abs(t.a) > 1e-6 || abs(t.d) > 1e-6)
    }

    /// Compose's `clipPath(path, clipOp) { }`: exact, antialiased. The block is recorded into a child layer
    /// that is composited through the path's coverage mask (`ClipOp.difference` uses bounds minus path).
    /// The path follows the current transform, as in Compose.
    public func clipPath(_ path: Path, clipOp: ClipOp = .intersect, _ block: () -> Void) {
        guard let end = beginClipPath(path, clipOp: clipOp) else {
            guard clipOp == .intersect else { block(); return }
            let b = path.getBounds()   // not recording a layer (no owner): bounds clip
            clipRect(left: b.minX, top: b.minY, right: b.maxX, bottom: b.maxY, block)
            return
        }
        block()
        end()
    }

#if canImport(UIKit)
    /// Starts recording into a child layer clipped by `path` (scope coordinates, current transform); the
    /// returned closure ends it. nil when not recording a layer.
#endif
    func beginClipPath(_ path: Path, clipOp: ClipOp) -> (() -> Void)? {
#if os(Android) || os(Linux)
        recorder.beginClipPath(path.cgPath, origin: origin, difference: clipOp == .difference)
#else
        let r = recorder
        guard let owner = r.renderNode, let node = r.node, let pool = r.pool else { return nil }
        // Path in layer coordinates: scope origin, then the DrawScope transform.
        var toLayer = CGAffineTransform(translationX: origin.x, y: origin.y).concatenating(r.transform)
        guard let outline = path.cgPath.copy(using: &toLayer) else { return {} }
        let child: RenderNode
        if r.pathClipIndex < owner.pathClipChildren.count {
            child = owner.pathClipChildren[r.pathClipIndex]
        } else {
            child = RenderNode(role: .isolation, node: node)
            child.preRecorded = true
            owner.pathClipChildren.append(child)
        }
        r.pathClipIndex += 1
        child.bounds = owner.bounds
        let layerSize = owner.bounds.size
        let clipShape: CGPath
        if clipOp == .difference {
            let m = CGMutablePath()
            m.addRect(CGRect(origin: .zero, size: layerSize).insetBy(dx: -1, dy: -1))
            m.addPath(outline)
            clipShape = m
        } else {
            clipShape = outline
        }
        child.clipEvenOdd = clipOp == .difference
        var props = GraphicsLayerScope()
        props.clip = true
        props.shape = GenericShape { p, _, _ in p.addPath(Path(clipShape)) }
        child.props = props
        child.propsBlock = nil

        return beginChild(child, owner: owner, node: node, pool: pool)
#endif
    }
#if os(Android) || os(Linux)
    func beginLayer(alpha: CGFloat, colorFilter: ColorFilter?, blendMode: BlendMode = .srcOver) -> (() -> Void)? {
        let r = recorder, end = r.beginLayer(alpha: alpha, blendMode: blendMode)
        guard let colorFilter else { return end }
        // The player's layer takes no filter: it goes on what is recorded inside.
        let was = r.colorFilter
        r.colorFilter = colorFilter.inside(was)
        return { end(); r.colorFilter = was }
    }
#else

    /// Records what follows into `child` (swapping the recorder's buffers) until the returned closure runs.
    func beginChild(_ child: RenderNode, owner: RenderNode, node: LayoutNode, pool: InstanceBufferPool) -> () -> Void {
        let r = recorder
        let sub = Recorder(atlas: r.atlas, scale: r.scale)
        sub.node = node; sub.layerOrigin = r.layerOrigin; sub.renderNode = owner; sub.pool = pool
        r.swapContents(with: sub)          // r records into a fresh buffer set; sub holds the parent's
        return { [r] in
            r.swapContents(with: sub)      // parent content back in r; the child's content in sub
            child.commit(sub, pool: pool, atlasGeneration: r.atlas.generation)
            r.addLayer(child)
        }
    }

    /// Compose's `saveLayer`: what follows (until the returned closure) is composited as a group with
    /// `alpha` / `colorFilter`. nil when not recording a layer.
    func beginLayer(alpha: CGFloat, colorFilter: ColorFilter?, blendMode: BlendMode = .srcOver) -> (() -> Void)? {
        let r = recorder
        guard let owner = r.renderNode, let node = r.node, let pool = r.pool else { return nil }
        let child: RenderNode
        if r.pathClipIndex < owner.pathClipChildren.count {
            child = owner.pathClipChildren[r.pathClipIndex]
        } else {
            child = RenderNode(role: .isolation, node: node)
            child.preRecorded = true
            owner.pathClipChildren.append(child)
        }
        r.pathClipIndex += 1
        child.bounds = owner.bounds
        child.clipEvenOdd = false
        var props = GraphicsLayerScope()
        props.alpha = alpha
        props.compositingStrategy = .offscreen
        props.blendMode = blendMode
        if let colorFilter { props.renderEffect = .colorFilter(colorFilter) }
        child.props = props
        child.propsBlock = nil
        return beginChild(child, owner: owner, node: node, pool: pool)
    }
#endif

#if canImport(UIKit)
    /// What follows, until the returned closure, is recorded into a layer over `rect` (scope coordinates) with `effect`, of which
    /// only `shown` is composited. The block draws as usual, in the same coordinates.
    func beginEffectLayer(_ effect: RenderEffect?, rect: CGRect, shown: CGRect) -> (() -> Void)? {
        let r = recorder
        guard let owner = r.renderNode, let node = r.node, let pool = r.pool else { return nil }
        func layer(_ rect: CGRect, _ effect: RenderEffect?) -> RenderNode {
            let child: RenderNode
            if r.pathClipIndex < owner.pathClipChildren.count {
                child = owner.pathClipChildren[r.pathClipIndex]
            } else {
                child = RenderNode(role: .isolation, node: node)
                child.preRecorded = true
                owner.pathClipChildren.append(child)
            }
            r.pathClipIndex += 1
            child.bounds = CGRect(x: owner.bounds.minX + origin.x + r.base.tx + rect.minX, y: owner.bounds.minY + origin.y + r.base.ty + rect.minY, width: rect.width, height: rect.height)
            child.clipEvenOdd = false
            var props = GraphicsLayerScope()
            if effect != nil { props.compositingStrategy = .offscreen }      // the cut alone is a scissor
            props.renderEffect = effect
            props.clip = true
            child.props = props
            child.propsBlock = nil
            return child
        }
        // Two layers: the inner one has room for the effect to sample from, the outer one cuts it to `shown`.
        let cut = beginChild(layer(shown, nil), owner: owner, node: node, pool: pool)
        let end = beginChild(layer(rect, effect), owner: owner, node: node, pool: pool)
        let saved = r.transform, base = r.base
        r.setBase(CGAffineTransform(translationX: -(origin.x + rect.minX), y: -(origin.y + rect.minY)))
        r.transform = saved.concatenating(CGAffineTransform(translationX: -(origin.x + base.tx + rect.minX), y: -(origin.y + base.ty + rect.minY)))
        return { [r] in r.setBase(base); r.transform = saved; end(); cut() }
    }
#endif

    // MARK: Insets

    /// Compose's `inset(left, top, right, bottom) { }`: a smaller scope offset into this one.
    public func inset(left: CGFloat = 0, top: CGFloat = 0, right: CGFloat = 0, bottom: CGFloat = 0,
                      _ block: (DrawScope) -> Void) {
        #if os(Android) || os(Linux)
        precondition(size.width - (left + right) >= 0 && size.height - (top + bottom) >= 0, "Width and height must be greater than or equal to zero")
        #else
        // Compose stops here in every build; on Apple only a debug build does, a released app draws into an empty scope.
        assert(size.width - (left + right) >= 0 && size.height - (top + bottom) >= 0, "Width and height must be greater than or equal to zero")
        #endif
        let s = DrawScope(recorder: recorder, origin: CGPoint(x: origin.x + left, y: origin.y + top),
                          size: CGSize(width: max(0, size.width - left - right), height: max(0, size.height - top - bottom)))
        s.ownDensity = ownDensity; s.ownDirection = ownDirection; s.recordingLayer = recordingLayer
        block(s)
    }

    public func inset(_ all: CGFloat, _ block: (DrawScope) -> Void) { inset(left: all, top: all, right: all, bottom: all, block) }
    public func inset(horizontal: CGFloat = 0, vertical: CGFloat = 0, _ block: (DrawScope) -> Void) {
        inset(left: horizontal, top: vertical, right: horizontal, bottom: vertical, block)
    }

    /// Draws `painter` at `size` (Compose's `with(painter) { draw(size, alpha, colorFilter) }`).
    public func draw(_ painter: Painter, size: CGSize? = nil, alpha: CGFloat = 1, colorFilter: ColorFilter? = nil) {
        painter.draw(self, size: size ?? self.size, alpha: alpha, colorFilter: colorFilter)
    }

    // Transforms (applied to everything drawn inside `block`)

    /// Compose's `withTransform({ }) { }`: several transforms and clips at once.
    public func withTransform(_ transformBlock: (inout DrawTransform) -> Void, _ drawBlock: (DrawScope) -> Void) {
        let transform = recorder.transform, clip = recorder.clip
        var t = DrawTransform(recorder: recorder, origin: origin, size: size)
        t.ownDensity = ownDensity; t.ownDirection = ownDirection; t.recordingLayer = recordingLayer
        transformBlock(&t)
        drawBlock(t.scope)
        for end in t.ends.reversed() { end() }
        recorder.transform = transform
        recorder.clip = clip
    }

    public func rotateRad(_ radians: CGFloat, pivot: CGPoint? = nil, _ block: () -> Void) {
        rotate(radians * 180 / .pi, pivot: pivot, block)
    }

    func withTransform(_ change: (inout CGAffineTransform) -> Void, _ block: () -> Void) {
        let saved = recorder.transform
        var t = saved
        change(&t)
        recorder.transform = t
        block()
        recorder.transform = saved
    }

    public func translate(left: CGFloat = 0, top: CGFloat = 0, _ block: () -> Void) {
        withTransform({ $0 = $0.translatedBy(x: left, y: top) }, block)
    }

    public func scale(_ sx: CGFloat, _ sy: CGFloat, pivot: CGPoint? = nil, _ block: () -> Void) {
        let p = pivot ?? center
        let px = origin.x + p.x, py = origin.y + p.y
        withTransform({ $0 = $0.translatedBy(x: px, y: py).scaledBy(x: sx, y: sy).translatedBy(x: -px, y: -py) }, block)
    }

    public func rotate(_ degrees: CGFloat, pivot: CGPoint? = nil, _ block: () -> Void) {
        let p = pivot ?? center
        let px = origin.x + p.x, py = origin.y + p.y
        withTransform({ $0 = $0.translatedBy(x: px, y: py).rotated(by: degrees * .pi / 180).translatedBy(x: -px, y: -py) }, block)
    }
}

extension DrawStyle {
    var strokeWidth: CGFloat {
        switch self {
        case .fill: return 0
        case .stroke(let w): return w
        case .styled(let s): return s.width
        }
    }
    /// Strokes the SDF rect path can draw exactly (plain width, no caps/joins/effects that matter).
    var isSimple: Bool {
        if case .stroke(let w) = self { return w > 0 }      // width 0 is a hairline, which the quad reads as a fill
        if case .styled(let s) = self { return s.pathEffect == nil && s.join == .miter && s.width > 0 }
        return true
    }
}

/// DrawScope with `drawContent()`, for drawWithContent and DrawModifierNode.
public final class ContentDrawScope: DrawScope {
    private let content: () -> Void
    init(recorder: Recorder, origin: CGPoint, size: CGSize, content: @escaping () -> Void) {
        self.content = content
        super.init(recorder: recorder, origin: origin, size: size)
    }
    public func drawContent() { content() }
}

/// drawWithCache's builder: compute expensive objects once, return an onDraw closure.
public final class CacheDrawScope {
    public let size: CGSize
    public let layoutDirection: LayoutDirection
    public let density: Density
    private weak var cache: DrawCacheState?
    private let scope: DrawScope?
    init(size: CGSize, layoutDirection: LayoutDirection = .ltr, density: Density = Density(density: 1), cache: DrawCacheState? = nil, scope: DrawScope? = nil) {
        self.size = size; self.layoutDirection = layoutDirection; self.density = density; self.cache = cache; self.scope = scope
    }
    /// A layer that lasts as long as this cache: it is released when the cache is built again or its node goes.
    public func obtainGraphicsLayer() -> GraphicsLayer {
        let l = GraphicsLayer()
        cache?.graphicsLayers.append(l)
        return l
    }
    /// Compose's `GraphicsLayer.record` in a CacheDrawScope: `block` can draw what is inside with `drawContent()` of the draw scope.
    public func record(_ layer: GraphicsLayer, size: CGSize? = nil, _ block: @escaping (DrawScope) -> Void) {
        if let scope { layer.record(scope, size: size ?? self.size, block) } else { layer.record(size: size ?? self.size, block) }
    }
    public func onDrawBehind(_ block: @escaping (DrawScope) -> Void) -> DrawResult { DrawResult(behind: block, withContent: nil) }
    public func onDrawWithContent(_ block: @escaping (ContentDrawScope) -> Void) -> DrawResult {
        DrawResult(behind: nil, withContent: block)
    }
}

/// Compose's DrawTransform: what `withTransform` changes before it draws.
public struct DrawTransform {
    let recorder: Recorder
    var origin: CGPoint
    public private(set) var size: CGSize
    var ends: [() -> Void] = []
    /// What the scope was given to say, which the scope of the draw block says too.
    var ownDensity: CGFloat?, ownDirection: LayoutDirection?, recordingLayer: GraphicsLayer?
    public var center: CGPoint { CGPoint(x: size.width / 2, y: size.height / 2) }
    var scope: DrawScope {
        let s = DrawScope(recorder: recorder, origin: origin, size: size)
        s.ownDensity = ownDensity; s.ownDirection = ownDirection; s.recordingLayer = recordingLayer
        return s
    }

    public mutating func inset(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat) {
        let w = size.width - (left + right), h = size.height - (top + bottom)
        precondition(w >= 0 && h >= 0, "Width and height must be greater than or equal to zero")
        origin.x += left; origin.y += top
        size = CGSize(width: w, height: h)
    }
    public mutating func inset(_ all: CGFloat) { inset(left: all, top: all, right: all, bottom: all) }
    public mutating func inset(horizontal: CGFloat = 0, vertical: CGFloat = 0) {
        inset(left: horizontal, top: vertical, right: horizontal, bottom: vertical)
    }

    public mutating func translate(left: CGFloat = 0, top: CGFloat = 0) {
        recorder.transform = recorder.transform.translatedBy(x: left, y: top)
    }
    public mutating func transform(_ matrix: CGAffineTransform) { around(.zero) { matrix.concatenating($0) } }
    public mutating func scale(_ scaleX: CGFloat, _ scaleY: CGFloat, pivot: CGPoint? = nil) {
        around(pivot ?? center) { CGAffineTransform(scaleX: scaleX, y: scaleY).concatenating($0) }
    }
    public mutating func scale(_ scale: CGFloat, pivot: CGPoint? = nil) { self.scale(scale, scale, pivot: pivot) }
    public mutating func rotate(_ degrees: CGFloat, pivot: CGPoint? = nil) {
        around(pivot ?? center) { CGAffineTransform(rotationAngle: degrees * .pi / 180).concatenating($0) }
    }
    public mutating func rotateRad(_ radians: CGFloat, pivot: CGPoint? = nil) { rotate(radians * 180 / .pi, pivot: pivot) }
    /// Applies `change` to what is about `pivot` (scope coordinates).
    private func around(_ pivot: CGPoint, _ change: (CGAffineTransform) -> CGAffineTransform) {
        let x = origin.x + pivot.x, y = origin.y + pivot.y
        recorder.transform = change(recorder.transform.translatedBy(x: x, y: y)).translatedBy(x: -x, y: -y)
    }

    public mutating func clipRect(left: CGFloat = 0, top: CGFloat = 0, right: CGFloat? = nil, bottom: CGFloat? = nil,
                                  clipOp: ClipOp = .intersect) {
        if clipOp == .difference || scope.turned {
            let p = Path(); p.addRect(CGRect(left: left, top: top, right: right ?? size.width, bottom: bottom ?? size.height))
            clipPath(p, clipOp: clipOp); return
        }
        var new = recorder.clip
        scope.clipRect(left: left, top: top, right: right, bottom: bottom) { new = recorder.clip }
        recorder.clip = new
    }
    public mutating func clipPath(_ path: Path, clipOp: ClipOp = .intersect) {
        if let end = scope.beginClipPath(path, clipOp: clipOp) { ends.append(end) }
        else if clipOp == .intersect {   // not recording a layer: bounds clip
            let b = path.getBounds()
            var new = recorder.clip
            scope.clipRect(left: b.minX, top: b.minY, right: b.maxX, bottom: b.maxY) { new = recorder.clip }
            recorder.clip = new
        }
    }
}

public struct DrawResult {
    let behind: ((DrawScope) -> Void)?
    let withContent: ((ContentDrawScope) -> Void)?
}

/// Compose's `CacheDrawModifierNode { }`, the node behind `drawWithCache` for an app's own modifier: what the block made is kept
/// until the size, the direction, the density or a state it read changes, or `invalidateDrawCache()`.
public final class CacheDrawModifierNode: ModifierNode, DrawModifierNode, ObserverModifierNode {
    private let cache = DrawCacheState()
    public var onBuildDrawCache: (CacheDrawScope) -> DrawResult { didSet { invalidateDrawCache() } }
    public init(_ onBuildDrawCache: @escaping (CacheDrawScope) -> DrawResult) {
        self.onBuildDrawCache = onBuildDrawCache
        super.init()
    }
    public func invalidateDrawCache() { cache.valid = false; invalidateDraw() }
    public func onObservedReadsChanged() { invalidateDrawCache() }
    public func onMeasureResultChanged() { invalidateDrawCache() }
    public override func onDetach() { cache.valid = false }
    public func draw(_ scope: ContentDrawScope) {
        let result = cache.resolve(scope, requireLayoutNode(), { build in
            var built: DrawResult?
            observeReads { built = build() }
            return built!
        }, onBuildDrawCache)
        if let behind = result?.behind {
            behind(scope)
            scope.drawContent()
        } else {
            result?.withContent?(scope)
        }
    }
}

/// Per-node state for drawWithCache: the built result, valid until size or a read state changes.
final class DrawCacheState: Linked {
    let link = NodeLink()
    init() { link.own = self }
    var size: CGSize = .zero
    var result: DrawResult?
    var valid = false { didSet { if !valid { releaseLayers() } } }
    var layoutDirection = LayoutDirection.ltr
    var density: Density?
    var graphicsLayers: [GraphicsLayer] = []
    func releaseLayers() { for l in graphicsLayers { l.release() }; graphicsLayers.removeAll() }
    deinit { link.own = nil; releaseLayers() }

    /// What to draw: built again when the size, the direction, the density or a state it read has changed.
    func resolve(_ scope: DrawScope, _ node: LayoutNode, _ ctx: (_ build: () -> DrawResult) -> DrawResult, _ build: @escaping (CacheDrawScope) -> DrawResult) -> DrawResult? {
        let d = LocalDensity.value(in: node.compositionLocals)
        if !valid || size != scope.size || layoutDirection != node.layoutDirection || density != d {
            releaseLayers()
            size = scope.size; layoutDirection = node.layoutDirection; density = d
            result = ctx { build(CacheDrawScope(size: scope.size, layoutDirection: node.layoutDirection, density: d, cache: self, scope: scope)) }
            valid = true
        }
        return result
    }
}
#endif
