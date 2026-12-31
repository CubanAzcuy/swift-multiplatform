#if canImport(UIKit)
import UIKit
import Metal
import simd

/// A retained drawing layer (Android's RenderNode / Compose's GraphicsLayer).
///
/// Holds recorded instances in layer-local points inside immutable GPU buffers. It is re-recorded only
/// when content inside it changes (`isDirty`). Moving, scaling, rotating, fading or clipping it changes
/// only the per-frame matrix and uniforms. With offscreen compositing, the rasterized texture is reused
/// across frames until the content (or anything nested inside it) changes, so an alpha or transform
/// animation re-runs nothing but the final composite.
package final class RenderNode: Linked {
    package let link = NodeLink()
    package enum Role { case isolation, element(Int), scrollContent(Int) }

    package var role: Role
    @WeakNode var node: LayoutNode?
    package var props = GraphicsLayerScope() { didSet { if props.movesDifferently(from: oldValue) { moved() } } }
    /// Layer bounds in root coordinates (from the latest placement).
    var bounds: CGRect = .zero { didSet { if bounds != oldValue, movesWithBounds { moved() } } }
    var matrixCache: LayerMatrix?
    package var propsBlock: Lambda<(inout GraphicsLayerScope) -> Void>? { didSet { moved() } }

    // Recording
    private(set) var segments: [Segment] = []
    private var zSections: [Range<Int>] = []

    /// The segments in the order they are drawn. As android.graphics.Canvas between `enableZ` and `disableZ`: the layers with an
    /// elevation come after the rest of their section, the lowest first, so each casts its shadow on those below.
    var drawOrder: [Segment] {
        guard !zSections.isEmpty else { return segments }
        var out: [Segment] = [], done = 0
        for section in zSections {
            out += segments[done..<section.lowerBound]
            var raised: [(CGFloat, Int, Segment)] = []
            for i in section {
                switch segments[i] {
                case .layer(let child), .placed(let child, _, _), .projected(let child, _):
                    let elevation = child.resolvedProps().shadowElevation
                    if elevation > 0 { raised.append((elevation, i, segments[i])); continue }
                default: break
                }
                out.append(segments[i])
            }
            out += raised.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.map { $0.2 }
            done = section.upperBound
        }
        out += segments[done...]
        return out
    }
    private(set) var rectBuffer: MTLBuffer?
    private(set) var glyphBuffer: MTLBuffer?
    private(set) var imageBuffer: MTLBuffer?
    private(set) var contentVersion = 0
    var isDirty = true
    /// Committed by its parent's recording (DrawScope.clipPath child); FrameBuilder never records it itself.
    var preRecorded = false
    /// Children made by exact `clipPath` during this layer's recording, reused by order across recordings.
    var pathClipChildren: [RenderNode] = []
    /// Fill rule for a generic clip mask (ClipOp.difference clips to bounds minus the path).
    var clipEvenOdd = false
    var recordedAtlasGeneration: UInt64 = 0
    var recordedRampGeneration: UInt64 = 0
    var recordedScale: CGFloat = 0

    // Offscreen cache (texture in layer-local pixels, padded for blur)
    var offscreen: MTLTexture?
    /// Ping-pong / downsampled targets of the layer's RenderEffect passes (sizes vary).
    var effectTextures: [MTLTexture] = []
    var offscreenSignature: Int?

    init(role: Role, node: LayoutNode) {
        self.role = role
        self.node = node
        link.own = self
    }

    // A GraphicsLayer's: recorded in `source`, at `sourceOffset` in it.
    @WeakNode private(set) var source: RenderNode?
    private(set) var sourceOffset: CGPoint = .zero
    init(recorded: Void) { role = .isolation; preRecorded = true; link.shared = self }
    func record(in source: RenderNode, at offset: CGPoint, size: CGSize, node: LayoutNode?) {
        self.source = source; sourceOffset = offset; self.node = node
        bounds = CGRect(origin: CGPoint(x: source.bounds.minX + offset.x, y: source.bounds.minY + offset.y), size: size)
    }
    /// The layers in it have moved with the layer it was recorded in.
    func followSource() {
        guard let s = source else { return }
        let o = CGPoint(x: s.bounds.minX + sourceOffset.x, y: s.bounds.minY + sourceOffset.y)
        if o != bounds.origin { bounds.origin = o }
    }
    func forgetRecording() { segments = []; zSections = []; rectBuffer = nil; glyphBuffer = nil; imageBuffer = nil; pathClipChildren = []; contentVersion &+= 1; dropOffscreen() }

    /// What is inside may show elsewhere now: position callbacks have to hear of it.
    private func moved() { node?.rootOwner?.positionWatch.layerMoved() }

    package func markDirty() {
        guard !isDirty else { return }
        isDirty = true
        node?.requestDraw()
    }

    /// Replaces the recording. The old buffers go back to the pool, which reuses them only after every
    /// frame that could still read them has completed on the GPU, so recording never races the GPU.
    func commit(_ r: Recorder, pool: InstanceBufferPool, atlasGeneration: UInt64) {
        r.closeProjections()
        segments = r.segments
        zSections = r.zSections
        pool.recycle(rectBuffer); pool.recycle(glyphBuffer); pool.recycle(imageBuffer)
        rectBuffer = r.rects.isEmpty ? nil : r.rects.withUnsafeBytes { pool.make($0) }
        glyphBuffer = r.glyphs.isEmpty ? nil : r.glyphs.withUnsafeBytes { pool.make($0) }
        imageBuffer = r.images.isEmpty ? nil : r.images.withUnsafeBytes { pool.make($0) }
        contentVersion &+= 1
        isDirty = false
        recordedAtlasGeneration = atlasGeneration
        recordedRampGeneration = GradientRamps.shared.generation
        recordedScale = r.scale
        contentWideColor = Self.hasWideColor(r)
        contentHDR = contentWideColor && r.segments.contains {
            if case let .images(tex, _) = $0 { return tex.label == TextureCache.hdrLabel } else { return false }
        }
    }

    /// Draws an HDR image (values above SDR white): frames that emit it present as EDR.
    private(set) var contentHDR = false

    /// Content needs more than 8-bit sRGB: a colour outside 0…1 (Display P3, extended, system tints in P3)
    /// or a float / extended-range image texture. Offscreen textures holding it are then rgba16Float.
    private(set) var contentWideColor = false

    private static func hasWideColor(_ r: Recorder) -> Bool {
        @inline(__always) func wide(_ c: SIMD4<Float>) -> Bool {
            c.x < -1e-3 || c.y < -1e-3 || c.z < -1e-3 || c.x > 1.001 || c.y > 1.001 || c.z > 1.001
        }
        for i in r.rects where wide(i.color) || wide(i.color2) { return true }
        for g in r.glyphs where wide(g.color) { return true }
        for i in r.images where i.params.x == 1 && wide(i.color) { return true }       // paths, arcs: tinted masks
        for s in r.segments {
            if case let .images(tex, _) = s, Self.isWideFormat(tex.pixelFormat) { return true }
        }
        return false
    }

    static func isWideFormat(_ f: MTLPixelFormat) -> Bool {
        switch f {
        case .rgba16Float, .bgr10_xr, .bgra10_xr, .bgr10_xr_srgb, .bgra10_xr_srgb, .rgba32Float, .rg11b10Float, .rgb9e5Float: return true
        default: return false
        }
    }

    /// Evaluated in the draw phase (lambda form of graphicsLayer).
    func resolvedProps() -> GraphicsLayerScope {
        var p = props
        if let block = propsBlock {
            p = GraphicsLayerScope(); p.size = bounds.size
            block.fn(&p)
        }
        if case .element(let k) = role, let node { p.shape = node.resolved(p.shape, element: k) }
        return p
    }

    /// Where offscreen textures go back to when dropped or when this layer goes away.
    weak var texturePool: OffscreenTexturePool?

    /// True if any segment is a child layer (stencil clipping is only needed then).
    var hasChildLayers: Bool {
        segments.contains { switch $0 { case .layer, .placed, .projected: return true; default: return false } }
    }

    func dropOffscreen() {
        texturePool?.recycle(offscreen); effectTextures.forEach { texturePool?.recycle($0) }
        offscreen = nil
        effectTextures = []
        offscreenSignature = nil
    }

    deinit {
        link.own = nil
        if preRecorded, !Thread.isMainThread {
            // The app may let go of its GraphicsLayer on any thread; the elements' layers it recorded go on the main thread.
            let inside = (segments, pathClipChildren)
            DispatchQueue.main.async { withExtendedLifetime(inside) {} }
        } else { assert(Thread.isMainThread, "a layer went off the main thread") }
        texturePool?.recycle(offscreen); effectTextures.forEach { texturePool?.recycle($0) }
    }
}
#endif
