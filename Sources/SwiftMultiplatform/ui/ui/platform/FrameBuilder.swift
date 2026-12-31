#if canImport(UIKit)
import UIKit
import Metal
import simd

/// Per-draw uniforms: layer-local points -> target pixels, plus layer clip and alpha. Mirrors MSL.
struct LayerUniforms {
    var matrix: simd_float4x4
    var clipRect: SIMD4<Float>     // layer-local points
    var clipRadii: SIMD4<Float>
    var params: SIMD4<Float>       // x alpha, y clip on, z clip corner style (1 continuous)
    var viewport: SIMD4<Float>     // target size in pixels
    /// Antialiased ancestor clip: inverse affine rows (pixel → clip layer points; aa0.w on, aa1.w corner
    /// style), its rect and radii. Inherited by every descendant drawn into the same target.
    var aa0 = SIMD4<Float>.zero
    var aa1 = SIMD4<Float>.zero
    var aaRect = SIMD4<Float>.zero
    var aaRadii = SIMD4<Float>.zero

    mutating func apply(_ c: AAClip?) {
        guard let c else { return }
        aa0 = c.row0; aa1 = c.row1; aaRect = c.rect; aaRadii = c.radii
    }
}

/// A clipping ancestor's rounded rect, carried down to descendants for antialiased clipping (the common
/// case); deeper nesting or perspective falls back to the stencil.
struct AAClip {
    let row0, row1, rect, radii: SIMD4<Float>

    /// nil if `world` has perspective (the inverse isn't affine).
    init?(world m: simd_float4x4, size: CGSize, radii: SIMD4<Float>, cornerStyle: Float) {
        guard abs(m.columns.0.w) < 1e-6, abs(m.columns.1.w) < 1e-6, abs(m.columns.3.w - 1) < 1e-6 else { return nil }
        let a = m.columns.0.x, b = m.columns.0.y, c = m.columns.1.x, d = m.columns.1.y
        let tx = m.columns.3.x, ty = m.columns.3.y
        let det = a * d - b * c
        guard abs(det) > 1e-8 else { return nil }
        row0 = SIMD4(d / det, -c / det, (c * ty - d * tx) / det, 1)
        row1 = SIMD4(-b / det, a / det, (b * tx - a * ty) / det, cornerStyle)
        rect = SIMD4(0, 0, Float(size.width), Float(size.height))
        self.radii = radii
    }

    /// Whether `px` (target pixels) reaches into one of the rounded corners: elsewhere the scissor's cut is the same.
    func cornerTouches(_ px: CGRect) -> Bool {
        let at = [(px.minX, px.minY), (px.maxX, px.minY), (px.minX, px.maxY), (px.maxX, px.maxY)].map { x, y in
            CGPoint(x: CGFloat(row0.x * Float(x) + row0.y * Float(y) + row0.z), y: CGFloat(row1.x * Float(x) + row1.y * Float(y) + row1.z))
        }
        let x = at.map(\.x), y = at.map(\.y)
        let local = CGRect(x: x.min()!, y: y.min()!, width: x.max()! - x.min()!, height: y.max()! - y.min()!)
        let w = CGFloat(rect.z), h = CGFloat(rect.w), k: CGFloat = row1.w > 0.5 ? 1.53 : 1      // a continuous corner reaches further along its sides
        // tl, tr, br, bl
        return [(radii.x, false, false), (radii.y, true, false), (radii.z, true, true), (radii.w, false, true)].contains { r, right, bottom in
            let side = CGFloat(r) * k
            return side > 0 && local.intersects(CGRect(x: right ? w - side : 0, y: bottom ? h - side : 0, width: side, height: side))
        }
    }
}

enum DrawCommand {
    case rects(LayerUniforms, MTLBuffer, Range<Int>, MTLScissorRect)
    case glyphs(LayerUniforms, MTLBuffer, Range<Int>, MTLTexture, MTLScissorRect)
    case images(LayerUniforms, MTLBuffer, Range<Int>, MTLTexture, MTLScissorRect)
    case mesh(LayerUniforms, MeshDraw, MTLScissorRect)
    /// Offscreen layer; the optional R8 mask clips it to a generic shape (rect in `clipRadii`, params.w = 1).
    case composite(LayerUniforms, MTLTexture, SIMD4<Float>, MTLScissorRect, MTLTexture?)
    /// Stencil clip for child layers (exact under rotation / rounded corners): push intersects the layer's
    /// clip shape (quad in layer points) with the current clip; pop restores the parent's.
    case stencilClip(push: Bool, LayerUniforms, SIMD4<Float>, MTLScissorRect, MTLTexture?)
    /// Layer shadow: quad (layer points), then ShadowU (rect, radii, ambient, spot, geo).
    case shadow(LayerUniforms, SIMD4<Float>, [SIMD4<Float>], MTLScissorRect)
    /// Liquid Glass lens over what is drawn beneath it (target pixels).
    case glass(GlassDraw, MTLScissorRect)
}

extension CGRect {
    init(_ v: SIMD4<Float>) { self.init(x: CGFloat(v.x), y: CGFloat(v.y), width: CGFloat(v.z), height: CGFloat(v.w)) }
}

/// A Liquid Glass lens in target pixels.
struct GlassDraw {
    var spec: GlassSpec
    var rectPx: SIMD4<Float>        // x, y, w, h
    var radiiPx: SIMD4<Float>       // tl, tr, br, bl
    var pxPerPt: Float
    var alpha: Float
    var viewport: SIMD2<Float>      // target size, pixels
    var more: [(rectPx: SIMD4<Float>, radiiPx: SIMD4<Float>)] = []      // as `spec.more`
    /// A rounded clip the glass reaches into a corner of (the scissor can only cut a rectangle).
    var clip: AAClip?
    /// How far (px) shape `i` of `more` flows into the ones before it. The closer they are, the less: measured on SwiftUI's
    /// container, touching shapes keep a waist and shapes a little apart still reach for one another.
    func reach(of i: Int) -> Float {
        func gap(_ a: (SIMD4<Float>, SIMD4<Float>), _ b: (SIMD4<Float>, SIMD4<Float>)) -> Float {
            let ra = min(a.1.min(), min(a.0.z, a.0.w) / 2), rb = min(b.1.min(), min(b.0.z, b.0.w) / 2)
            func apart(_ p: Float, _ l: Float, _ q: Float, _ m: Float) -> Float { max(0, max(q + rb - (p + l - ra), p + ra - (q + m - rb))) }
            let x = apart(a.0.x, a.0.z, b.0.x, b.0.z), y = apart(a.0.y, a.0.w, b.0.y, b.0.w)
            return (x * x + y * y).squareRoot() - ra - rb
        }
        let spacing = Float(spec.spacing) * pxPerPt
        guard spacing > 0 else { return 0 }
        let me = (more[i].rectPx, more[i].radiiPx)
        var nearest = gap((rectPx, radiiPx), me)
        for j in 0..<i { nearest = min(nearest, gap((more[j].rectPx, more[j].radiiPx), me)) }
        return spacing * max(0.3, min(1, 2 / 3 + 0.65 * nearest / spacing))
    }
    /// Everything the lens draws on: all shapes, how far they bulge when they merge, and the shadow.
    var boundsPx: CGRect {
        var r = CGRect(rectPx)
        for m in more { r = r.union(CGRect(m.rectPx)) }
        let bulge = more.isEmpty ? 0 : spec.spacing * CGFloat(pxPerPt) * 0.25
        return r.insetBy(dx: -bulge, dy: -bulge)
    }
    /// `boundsPx` and what is drawn around it: the shadow as far as the shader draws it (`glassPixel` leaves out what is fainter
    /// than 0.002), and the hairline of macOS 27's glass half a point outside.
    var paintedPx: CGRect {
        let k = CGFloat(pxPerPt), line = k + 1
        var up = line, down = line, side = line
        let faintest = Self.testWideBounds ? 0.0000001 : 0.002, peak = Double(spec.shadow * alpha)
        if peak * 0.5 > faintest {
            // The distance, in sigmas, where a straight edge's Gaussian shadow has faded to that.
            var near = 0.0, far = 6.0
            for _ in 0..<20 { let x = (near + far) / 2; if peak * 0.5 * erfc(x / 2.0.squareRoot()) > faintest { near = x } else { far = x } }
            let reach = (CGFloat(far) * spec.shadowRadius + 1) * k, offset = spec.shadowOffset * k
            up = max(line, reach - offset); down = max(line, reach + offset); side = max(line, reach)
        } else if peak > 0 {
            down = max(line, (spec.shadowOffset + 1) * k)
        }
        let b = boundsPx
        return CGRect(x: b.minX - side, y: b.minY - up, width: b.width + 2 * side, height: b.height + up + down)
    }
    /// Tests: bounds far wider than anything drawn, to compare the picture with.
    nonisolated(unsafe) static var testWideBounds = false
}

final class OffscreenJob {
    let target: MTLTexture
    /// RenderEffect passes run after the content, in order (each reads the previous pass's output).
    let effects: [EffectPass]
    let commands: [DrawCommand]
    let needsRender: Bool
    init(target: MTLTexture, effects: [EffectPass], commands: [DrawCommand], needsRender: Bool) {
        self.target = target; self.effects = effects
        self.commands = commands; self.needsRender = needsRender
    }
}

/// One full-texture post-processing pass of a layer's RenderEffect chain.
struct EffectPass {
    enum Kind {
        /// Separable Gaussian along `dir` (uv per texel): linear taps (texel offset, weight), edge mode
        /// (TileMode raw value) relative to the content rect `rect` (uv lo.xy, hi.zw).
        case blur(dir: SIMD2<Float>, taps: [SIMD2<Float>], mode: Int32, rect: SIMD4<Float>)
        /// 2× box downsample (dst is half the size).
        case downsample
        /// Color matrix on unpremultiplied color: rows and offset (0...1).
        /// One direction of a blur whose radius is read per pixel (`ProgU`), and the mask when it is a texture.
        case progressive([Float], mask: MTLTexture?)
        case colorMatrix(SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)
        /// Moves the content by `delta` (uv).
        case shift(SIMD2<Float>)
        /// RuntimeShader: uniforms snapshot and geometry (origin px, px per point; content size points).
        case shader(RuntimeShader, Data, SIMD4<Float>, SIMD4<Float>, brush: Bool)
    }
    let kind: Kind
    let src: MTLTexture
    let dst: MTLTexture
}

/// Immutable description of one frame: offscreen layer renders (children first), then the main pass.
struct Frame {
    var jobs: [OffscreenJob] = []
    var commands: [DrawCommand] = []
    var recordedLayers = 0
    var renderedOffscreen = 0
    /// Layers whose cached texture this frame draws. If the frame is never submitted, that texture stays empty.
    var renderedLayers: [RenderNode] = []

    /// The GPU never got this frame: its cached layers must be drawn again by the next one.
    func notSubmitted() { for l in renderedLayers { l.offscreenSignature = nil } }
    /// A visible layer draws HDR content (the view presents EDR while this holds).
    var hasHDR = false
    /// Draws Liquid Glass: the target must be readable (CAMetalLayer.framebufferOnly = false).
    var hasGlass = false
    /// The gradient table its rows are in: a later frame may start a new one before this one is encoded.
    var ramp: MTLTexture?
    /// The colour of the shapes that covered the whole target at the start of the frame. They are no longer among the commands: the target
    /// is cleared to this colour, which costs the GPU nothing, where filling it costs as much as all the text of a page.
    var paper: SIMD4<Float>?
}

/// Offscreen textures allocated since the last read (diagnostics: allocation spikes).
var offscreenTexturesAllocated = 0

/// Walks the layer tree. Dirty layers are re-recorded; everything else reuses its GPU buffers. Offscreen
/// layers reuse their texture when the signature of everything inside them (recordings, nested
/// transforms) is unchanged.
final class FrameBuilder {
    let device: MTLDevice
    let atlas: GlyphAtlas
    let observer: OwnerObserver
    private var scale: CGFloat = 1
    private var frame = Frame()

    let buffers: InstanceBufferPool
    let textures: OffscreenTexturePool
    /// Set by the host when the drawable is extended range: offscreen layers holding wide colour then use
    /// rgba16Float so P3 survives alpha / blur / effects (else 8-bit sRGB, half the bandwidth).
    var wideOffscreens = false
    /// Debug/test: clip child layers with the stencil only (no antialiased ancestor clip).
    var forceStencilClips = ProcessInfo.processInfo.environment["MC_STENCIL_CLIPS"] != nil
    /// The antialiased ancestor clip in effect for what is being emitted (nil = none, or inside a target
    /// it doesn't belong to).
    private var currentAA: AAClip?
    /// Whether anything emitted into the current offscreen target (or the frame) since the last reset is wide.
    private var wideInScope = false

    init(device: MTLDevice, atlas: GlyphAtlas, observer: OwnerObserver, buffers: InstanceBufferPool, textures: OffscreenTexturePool) {
        self.device = device
        self.atlas = atlas
        self.observer = observer
        self.buffers = buffers
        self.textures = textures
    }

    /// `root` nil: overlays only (the overlay host above UIKit interop views).
    func build(root: LayoutNode?, overlays: [LayoutNode] = [], scale: CGFloat, viewportPx: CGSize, takesPaper: Bool = false) -> Frame {
        GradientRamps.shared.beginFrame()
        self.scale = scale
        frame = Frame()
        let target = CGRect(origin: .zero, size: viewportPx)
        var sig = Hasher()
        var commands: [DrawCommand] = []
        if let root {
            guard let rootLayer = root.isolationLayer else { return frame }
            emit(rootLayer, parentWorld: scale4(Float(scale), Float(scale)), parentOrigin: .zero, alpha: 1,
                 scissor: target, target: target, into: &commands, signature: &sig)
        }
        for o in overlays {
            guard let l = o.isolationLayer else { continue }
            emit(l, parentWorld: scale4(Float(scale), Float(scale)), parentOrigin: .zero, alpha: 1,
                 scissor: target, target: target, into: &commands, signature: &sig)
        }
        if takesPaper, Self.takesPaper { frame.paper = Self.takePaper(&commands, target) }
        frame.commands = commands
        frame.ramp = GradientRamps.shared.texture(device)
        return frame
    }

    /// `MC_NO_PAPER` in the environment: the background is drawn as every shape, to measure one against the other.
    nonisolated(unsafe) static var takesPaper = ProcessInfo.processInfo.environment["MC_NO_PAPER"] == nil

    /// Takes the shapes that begin the frame, cover all of the target and hide what is under them; the colour of the last one.
    static func takePaper(_ commands: inout [DrawCommand], _ target: CGRect) -> SIMD4<Float>? {
        var paper: SIMD4<Float>?
        for i in commands.indices {
            guard case let .rects(u, buffer, range, scissor) = commands[i], scissor.x == 0, scissor.y == 0,
                  CGFloat(scissor.width) >= target.width, CGFloat(scissor.height) >= target.height else { return paper }
            let shapes = buffer.contents().assumingMemoryBound(to: RectInstance.self)
            var from = range.lowerBound
            while from < range.upperBound, MetalRenderer.covers(target, shapes[from], u) { paper = shapes[from].color; from += 1 }
            if from > range.lowerBound { commands[i] = .rects(u, buffer, from..<range.upperBound, scissor) }
            if from < range.upperBound { return paper }
        }
        return paper
    }

    /// A picture of one layer on its own (GraphicsLayer.toImageBitmap).
    func build(layer: RenderNode, scale: CGFloat, sizePx: CGSize) -> Frame {
        self.scale = scale
        frame = Frame()
        var sig = Hasher(), commands: [DrawCommand] = []
        let target = CGRect(origin: .zero, size: sizePx)
        layer.followSource()
        emit(layer, parentWorld: scale4(Float(scale), Float(scale)), parentOrigin: layer.bounds.origin, alpha: 1,
             scissor: target, target: target, into: &commands, signature: &sig)
        frame.commands = commands
        frame.ramp = GradientRamps.shared.texture(device)
        return frame
    }

    /// Records a layer that isn't in the tree.
    func record(_ layer: RenderNode, scale: CGFloat, _ draw: (Recorder) -> Void) {
        let r = Recorder(atlas: atlas, scale: scale)
        r.node = layer.node; r.renderNode = layer; r.pool = buffers
        draw(r)
        layer.commit(r, pool: buffers, atlasGeneration: atlas.generation)
    }

    private func ensureRecorded(_ layer: RenderNode) {
        guard !layer.preRecorded else { return }
        guard layer.isDirty || layer.recordedAtlasGeneration != atlas.generation || layer.recordedScale != scale
                || layer.recordedRampGeneration != GradientRamps.shared.generation,
              let node = layer.node else { return }
        let r = Recorder(atlas: atlas, scale: scale)
        r.node = node
        r.layerOrigin = layer.bounds.origin
        r.renderNode = layer
        r.pool = buffers
        observer.draw(layer) {
            node.recordLayer(layer, into: r, RecordContext(observer: observer, layer: layer))
        }
        layer.commit(r, pool: buffers, atlasGeneration: atlas.generation)
        if layer.pathClipChildren.count > r.pathClipIndex {     // clipPath calls that went away
            for c in layer.pathClipChildren[r.pathClipIndex...] { c.dropOffscreen() }
            layer.pathClipChildren.removeLast(layer.pathClipChildren.count - r.pathClipIndex)
        }
        frame.recordedLayers += 1
    }

    private func emit(_ layer: RenderNode, parentWorld: simd_float4x4, parentOrigin: CGPoint, alpha: Float,
                      scissor: CGRect, target: CGRect, into commands: inout [DrawCommand], signature: inout Hasher) {
        ensureRecorded(layer)
        let p = observer.layerProps(layer) { layer.resolvedProps() }
        let size = layer.bounds.size
        let rel = CGPoint(x: layer.bounds.minX - parentOrigin.x, y: layer.bounds.minY - parentOrigin.y)
        var world = parentWorld * translation4(Float(rel.x), Float(rel.y), 0) * p.matrix(size: size)
        snapTranslation(&world)

        var pad = p.renderEffect?.outsets ?? .zero          // offscreen texture padding (effects and `outsets`)
        if !p.outsets.isZero {
            let o = p.outsets
            pad = LayerOutsets(left: pad.left + o.left, top: pad.top + o.top, right: pad.right + o.right, bottom: pad.bottom + o.bottom)
        }
        let e = p.shadowElevation
        let reach = e > 0 ? pad.union(LayerOutsets(left: 2.7 * e, top: 2.7 * e, right: 2.7 * e, bottom: 3.2 * e)) : pad
        let bounds = aabb(world, CGRect(x: -reach.left, y: -reach.top, width: size.width + reach.left + reach.right,
                                        height: size.height + reach.top + reach.bottom))
        guard bounds.intersects(target), p.alpha > 0 else {
            signature.combine(ObjectIdentifier(layer))
            return
        }

        if p.shadowElevation > 0 {
            emitShadow(layer, p, world: world, alpha: alpha * Float(p.alpha), scissor: scissor, target: target,
                       into: &commands, signature: &signature)
        }
        if p.needsOffscreen {
            emitOffscreen(layer, p, world: world, pad: pad, alpha: alpha, scissor: scissor, target: target,
                          into: &commands, signature: &signature)
        } else {
            if layer.offscreen != nil { layer.dropOffscreen() }        // a fade that ended: its textures go back to the pool
            let a = alpha * (p.compositingStrategy == .modulateAlpha ? Float(p.alpha) : 1)
            emitContent(layer, p, world: world, alpha: a, scissor: scissor, target: target,
                        into: &commands, signature: &signature)
        }
    }

    #if os(tvOS)
    /// How far above its own top the scroller of `node` shows its content.
    private static func raisedClip(of node: LayoutNode?) -> CGFloat {
        guard let node else { return 0 }
        var n = node.parent
        while let cur = n {
            for case let s as NestedScrollNode in cur.allModifierNodes { if let c = s.connection as? any RaisedClipConnection { return abs(node.frame.minY - c.top) < 1 ? c.top : 0 } }
            n = cur.parent
        }
        return 0
    }
    #endif

    private func emitContent(_ layer: RenderNode, _ p: GraphicsLayerScope, world: simd_float4x4, alpha: Float,
                             scissor: CGRect, target: CGRect, into commands: inout [DrawCommand],
                             signature: inout Hasher) {
        let size = layer.bounds.size
        var u = LayerUniforms(matrix: world, clipRect: .zero, clipRadii: .zero, params: SIMD4(alpha, 0, 0, 0),
                              viewport: SIMD4(Float(target.width), Float(target.height), 0, 0))
        u.apply(currentAA)
        var clipScissor = scissor, cut = CGRect.null
        if p.clip {
            var shown = CGRect(origin: .zero, size: size).insetBy(dx: -p.clipReach.width, dy: -p.clipReach.height)
            #if os(tvOS)
            if p.clipReach.width > 0 { let up = Self.raisedClip(of: layer.node); shown.origin.y -= up; shown.size.height += up }
            #endif
            u.clipRect = SIMD4(Float(shown.minX), Float(shown.minY), Float(shown.width), Float(shown.height))
            u.clipRadii = p.shape.radii(for: size, layer.node?.layoutDirection ?? .ltr)
            u.params.y = 1
            u.params.z = p.shape.cornerStyle
            let edges = aabb(world, shown)
            if Self.cutsStraightClips, u.clipRadii == .zero, isAxisAligned(world), let whole = Self.onWholePixels(edges, target) {
                u.params.y = 0
                u.clipRect = .zero; u.params.z = 0
                clipScissor = scissor.intersection(whole)
                cut = whole
            } else {
                clipScissor = scissor.intersection(edges)
            }
        }
        signature.combine(ObjectIdentifier(layer))
        signature.combine(layer.contentVersion)
        signature.combine(u.clipRect); signature.combine(u.clipRadii); signature.combine(u.params.y); signature.combine(u.params.z)
        signature.combine(cut.minX); signature.combine(cut.minY); signature.combine(cut.width); signature.combine(cut.height)
        combine(world, alpha, into: &signature)
        if layer.contentWideColor { wideInScope = true }
        guard !clipScissor.isEmpty else { return }
        if layer.contentHDR { frame.hasHDR = true }
        let sc = scissorRect(clipScissor, target)
        // Child layers are clipped by scissor (an AABB). When that isn't exact (rotation, skew, perspective,
        // rounded corners) the clip shape also goes into the stencil buffer for them.
        // The first such clip on a path is carried to descendants as an antialiased SDF (AAClip); a second
        // nested one, or a perspective transform, uses the stencil.
        var stencil: (LayerUniforms, SIMD4<Float>)?
        let outerAA = currentAA
        defer { currentAA = outerAA }
        if p.clip, layer.hasChildLayers, !(isAxisAligned(world) && u.clipRadii == .zero) {
            if currentAA == nil, !forceStencilClips,
               let aa = AAClip(world: world, size: size, radii: u.clipRadii, cornerStyle: u.params.z) {
                currentAA = aa
            } else {
                var cu = u
                cu.params.x = 1
                stencil = (cu, SIMD4(0, 0, Float(size.width), Float(size.height)))
            }
        }
        var pushed = false
        defer { if pushed, let s = stencil { commands.append(.stencilClip(push: false, s.0, s.1, sc, nil)) } }
        for seg in layer.drawOrder {
            switch seg {
            case .rects(let r):
                if let b = layer.rectBuffer { commands.append(.rects(u, b, r, sc)) }
            case let .glyphs(page, r):
                if let b = layer.glyphBuffer, page < atlas.pages.count {
                    commands.append(.glyphs(u, b, r, atlas.pages[page], sc))
                }
            case let .images(tex, r):
                if let b = layer.imageBuffer { commands.append(.images(u, b, r, tex, sc)) }
            case .mesh(let m):
                commands.append(.mesh(u, m, sc))
            case .blend(let code):
                u.viewport.z = Float(code)
            case .backdrop(let g):
                frame.hasGlass = true
                // Axis-aligned lenses (translation + scale): the rect maps to an exact pixel rect.
                let px = aabb(world, g.rect)
                let kx = Float(hypot(CGFloat(world.columns.0.x), CGFloat(world.columns.0.y)))
                let ky = Float(hypot(CGFloat(world.columns.1.x), CGFloat(world.columns.1.y)))
                let k = 0.5 * (kx + ky)
                guard px.width > 0, px.height > 0, k > 0 else { continue }
                // The recorded DrawScope clip bounds the lens tighter than the layer scissor (glass drawn
                // inside a clipped scope shows only within it; the backdrop pass must not grab more).
                var glassClip = clipScissor
                if g.drawClip.z >= g.drawClip.x {
                    glassClip = glassClip.intersection(aabb(world, CGRect(
                        x: CGFloat(g.drawClip.x), y: CGFloat(g.drawClip.y),
                        width: CGFloat(g.drawClip.z - g.drawClip.x), height: CGFloat(g.drawClip.w - g.drawClip.y))))
                }
                guard !glassClip.isEmpty else { continue }
                let glassSc = scissorRect(glassClip, target)
                let more = g.more.map { m in
                    let r = aabb(world, m.rect)
                    return (rectPx: SIMD4(Float(r.minX), Float(r.minY), Float(r.width), Float(r.height)), radiiPx: m.radii * k)
                }
                commands.append(.glass(GlassDraw(spec: g, rectPx: SIMD4(Float(px.minX), Float(px.minY), Float(px.width), Float(px.height)),
                                                 radiiPx: g.radii * k, pxPerPt: k, alpha: alpha * g.alpha,
                                                 viewport: SIMD2(Float(target.width), Float(target.height)),
                                                 more: more,
                                                 clip: (p.clip && u.clipRadii != .zero ? AAClip(world: world, size: size, radii: u.clipRadii, cornerStyle: u.params.z) : currentAA)
                                                    .flatMap { $0.cornerTouches(px) ? $0 : nil }), glassSc))
            case .layer(let child):
                if !pushed, let s = stencil { commands.append(.stencilClip(push: true, s.0, s.1, sc, nil)); pushed = true }
                emit(child, parentWorld: world, parentOrigin: layer.bounds.origin, alpha: alpha,
                     scissor: clipScissor, target: target, into: &commands, signature: &signature)
            case let .projected(child, m):
                if !pushed, let s = stencil { commands.append(.stencilClip(push: true, s.0, s.1, sc, nil)); pushed = true }
                emit(child, parentWorld: world * m, parentOrigin: child.bounds.origin, alpha: alpha,
                     scissor: clipScissor, target: target, into: &commands, signature: &signature)
            case let .placed(child, t, own):
                if !pushed, let s = stencil { commands.append(.stencilClip(push: true, s.0, s.1, sc, nil)); pushed = true }
                child.followSource()
                var m = matrix_identity_float4x4
                m.columns.0 = SIMD4(Float(t.a), Float(t.b), 0, 0); m.columns.1 = SIMD4(Float(t.c), Float(t.d), 0, 0)
                m.columns.3 = SIMD4(Float(t.tx), Float(t.ty), 0, 1)
                emit(child, parentWorld: world * m, parentOrigin: own ? child.bounds.origin : layer.bounds.origin, alpha: alpha,
                     scissor: clipScissor, target: target, into: &commands, signature: &signature)
            }
        }
    }

    private func emitOffscreen(_ layer: RenderNode, _ p: GraphicsLayerScope, world: simd_float4x4, pad: LayerOutsets,
                               alpha: Float, scissor: CGRect, target: CGRect, into commands: inout [DrawCommand],
                               signature: inout Hasher) {
        let size = layer.bounds.size
        let fullW = size.width + pad.left + pad.right, fullH = size.height + pad.top + pad.bottom
        // A layer larger than a texture may be is drawn with fewer pixels to a point.
        let most: CGFloat = 8192, scale = min(self.scale, most / max(fullW, fullH, 1))
        let w = min(Int(ceil(fullW * scale)), Int(most)), h = min(Int(ceil(fullH * scale)), Int(most))
        guard w > 0, h > 0 else { return }
        let texRect = CGRect(x: 0, y: 0, width: w, height: h)
        let offWorld = scale4(Float(scale), Float(scale)) * translation4(Float(pad.left), Float(pad.top), 0)

        // Content of the layer in its own pixel space (no transform, no layer alpha).
        var contentProps = p
        contentProps.clip = p.clip && p.compositingStrategy == .offscreen
        var sub: [DrawCommand] = []
        var subSig = Hasher()
        let outerWide = wideInScope
        wideInScope = false
        let outerAA = currentAA
        currentAA = nil                               // ancestor clips apply at the composite, in the parent's target
        emitContent(layer, contentProps, world: offWorld, alpha: 1, scissor: texRect, target: texRect,
                    into: &sub, signature: &subSig)
        currentAA = outerAA
        let wide = wideOffscreens && wideInScope
        wideInScope = outerWide || wideInScope       // the composite carries it into the parent target
        let format: MTLPixelFormat = wide ? .rgba16Float : .bgra8Unorm
        subSig.combine(format.rawValue)
        subSig.combine(w); subSig.combine(h)
        // The colour filter is the last pass over the layer (Compose's layer paint).
        let effect = p.colorFilter.map { f in p.renderEffect.map { RenderEffect.chain(outer: .colorFilter(f), inner: $0) } ?? .colorFilter(f) } ?? p.renderEffect
        effect?.hash(into: &subSig)
        let contentSignature = subSig.finalize()

        var fresh = false
        if layer.offscreen?.width != w || layer.offscreen?.height != h || layer.offscreen?.pixelFormat != format {
            textures.recycle(layer.offscreen)
            layer.offscreen = makeTarget(w, h, format)
            layer.texturePool = textures
            fresh = true
        }
        guard let tex = layer.offscreen else { return }
        let (passes, output, trailing, newTextures) = planEffects(effect, layer: layer, content: tex,
                                                                    size: size, pad: pad, outsets: p.outsets)
        if newTextures { fresh = true }
        let needsRender = fresh || layer.offscreenSignature != contentSignature
        layer.offscreenSignature = contentSignature
        let job = OffscreenJob(target: tex, effects: passes, commands: sub, needsRender: needsRender)
        frame.jobs.append(job)   // nested offscreen layers were appended during emitContent: children first
        if needsRender { frame.renderedOffscreen += 1; frame.renderedLayers.append(layer) }

        var u = LayerUniforms(matrix: world, clipRect: .zero, clipRadii: .zero,
                              params: SIMD4(alpha * Float(p.alpha), 0, 0, 0),
                              viewport: SIMD4(Float(target.width), Float(target.height), Float(p.blendMode.gpuCode), 0))
        u.apply(currentAA)
        var mask: MTLTexture?
        if p.clip, let path = p.shape.genericPath(size: size, layoutDirection: layer.node?.layoutDirection ?? .ltr) {
            // Generic shape (GenericShape, Outline.Generic): coverage mask sampled by the composite.
            let tScale = max(abs(world.columns.0.x * world.columns.1.y - world.columns.0.y * world.columns.1.x).squareRoot(), 0.01)
            if let m = PathMasks.shared.mask(path, evenOdd: layer.clipEvenOdd, stroke: nil, scale: CGFloat(tScale), device: atlas.device) {
                mask = m.texture
                u.clipRadii = SIMD4(Float(m.rect.minX), Float(m.rect.minY), Float(m.rect.width), Float(m.rect.height))
                u.params.w = 1
                signature.combine(ObjectIdentifier(m.texture))
            }
        } else if p.clip {
            u.clipRect = SIMD4(0, 0, Float(size.width), Float(size.height))
            u.clipRadii = p.shape.radii(for: size, layer.node?.layoutDirection ?? .ltr)
            u.params.y = 1
            u.params.z = p.shape.cornerStyle
        }
        let quad = SIMD4(Float(-pad.left + trailing.x), Float(-pad.top + trailing.y), Float(fullW), Float(fullH))
        commands.append(.composite(u, output, quad, scissorRect(scissor, target), mask))
        signature.combine(contentSignature)
        signature.combine(p.blendMode.gpuCode)
        signature.combine(u.clipRect); signature.combine(u.clipRadii); signature.combine(u.params)
        combine(world, alpha * Float(p.alpha), into: &signature)
    }

    /// Plans a layer's RenderEffect chain as full-texture passes. Targets ping-pong: a pass writes any
    /// texture of the right size except its source (the content texture included, since content and
    /// effects always re-render together). Offsets after the last other effect only move the composite quad.
    /// A large final blur first downsamples (2× steps) so sigma stays ≤ 10 texels; the composite upsamples.
    private func planEffects(_ effect: RenderEffect?, layer: RenderNode, content: MTLTexture, size: CGSize,
                             pad: LayerOutsets, outsets: LayerOutsets = .zero) -> ([EffectPass], MTLTexture, CGPoint, Bool) {
        guard let effect else {
            if !layer.effectTextures.isEmpty { layer.effectTextures.forEach { textures.recycle($0) }; layer.effectTextures = [] }
            return ([], content, .zero, false)
        }
        let list = effect.flattened
        let lastReal = list.lastIndex { if case .offset = $0 { return false } else { return true } }
        var trailing = CGPoint.zero
        var passes: [EffectPass] = []
        var available = layer.effectTextures
        var held: [MTLTexture] = []               // masks: read by a later pass, so no pass may write them
        var used: [MTLTexture] = []
        var allocated = false
        var src = content
        let fullW = size.width + pad.left + pad.right, fullH = size.height + pad.top + pad.bottom
        // Edge treatments work on the layer's own bounds, which `outsets` enlarge.
        let rect = SIMD4(Float((pad.left - outsets.left) / fullW), Float((pad.top - outsets.top) / fullH),
                         Float((pad.left + size.width + outsets.right) / fullW), Float((pad.top + size.height + outsets.bottom) / fullH))
        var pxPerPt = Float(scale)

        func target(_ w: Int, _ h: Int) -> MTLTexture? {
            let f = content.pixelFormat
            if content !== src, content.width == w, content.height == h { return content }
            if let i = used.firstIndex(where: { $0 !== src && $0.width == w && $0.height == h && $0.pixelFormat == f }) { return used[i] }
            if let i = available.firstIndex(where: { $0.width == w && $0.height == h && $0.pixelFormat == f }) {
                let t = available.remove(at: i); used.append(t); return t
            }
            guard let t = makeTarget(w, h, content.pixelFormat) else { return nil }
            allocated = true; used.append(t); return t
        }
        func add(_ kind: EffectPass.Kind, w: Int? = nil, h: Int? = nil) {
            guard let dst = target(w ?? src.width, h ?? src.height) else { return }
            passes.append(EffectPass(kind: kind, src: src, dst: dst))
            src = dst
        }

        for (i, e) in list.enumerated() {
            switch e {
            case let .offset(x, y):
                if lastReal == nil || i > lastReal! { trailing.x += x; trailing.y += y; continue }
                add(.shift(SIMD2(Float(x) * pxPerPt / Float(src.width), Float(y) * pxPerPt / Float(src.height))))
            case let .blur(rx, ry, edge):
                var sx = Float(RenderEffect.sigma(forRadius: rx)) * pxPerPt
                var sy = Float(RenderEffect.sigma(forRadius: ry)) * pxPerPt
                // Also before a colour filter or offset, which look the same at any size.
                if list[(i + 1)...].allSatisfy({ if case .offset = $0 { return true }; if case .colorFilter = $0 { return true }; return false }) {
                    while max(sx, sy) > 10, src.width > 8, src.height > 8 {
                        add(.downsample, w: (src.width + 1) / 2, h: (src.height + 1) / 2)
                        sx /= 2; sy /= 2; pxPerPt /= 2
                    }
                }
                if sx > 0.05 {
                    add(.blur(dir: SIMD2(1 / Float(src.width), 0), taps: Self.linearTaps(sx), mode: Int32(edge.rawValue), rect: rect))
                }
                if sy > 0.05 {
                    add(.blur(dir: SIMD2(0, 1 / Float(src.height)), taps: Self.linearTaps(sy), mode: Int32(edge.rawValue), rect: rect))
                }
            case let .colorFilter(f):
                let m = f.matrix
                add(.colorMatrix(m.row(0), m.row(1), m.row(2), m.row(3), m.offsets))
            case let .shader(s, name):
                let sx = Float(src.width) / Float(fullW), sy = Float(src.height) / Float(fullH)
                add(.shader(s, s.uniformBytes, SIMD4(Float(pad.left) * sx, Float(pad.top) * sy, sx, 0),
                            SIMD4(Float(size.width), Float(size.height), 0, 0), brush: name == RuntimeShader.brushCoverage))
            case let .progressiveBlur(p):
                guard let m = p.mask else { continue }
                let sx = Float(src.width) / Float(fullW), sy = Float(src.height) / Float(fullH)
                var maskTexture: MTLTexture?
                if case let .brush(b) = m.source, b.kind == .shader, let shader = b.shader {
                    // A RuntimeShader as the mask: drawn once into a texture of its own.
                    let content = src
                    var dst: MTLTexture?
                    if let i = available.lastIndex(where: { $0.width == src.width && $0.height == src.height && $0.pixelFormat == src.pixelFormat }) {
                        dst = available.remove(at: i)
                    } else if let t = makeTarget(src.width, src.height, src.pixelFormat) {
                        dst = t; allocated = true
                    }
                    if let dst {
                        held.append(dst)
                        passes.append(EffectPass(kind: .shader(shader, shader.uniformBytes, SIMD4(Float(pad.left) * sx, Float(pad.top) * sy, sx, 0),
                                                               SIMD4(Float(size.width), Float(size.height), 0, 0), brush: false), src: content, dst: dst))
                        maskTexture = dst
                    }
                }
                // A picture as the mask is sampled as it is, placed and tiled by the shader.
                if case let .brush(b) = m.source, b.kind == .image, b.extra == nil, let image = b.image {
                    maskTexture = TextureCache.shared.texture(for: image, device: device)
                }
                let origin = SIMD2(Float(pad.left) * sx, Float(pad.top) * sy), extent = SIMD2(Float(size.width) * sx, Float(size.height) * sy)
                for dir in [SIMD2<Float>(1, 0), SIMD2<Float>(0, 1)] {
                    let u = Self.progressiveUniforms(p, m, origin: origin, size: extent, dir: dir, pxPerPt: sx, mask: maskTexture != nil)
                    add(.progressive(u, mask: maskTexture))
                }
            case .chain:
                break
            }
        }
        available.forEach { textures.recycle($0) }       // sizes no longer used
        layer.effectTextures = used + held
        return (passes, src, trailing, allocated)
    }

    /// As many stops as `setFragmentBytes` takes (4 KB).
    private static let mostStops = 512

    /// `ProgU` of `fxProgressiveBlur`: origin, size, direction, radius, unbounded, kind, tile mode, start, end, how many stops;
    /// then each stop's position and share of the radius. Lengths in pixels of the texture.
    static func progressiveUniforms(_ e: ProgressiveBlurEffect, _ m: ProgressiveBlurMask, origin: SIMD2<Float>, size: SIMD2<Float>,
                                    dir: SIMD2<Float>, pxPerPt: Float, mask: Bool) -> [Float] {
        var kind: Int32 = 0, tile: Int32 = 0
        var start = SIMD2<Float>.zero, end = SIMD2<Float>.zero
        var intensities = m.intensities, positions = m.positions
        func px(_ p: CGPoint) -> SIMD2<Float> { SIMD2(Float(p.x), Float(p.y)) * pxPerPt }
        switch m.source {
        case let .linear(a, b): start = px(a); end = px(b)
        case let .radial(c, r): kind = 1; start = px(c); end = SIMD2(Float(r) * pxPerPt, 0)
        case let .brush(brush):
            if mask, brush.kind == .image, let image = brush.image {
                // Where the picture starts, how large it is, and how it goes on across and down.
                let b = brush.placed(in: CGRect(origin: .zero, size: e.size))
                kind = 4
                tile = Int32(b.tileMode.rawValue | b.tileModeY.rawValue << 8)
                start = (b.absolute ? SIMD2(b.from.x, b.from.y) : .zero) * pxPerPt
                end = SIMD2(Float(image.width), Float(image.height)) * (pxPerPt / Float(image.density))
                break
            }
            if mask { kind = 3; break }
            // A gradient's alpha is the share of the radius.
            let b = brush.placed(in: CGRect(origin: .zero, size: e.size))
            var stops = b.kind == .solid || b.kind == .shader ? [ColorStop(0, b.start), ColorStop(1, b.start)] : b.stops ?? [ColorStop(0, b.start), ColorStop(1, b.end)]
            if stops.count > Self.mostStops {       // more than fits in the buffer: sampled evenly
                let all = stops
                stops = (0..<Self.mostStops).map { i in
                    let t = Float(i) / Float(Self.mostStops - 1)
                    let j = all.lastIndex { $0.offset <= t } ?? 0, k = min(j + 1, all.count - 1)
                    let f = all[k].offset > all[j].offset ? max(0, min(1, (t - all[j].offset) / (all[k].offset - all[j].offset))) : 0
                    var c = all[j].color; c.a += (all[k].color.a - c.a) * f
                    return ColorStop(t, c)
                }
            }
            intensities = stops.map { $0.color.a }; positions = stops.map(\.offset)
            tile = Int32(b.tileMode.rawValue)
            switch b.kind {
            case .radial: kind = 1; start = SIMD2(b.from.x, b.from.y) * pxPerPt; end = SIMD2(b.to.x * pxPerPt, 0)
            case .sweep: kind = 2; start = SIMD2(b.from.x, b.from.y) * pxPerPt
            case .linear: start = SIMD2(b.from.x, b.from.y) * pxPerPt; end = SIMD2(b.to.x, b.to.y) * pxPerPt
            default: break
            }
        }
        // A mask that is a texture has no stops; the buffer is never empty.
        if intensities.isEmpty { intensities = [0]; positions = [0] }
        var u: [Float] = [origin.x, origin.y, size.x, size.y, dir.x, dir.y, min(Float(m.maxRadius) * pxPerPt, 150), e.isDecal ? 1 : 0,
                          Float(bitPattern: UInt32(bitPattern: kind)), Float(bitPattern: UInt32(bitPattern: tile)), start.x, start.y, end.x, end.y,
                          Float(bitPattern: UInt32(intensities.count)), 0]
        for i in intensities.indices { u.append(positions[i]); u.append(intensities[i]) }
        return u
    }

    /// Gaussian weights for `sigma` (texels) folded into linear-filtered taps: each tap samples between two
    /// texels so one fetch covers both (x = texel offset, y = weight; tap 0 is the centre). At most 32 taps.
    static func linearTaps(_ sigma: Float) -> [SIMD2<Float>] {
        let radius = min(Int(ceil(3 * sigma)), 62)
        let two = 2 * sigma * sigma
        var w = (0...radius).map { exp(-Float($0 * $0) / two) }
        let norm = w[0] + 2 * w.dropFirst().reduce(0, +)
        w = w.map { $0 / norm }
        var taps = [SIMD2<Float>(0, w[0])]
        var i = 1
        while i <= radius && taps.count < 32 {
            let a = w[i], b = i + 1 <= radius ? w[i + 1] : 0
            let sum = a + b
            taps.append(SIMD2((Float(i) * a + Float(i + 1) * b) / max(sum, 1e-12), sum))
            i += 2
        }
        return taps
    }

    private func makeTarget(_ w: Int, _ h: Int, _ format: MTLPixelFormat = .bgra8Unorm) -> MTLTexture? {
        let before = textures.allocated
        let t = textures.make(w, h, format: format)
        if textures.allocated != before { offscreenTexturesAllocated += 1 }
        return t
    }

    // MARK: Math

    /// Ambient + spot shadow of the layer's shape (outline radii; generic shapes use their bounds), drawn
    /// before the layer in its own transform. Spot: σ = 0.875 e, offset y = e / 2 (matches CALayer
    /// shadowRadius e, offset e / 2); ambient: same σ, no offset. Colours are scaled by Android's theme shadow alphas.
    private func emitShadow(_ layer: RenderNode, _ p: GraphicsLayerScope, world: simd_float4x4, alpha: Float,
                            scissor: CGRect, target: CGRect, into commands: inout [DrawCommand], signature: inout Hasher) {
        let e = Float(p.shadowElevation)
        let size = layer.bounds.size
        var rect = CGRect(origin: .zero, size: size)
        var radii = p.shape.radii(for: size, layer.node?.layoutDirection ?? .ltr)
        if let free = p.shape.freeOutline(size: size, layoutDirection: layer.node?.layoutDirection ?? .ltr) {
            rect = free.cgPath.isEmpty ? .zero : free.cgPath.boundingBoxOfPath; radii = free.ovalShadowRadii
        }
        let sigma = e * 0.875, dy = e / 2      // fitted to CALayer (shadowRadius e ≈ σ 0.875e) in testShadowMatchesCALayer
        let reach = CGFloat(3 * sigma)
        let quad = SIMD4(Float(rect.minX - reach), Float(rect.minY - reach),
                         Float(rect.width + 2 * reach), Float(rect.height + 2 * reach + CGFloat(dy)))
        let amb = p.ambientShadowColor, spot = p.spotShadowColor
        let params: [SIMD4<Float>] = [
            SIMD4(Float(rect.minX), Float(rect.minY), Float(rect.width), Float(rect.height)), radii,
            SIMD4(amb.r, amb.g, amb.b, amb.a * GraphicsLayerScope.ambientShadowAlpha),
            SIMD4(spot.r, spot.g, spot.b, spot.a * GraphicsLayerScope.spotShadowAlpha),
            SIMD4(sigma, sigma, dy, p.shadowOutsideOnly ? 1 : 0),
        ]
        var u = LayerUniforms(matrix: world, clipRect: .zero, clipRadii: .zero, params: SIMD4(alpha, 0, 0, 0),
                              viewport: SIMD4(Float(target.width), Float(target.height), 0, 0))
        u.apply(currentAA)
        commands.append(.shadow(u, quad, params, scissorRect(scissor, target)))
        signature.combine(e); signature.combine(amb); signature.combine(spot)
        for v in params { signature.combine(v.x); signature.combine(v.y); signature.combine(v.z); signature.combine(v.w) }
    }

    /// `r` with its edges on the pixels they lie on: the scissor cuts there exactly, and the shaders have no clip to work out. nil if an
    /// edge inside the target lies between two pixels, which only they can smooth.
    static func onWholePixels(_ r: CGRect, _ target: CGRect) -> CGRect? {
        guard let x0 = wholePixel(r.minX, target.minX, target.maxX), let x1 = wholePixel(r.maxX, target.minX, target.maxX),
              let y0 = wholePixel(r.minY, target.minY, target.maxY), let y1 = wholePixel(r.maxY, target.minY, target.maxY) else { return nil }
        return CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }
    private static func wholePixel(_ v: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat? {
        if v <= low { return low }
        if v >= high { return high }
        let w = v.rounded()
        return abs(v - w) < 0.002 ? w : nil
    }
    /// `MC_SHADER_CLIPS` in the environment: every clip in the shaders, to measure one against the other.
    nonisolated(unsafe) static var cutsStraightClips = ProcessInfo.processInfo.environment["MC_SHADER_CLIPS"] == nil

    /// Scale + translate only: a scissor rect clips it exactly.
    private func isAxisAligned(_ m: simd_float4x4) -> Bool {
        m.columns.0.y == 0 && m.columns.1.x == 0 && m.columns.0.w == 0 && m.columns.1.w == 0 && m.columns.2.w == 0
    }

    private func snapTranslation(_ m: inout simd_float4x4) {
        // Pure scale+translate: snap to device pixels so text and hairlines stay crisp.
        if m.columns.0.y == 0, m.columns.1.x == 0, m.columns.0.w == 0, m.columns.1.w == 0, m.columns.2.w == 0 {
            m.columns.3.x = m.columns.3.x.rounded()
            m.columns.3.y = m.columns.3.y.rounded()
        }
    }

    private func aabb(_ m: simd_float4x4, _ r: CGRect) -> CGRect {
        var minX = Float.infinity, minY = Float.infinity, maxX = -Float.infinity, maxY = -Float.infinity
        for (x, y) in [(r.minX, r.minY), (r.maxX, r.minY), (r.minX, r.maxY), (r.maxX, r.maxY)] {
            let c = m * SIMD4(Float(x), Float(y), 0, 1)
            let w = abs(c.w) < 1e-6 ? 1e-6 : c.w
            minX = min(minX, c.x / w); maxX = max(maxX, c.x / w)
            minY = min(minY, c.y / w); maxY = max(maxY, c.y / w)
        }
        return CGRect(x: CGFloat(minX), y: CGFloat(minY), width: CGFloat(maxX - minX), height: CGFloat(maxY - minY))
    }

    private func scissorRect(_ r: CGRect, _ target: CGRect) -> MTLScissorRect {
        let c = r.intersection(target)
        guard !c.isNull, !c.isEmpty else { return MTLScissorRect(x: 0, y: 0, width: 0, height: 0) }
        let x = Int(floor(c.minX)), y = Int(floor(c.minY))
        return MTLScissorRect(x: x, y: y, width: max(0, Int(ceil(c.maxX)) - x), height: max(0, Int(ceil(c.maxY)) - y))
    }

    private func combine(_ m: simd_float4x4, _ alpha: Float, into h: inout Hasher) {
        for c in [m.columns.0, m.columns.1, m.columns.2, m.columns.3] {
            h.combine(c.x.bitPattern); h.combine(c.y.bitPattern); h.combine(c.z.bitPattern); h.combine(c.w.bitPattern)
        }
        h.combine(alpha.bitPattern)
    }
}
#endif
