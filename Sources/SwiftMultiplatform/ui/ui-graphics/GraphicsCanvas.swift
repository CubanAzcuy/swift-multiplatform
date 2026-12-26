/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.ui.graphics.Canvas / Paint: the imperative canvas behind DrawScope
// (`drawContext.canvas`, `drawIntoCanvas { }`). Named `GraphicsCanvas` here because Swift can't have a
// type and the `Canvas { }` composable function with one name.

/// Compose's `PaintingStyle`.
public enum PaintingStyle: Equatable {
    case fill, stroke
    public static let Fill = PaintingStyle.fill, Stroke = PaintingStyle.stroke
}

/// Compose's `Paint`.
public final class Paint {
    public var color: Color = Color(0, 0, 0)
    /// As Compose on Android: the colour's own alpha, so that setting `color` sets it and the other way round.
    public var alpha: CGFloat {
        get { CGFloat(color.a) }
        set { color = color.copy(alpha: Float(newValue)) }
    }
    public var style: PaintingStyle = .fill
    public var strokeWidth: CGFloat = 0
    public var strokeCap: StrokeCap = .butt
    public var strokeJoin: StrokeJoin = .miter
    public var strokeMiterLimit: CGFloat = 4
    public var pathEffect: PathEffect?
    public var blendMode: BlendMode = .srcOver
    /// Compose's `Paint.shader`: a Brush here (gradients, ShaderBrush) used instead of `color`.
    public var shader: Brush?
    public var colorFilter: ColorFilter?
    public var isAntiAlias = true
    public var filterQuality: FilterQuality = .low
    public init() {}

    var drawStyle: DrawStyle {
        style == .fill ? .fill : .styled(StrokeStyle(width: strokeWidth, miter: strokeMiterLimit, cap: strokeCap,
                                                     join: strokeJoin, pathEffect: pathEffect))
    }
}

/// Compose's `DrawContext`: what a DrawScope draws with. Everything can be set, for what is drawn from then on.
public struct DrawContext {
    let scope: DrawScope
    /// Every canvas of one scope shares its saves, so `save` and `restore` pair across calls.
    private let state: CanvasState
    init(_ scope: DrawScope, _ state: CanvasState) { self.scope = scope; self.state = state }
    public var size: CGSize {
        get { scope.size }
        nonmutating set { scope.size = newValue }
    }
    /// Another canvas: the scope draws into it, at its origin.
    public var canvas: GraphicsCanvas {
        get { GraphicsCanvas(scope, state) }
        nonmutating set {
            guard newValue.scope !== scope else { return }
            scope.recorder = newValue.scope.recorder; scope.origin = newValue.scope.origin
        }
    }
    /// The layer being recorded into; nil outside `GraphicsLayer.record`.
    public var graphicsLayer: GraphicsLayer? { scope.recordingLayer }
    public var density: CGFloat {
        get { scope.density }
        nonmutating set { scope.ownDensity = newValue }
    }
    public var layoutDirection: LayoutDirection {
        get { scope.layoutDirection }
        nonmutating set { scope.ownDirection = newValue }
    }
    /// `drawContext.transform.translate(…)`: applies to what is drawn from then on, until the canvas is restored; `inset`
    /// changes the size as well, which stays.
    public var transform: DrawTransform {
        get { DrawTransform(recorder: scope.recorder, origin: scope.origin, size: scope.size) }
        nonmutating set {
            scope.origin = newValue.origin; scope.size = newValue.size
            state.ends += newValue.ends                      // clips; the rest went to the recorder already
        }
    }
}

/// What `save` has put away; held by the scope, which the canvas holds (so it can't hold the canvas).
final class CanvasState {
    struct Saved { let transform: CGAffineTransform; let clip: SIMD4<Float>; let origin: CGPoint; var ends: [() -> Void] }
    var stack: [Saved] = []
    var ends: [() -> Void] = []
}

/// Compose's `androidx.compose.ui.graphics.Canvas`, drawing into a DrawScope with its own save stack.
/// Transforms are in the scope's coordinates (rotate / scale about the canvas origin, as in Compose).
public final class GraphicsCanvas {
    let scope: DrawScope
    let state: CanvasState
    #if os(Android) || os(Linux)
    /// The scale the canvas started with: not 1 over a bitmap whose density isn't the screen's.
    let baseScale: CGFloat
    init(_ scope: DrawScope, _ state: CanvasState = CanvasState()) { self.scope = scope; self.state = state; baseScale = scope.recorder.sink != nil ? scope.recorder.transform.a : 1 }
    #else
    init(_ scope: DrawScope, _ state: CanvasState = CanvasState()) { self.scope = scope; self.state = state }
    #endif

    private var r: Recorder { scope.recorder }

    // MARK: Save / restore

    public func save() { state.stack.append(CanvasState.Saved(transform: r.transform, clip: r.clip, origin: scope.origin, ends: state.ends)); state.ends = [] }

    /// Compose's `saveLayer(bounds, paint)`: until `restore`, drawing is composited as one group with the
    /// paint's alpha, colour filter and blend mode.
    public func saveLayer(_ bounds: CGRect? = nil, _ paint: Paint) {
        save()
        if let end = scope.beginLayer(alpha: paint.alpha, colorFilter: paint.colorFilter, blendMode: paint.blendMode) { state.ends.append(end) }
        if let bounds { clipRect(bounds) }
    }

    public func restore() {
        for end in state.ends.reversed() { end() }
        guard let s = state.stack.popLast() else { state.ends = []; return }
        r.transform = s.transform
        r.clip = s.clip
        scope.origin = s.origin
        state.ends = s.ends
    }

    /// Restores everything still saved (end of the draw block).
    func finish() { while !state.stack.isEmpty { restore() }; for end in state.ends.reversed() { end() }; state.ends = [] }

    // MARK: Transforms

    /// Applies `m` (canvas coordinates) after the current transform.
    public func concat(_ m: CGAffineTransform) {
        let o = scope.origin
        r.transform = CGAffineTransform(translationX: -o.x, y: -o.y).concatenating(m)
            .concatenating(CGAffineTransform(translationX: o.x, y: o.y)).concatenating(r.transform)
    }
    /// A matrix with perspective: not part of `transform`, the canvas itself holds it until the restore.
    func project(_ m: Matrix) -> Bool {
        guard let end = r.beginProjected(m, at: scope.origin) else { return false }
        state.ends.append(end)
        return true
    }
    public func translate(_ dx: CGFloat, _ dy: CGFloat) { concat(CGAffineTransform(translationX: dx, y: dy)) }
    public func scale(_ sx: CGFloat, _ sy: CGFloat? = nil) { concat(CGAffineTransform(scaleX: sx, y: sy ?? sx)) }
    public func rotate(_ degrees: CGFloat) { concat(CGAffineTransform(rotationAngle: degrees * .pi / 180)) }
    /// Shear factors, as android.graphics.Canvas.skew: x moves by `sx` times y, y by `sy` times x.
    public func skew(_ sx: CGFloat, _ sy: CGFloat) { concat(CGAffineTransform(a: 1, b: sy, c: sx, d: 1, tx: 0, ty: 0)) }

    /// Compose's `skewRad`, which hands the angles in degrees to `skew` as its factors.
    public func skewRad(_ sxRad: CGFloat, _ syRad: CGFloat) { skew(sxRad * 180 / .pi, syRad * 180 / .pi) }
    public func rotate(_ degrees: CGFloat, pivotX: CGFloat, pivotY: CGFloat) {
        translate(pivotX, pivotY); rotate(degrees); translate(-pivotX, -pivotY)
    }
    public func rotateRad(_ radians: CGFloat, pivotX: CGFloat = 0, pivotY: CGFloat = 0) {
        rotate(radians * 180 / .pi, pivotX: pivotX, pivotY: pivotY)
    }
    public func scale(_ sx: CGFloat, _ sy: CGFloat? = nil, pivotX: CGFloat, pivotY: CGFloat) {
        translate(pivotX, pivotY); scale(sx, sy); translate(-pivotX, -pivotY)
    }
    public func withSave(_ block: () -> Void) { save(); block(); restore() }
    public func withSaveLayer(_ bounds: CGRect, _ paint: Paint, _ block: () -> Void) { saveLayer(bounds, paint); block(); restore() }

    // MARK: Clips (last until restore)

    public func clipRect(_ rect: CGRect, clipOp: ClipOp = .intersect) {
        clipRect(left: rect.minX, top: rect.minY, right: rect.maxX, bottom: rect.maxY, clipOp: clipOp)
    }
    public func clipRect(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat, clipOp: ClipOp = .intersect) {
        // Rotated / skewed transforms or `difference` need an exact clip: use the path clip.
        let t = r.transform
        if clipOp == .difference || abs(t.b) > 1e-6 || abs(t.c) > 1e-6 {
            clipPath(Path(CGPath(rect: CGRect(x: left, y: top, width: right - left, height: bottom - top), transform: nil)), clipOp: clipOp)
            return
        }
        var newClip = r.clip
        scope.clipRect(left: left, top: top, right: right, bottom: bottom) { newClip = r.clip }
        r.clip = newClip
    }
    public func clipPath(_ path: Path, clipOp: ClipOp = .intersect) {
        if let end = scope.beginClipPath(path, clipOp: clipOp) { state.ends.append(end) }
        else { let b = path.getBounds(); clipRect(left: b.minX, top: b.minY, right: b.maxX, bottom: b.maxY) }
    }

    // MARK: Drawing

    /// What `paint` says of every drawing: its colour filter, and on Android and Linux whether edges are smoothed.
    private func painted(_ paint: Paint, _ draw: () -> Void) { smoothed(paint) { scope.faded(1, paint.colorFilter, draw) } }
    private func smoothed(_ paint: Paint, _ draw: () -> Void) {
        #if os(Android) || os(Linux)
        let was = r.isAntiAlias
        r.isAntiAlias = paint.isAntiAlias
        draw()
        r.isAntiAlias = was
        #else
        draw()
        #endif
    }

    public func drawRect(_ rect: CGRect, _ paint: Paint) {
        painted(paint) {
            if let brush = paint.shader {
                scope.drawRect(brush, topLeft: rect.origin, size: rect.size, alpha: paint.alpha, style: paint.drawStyle, blendMode: paint.blendMode)
            } else {
                scope.drawRect(paint.color, topLeft: rect.origin, size: rect.size, style: paint.drawStyle, blendMode: paint.blendMode)
            }
        }
    }
    public func drawRect(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat, _ paint: Paint) {
        drawRect(CGRect(x: left, y: top, width: right - left, height: bottom - top), paint)
    }
    public func drawRoundRect(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat, radiusX: CGFloat, radiusY: CGFloat,
                              _ paint: Paint) {
        let rect = CGRect(x: left, y: top, width: right - left, height: bottom - top)
        if abs(radiusX - radiusY) > 0.01 {
            drawPath(Path(CGPath(roundedRect: rect, cornerWidth: min(radiusX, rect.width / 2), cornerHeight: min(radiusY, rect.height / 2),
                                 transform: nil)), paint)
        } else if let brush = paint.shader {
            smoothed(paint) {
                scope.drawRoundRect(brush, topLeft: rect.origin, size: rect.size, cornerRadius: radiusX, alpha: paint.alpha, style: paint.drawStyle,
                                    colorFilter: paint.colorFilter, blendMode: paint.blendMode)
            }
        } else {
            painted(paint) {
                scope.drawRoundRect(paint.color, topLeft: rect.origin, size: rect.size, cornerRadius: radiusX,
                                    style: paint.drawStyle, blendMode: paint.blendMode)
            }
        }
    }
    public func drawOval(_ rect: CGRect, _ paint: Paint) {
        painted(paint) {
            if let brush = paint.shader {
                scope.drawOval(brush, topLeft: rect.origin, size: rect.size, alpha: paint.alpha, style: paint.drawStyle, blendMode: paint.blendMode)
            } else {
                scope.drawOval(paint.color, topLeft: rect.origin, size: rect.size, style: paint.drawStyle, blendMode: paint.blendMode)
            }
        }
    }
    public func drawCircle(_ center: CGPoint, _ radius: CGFloat, _ paint: Paint) {
        painted(paint) {
            if let brush = paint.shader {
                scope.drawCircle(brush, radius: radius, center: center, alpha: paint.alpha, style: paint.drawStyle, blendMode: paint.blendMode)
            } else {
                scope.drawCircle(paint.color, radius: radius, center: center, style: paint.drawStyle, blendMode: paint.blendMode)
            }
        }
    }
    public func drawArc(_ rect: CGRect, startAngle: CGFloat, sweepAngle: CGFloat, useCenter: Bool, _ paint: Paint) {
        painted(paint) {
            if let brush = paint.shader {
                scope.drawArc(brush, startAngle: startAngle, sweepAngle: sweepAngle, useCenter: useCenter, topLeft: rect.origin,
                              size: rect.size, alpha: paint.alpha, style: paint.drawStyle, blendMode: paint.blendMode)
            } else {
                scope.drawArc(paint.color, startAngle: startAngle, sweepAngle: sweepAngle, useCenter: useCenter, topLeft: rect.origin,
                              size: rect.size, style: paint.drawStyle, blendMode: paint.blendMode)
            }
        }
    }
    public func drawArcRad(_ rect: CGRect, startAngleRad: CGFloat, sweepAngleRad: CGFloat, useCenter: Bool, _ paint: Paint) {
        drawArc(rect, startAngle: startAngleRad * 180 / .pi, sweepAngle: sweepAngleRad * 180 / .pi, useCenter: useCenter, paint)
    }
    public func drawOval(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat, _ paint: Paint) {
        drawOval(CGRect(x: left, y: top, width: right - left, height: bottom - top), paint)
    }
    public func drawLine(_ p1: CGPoint, _ p2: CGPoint, _ paint: Paint) {
        painted(paint) {
            if let brush = paint.shader {
                scope.drawLine(brush, start: p1, end: p2, strokeWidth: max(paint.strokeWidth, 0), cap: paint.strokeCap,
                               pathEffect: paint.pathEffect, alpha: paint.alpha, blendMode: paint.blendMode)
            } else {
                scope.drawLine(paint.color, start: p1, end: p2, strokeWidth: max(paint.strokeWidth, 0), cap: paint.strokeCap,
                               pathEffect: paint.pathEffect, blendMode: paint.blendMode)
            }
        }
    }
    public func drawPath(_ path: Path, _ paint: Paint) {
        painted(paint) {
            if let brush = paint.shader {
                scope.drawPath(path, brush: brush, alpha: paint.alpha, style: paint.drawStyle, blendMode: paint.blendMode)
            } else {
                scope.drawPath(path, color: paint.color, style: paint.drawStyle, blendMode: paint.blendMode)
            }
        }
    }
    public func drawPoints(_ pointMode: PointMode, _ points: [CGPoint], _ paint: Paint) {
        if paint.shader != nil, pointMode != .points {      // segment by segment, each with the brush
            var i = 0
            while i + 1 < points.count { drawLine(points[i], points[i + 1], paint); i += pointMode == .lines ? 2 : 1 }
            return
        }
        painted(paint) {
            scope.drawPoints(points, pointMode: pointMode, color: paint.color, strokeWidth: paint.strokeWidth, cap: paint.strokeCap,
                             pathEffect: paint.pathEffect, blendMode: paint.blendMode)
        }
    }
    /// Compose's `drawVertices`. As on Android, `blendMode` changes nothing: the colours of the corners are multiplied by the
    /// paint's shader (sampled at the texture coordinates) where it has one, and the paint's alpha and blend mode apply.
    public func drawVertices(_ vertices: Vertices, _ blendMode: BlendMode, _ paint: Paint) {
        painted(paint) {
            r.blendMode = paint.blendMode
            let fade = Float(paint.alpha)
            #if os(Android) || os(Linux)
            r.addVertices(vertices, origin: scope.origin, size: scope.size, shader: paint.shader, alpha: fade)
            #else
            r.addVertices(vertices, origin: scope.origin, shader: paint.shader, alpha: fade)
            #endif
            r.blendMode = .srcOver
        }
    }
    /// The points as x, y, x, y ….
    public func drawRawPoints(_ pointMode: PointMode, _ points: [Float], _ paint: Paint) {
        precondition(points.count % 2 == 0, "points must have an even number of values")
        drawPoints(pointMode, stride(from: 0, to: points.count, by: 2).map { CGPoint(x: CGFloat(points[$0]), y: CGFloat(points[$0 + 1])) }, paint)
    }
    #if os(Android)
    /// android.graphics.Canvas.enableZ / disableZ: the layers drawn between them are ordered by their elevation and cast
    /// shadows on each other.
    public func enableZ() { r.setZ(true) }
    public func disableZ() { r.setZ(false) }
    #else
    /// Compose's `enableZ` / `disableZ`: the layers drawn between them are ordered by their elevation and cast shadows on
    /// each other.
    public func enableZ() { r.setZ(true) }
    public func disableZ() { r.setZ(false) }
    #endif
    public func drawImage(_ image: ImageBitmap, _ topLeftOffset: CGPoint, _ paint: Paint) {
        smoothed(paint) {
            scope.drawImage(image, topLeft: topLeftOffset, alpha: paint.alpha, colorFilter: paint.colorFilter,
                            filterQuality: paint.filterQuality, blendMode: paint.blendMode)
        }
    }
    public func drawImageRect(_ image: ImageBitmap, srcOffset: CGPoint = .zero, srcSize: CGSize? = nil,
                              dstOffset: CGPoint = .zero, dstSize: CGSize? = nil, _ paint: Paint) {
        smoothed(paint) {
            scope.drawImage(image, srcOffset: srcOffset, srcSize: srcSize ?? CGSize(width: image.width, height: image.height),
                            dstOffset: dstOffset, dstSize: dstSize, alpha: paint.alpha, colorFilter: paint.colorFilter,
                            filterQuality: paint.filterQuality, blendMode: paint.blendMode)
        }
    }
}

public extension DrawScope {
    /// Compose's `drawContext` (its canvas lasts for this draw call; unbalanced saves are restored at the end
    /// of `drawIntoCanvas`).
    var drawContext: DrawContext {
        let state = canvasState ?? CanvasState()
        canvasState = state
        #if !os(Android) && !os(Linux)
        // Ended with the recording: a clip or layer left open there holds what was drawn before it.
        if !recorder.openCanvases.contains(where: { $0.state === state }) { recorder.openCanvases.append(GraphicsCanvas(self, state)) }
        #endif
        return DrawContext(self, state)
    }

    /// Compose's `drawIntoCanvas { canvas in }`.
    func drawIntoCanvas(_ block: (GraphicsCanvas) -> Void) {
        let canvas = GraphicsCanvas(self)
        let t = recorder.transform, c = recorder.clip
        block(canvas)
        canvas.finish()
        recorder.transform = t; recorder.clip = c
    }
}
#endif
