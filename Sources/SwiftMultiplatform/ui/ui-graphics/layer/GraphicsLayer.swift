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

// androidx.compose.ui.graphics.layer.GraphicsLayer (Compose 1.7): record drawing once, draw it anywhere in
// the same frame with its own transform and alpha, and read it back as an ImageBitmap.
//
//     let layer = rememberGraphicsLayer()
//     Box(Modifier.drawWithContent { s in
//         layer.record(s) { _ in s.drawContent() }
//         s.drawLayer(layer)
//     })
//     ... later: let bitmap = await layer.toImageBitmap()
//
// Replay re-runs the recorded block into the current layer's recorder (instances are cheap to re-emit and
// stay batched), so `drawLayer` has to run in the draw pass that recorded it, which is the documented pattern.
// `toImageBitmap` renders the window region the layer was last drawn at through the Metal renderer.

public final class GraphicsLayer {
    private var block: ((DrawScope) -> Void)?
    /// Size the content was recorded at (Compose's `size`).
    public private(set) var size: CGSize = .zero
    /// Offset of the layer when drawn (Compose's `topLeft`).
    public var topLeft: CGPoint = .zero
    public var alpha: CGFloat = 1
    public var scaleX: CGFloat = 1
    public var scaleY: CGFloat = 1
    public var rotationZ: CGFloat = 0
    public var translationX: CGFloat = 0
    public var translationY: CGFloat = 0
    /// Pivot for scale and rotation; nil is the center (Compose's `Offset.Unspecified`).
    public var pivotOffset: CGPoint?
    /// Clip drawing to the recorded size.
    public var clip = false
    public var colorFilter: ColorFilter?
    /// True after `release()` or before the first `record`.
    public var isReleased: Bool { block == nil }

    // Readback: where the layer was last drawn.
    weak var drawnNode: LayoutNode?
    var drawnRectInRoot: CGRect = .zero

    public init() {}

    /// Compose's `DrawScope.record(size) { }`: captures `block` to replay with `drawLayer`.
    public func record(_ scope: DrawScope, size: CGSize? = nil, _ block: @escaping (DrawScope) -> Void) {
        self.size = size ?? scope.size
        self.block = block
    }

    /// Records without a scope; `drawLayer` provides one.
    public func record(size: CGSize, _ block: @escaping (DrawScope) -> Void) {
        self.size = size
        self.block = block
    }

    public func release() { block = nil }

    func replay(into scope: DrawScope) {
        guard let block else { return }
        let r = scope.recorder
        let savedAlpha = r.alphaMultiplier, savedFilter = r.colorFilter
        r.alphaMultiplier *= Float(alpha)
        if let colorFilter { r.colorFilter = colorFilter }
        defer { r.alphaMultiplier = savedAlpha; r.colorFilter = savedFilter }

        let origin = CGPoint(x: scope.origin.x + topLeft.x, y: scope.origin.y + topLeft.y)
        let pivot = pivotOffset ?? CGPoint(x: size.width / 2, y: size.height / 2)
        let px = origin.x + pivot.x, py = origin.y + pivot.y
        let inner = DrawScope(recorder: r, origin: origin, size: size)
        scope.withTransform({ t in
            t = t.translatedBy(x: translationX, y: translationY)
                .translatedBy(x: px, y: py).rotated(by: rotationZ * .pi / 180)
                .scaledBy(x: scaleX, y: scaleY).translatedBy(x: -px, y: -py)
        }) {
            if clip {
                inner.clipRect { block(inner) }
            } else {
                block(inner)
            }
        }
        drawnNode = r.node
        drawnRectInRoot = CGRect(origin: CGPoint(x: origin.x + r.layerOrigin.x + translationX,
                                                 y: origin.y + r.layerOrigin.y + translationY), size: size)
    }

    /// Compose's `suspend fun toImageBitmap()`: the layer's pixels as last drawn (window content in that
    /// region, rendered by Metal at the screen scale). Nil before the layer has been drawn.
    @MainActor
    public func toImageBitmap() async -> ImageBitmap? {
#if os(Android) || os(Linux)
        return nil
#else
        // Let a pending frame draw the layer first.
        await Task.yield()
        guard let node = drawnNode else { return nil }
        var root = node
        while let p = root.parent { root = p }
        guard let view = root.owner as? ComposeView,
              let cg = view.captureImage(rect: drawnRectInRoot) else { return nil }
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
    public func drawLayer(_ layer: GraphicsLayer) { layer.replay(into: self) }
}
#endif
