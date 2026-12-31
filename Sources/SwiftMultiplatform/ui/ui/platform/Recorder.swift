#if canImport(UIKit)
import UIKit
import simd
import Metal

/// GPU instance layouts, mirrored by the MSL structs. Positions are in the owning layer's local points;
/// `m`/`t` is the DrawScope affine (a, b, c, d / tx, ty) applied before the layer matrix.
struct RectInstance {
    var rect: SIMD4<Float>       // x, y, w, h (pre-affine)
    var color: SIMD4<Float>      // straight alpha
    var color2: SIMD4<Float>     // gradient end color
    var gradient: SIMD4<Float>   // from.xy, to.xy in unit space of rect
    var radii: SIMD4<Float>      // tl, tr, br, bl
    var params: SIMD4<Float>     // x stroke width (0 = fill), y gradient on, z soft edge (shadow blur), w corner style (1 continuous)
    var m: SIMD4<Float>
    var t: SIMD4<Float>
    var clip: SIMD4<Float> = Recorder.noClip   // DrawScope.clipRect in layer points (minX, minY, maxX, maxY)
}

struct GlyphInstance {
    var rect: SIMD4<Float>
    var uv: SIMD4<Float>
    var color: SIMD4<Float>
    var m: SIMD4<Float>
    var t: SIMD4<Float>
    var clip: SIMD4<Float> = Recorder.noClip
}

/// Textured quad: an RGBA image (premultiplied) or an R8 coverage mask (paths, ovals, arcs) tinted by
/// `color`. Images can carry a 4×5 color matrix (ColorFilter.tint / colorMatrix / lighting) applied to
/// unpremultiplied color. Mask mode reuses `cm0`/`cm1` as the gradient end color and axis.
struct ImageInstance {
    var rect: SIMD4<Float>
    var uv: SIMD4<Float>
    var color: SIMD4<Float>      // mask: fill color; image: (1, 1, 1, alpha)
    var params: SIMD4<Float>     // x mode (0 image, 1 mask), y color matrix (image) / gradient (mask), z nearest
    var cm0: SIMD4<Float>
    var cm1: SIMD4<Float>
    var cm2: SIMD4<Float>
    var cm3: SIMD4<Float>
    var cmOff: SIMD4<Float>
    var m: SIMD4<Float>
    var t: SIMD4<Float>
    var clip: SIMD4<Float> = Recorder.noClip
}

/// Recorded content of one layer: instance arrays plus ordered segments that interleave
/// rect batches, glyph batches and child layers (drawn with their own transform/effects).
enum Segment {
    case rects(Range<Int>)
    case glyphs(page: Int, Range<Int>)
    case images(MTLTexture, Range<Int>)
    case layer(RenderNode)
    /// A child layer under a transform of the drawing around it. `own`: a GraphicsLayer, which starts at the transform's origin
    /// wherever it was recorded.
    case placed(RenderNode, CGAffineTransform, own: Bool)
    /// A child under a matrix with perspective (Canvas.concat).
    case projected(RenderNode, simd_float4x4)
    /// `drawVertices`: triangles with a colour at each corner.
    case mesh(MeshDraw)
    /// Blend mode (BlendMode.gpuCode) for the segments that follow, until the next marker.
    case blend(Int)
    /// Liquid Glass: refracts and blurs what is already drawn beneath (a backdrop pass in the main target).
    case backdrop(GlassSpec)
}

/// iOS 26 Liquid Glass parameters (points; colors straight alpha). The lens: an SDF rounded rect whose rim
/// (`bezel` wide) is a convex profile z = √(1 − (1 − e)²); the backdrop is displaced along the SDF gradient
/// by up to `refraction` at the rim, blurred (Gaussian `blur` σ), saturated, tinted, then lit by a rim.
public struct GlassSpec: Equatable {
    public var rect: CGRect
    public var radii: SIMD4<Float>
    /// DrawScope `clipRect` in layer points (minX, minY, maxX, maxY); `Recorder.noClip` when none.
    var drawClip: SIMD4<Float> = Recorder.noClip
    public var cornerStyle: Float = 1
    public var blur: CGFloat = 8
    public var refraction: CGFloat = 10
    public var bezel: CGFloat = 14
    public var tint: Color = Color(1, 1, 1, 0.08)
    public var saturation: Float = 1.5
    public var highlight: Float = 0.6
    public var dispersion: Float = 0.05
    public var dark = false
    /// Drawn alpha (layer alpha × draw alpha).
    public var alpha: Float = 1
    /// 1 while Increase Contrast is on: `LiquidGlass.apply` makes the glass nearly solid.
    public var highContrast: Float = 0
    /// Optional touch-point light in unit coordinates of `rect` (0...1, negative x = disabled) and
    /// intensity (0...1).
    public var lightPoint: SIMD2<Float> = SIMD2(-1, -1)
    public var lightIntensity: Float = 0
    /// Optional vertical scroll-edge fade: 0 = off, >0 = top-to-bottom fade power, <0 = bottom-to-top fade.
    public var edgeFade: Float = 0
    /// More shapes of the same glass (same coordinate space as `rect`), at most `maxShapes` - 1. Shapes nearer to each
    /// other than `spacing` points flow into one another, and so do their tints.
    public struct More: Equatable {
        public var rect: CGRect, radii: SIMD4<Float>, cornerStyle: Float, tint: Color
        public init(rect: CGRect, radii: SIMD4<Float>, cornerStyle: Float = 1, tint: Color) {
            self.rect = rect; self.radii = radii; self.cornerStyle = cornerStyle; self.tint = tint
        }
    }
    /// How strongly the glass shows along a line or away from a point (Haze's masks), instead of `edgeFade`. At most two, multiplied. Not
    /// together with `more`, whose place in the shader's values they take.
    package struct Fade: Equatable {
        package static let samples = 16
        /// Fractions of `rect`. Of a radial one `to.x` is the radius in points.
        package var from: SIMD2<Float>, to: SIMD2<Float>, isRadial = false
        /// At `samples` places from the first to the last, evenly apart.
        package var strengths: [Float]
        package init(from: SIMD2<Float>, to: SIMD2<Float>, isRadial: Bool = false, strengths: [Float]) {
            self.from = from; self.to = to; self.isRadial = isRadial; self.strengths = strengths
        }
    }
    package var fades: [Fade] = []
    public static let maxShapes = 8
    public var more: [More] = []
    public var spacing: CGFloat = 0
    /// Soft shadow around (never inside) the whole outline: opacity, Gaussian sigma and downward offset in points.
    public var shadow: Float = 0
    public var shadowRadius: CGFloat = 0, shadowOffset: CGFloat = 0
    /// A clear optical lens (Switch, Slider, segmented control): the size of the content seen through it
    /// (1 = unchanged, 0.65 = smaller, so the lens wraps around it). 0 = not a lens: an ordinary glass platter.
    /// For a lens `refraction` is how far inside the rim band picks its color up from.
    public var contentScale: Float = 0
    /// Adaptive glass (UIKit's `.glass()` button): 0 = the dark material, 1 = the light one, in between while it switches;
    /// 2 = `macOS27`; < 0 = plain glass that only saturates and tints; 10 and more = one of SwiftUI's materials.
    public var tone: Float = -1
    /// `tone` of AppKit's glass since macOS 27: its own colours, edges and answer to the slider in Appearance.
    package static let macOS27: Float = 2
    /// Told how bright the backdrop is, each time this glass is drawn.
    public var probe: GlassProbe?
    /// Rim specular band width in points (grows thicker as interactive buttons rise toward the finger).
    public var rimWidth: Float = 1.8
    /// Follows `LiquidGlass.tinting` (Settings › Liquid Glass). `Glass.clear` doesn't.
    public var adaptsToSetting = true
    /// A bar: dark, it keeps its gray body whatever the setting and only lets less through.
    public var isBar = false
    /// The backdrop is taken this much brighter (0 = as it is): a bar button sees past the scroll edge that dims around it.
    public var lift: Float = 0
    /// A bar button's rim, brighter over what has colour: light toward white by this much, dark by this share of itself.
    public var rimLift: Float = 0
    /// Fades like a box blurred by this many points (a deviation), 2.2 of them smaller than `rect` on every side.
    public var feather: CGFloat = 0

    public init(rect: CGRect, radii: SIMD4<Float>, cornerStyle: Float = 1, blur: CGFloat = 8,
                refraction: CGFloat = 10, bezel: CGFloat = 14, tint: Color = Color(1, 1, 1, 0.08),
                saturation: Float = 1.5, highlight: Float = 0.6, dispersion: Float = 0.05,
                dark: Bool = false, alpha: Float = 1,
                lightPoint: SIMD2<Float> = SIMD2(-1, -1), lightIntensity: Float = 0,
                edgeFade: Float = 0, more: [More] = [], spacing: CGFloat = 0, highContrast: Float = 0,
                contentScale: Float = 0, rimWidth: Float = 1.8,
                shadow: Float = 0, shadowRadius: CGFloat = 0, shadowOffset: CGFloat = 0) {
        self.rect = rect; self.radii = radii; self.cornerStyle = cornerStyle; self.blur = blur
        self.refraction = refraction; self.bezel = bezel; self.tint = tint; self.saturation = saturation
        self.highlight = highlight; self.dispersion = dispersion; self.dark = dark; self.alpha = alpha
        self.lightPoint = lightPoint; self.lightIntensity = lightIntensity; self.edgeFade = edgeFade
        self.more = Array(more.prefix(Self.maxShapes - 1)); self.spacing = spacing
        self.shadow = shadow; self.shadowRadius = shadowRadius; self.shadowOffset = shadowOffset
        self.highContrast = highContrast
        self.contentScale = contentScale; self.rimWidth = rimWidth
    }
}

struct MeshVertex {
    var position: SIMD2<Float>      // layer points
    var texture: SIMD2<Float>       // 0...1 across the shader's area
    var color: SIMD4<Float>         // premultiplied
}
struct MeshUniforms {
    var color: SIMD4<Float>, color2: SIMD4<Float>, gradient: SIMD4<Float>
    var params: SIMD4<Float>        // gradient code (0 none), its area's size, alpha
    var clip: SIMD4<Float>
}
final class MeshDraw {
    let buffer: MTLBuffer
    let count: Int
    let uniforms: MeshUniforms
    /// A RuntimeShader in the paint, with its uniforms as they were.
    let shader: (RuntimeShader, Data)?
    init(_ buffer: MTLBuffer, _ count: Int, _ uniforms: MeshUniforms, _ shader: (RuntimeShader, Data)? = nil) {
        self.buffer = buffer; self.count = count; self.uniforms = uniforms; self.shader = shader
    }
}

package final class Recorder {
    // `@exclusivity(unchecked)`: used for every shape and letter, and nothing here runs code of others while it changes one.
    @exclusivity(unchecked) private(set) var rects: [RectInstance] = []
    @exclusivity(unchecked) private(set) var glyphs: [GlyphInstance] = []
    @exclusivity(unchecked) private(set) var images: [ImageInstance] = []
    /// Painter.draw(alpha:colorFilter:) state: multiplied into / applied to everything drawn meanwhile.
    @exclusivity(unchecked) var alphaMultiplier: Float = 1
    /// Current DrawScope clip (layer points); `noClip` when none.
    @exclusivity(unchecked) var clip = Recorder.noClip
    static let noClip = SIMD4<Float>(0, 0, -1, -1)
    @exclusivity(unchecked) package var colorFilter: ColorFilter?
    /// While a picture brush draws all its tiles as one quad: 1 the sampler repeats, 2 it mirrors.
    var tileSampler: Float = 0
    @exclusivity(unchecked) private(set) var segments: [Segment] = []
    /// What of `segments` was drawn between `enableZ` and `disableZ`, and where an open section began.
    private var zClosed: [Range<Int>] = [], zStart: Int?
    var zSections: [Range<Int>] { zStart.map { zClosed + [$0..<segments.count] } ?? zClosed }
    func setZ(_ on: Bool) {
        if on { zStart = zStart ?? segments.count }
        else if let from = zStart { zClosed.append(from..<segments.count); zStart = nil }
    }
    @exclusivity(unchecked) var transform = CGAffineTransform.identity
    let atlas: GlyphAtlas
    let scale: CGFloat
    /// The density and layout direction a GraphicsLayer was recorded with, when not the window's.
    var givenDensity: CGFloat?, givenDirection: LayoutDirection?
    /// The layer being recorded and its origin in root points (GraphicsLayer readback).
    @WeakNode package var node: LayoutNode?
    var layerOrigin: CGPoint = .zero
    /// The chain element whose `drawBehind` block is running.
    package var element: (node: LayoutNode, index: Int)?
    /// The layer being recorded (exact clipPath children hang off it) and the buffer pool to commit them.
    @WeakNode var renderNode: RenderNode?
    weak var pool: InstanceBufferPool?
    var pathClipIndex = 0
    /// DrawScope `blendMode:` of the draw call being recorded.
    @exclusivity(unchecked) var blendMode: BlendMode = .srcOver
    /// Shader code of a vibrant foreground style; replaces `blendMode` while set.
    @exclusivity(unchecked) package var vibrancy = 0
    @exclusivity(unchecked) private var segmentBlend = 0

    /// Starts a blend marker when the current draw's mode differs from the segments before it.
    @inline(__always) private func syncBlend() {
        let code = vibrancy != 0 ? vibrancy : blendMode.gpuCode
        if code != segmentBlend { segments.append(.blend(code)); segmentBlend = code }
    }

    /// Exchanges recorded content with `other` (clipPath records its block into a child layer).
    func swapContents(with other: Recorder) {
        assert(other !== self)
        swap(&rects, &other.rects); swap(&glyphs, &other.glyphs)
        swap(&images, &other.images); swap(&segments, &other.segments)
        swap(&segmentBlend, &other.segmentBlend)
        swap(&zClosed, &other.zClosed); swap(&zStart, &other.zStart)
    }

    /// Records a Liquid Glass lens (`GlassSpec.rect` in DrawScope coordinates).
    package func addGlass(_ g: GlassSpec) {
        var g = g
        g.rect = g.rect.applying(transform)
        for i in g.more.indices { g.more[i].rect = g.more[i].rect.applying(transform) }
        if transform != .identity {
            let k = Float(hypot(transform.a, transform.b))
            if k != 1, k > 0 {
                g.radii *= k
                for i in g.more.indices { g.more[i].radii *= k }
            }
        }
        g.drawClip = clip      // already in layer points: `clipRect` applied the transform it was made under
        g.alpha *= alphaMultiplier
        segments.append(.backdrop(g))
    }

    init(atlas: GlyphAtlas, scale: CGFloat) {
        self.atlas = atlas
        self.scale = scale
    }

    private var affine: (SIMD4<Float>, SIMD4<Float>) {
        let t = transform
        return (SIMD4(Float(t.a), Float(t.b), Float(t.c), Float(t.d)), SIMD4(Float(t.tx), Float(t.ty), 0, 0))
    }

    func addRect(_ r: CGRect, brush: Brush, radii: SIMD4<Float>, stroke: CGFloat = 0, softEdge: CGFloat = 0,
                 cornerStyle: Float = 0) {
        if brush.needsLayer {
            let out = max(0, softEdge)
            drawLayered(brush, bounds: r.insetBy(dx: -out, dy: -out)) {
                addRect(r, brush: $0, radii: radii, stroke: stroke, softEdge: softEdge, cornerStyle: cornerStyle)
            }
            return
        }
        let brush = brush.fractions(of: r)
        if brush.kind == .shader, let s = brush.shader {
            withShaderBrush(s) { addRect(r, brush: .solid(Color(1, 1, 1)), radii: radii, stroke: stroke, softEdge: softEdge, cornerStyle: cornerStyle) }
            return
        }
        syncBlend()
        let (m, t) = affine
        rects.append(RectInstance(
            rect: SIMD4(Float(r.minX), Float(r.minY), Float(r.width), Float(r.height)),
            color: filtered(brush.start), color2: filtered(brush.end),
            gradient: SIMD4(brush.from.x, brush.from.y, brush.to.x, brush.to.y), radii: radii,
            params: SIMD4(Float(stroke), gradientCode(brush), Float(softEdge), cornerStyle), m: m, t: t, clip: clip))
        let i = rects.count - 1
        if case .rects(let range)? = segments.last, range.upperBound == i {
            segments[segments.count - 1] = .rects(range.lowerBound..<(i + 1))
        } else {
            segments.append(.rects(i..<(i + 1)))
        }
    }

    /// Single line of text; `origin` is the top-left of the line box in layer points.
    func addText(_ string: String, origin: CGPoint, role: FontRole, size: CGFloat, color: Color) {
        let line = atlas.shapeLine(text: string, role: role, sizePt: size, scale: scale)
        addLine(line, origin: origin, color: color)
    }

    /// One glyph quad at layer position (x, y) = top-left.
    func glyph(_ e: GlyphEntry, x: Float, y: Float, color: Color) {
        syncBlend()
        let (m, t) = affine
        glyphs.append(GlyphInstance(rect: SIMD4(x, y, e.width, e.height), uv: SIMD4(e.u0, e.v0, e.u1, e.v1),
                                    color: filtered(color), m: m, t: t, clip: clip))
        let i = glyphs.count - 1
        if case let .glyphs(page, range)? = segments.last, page == e.pageIndex, range.upperBound == i {
            segments[segments.count - 1] = .glyphs(page: page, range.lowerBound..<(i + 1))
        } else {
            segments.append(.glyphs(page: e.pageIndex, i..<(i + 1)))
        }
    }

    /// `glyph` for a whole text: what its letters share is worked out once, and a colour once for each span.
    @inline(__always)
    func addGlyphs(_ list: [RenderedText.Glyph], skips: (Int32) -> Bool, color: (Int32) -> Color,
                   at place: (RenderedText.Glyph) -> (x: Float, y: Float)) {
        guard !list.isEmpty else { return }
        syncBlend()
        let (m, t) = affine, clip = clip
        var span: Int32?, skipped = false, tint = SIMD4<Float>.zero
        var page: Int?, first = glyphs.count
        for g in list {
            if g.span != span {
                span = g.span; skipped = skips(g.span)
                if !skipped { tint = filtered(color(g.span)) }
            }
            if skipped { continue }
            let e = g.entry
            if e.pageIndex != page { closeRun(page, first); page = e.pageIndex; first = glyphs.count }
            let (x, y) = place(g)
            glyphs.append(GlyphInstance(rect: SIMD4(x, y, e.width, e.height), uv: SIMD4(e.u0, e.v0, e.u1, e.v1), color: tint, m: m, t: t, clip: clip))
        }
        closeRun(page, first)
    }
    /// The glyphs from `first` on are one segment, or the end of the one before.
    private func closeRun(_ page: Int?, _ first: Int) {
        guard let page, first < glyphs.count else { return }
        if case let .glyphs(last, range)? = segments.last, last == page, range.upperBound == first {
            segments[segments.count - 1] = .glyphs(page: page, range.lowerBound..<glyphs.count)
        } else {
            segments.append(.glyphs(page: page, first..<glyphs.count))
        }
    }

    func addLine(_ line: ShapedLine, origin: CGPoint, color: Color) {
        syncBlend()
        let (m, t) = affine
        let s = Float(scale)
        // Snap to device pixels in layer space (layer offsets are snapped too) so subpixel phases hold.
        let ox = (Float(origin.x) * s).rounded() / s
        let baseline = ((Float(origin.y) + line.ascent) * s).rounded() / s
        for g in line.glyphs {
            let e = g.entry
            let x = ox + ((g.x * s).rounded() / s) + e.bearingX
            let y = baseline - (g.y + e.bearingY + e.height)
            glyphs.append(GlyphInstance(rect: SIMD4(x, y, e.width, e.height), uv: SIMD4(e.u0, e.v0, e.u1, e.v1),
                                        color: filtered(color), m: m, t: t, clip: clip))
            let i = glyphs.count - 1
            if case let .glyphs(page, range)? = segments.last, page == e.pageIndex, range.upperBound == i {
                segments[segments.count - 1] = .glyphs(page: page, range.lowerBound..<(i + 1))
            } else {
                segments.append(.glyphs(page: e.pageIndex, i..<(i + 1)))
            }
        }
        for c in line.colorGlyphs {
            guard let tex = TextureCache.shared.texture(for: c.glyph.bitmap, device: atlas.device) else { continue }
            let g = c.glyph
            addImage(tex, rect: CGRect(x: CGFloat(ox + c.x + g.bearingX), y: CGFloat(baseline - (c.y + g.bearingY + g.height)), width: CGFloat(g.width), height: CGFloat(g.height)),
                     uv: SIMD4(0, 0, 1, 1), alpha: color.a, colorFilter: nil, nearest: false)
        }
    }

    package func addLayer(_ layer: RenderNode, plain: Bool = false) {
        syncBlend()
        let t = plain || transform == base ? .identity : base.inverted().concatenating(transform)
        segments.append(t.isIdentity ? .layer(layer) : .placed(layer, t, own: false))
    }

    /// How drawing coordinates map to the layer being recorded, apart from the transforms of the drawing itself.
    private(set) var base = CGAffineTransform.identity
    func setBase(_ t: CGAffineTransform) { base = t; transform = t }

    /// What is drawn until the returned closure runs goes into `layer`, whose top left is `at`.
    func beginRecording(into layer: RenderNode, at o: CGPoint, size: CGSize) -> (() -> Void)? {
        guard let owner = renderNode, let pool else { return nil }
        let sub = Recorder(atlas: atlas, scale: scale), was = (transform, base, clip, alphaMultiplier, colorFilter, blendMode, vibrancy, pathClipIndex)
        // Drawing coordinates are those of the layer around it, or of the one that is recorded into (`base`).
        layer.record(in: owner, at: CGPoint(x: o.x + base.tx, y: o.y + base.ty), size: size, node: node)
        swapContents(with: sub)
        setBase(CGAffineTransform(translationX: -o.x, y: -o.y))
        clip = Recorder.noClip; alphaMultiplier = 1; colorFilter = nil; blendMode = .srcOver; vibrancy = 0
        renderNode = layer; pathClipIndex = 0
        return { [self] in
            swapContents(with: sub)
            layer.commit(sub, pool: pool, atlasGeneration: atlas.generation)
            if layer.pathClipChildren.count > pathClipIndex { layer.pathClipChildren.removeLast(layer.pathClipChildren.count - pathClipIndex) }
            renderNode = owner
            (transform, base, clip, alphaMultiplier, colorFilter, blendMode, vibrancy, pathClipIndex) = was
        }
    }
    func addRecorded(_ layer: RenderNode, at o: CGPoint) {
        syncBlend()
        segments.append(.placed(layer, CGAffineTransform(translationX: o.x, y: o.y).concatenating(transform), own: true))
    }

    /// The layer's own children (path clips, brushes, projections), reused across recordings by their order.
    private func nextChild(of owner: RenderNode, _ node: LayoutNode) -> RenderNode {
        let child: RenderNode
        if pathClipIndex < owner.pathClipChildren.count {
            child = owner.pathClipChildren[pathClipIndex]
        } else {
            child = RenderNode(role: .isolation, node: node)
            child.preRecorded = true
            owner.pathClipChildren.append(child)
        }
        pathClipIndex += 1
        return child
    }

    /// Canvas.concat with perspective: until the returned closure runs, drawing goes into a child that is composited through
    /// `m` (about `o`, the canvas's corner). A rectangle clip from before stays, by a child around it that is cut to it.
    func beginProjected(_ m: Matrix, at o: CGPoint) -> (() -> Void)? {
        guard let owner = renderNode, let node, let pool else { return nil }
        let pivot = simd_float4(Float(o.x), Float(o.y), 0, 1)
        var to = matrix_identity_float4x4, back = matrix_identity_float4x4
        to.columns.3 = pivot; back.columns.3 = simd_float4(-pivot.x, -pivot.y, 0, 1)
        // Compose's Matrix is rows of a row vector: its row i is what x, y or 1 adds. Nothing of z is kept.
        let flat = simd_float4x4(SIMD4(m[0, 0], m[0, 1], 0, m[0, 3]), SIMD4(m[1, 0], m[1, 1], 0, m[1, 3]),
                                 SIMD4(0, 0, 1, 0), SIMD4(m[3, 0], m[3, 1], 0, m[3, 3]))
        let t = transform
        let outside = simd_float4x4(SIMD4(Float(t.a), Float(t.b), 0, 0), SIMD4(Float(t.c), Float(t.d), 0, 0),
                                    SIMD4(0, 0, 1, 0), SIMD4(Float(t.tx), Float(t.ty), 0, 1))
        var world = outside * to * flat * back
        var cut: RenderNode?
        if clip.z >= clip.x {
            let c = nextChild(of: owner, node)
            c.bounds = CGRect(x: owner.bounds.minX + CGFloat(clip.x), y: owner.bounds.minY + CGFloat(clip.y),
                              width: CGFloat(clip.z - clip.x), height: CGFloat(clip.w - clip.y))
            var props = GraphicsLayerScope(); props.clip = true
            c.props = props; c.propsBlock = nil; c.clipEvenOdd = false
            var shift = matrix_identity_float4x4
            shift.columns.3 = simd_float4(-clip.x, -clip.y, 0, 1)
            world = shift * world
            cut = c
        }
        let child = cut.map { c -> RenderNode in
            if let first = c.pathClipChildren.first { return first }
            let made = RenderNode(role: .isolation, node: node); made.preRecorded = true; c.pathClipChildren = [made]; return made
        } ?? nextChild(of: owner, node)
        child.bounds = cut?.bounds ?? owner.bounds
        child.props = GraphicsLayerScope(); child.propsBlock = nil; child.clipEvenOdd = false
        let sub = Recorder(atlas: atlas, scale: scale), was = (transform, base, clip, pathClipIndex)
        swapContents(with: sub)
        setBase(.identity); clip = Recorder.noClip; renderNode = child; pathClipIndex = 0
        var open = true
        let end = { [self] in
            guard open else { return }
            open = false
            projections.removeLast()
            swapContents(with: sub)
            child.commit(sub, pool: pool, atlasGeneration: atlas.generation)
            if child.pathClipChildren.count > pathClipIndex { child.pathClipChildren.removeLast(child.pathClipChildren.count - pathClipIndex) }
            renderNode = owner
            (transform, base, clip, pathClipIndex) = was
            if let cut {
                let around = Recorder(atlas: atlas, scale: scale)
                around.segments = [.projected(child, world)]
                cut.commit(around, pool: pool, atlasGeneration: atlas.generation)
                addLayer(cut, plain: true)
            } else {
                syncBlend()
                segments.append(.projected(child, world))
            }
        }
        projections.append(end)
        return end
    }
    /// A canvas that was never restored (`drawContext.canvas` outside `drawIntoCanvas`): closed before the layer is committed.
    private var projections: [() -> Void] = []
    func closeProjections() {
        for canvas in openCanvases.reversed() { canvas.finish() }
        openCanvases = []
        while let end = projections.last { end() }
    }
    /// The canvases a draw block took from `drawContext`.
    var openCanvases: [GraphicsCanvas] = []

    /// ShaderBrush: `draw` records the shape in white into an isolated child layer whose RuntimeShader pass
    /// colours it (shader output × coverage). Children are reused across recordings by index, like clipPath.
    func withShaderBrush(_ shader: RuntimeShader, _ draw: () -> Void) {
        guard let owner = renderNode, let node, let pool else { draw(); return }
        let child = nextChild(of: owner, node)
        child.bounds = owner.bounds
        child.clipEvenOdd = false
        var props = GraphicsLayerScope()
        props.renderEffect = .shader(shader, uniformShaderName: RuntimeShader.brushCoverage)
        child.props = props
        child.propsBlock = nil
        let sub = Recorder(atlas: atlas, scale: scale)
        sub.node = node; sub.layerOrigin = layerOrigin; sub.renderNode = owner; sub.pool = pool
        sub.transform = transform; sub.clip = clip
        swapContents(with: sub)
        draw()
        swapContents(with: sub)
        child.commit(sub, pool: pool, atlasGeneration: atlas.generation)
        addLayer(child, plain: true)       // the shape was recorded with the transform already
    }

    /// Background/border of `shape` in `rect`: SDF for rect/rounded/cut/continuous corners; generic
    /// outlines become path masks (a border is the inner `stroke`-wide band, as in Compose).
    func addShape(_ rect: CGRect, shape: Shape, brush: Brush, stroke: CGFloat = 0, layoutDirection: LayoutDirection) {
        let brush = brush.placed(in: rect)
        guard let free = shape.freeOutline(size: rect.size, layoutDirection: layoutDirection) else {
            addRect(rect, brush: brush, radii: shape.radii(for: rect.size, layoutDirection), stroke: stroke,
                    cornerStyle: shape.cornerStyle)
            return
        }
        let path = free.cgPath
        var outline: CGPath = path, evenOdd = false
        if stroke > 0 {
            if let oval = free.outlineRoundRect {
                outline = Shape.ovalBorder(oval, stroke); evenOdd = true
            } else {
                outline = path.copy(strokingWithWidth: stroke * 2, lineCap: .butt, lineJoin: .miter, miterLimit: 4)
                    .intersection(path)
            }
        }
        let t = transform
        let tScale = max(abs(t.a * t.d - t.b * t.c).squareRoot(), 0.01)
        guard let m = PathMasks.shared.mask(outline, evenOdd: evenOdd, stroke: nil, scale: scale * tScale,
                                            device: atlas.device) else { return }
        addMask(m.texture, rect: m.rect.offsetBy(dx: rect.minX, dy: rect.minY), brush: brush, alpha: 1)
    }

    /// Packs a brush for the shader: kind (0 solid, 1 linear, 2 radial, 3 sweep) + 4 × tile mode +
    /// 16 × (ramp row + 1); row 0 means "interpolate color → color2".
    func gradientCode(_ brush: Brush) -> Float {
        let kind: Int
        switch brush.kind { case .solid, .shader, .image, .composite, .custom: return 0; case .linear: kind = 1; case .radial: kind = 2; case .sweep: kind = 3 }
        var row = 0
        if var stops = brush.stops {
            if colorFilter != nil || alphaMultiplier != 1 {
                stops = stops.map { ColorStop($0.offset, Color(filtered($0.color).x, filtered($0.color).y,
                                                                 filtered($0.color).z, filtered($0.color).w)) }
            }
            if let r = GradientRamps.shared.row(for: stops, device: atlas.device) { row = r + 1 }
        }
        return Float(kind + 4 * brush.tileMode.rawValue + 16 * row)
    }

    /// Solid colors pass through the active color filter on the CPU, then the alpha multiplier.
    func filtered(_ c: Color) -> SIMD4<Float> {
        var v = (colorFilter?.apply(c) ?? c).simd
        v.w *= alphaMultiplier
        return v
    }

    /// RGBA image `texture`, sampling `uv` (normalized src rect) into `rect` (layer points).
    func addImage(_ texture: MTLTexture, rect: CGRect, uv: SIMD4<Float>, alpha: Float, colorFilter: ColorFilter?,
                  nearest: Bool) {
        let cf = colorFilter ?? self.colorFilter
        // A tint in a mode that is no colour matrix: the picture and then the tint, blended in that mode, in a layer of their own.
        if let cf, let tint = cf.tint, !cf.blendMode.isMatrixTint {
            let was = (self.colorFilter, blendMode, alphaMultiplier)
            (self.colorFilter, blendMode, alphaMultiplier) = (nil, .srcOver, 1)
            defer { (self.colorFilter, blendMode, alphaMultiplier) = was }
            if let end = DrawScope(recorder: self, origin: .zero, size: rect.size).beginLayer(alpha: CGFloat(was.2), colorFilter: nil, blendMode: was.1) {
                addImage(texture, rect: rect, uv: uv, alpha: alpha, colorFilter: nil, nearest: nearest)
                blendMode = cf.blendMode
                addRect(rect, brush: .solid(tint), radii: .zero)
                blendMode = .srcOver
                end()
                return
            }
            (self.colorFilter, blendMode, alphaMultiplier) = was      // no layer to draw into: by the matrix
        }
        let (m, t) = affine
        let cm = cf?.matrix ?? ColorMatrix()
        let inst = ImageInstance(
            rect: SIMD4(Float(rect.minX), Float(rect.minY), Float(rect.width), Float(rect.height)), uv: uv,
            color: SIMD4(1, 1, 1, alpha * alphaMultiplier),
            params: SIMD4(0, cf == nil ? 0 : 1, nearest ? 1 : 0, tileSampler),
            cm0: cm.row(0), cm1: cm.row(1), cm2: cm.row(2), cm3: cm.row(3), cmOff: cm.offsets, m: m, t: t)
        append(inst, texture)
    }

    /// A list, strip or fan of triangles. `shader` is read at the texture coordinates and multiplies the corner colours.
    func addVertices(_ v: Vertices, origin: CGPoint, shader: Brush?, alpha: Float) {
        let n = v.colors.count
        let order: [Int] = v.indices.isEmpty ? Array(0..<n) : v.indices.map { Int(UInt16(bitPattern: $0)) }
        var corners: [Int] = []
        if v.vertexMode == .Triangles {
            corners = Array(order.prefix(order.count / 3 * 3))
        } else if order.count >= 3 {
            for i in 0..<order.count - 2 {
                corners += v.vertexMode == .TriangleStrip ? [order[i], order[i + 1], order[i + 2]] : [order[0], order[i + 1], order[i + 2]]
            }
        }
        guard !corners.isEmpty else { return }
        func tex(_ i: Int) -> CGPoint { CGPoint(x: origin.x + CGFloat(v.textureCoordinates[2 * i]), y: origin.y + CGFloat(v.textureCoordinates[2 * i + 1])) }
        var area = CGRect.null
        for i in corners { area = area.union(CGRect(origin: tex(i), size: .zero)) }
        area.size = CGSize(width: max(area.width, 0.001), height: max(area.height, 0.001))
        var brush = shader.map { $0.fractions(of: area) }
        let runtime = brush?.shader
        if brush?.kind == .shader { brush = nil }
        let verts = corners.map { i -> MeshVertex in
            let p = CGPoint(x: origin.x + CGFloat(v.positions[2 * i]), y: origin.y + CGFloat(v.positions[2 * i + 1])).applying(transform)
            let c = UInt32(bitPattern: v.colors[i])
            var color = Color(Float(c >> 16 & 255) / 255, Float(c >> 8 & 255) / 255, Float(c & 255) / 255, Float(c >> 24) / 255)
            if let colorFilter, brush == nil { color = colorFilter.apply(color) }
            let t = tex(i)
            return MeshVertex(position: SIMD2(Float(p.x), Float(p.y)),
                              texture: SIMD2(Float((t.x - area.minX) / area.width), Float((t.y - area.minY) / area.height)),
                              color: SIMD4(color.r * color.a, color.g * color.a, color.b * color.a, color.a))
        }
        guard let buffer = verts.withUnsafeBytes({ atlas.device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else { return }
        var uniforms = MeshUniforms(color: .zero, color2: .zero, gradient: .zero,
                                    params: SIMD4(0, Float(area.width), Float(area.height), alpha * alphaMultiplier), clip: clip)
        if let b = brush {
            if b.kind == .solid {
                uniforms.params.w = alpha * alphaMultiplier
            } else {
                let kept = alphaMultiplier
                alphaMultiplier = 1
                uniforms.color = filtered(b.start); uniforms.color2 = filtered(b.end)
                uniforms.gradient = SIMD4(b.from.x, b.from.y, b.to.x, b.to.y)
                uniforms.params.x = gradientCode(b)
                alphaMultiplier = kept
            }
        }
        // Where the texture coordinates of a RuntimeShader count from.
        if runtime != nil { uniforms.gradient = SIMD4(Float(area.minX), Float(area.minY), 0, 0) }
        syncBlend()
        segments.append(.mesh(MeshDraw(buffer, verts.count, uniforms, runtime.map { ($0, $0.uniformBytes) })))
    }

    /// R8 coverage `texture` covering `rect` (layer points), filled with `brush` (gradient in unit space
    /// of `rect`).
    func addMask(_ texture: MTLTexture, rect: CGRect, brush: Brush, alpha: Float) {
        if brush.needsLayer {
            let was = alphaMultiplier
            alphaMultiplier *= alpha
            drawLayered(brush, bounds: rect) { addMask(texture, rect: rect, brush: $0, alpha: 1) }
            alphaMultiplier = was
            return
        }
        let brush = brush.fractions(of: rect)
        if brush.kind == .shader, let s = brush.shader {
            withShaderBrush(s) { addMask(texture, rect: rect, brush: .solid(Color(1, 1, 1, alpha)), alpha: 1) }
            return
        }
        let (m, t) = affine
        let was = alphaMultiplier
        alphaMultiplier *= alpha            // also for the colours of a ramp
        defer { alphaMultiplier = was }
        let c = filtered(brush.start), c2 = filtered(brush.end)
        let inst = ImageInstance(
            rect: SIMD4(Float(rect.minX), Float(rect.minY), Float(rect.width), Float(rect.height)),
            uv: SIMD4(0, 0, 1, 1), color: c,
            params: SIMD4(1, gradientCode(brush), 0, 0),
            cm0: c2, cm1: SIMD4(brush.from.x, brush.from.y, brush.to.x, brush.to.y),
            cm2: SIMD4(Float(rect.width), Float(rect.height), 0, 0), cm3: .zero,
            cmOff: .zero, m: m, t: t)
        append(inst, texture)
    }

    private func append(_ inst: ImageInstance, _ texture: MTLTexture) {
        var inst = inst
        inst.clip = clip
        syncBlend()
        images.append(inst)
        let i = images.count - 1
        if case let .images(tex, range)? = segments.last, tex === texture, range.upperBound == i {
            segments[segments.count - 1] = .images(tex, range.lowerBound..<(i + 1))
        } else {
            segments.append(.images(texture, i..<(i + 1)))
        }
    }
}

extension Color {
    var simd: SIMD4<Float> { SIMD4(r, g, b, a) }
}
#endif
