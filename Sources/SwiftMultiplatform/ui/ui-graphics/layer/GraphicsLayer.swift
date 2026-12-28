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

// androidx.compose.ui.graphics.layer.GraphicsLayer: what was drawn once, kept as a picture that can be drawn anywhere, in any later
// frame, with its own transform, alpha and effects, and read back as an ImageBitmap.
//
//     let layer = rememberGraphicsLayer()
//     Box(Modifier.drawWithContent { s in
//         layer.record(s) { _ in s.drawContent() }
//         s.drawLayer(layer)
//     })
//     ... later: let bitmap = await layer.toImageBitmap()
//
// The picture is a RenderNode, as the layers of Modifier.graphicsLayer are: `record` fills it, `drawLayer` puts it into the layer being
// drawn, and changing a property only moves it.

public final class GraphicsLayer {
    let render = RenderNode(recorded: ())
    /// A recording asked for without a scope to draw in: made when there is one.
    private var waiting: ((DrawScope) -> Void)?
    private var isRecorded = false

    /// Size the content was recorded at (Compose's `size`).
    public private(set) var size: CGSize = .zero { didSet { if size != oldValue { update() } } }
    /// Offset of the layer when drawn (Compose's `topLeft`).
    public var topLeft: CGPoint = .zero { didSet { if topLeft != oldValue { render.node?.invalidateDrawContent() } } }
    public var alpha: CGFloat = 1 { didSet { if alpha != oldValue { update() } } }
    public var scaleX: CGFloat = 1 { didSet { if scaleX != oldValue { update() } } }
    public var scaleY: CGFloat = 1 { didSet { if scaleY != oldValue { update() } } }
    public var rotationX: CGFloat = 0 { didSet { if rotationX != oldValue { update() } } }
    public var rotationY: CGFloat = 0 { didSet { if rotationY != oldValue { update() } } }
    public var rotationZ: CGFloat = 0 { didSet { if rotationZ != oldValue { update() } } }
    public var translationX: CGFloat = 0 { didSet { if translationX != oldValue { update() } } }
    public var translationY: CGFloat = 0 { didSet { if translationY != oldValue { update() } } }
    /// As `GraphicsLayerScope.cameraDistance`.
    public var cameraDistance: CGFloat = 8 { didSet { if cameraDistance != oldValue { update() } } }
    /// Pivot for scale and rotation; nil is the center (Compose's `Offset.Unspecified`).
    public var pivotOffset: CGPoint? { didSet { if pivotOffset != oldValue { update() } } }
    /// Clips to the outline: the recorded size, unless another was set.
    public var clip = false { didSet { if clip != oldValue { update() } } }
    public var shadowElevation: CGFloat = 0 { didSet { if shadowElevation != oldValue { update() } } }
    public var ambientShadowColor = Color(0, 0, 0) { didSet { if ambientShadowColor != oldValue { update() } } }
    public var spotShadowColor = Color(0, 0, 0) { didSet { if spotShadowColor != oldValue { update() } } }
    public var compositingStrategy: CompositingStrategy = .auto { didSet { if compositingStrategy != oldValue { update() } } }
    public var renderEffect: RenderEffect? { didSet { if renderEffect != oldValue { update() } } }
    public var colorFilter: ColorFilter? { didSet { if colorFilter != oldValue { update() } } }
    /// How the layer is blended with what is behind it where it is drawn.
    public var blendMode: BlendMode = .srcOver { didSet { if blendMode != oldValue { update() } } }
    private var outsets: LayerOutsets = .zero { didSet { if outsets != oldValue { update() } } }
    /// Compose's `setOutsets`, in points: how far the layer's offscreen buffer reaches beyond its size.
    public func setOutsets(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat) {
        outsets = LayerOutsets(left: left, top: top, right: right, bottom: bottom)
    }
    /// The outline a shadow falls from and `clip` cuts to.
    public var outline: Outline { shape.createOutline(size: size, layoutDirection: render.node?.layoutDirection ?? .ltr) }
    /// True after `release()`.
    public private(set) var isReleased = false

    public init() {}

    // The outline a shadow falls from and `clip` cuts to.
    private var shape: Shape = .rectangle
    public func setRectOutline(topLeft: CGPoint = .zero, size: CGSize? = nil) {
        let size = size.flatMap { $0.width.isNaN ? nil : $0 }      // Size.Unspecified: the layer's own
        if topLeft == .zero, size == nil { shape = .rectangle; update(); return }
        setPathOutline { own in let p = Path(); p.addRect(CGRect(origin: topLeft, size: size ?? own)); return p }
    }
    public func setRoundRectOutline(topLeft: CGPoint = .zero, size: CGSize? = nil, cornerRadius: CGFloat = 0) {
        let size = size.flatMap { $0.width.isNaN ? nil : $0 }
        if topLeft == .zero, size == nil { shape = RoundedCornerShape(cornerRadius); update(); return }
        setPathOutline { own in
            let p = Path(); p.addRoundRect(CGRect(origin: topLeft, size: size ?? own), cornerRadius: cornerRadius); return p
        }
    }
    public func setPathOutline(_ path: Path) { setPathOutline { _ in path } }
    private func setPathOutline(_ make: @escaping (CGSize) -> Path) {
        shape = GenericShape { p, size, _ in p.addPath(make(size)) }
        update()
    }

    private func update() {
        var p = GraphicsLayerScope()
        p.alpha = alpha; p.scaleX = scaleX; p.scaleY = scaleY; p.rotationX = rotationX; p.rotationY = rotationY; p.rotationZ = rotationZ
        p.translationX = translationX; p.translationY = translationY; p.cameraDistance = cameraDistance
        if let v = pivotOffset, !v.x.isNaN, !v.y.isNaN, size.width > 0, size.height > 0 { p.transformOrigin = TransformOrigin(v.x / size.width, v.y / size.height) }
        p.clip = clip; p.shape = shape
        p.shadowElevation = shadowElevation; p.ambientShadowColor = ambientShadowColor; p.spotShadowColor = spotShadowColor
        p.compositingStrategy = compositingStrategy
        p.renderEffect = renderEffect; p.colorFilter = colorFilter; p.blendMode = blendMode; p.outsets = outsets
        render.props = p
        render.node?.requestDraw()
    }

    /// Compose's `GraphicsLayer.record { }` inside a draw scope: what `block` draws goes into the layer. `drawContent()` of the scope
    /// it is called in goes there too.
    public func record(_ scope: DrawScope, size: CGSize? = nil, _ block: @escaping (DrawScope) -> Void) {
        guard !isReleased else { return }
        self.size = size ?? scope.size
        waiting = nil
        let end = scope.recorder.beginRecording(into: render, at: scope.origin, size: self.size)
        let recording = DrawScope(recorder: scope.recorder, origin: scope.origin, size: self.size)
        recording.recordingLayer = self
        block(recording)
        end?()
        isRecorded = end != nil
    }

    /// `record` for the layout's own use, when a node is placed with this layer. False: nothing to record into, and `draw` has run.
    func recordNow(_ scope: DrawScope, _ draw: () -> Void) -> Bool {
        guard !isReleased else { draw(); return false }
        size = scope.size
        waiting = nil
        let end = scope.recorder.beginRecording(into: render, at: scope.origin, size: size)
        draw()
        end?()
        isRecorded = end != nil
        return isRecorded
    }

    /// Records outside of drawing. The text and pictures in it need a window, so this is done when the layer is first drawn or read.
    public func record(size: CGSize, _ block: @escaping (DrawScope) -> Void) {
        guard !isReleased else { return }
        self.size = size
        waiting = block
        render.node?.invalidateDrawContent()      // the node that draws the layer draws again, and records it
    }

    /// Compose's `record(density, layoutDirection, size, block)`: what `block` sees as the two, whatever the window says.
    public func record(density: Density, layoutDirection: LayoutDirection, size: CGSize, _ block: @escaping (DrawScope) -> Void) {
        record(size: size) { scope in
            let r = scope.recorder, was = (r.givenDensity, r.givenDirection)
            r.givenDensity = density.density
            r.givenDirection = layoutDirection
            defer { (r.givenDensity, r.givenDirection) = was }
            block(scope)
        }
    }

    public func release() { isReleased = true; waiting = nil; isRecorded = false; render.forgetRecording() }

    func draw(into scope: DrawScope) {
        if let block = waiting { record(scope, size: size, block) }
        // Also while nothing is recorded: what is recorded later, in a layer that is drawn after this one, shows here too.
        guard !isReleased else { return }
        scope.recorder.addRecorded(render, at: CGPoint(x: scope.origin.x + topLeft.x, y: scope.origin.y + topLeft.y))
    }

#if os(Android) || os(Linux)
    /// What was drawn last, at once. Nil when it hasn't been on the screen.
    func pictureNow() -> ImageBitmap? {
        guard isRecorded, size.width > 0, size.height > 0 else { return nil }
        let w = Int32((size.width * PixelGrid.scale).rounded(.up)), h = Int32((size.height * PixelGrid.scale).rounded(.up))
        let id = AndroidBitmaps.layer(render.id, w, h)
        return id == 0 ? nil : ImageBitmap(id: id, width: w, height: h, look: 4 | 8)
    }
#endif
    /// Compose's `suspend fun toImageBitmap()`: the layer's own pixels, clear where nothing was drawn. Nil before anything was recorded.
    @MainActor
    public func toImageBitmap() async -> ImageBitmap? {
        await Task.yield()          // a frame that is due draws first
        // A recording still waiting is no picture yet; the one before it is not to be handed out.
        guard waiting == nil, isRecorded, size.width > 0, size.height > 0, let owner = render.node?.rootOwner else { return nil }
#if os(Android) || os(Linux)
        guard let view = owner as? ComposeView else { return nil }
        for _ in 0..<10 where render.pending != nil { view.onDrawRequested(); try? await Task.sleep(nanoseconds: 16_000_000) }
        let w = Int32((size.width * PixelGrid.scale).rounded(.up)), h = Int32((size.height * PixelGrid.scale).rounded(.up))
        let id = AndroidBitmaps.layer(render.id, w, h)
        return id == 0 ? nil : ImageBitmap(id: id, width: w, height: h, look: 4 | 8)
#else
        guard let view = owner as? ComposeView, let cg = view.captureLayer(render) else { return nil }
        return ImageBitmap(cgImage: cg, density: view.contentScaleFactor)
#endif
    }
}

/// Compose's `rememberGraphicsLayer()`: a layer owned by the composition, released when it leaves.
public func rememberGraphicsLayer(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> GraphicsLayer {
    guard let c = Composer.current else { return GraphicsLayer() }
    return c.rememberImpl(siteKey(file, line, column), keys: []) { GraphicsLayerHolder() }.layer
}

final class GraphicsLayerHolder: RememberObserver {
    let layer = GraphicsLayer()
    func onRemembered() {}
    func onForgotten() { layer.release() }
    func onAbandoned() { layer.release() }
}

extension DrawScope {
    /// Compose's `DrawScope.drawLayer(graphicsLayer)`.
    public func drawLayer(_ layer: GraphicsLayer) { layer.draw(into: self) }
}
#endif
