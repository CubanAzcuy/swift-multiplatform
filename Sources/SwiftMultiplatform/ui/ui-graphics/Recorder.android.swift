#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The frame list Kotlin replays. 32-bit words; floats as bits; pixels.
package enum Op {
    static let props: Int32 = 1, record: Int32 = 2, freeLayer: Int32 = 4, freeText: Int32 = 5, viewFrame: Int32 = 3
    static let rect: Int32 = 10, layer: Int32 = 11, view: Int32 = 12, text: Int32 = 13, save: Int32 = 14
    static let restore: Int32 = 15, clipRect: Int32 = 16, path: Int32 = 17, clipPath: Int32 = 18, saveLayer: Int32 = 19
    package static let gradient: Int32 = 20, ripple: Int32 = 21, arc: Int32 = 22, roots: Int32 = 6, picture: Int32 = 23, freePicture: Int32 = 7, outline: Int32 = 8, image: Int32 = 24, blend: Int32 = 25, haze: Int32 = 26, hazeRim: Int32 = 27, edges: Int32 = 28, freeEdges: Int32 = 10, effect: Int32 = 9
    /// Join, miter and path effect of what is drawn next; and a layer's turn in depth, how and whether it is drawn on its own first
    /// (blend mode, outsets, colour filter). `depth` comes before the layer's `props`, which place it by the outsets.
    static let stroke: Int32 = 29, depth: Int32 = 11
    /// Android only: stroke width (-1 fills) and cap of the next text, which also takes the gradient and join sent before it.
    static let textStyle: Int32 = 30
    static let shaderMatrix: Int32 = 40
    /// Among the drawing commands: the blur of what is drawn next (BlurMaskFilter's radius; a path is first shrunk by the second value). 0 ends it.
    static let maskBlur: Int32 = 32, vertices: Int32 = 31, wideColor: Int32 = 41
    /// A RuntimeShader with its uniforms, among the drawing commands; and in the frame, that one is gone.
    static let runtimeShader: Int32 = 42, freeShader: Int32 = 12
    /// A save with a matrix that has perspective; and android.graphics.Canvas's enableZ and disableZ.
    static let project: Int32 = 43, z: Int32 = 44
    /// Among a brush's words (not a drawing command): two brushes in one. The blend mode, the destination's length, then both.
    static let composeShader: Int32 = 46
    /// One patch of a mesh gradient for android.graphics.Mesh; and in the frame, that a renderer's meshes are gone.
    static let mesh: Int32 = 45, freeMesh: Int32 = 13
    /// Among the drawing commands: whether the edges of what is drawn next are smoothed (Paint.isAntiAlias). They are until this says 0.
    static let antiAlias: Int32 = 47
    /// The popups and dialogs that have windows of their own (WindowOverlays.android.swift).
    static let windows: Int32 = 60
}

final class GlyphAtlas { var generation: UInt64 = 0 }

package final class RenderNode: Linked {
    package let link = NodeLink()
    package enum Role { case isolation, element(Int), scrollContent(Int) }
    private static var nextID: Int32 = 1
    package let id: Int32
    var role: Role
    @WeakNode var node: LayoutNode?
    var props = GraphicsLayerScope() { didSet { resolved = nil; if props.movesDifferently(from: oldValue) { moved() } } }
    /// `props` or the result of `propsBlock`, kept until a state it read changes.
    var resolved: GraphicsLayerScope? { didSet { if case nil = resolved { touch() } } }
    var bounds: CGRect = .zero { didSet { if bounds != oldValue { touch() }; if bounds.size != oldValue.size, propsBlock != nil { resolved = nil }; if bounds != oldValue, movesWithBounds { moved() } } }
    var matrixCache: LayerMatrix?
    var propsBlock: Lambda<(inout GraphicsLayerScope) -> Void>? { didSet { resolved = nil; moved() } }
    var isDirty = true { didSet { if isDirty { touch() } } }

    // What the frame has to look at (FrameWriter.visit). A layer that is `touched` has only touched ones above it.
    /// This layer, or one drawn inside it, has changed since it was last written.
    private(set) var touched = true
    /// It holds a GraphicsLayer's recording, or a layer that is drawn in two places: neither is reached by one way up, so it is always looked at.
    private(set) var always = false
    /// The layer it was last drawn in.
    @WeakNode private(set) var holder: RenderNode?
    private var drawnTwice = false
    private func touch() {
        guard !touched else { return }
        touched = true
        var up = holder
        while let l = up, !l.touched { l.touched = true; up = l.holder }
    }
    /// Begins its turn: what changes from here on is for the next frame.
    func beginVisit() { touched = false }
    /// Its children have had their turn.
    func endVisit() { always = isRecorded || drawnTwice || children.contains { $0.always } }
    /// `parent` has just drawn it.
    func drawn(in parent: RenderNode) {
        let before = holder
        guard before !== parent else { return }
        holder = parent
        drawnTwice = before.map { b in b.children.contains { $0 === self } } ?? false
        // The other one keeps looking at it too.
        if drawnTwice { always = true; var up = before; while let l = up, !l.always { l.always = true; up = l.holder } }
    }
    /// The edge effects that bend this layer (AndroidEdgeEffectOverscrollEffect); 0: none.
    var edges: Int32 = 0
    var words: [Int32] = []
    var children: [RenderNode] = []
    var sentEffect: RenderEffect?
    var sentShaderVersion: Int?
    /// Op.depth as last written: rotationX, rotationY, cameraDistance, compositing strategy, then the layer's paint and outsets.
    var sentDepth: [Int32] = [0, 0, Int32(bitPattern: Float(8).bitPattern), 0, -1, 0, 0, 0, 0, 0, 0]
    var sent = SIMD4<Int32>(repeating: .min)      // position and size last written, in pixels
    var writtenOrigin = CGPoint.zero              // where it was when the layers inside it were last written

    init(role: Role, node: LayoutNode) { self.role = role; self.node = node; isRecorded = false; id = RenderNode.nextID; RenderNode.nextID += 1; link.own = self }

    // A GraphicsLayer's: recorded in `source`, at `sourceOffset` in it. `pending`: a recording Kotlin hasn't got yet.
    let isRecorded: Bool
    var pending: [Int32]?
    @WeakNode private var source: RenderNode?
    private var sourceOffset: CGPoint = .zero
    static var waiting: [Weak<RenderNode>] = []
    init(recorded: Void) { role = .isolation; isRecorded = true; isDirty = false; id = RenderNode.nextID; RenderNode.nextID += 1; link.shared = self }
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
    func recorded(_ words: [Int32], _ children: [RenderNode]) {
        if pending == nil { RenderNode.waiting.append(Weak(self)) }
        pending = words; self.children = children
    }
    func forgetRecording() { recorded([], []) }
    /// What is inside may show elsewhere now: position callbacks have to hear of it.
    private func moved() { node?.rootOwner?.positionWatch.layerMoved() }
    func markDirty() { guard !isDirty else { return }; isDirty = true; node?.requestDraw() }
    /// What was drawn with last, while nothing it read has changed: a touch asks every layer, and must not run all the app's blocks.
    func resolvedProps() -> GraphicsLayerScope {
        guard let block = propsBlock else { return props }
        if let resolved { return resolved }
        var p = GraphicsLayerScope(); p.size = bounds.size; block.fn(&p); return p
    }
    func dropOffscreen() {}
    deinit {
        if isRecorded, !Thread.isMainThread {
            // The app may let go of its GraphicsLayer on any thread; the elements' layers it recorded go on the main thread.
            let inside = children
            DispatchQueue.main.async { withExtendedLifetime(inside) {} }
        }
        link.own = nil; Freed.lock.lock(); Freed.layers.append(id); Freed.lock.unlock()
    }
}

/// Kotlin objects to drop with the next frame. A `deinit` runs on any thread: append and take under `lock`.
enum Freed {
    static let lock = NSLock()
    static var layers: [Int32] = [], texts: [Int32] = [], pictures: [Int32] = [], edges: [Int32] = [], shaders: [Int32] = [], meshes: [Int32] = []
}

package final class Recorder {
    /// The chain element whose `drawBehind` block is running.
    var element: (node: LayoutNode, index: Int)?
    package var words: [Int32] = []
    package var children: [RenderNode] = []
    let atlas: GlyphAtlas
    package let scale: CGFloat
    @WeakNode var node: LayoutNode?
    /// The layer being recorded.
    @WeakNode package var layer: RenderNode?
    var layerOrigin: CGPoint = .zero
    var alphaMultiplier: Float = 1
    package var colorFilter: ColorFilter?
    /// What CanvasDrawScope was asked to draw with.
    var givenDensity: CGFloat?, givenDirection: LayoutDirection?
    var blendMode: BlendMode = .srcOver
    var vibrancy = 0
    static let noClip = SIMD4<Float>(0, 0, -1, -1)
    var clip = Recorder.noClip
    /// Set on a canvas over a bitmap: takes the commands whenever no clip or layer is open.
    var sink: (([Int32]) -> Void)?
    private var open = 0
    private func drain() { if open == 0, let sink, !words.isEmpty { let w = words; words = []; sink(w) } }
    var transform = CGAffineTransform.identity
    init(atlas: GlyphAtlas, scale: CGFloat) { self.atlas = atlas; self.scale = scale }

    @inline(__always) package func put(_ v: Int32) { words.append(v) }
    @inline(__always) package func put(_ v: CGFloat) { words.append(Int32(bitPattern: Float(v).bitPattern)) }
    func argb(_ c: Color, _ alpha: Float = 1) -> Int32 {
        var c = colorFilter?.apply(c) ?? c
        c.a *= alphaMultiplier * alpha
        return Int32(bitPattern: c.toArgb())
    }
    /// The paint's colour for a shape. Android multiplies a gradient by it: its colours and what fades the drawing are in its stops,
    /// so all that is left for the paint is the alpha of this call.
    func paintColor(_ brush: Brush, _ alpha: Float = 1) -> Int32 {
        switch brush.kind {
        case .linear, .radial, .sweep: return Int32(bitPattern: Color(0, 0, 0, alpha).toArgb())
        default: return argb(brush.start, alpha)
        }
    }
    /// Before a shape in a colour that sRGB doesn't hold: the parts as they are, which the player gives the paint as an extended
    /// sRGB long. Shown on a window in the wide colour mode; elsewhere Android clips it. A gradient sends its own
    /// (`putGradient`); a text's solid colour stays sRGB, as AndroidTextPaint.setColor's.
    func putWide(_ brush: Brush, _ alpha: Float = 1) {
        guard brush.kind == .solid else { return }
        let c = colorFilter?.apply(brush.start) ?? brush.start
        guard c.isWideGamut else { return }
        put(Op.wideColor); for v in [c.r, c.g, c.b, c.a * alphaMultiplier * alpha] { put(Int32(bitPattern: v.bitPattern)) }
    }
    /// Paint.isAntiAlias of what is drawn now.
    var isAntiAlias = true
    /// Runs `body` under the DrawScope clip and transform. Plain translations are folded into the coordinates.
    package func with(foldsTranslation: Bool = true, _ body: (CGFloat, CGFloat) -> Void) {
        if blendMode != .srcOver { put(Op.blend); put(Int32(BlendMode.allCases.firstIndex(of: blendMode)!)) }      // in the order of Android's
        defer { if blendMode != .srcOver { put(Op.blend); put(Int32(-1)); drain() } }
        let smooth = isAntiAlias
        if !smooth { put(Op.antiAlias); put(Int32(0)) }
        defer { if !smooth { put(Op.antiAlias); put(Int32(1)); drain() } }
        let t = transform, plain = t.a == 1 && t.b == 0 && t.c == 0 && t.d == 1, clipped = clip.z >= clip.x
        if plain && !clipped && (foldsTranslation || (t.tx == 0 && t.ty == 0)) { body(t.tx, t.ty); drain(); return }
        put(Op.save); put(plain ? 1 : t.a); put(plain ? 0 : t.b); put(plain ? 0 : t.c); put(plain ? 1 : t.d)
        put(plain ? 0 : t.tx * scale); put(plain ? 0 : t.ty * scale)
        put(clipped ? 1 : Int32(0))
        for v in [clip.x, clip.y, clip.z, clip.w] { put(CGFloat(v) * scale) }
        body(plain ? t.tx : 0, plain ? t.ty : 0)
        put(Op.restore)
        drain()
    }
    /// Android's Canvas.drawVertices: mode, corners, indices, paint alpha, then x y, u v, the colours and the indices.
    func addVertices(_ v: Vertices, origin: CGPoint, size: CGSize, shader: Brush?, alpha: Float) {
        let n = v.colors.count
        guard n > 0 else { return }
        with { dx, dy in
            let x = origin.x + dx, y = origin.y + dy
            var textured = false
            if let shader, let runtime = shader.shader {
                // The shader is read at the texture coordinates, which are the drawing's own.
                if !runtime.runs { return }
                putGradient(shader, CGRect(x: x, y: y, width: size.width, height: size.height), 0, 0)
                textured = true
            } else if let shader, shader.kind != .solid {
                var box = CGRect.null
                for i in 0..<n { box = box.union(CGRect(x: x + CGFloat(v.textureCoordinates[2 * i]), y: y + CGFloat(v.textureCoordinates[2 * i + 1]), width: 0, height: 0)) }
                putGradient(shader, box, 0, 0)
                textured = true
            }
            put(Op.vertices); put(v.vertexMode.value); put(Int32(n)); put(Int32(v.indices.count)); put(textured ? 1 : Int32(0))
            put(CGFloat(max(0, min(1, alpha * alphaMultiplier))))
            for i in 0..<n { put((x + CGFloat(v.positions[2 * i])) * scale); put((y + CGFloat(v.positions[2 * i + 1])) * scale) }
            for i in 0..<n { put((x + CGFloat(v.textureCoordinates[2 * i])) * scale); put((y + CGFloat(v.textureCoordinates[2 * i + 1])) * scale) }
            for c in v.colors {
                guard let colorFilter else { put(c); continue }
                let u = UInt32(bitPattern: c)
                let color = Color(Float(u >> 16 & 255) / 255, Float(u >> 8 & 255) / 255, Float(u & 255) / 255, Float(u >> 24) / 255)
                put(Vertices.argb(colorFilter.apply(color)))
            }
            for i in v.indices { put(Int32(UInt16(bitPattern: i))) }
        }
    }
    /// A gradient for the next rectangle. Its geometry is in fractions of `r`, except a radius, which is in points.
    func putGradient(_ b: Brush, _ r: CGRect, _ dx: CGFloat, _ dy: CGFloat) {
        let b = b.placed(in: r), kind: Int32
        if b.kind == .shader, let s = b.shader {
            if s.runs { putShader(s, apply: true, from: CGPoint(x: CGFloat(b.from.x), y: CGFloat(b.from.y)), local: b.extra?.local, by: CGPoint(x: dx, y: dy)) }
            return
        }
        if let t = b.extra?.local, b.kind != .solid {
            // The shader's matrix, in pixels: a place q is where `t` puts (q / scale - d), d later.
            put(Op.shaderMatrix)
            put(t.a); put(t.b); put(t.c); put(t.d)
            put((t.tx + dx - t.a * dx - t.c * dy) * scale); put((t.ty + dy - t.b * dx - t.d * dy) * scale)
        }
        if b.kind == .image, let image = b.image {
            // The same eight words as a gradient without colours: kind, tile x and y, none, picture, where it starts, its scale.
            put(Op.gradient); put(Int32(3)); put(Int32(b.tileMode.rawValue | b.tileModeY.rawValue << 8)); put(Int32(0)); put(image.id)
            put((b.absolute ? CGFloat(b.from.x) + dx : r.minX + dx) * scale); put((b.absolute ? CGFloat(b.from.y) + dy : r.minY + dy) * scale); put(scale / image.density)
            return
        }
        switch b.kind { case .linear: kind = 0; case .radial: kind = 1; case .sweep: kind = 2; default: return }
        // Two colours without stops are read straight from the brush: no list is made at each draw.
        let st = b.stops, count = st?.count ?? 2
        put(Op.gradient); let head = words.count; put(kind); put(Int32(b.tileMode.rawValue)); put(Int32(count))
        func at(_ p: SIMD2<Float>) {
            if b.absolute { put((CGFloat(p.x) + dx) * scale); put((CGFloat(p.y) + dy) * scale); return }
            put((r.minX + dx + CGFloat(p.x) * r.width) * scale); put((r.minY + dy + CGFloat(p.y) * r.height) * scale)
        }
        at(b.from)
        if b.kind == .linear { at(b.to) } else { put((b.to.x > 0 ? CGFloat(b.to.x) : min(r.width, r.height) / 2) * scale); put(CGFloat(0)) }
        // A gradient with a colour that sRGB doesn't hold also sends every colour's parts, for Android's ColorLongs.
        var wide = false
        for i in 0..<count {
            var c = st?[i].color ?? (i == 0 ? b.start : b.end)
            if let colorFilter { c = colorFilter.apply(c) }
            if c.isWideGamut { wide = true }
            c.a *= alphaMultiplier
            put(Int32(bitPattern: c.toArgb()))
        }
        for i in 0..<count { put(CGFloat(st?[i].offset ?? Float(i))) }
        guard wide else { return }
        words[head] = kind | 16
        for i in 0..<count {
            var c = st?[i].color ?? (i == 0 ? b.start : b.end)
            if let colorFilter { c = colorFilter.apply(c) }
            put(Int32(bitPattern: c.r.bitPattern)); put(Int32(bitPattern: c.g.bitPattern)); put(Int32(bitPattern: c.b.bitPattern))
            put(Int32(bitPattern: (c.a * alphaMultiplier).bitPattern))
        }
    }
    /// The words of a text: how many, then its UTF-16 units.
    package func putString(_ s: String) {
        put(Int32(s.utf16.count))
        for u in s.utf16 { put(Int32(u)) }
    }
    /// The next shape's (`apply`) or a text span's RuntimeShader: number, whether the paint takes it, the local matrix (its
    /// coordinates start at `from`, `local` is the brush's transform around that, `by` comes after it; points), the source,
    /// the uniforms and the input shaders.
    package func putShader(_ s: RuntimeShader, apply: Bool, from o: CGPoint, local: CGAffineTransform?, by d: CGPoint) {
        guard let source = s.agsl else { return }
        s.sent = true
        put(Op.runtimeShader); let start = words.count; put(Int32(0))
        put(s.id); put(apply ? 1 : Int32(0))
        let t = local ?? .identity
        let start0 = o.applying(t)
        put(t.a); put(t.b); put(t.c); put(t.d); put((start0.x + d.x) * scale); put((start0.y + d.y) * scale)
        putString(source)
        put(Int32(s.uniforms.count))
        for (name, value) in s.uniforms {
            switch value {
            case let .floats(v): put(Int32(0)); putString(name); put(Int32(v.count)); for x in v { put(Int32(bitPattern: x.bitPattern)) }
            case let .ints(v): put(Int32(1)); putString(name); put(Int32(v.count)); for x in v { put(x) }
            case let .color(c): put(Int32(2)); putString(name); put(c)
            case let .input(brush):
                put(Int32(3)); putString(name); let at = words.count; put(Int32(0))
                if brush.shader !== s { putBrushShader(brush, CGSize.zero) }
                words[at] = Int32(words.count - at - 1)
            }
        }
        words[start] = Int32(words.count - start - 1)
    }
    /// A brush as a shader by itself (a mask, an input shader): a plain colour is a gradient of one, a composite is
    /// Android's ComposeShader. Nothing for one that android.graphics has no shader for.
    package func putBrushShader(_ b: Brush, _ size: CGSize) {
        var b = b
        if b.kind == .composite || b.kind == .custom { b = b.placed(in: CGRect(origin: .zero, size: size)) }
        if let c = b.extra?.composite {
            let start = words.count
            put(Op.composeShader); put(Int32(BlendMode.allCases.firstIndex(of: c.mode)!))
            let at = words.count; put(Int32(0))
            putBrushShader(c.dst, size)
            let dst = words.count - at - 1
            words[at] = Int32(dst)
            putBrushShader(c.src, size)
            // A part without a shader leaves none for the two.
            if dst == 0 || words.count == at + 1 + dst { words.removeSubrange(start...) }
            return
        }
        if b.kind == .solid { b = Brush(kind: .linear, start: b.start, end: b.start, from: .zero, to: SIMD2(1, 0)) }
        putGradient(b, CGRect(origin: .zero, size: size), 0, 0)
    }
    func addRect(_ r: CGRect, brush: Brush, radii: SIMD4<Float>, stroke: CGFloat = 0, softEdge: CGFloat = 0, cornerStyle: Float = 0) {
        let brush = brush.placed(in: r)
        if brush.needsLayer {
            let out = max(0, softEdge) * 2
            drawLayered(brush, bounds: r.insetBy(dx: -out, dy: -out)) {
                addRect(r, brush: $0, radii: radii, stroke: stroke, softEdge: softEdge, cornerStyle: cornerStyle)
            }
            return
        }
        if radii.min() < 0 || radii.min() != radii.max() {        // corners that differ or are cut
            if radii.min() >= 0 {
                with { dx, dy in
                    if brush.kind != .solid { putGradient(brush, r, dx, dy) }
                    putWide(brush); put(Op.path); put(paintColor(brush)); put(Int32(bitPattern: Float(-1).bitPattern)); put(Int32(1)); put(Int32(0)); put(CGFloat(0)); put(CGFloat(0))
                    // As Border.kt: an outline is the shape without a smaller one inside.
                    let inner = r.insetBy(dx: stroke, dy: stroke), parts = stroke > 0 ? [(r, radii), (inner, simd_max(radii - Float(stroke), .zero))] : [(r, radii)]
                    put(Int32(parts.count * 9))
                    for (q, c) in parts {
                        put(Int32(5)); put((q.minX + dx) * scale); put((q.minY + dy) * scale); put((q.maxX + dx) * scale); put((q.maxY + dy) * scale)
                        for i in 0..<4 { put(CGFloat(c[i]) * scale) }
                    }
                }
                return
            }
            let half = stroke / 2
            addPath(cornerPath(r.insetBy(dx: half, dy: half), radii.replacing(with: radii + Float(half), where: radii .< 0)),
                    origin: .zero, evenOdd: false, brush: brush, alpha: 1, stroke: stroke > 0 ? stroke : nil)
            return
        }
        with { dx, dy in
            putGradient(brush, r, dx, dy)
            putWide(brush); put(Op.rect); put((r.minX + dx) * scale); put((r.minY + dy) * scale); put((r.maxX + dx) * scale); put((r.maxY + dy) * scale)
            put(CGFloat(radii.max()) * scale); put(stroke * scale); put(softEdge * scale); put(paintColor(brush))
        }
    }
    /// Radii: top left, top right, bottom right, bottom left; a negative one cuts the corner off.
    private func cornerPath(_ r: CGRect, _ radii: SIMD4<Float>) -> CGPath {
        let p = CGMutablePath(), k: CGFloat = 0.44771525        // 1 minus the length of a quarter circle's handle
        let corners = [(CGPoint(x: r.minX, y: r.minY), CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 0)), (CGPoint(x: r.maxX, y: r.minY), CGPoint(x: -1, y: 0), CGPoint(x: 0, y: 1)),
                       (CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: 0, y: -1), CGPoint(x: -1, y: 0)), (CGPoint(x: r.minX, y: r.maxY), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: -1))]
        for (i, (c, from, to)) in corners.enumerated() {
            let v = CGFloat(radii[i]), a = abs(v)
            func at(_ d: CGPoint, _ l: CGFloat) -> CGPoint { CGPoint(x: c.x + d.x * l, y: c.y + d.y * l) }
            if i == 0 { p.move(to: at(from, a)) } else { p.addLine(to: at(from, a)) }
            if v > 0 { p.addCurve(to: at(to, a), control1: at(from, a * k), control2: at(to, a * k)) } else if v < 0 { p.addLine(to: at(to, a)) }
        }
        p.closeSubpath()
        return p
    }
    func addShape(_ rect: CGRect, shape: Shape, brush: Brush, stroke: CGFloat = 0, layoutDirection: LayoutDirection) {
        if let free = shape.freeOutline(size: rect.size, layoutDirection: layoutDirection) {
            let p = free.cgPath
            if stroke > 0, let oval = free.outlineRoundRect {
                addPath(Shape.ovalBorder(oval, stroke), origin: rect.origin, evenOdd: true,
                        brush: brush.placed(in: CGRect(origin: .zero, size: rect.size)), alpha: 1, stroke: nil)
                return
            }
            let placed = brush.placed(in: CGRect(origin: .zero, size: rect.size)), bounds = p.boundingBox
            // As BorderLogic.kt: twice the width along the outline, only its inner half shown; the whole shape when that would fill it.
            let width = min(stroke, (min(bounds.width, bounds.height) * scale / 2 - 1e-6).rounded(.up) / scale)
            guard width > 0, width * 2 <= min(bounds.width, bounds.height) else {
                addPath(p, origin: rect.origin, evenOdd: false, brush: placed, alpha: 1, stroke: nil)
                return
            }
            let end = beginClipPath(p, origin: rect.origin, difference: false)
            addPath(p, origin: rect.origin, evenOdd: false, brush: placed, alpha: 1, stroke: width * 2)
            end()
        } else {
            let radii = shape.radii(for: rect.size, layoutDirection)
            if stroke > 0, stroke * 2 > min(rect.width, rect.height) { addRect(rect, brush: brush, radii: radii); return }
            // Corners smaller than half the stroke stay round outside, with a square inside.
            if stroke > 0, radii.min() == radii.max(), radii.x > 0, CGFloat(radii.x) < stroke / 2 {
                let inner = CGMutablePath(); inner.addRect(rect.insetBy(dx: stroke, dy: stroke))
                let end = beginClipPath(inner, origin: .zero, difference: true)
                addRect(rect, brush: brush, radii: radii)
                end()
                return
            }
            addRect(rect, brush: brush, radii: radii, stroke: stroke)
        }
    }
    func putPath(_ p: CGPath, _ dx: CGFloat, _ dy: CGFloat) {
        let at = words.count; put(Int32(0))
        func pt(_ q: CGPoint) { put((q.x + dx) * scale); put((q.y + dy) * scale) }
        var skip = 0
        for (i, v) in p.verbs.enumerated() {
            if skip > 0 { skip -= 1; continue }
            if !p.rounds.isEmpty, let r = p.rounds[i] {
                put(Int32(5)); pt(CGPoint(x: r.rect.minX, y: r.rect.minY)); pt(CGPoint(x: r.rect.maxX, y: r.rect.maxY))
                for c in r.radii { put(c * scale) }
                skip = r.count - 1; continue
            }
            switch v {
            case .move(let a): put(Int32(0)); pt(a)
            case .line(let a): put(Int32(1)); pt(a)
            case let .quad(a, b): put(Int32(2)); pt(a); pt(b)
            case let .cubic(a, b, c): put(Int32(3)); pt(a); pt(b); pt(c)
            case .close: put(Int32(4))
            }
        }
        words[at] = Int32(words.count - at - 1)
    }
    /// `stroke`: its width as it is, as AndroidPaint gives it on: 0 is Skia's hairline.
    func addPath(_ p: CGPath, origin: CGPoint, evenOdd: Bool, brush: Brush, alpha: Float, stroke: CGFloat?, cap: Int32 = 0) {
        if brush.needsLayer {       // the brush's places count from `origin`
            let out = max(stroke ?? 0, 1 / scale) * 2, was = alphaMultiplier, saved = transform, bounds = p.boundingBox
            alphaMultiplier *= alpha
            transform = CGAffineTransform(translationX: origin.x, y: origin.y).concatenating(saved)
            drawLayered(brush.placed(in: bounds), bounds: bounds.insetBy(dx: -out, dy: -out)) {
                addPath(p, origin: .zero, evenOdd: evenOdd, brush: $0, alpha: 1, stroke: stroke, cap: cap)
            }
            transform = saved
            alphaMultiplier = was
            return
        }
        with { dx, dy in
            if brush.kind != .solid { putGradient(brush, p.boundingBox, 0, 0) }
            putWide(brush, alpha); put(Op.path); put(paintColor(brush, alpha)); put((stroke.map { max($0, 0) } ?? -1) * scale)
            put(evenOdd ? 1 : Int32(0)); put(cap)
            // The canvas moves, not the points, as in Compose: rounding them would make Skia draw some edges differently.
            put((origin.x + dx) * scale); put((origin.y + dy) * scale); putPath(p, 0, 0)
        }
    }
    /// How the next strokes join and what bends them (AndroidPaint's strokeJoin, strokeMiterLimit, pathEffect), when it isn't the usual.
    func putStroke(_ style: DrawStyle) {
        guard case .styled(let s) = style, s.hasExtras else { return }
        put(Op.stroke); let at = words.count; put(Int32(0))
        put(s.join == .round ? 1 : s.join == .bevel ? 2 : Int32(0)); put(s.miter)
        if let e = s.pathEffect { putPathEffect(e) }
        words[at] = Int32(words.count - at - 1)
    }
    func endStroke(_ style: DrawStyle) {
        guard case .styled(let s) = style, s.hasExtras else { return }
        put(Op.stroke); put(Int32(0)); drain()
    }
    private func putPathEffect(_ e: PathEffect) {
        switch e {
        case let .dash(intervals, phase): put(Int32(1)); put(Int32(intervals.count)); put(phase * scale); for v in intervals { put(v * scale) }
        case let .corner(radius): put(Int32(2)); put(radius * scale)
        case let .chain(outer, inner): put(Int32(3)); putPathEffect(outer); putPathEffect(inner)
        case let .stamped(shape, advance, phase, style):
            put(Int32(4)); put(advance * scale); put(phase * scale); put(style == .translate ? 0 : style == .rotate ? 1 : Int32(2)); putPath(shape.path.cgPath, 0, 0)
        }
    }
    func addArc(_ r: CGRect, start: CGFloat, sweep: CGFloat, useCenter: Bool, brush: Brush, alpha: Float, stroke: CGFloat?, cap: Int32) {
        with { dx, dy in
            putGradient(brush, r, dx, dy)
            putWide(brush, alpha); put(Op.arc); put(paintColor(brush, alpha)); put((stroke.map { max($0, 0) } ?? -1) * scale); put(cap); put(useCenter ? 1 : Int32(0))
            put((r.minX + dx) * scale); put((r.minY + dy) * scale); put((r.maxX + dx) * scale); put((r.maxY + dy) * scale); put(start); put(sweep)
        }
    }
    /// Canvas.concat with perspective: a save that holds the clip and everything up to here, then the matrix (about `o`, the
    /// canvas's corner). What follows counts from there, until the returned closure runs.
    func beginProjected(_ m: Matrix, at o: CGPoint) -> (() -> Void)? {
        let was = (transform, clip), t = transform
        put(Op.project)
        put(clip.z >= clip.x ? 1 : Int32(0))
        for v in [clip.x, clip.y, clip.z, clip.w] { put(CGFloat(v) * scale) }
        let at = CGPoint(x: o.x, y: o.y).applying(t)
        put(t.a); put(t.b); put(t.c); put(t.d); put(at.x * scale); put(at.y * scale)
        // android.graphics.Matrix's nine values, in pixels (AndroidMatrixConversions' setFrom).
        for v in [m[0, 0], m[1, 0], m[3, 0] * Float(scale), m[0, 1], m[1, 1], m[3, 1] * Float(scale),
                  m[0, 3] / Float(scale), m[1, 3] / Float(scale), m[3, 3]] { put(Int32(bitPattern: v.bitPattern)) }
        put(-o.x * scale); put(-o.y * scale)
        transform = .identity; clip = Recorder.noClip; open += 1
        return { [self] in put(Op.restore); open -= 1; (transform, clip) = was; drain() }
    }
    func setZ(_ on: Bool) {
        #if os(Linux)
        // Skia's player keeps no order of its own, so it is made here (ViewGroup's between enableZ and disableZ).
        if on { if raised == nil { raised = [] } } else { endZ() }
        #endif
        put(Op.z); put(on ? 1 : Int32(0)); drain()
    }
    #if os(Linux)
    /// Between `enableZ` and `disableZ`: the layers with an elevation, held back until the rest of the section is drawn.
    private var raised: [(CGFloat, [Int32])]?
    /// The held layers, the lowest first and then as they were drawn, so each casts its shadow on those below.
    func endZ() {
        guard let held = raised else { return }
        raised = nil
        for layer in held.enumerated().sorted(by: { ($0.element.0, $0.offset) < ($1.element.0, $1.offset) }) { words += layer.element.1 }
        drain()
    }
    #endif
    private func putLayer(_ l: RenderNode) {
        #if os(Linux)
        // Read here, so that a changed elevation records this layer, and its order, again.
        if raised != nil, case let elevation = l.resolvedProps().shadowElevation, elevation > 0 {
            let start = words.count
            open += 1       // nothing goes to a bitmap's sink from in between
            with(foldsTranslation: false) { _, _ in put(Op.layer); put(l.id) }
            open -= 1
            raised?.append((elevation, Array(words[start...])))
            words.removeSubrange(start...)
            return
        }
        #endif
        with(foldsTranslation: false) { _, _ in put(Op.layer); put(l.id) }
    }
    func beginClipPath(_ p: CGPath, origin: CGPoint, difference: Bool) -> () -> Void {
        put(Op.clipPath); put(difference ? 1 : Int32(0))
        var t = CGAffineTransform(translationX: origin.x, y: origin.y).concatenating(transform)
        putPath(p.copy(using: &t)!, 0, 0)
        open += 1
        return { [self] in put(Op.restore); open -= 1; drain() }
    }
    func beginLayer(alpha: CGFloat, blendMode: BlendMode = .srcOver) -> () -> Void {
        put(Op.saveLayer); put(alpha); put(blendMode == .srcOver ? -1 : Int32(BlendMode.allCases.firstIndex(of: blendMode)!)); open += 1
        return { [self] in put(Op.restore); open -= 1; drain() }
    }
    func maskBlur(_ radius: CGFloat, shrink: CGFloat = 0, _ draw: () -> Void) {
        guard radius > 0 || shrink > 0 else { draw(); return }
        open += 1
        put(Op.maskBlur); put(radius * scale); put(shrink * scale)
        draw()
        put(Op.maskBlur); put(CGFloat(0)); put(CGFloat(0))
        open -= 1; drain()
    }
    /// A layer has its place in its own node, so a translation around it can't be folded into coordinates.
    func addLayer(_ l: RenderNode) {
        let was = transform; transform = base.inverted().concatenating(was); defer { transform = was }
        children.append(l); putLayer(l)
    }

    /// How drawing coordinates map to the layer being recorded, apart from the transforms of the drawing itself.
    private var base = CGAffineTransform.identity
    /// What is drawn until the returned closure runs goes into `to`, whose top left is `at`.
    func beginRecording(into to: RenderNode, at o: CGPoint, size: CGSize) -> (() -> Void)? {
        guard let owner = layer else { return nil }
        let was = (transform, base, clip, alphaMultiplier, colorFilter, blendMode, isAntiAlias, vibrancy), outer = (words, children)
        to.record(in: owner, at: CGPoint(x: o.x + base.tx, y: o.y + base.ty), size: size, node: node)
        words = []; children = []
        base = CGAffineTransform(translationX: -o.x, y: -o.y); transform = base
        clip = Recorder.noClip; alphaMultiplier = 1; colorFilter = nil; blendMode = .srcOver; isAntiAlias = true; vibrancy = 0
        layer = to
        return { [self] in
            to.recorded(words, children)
            (words, children) = outer; layer = owner
            (transform, base, clip, alphaMultiplier, colorFilter, blendMode, isAntiAlias, vibrancy) = was
        }
    }
    func addRecorded(_ l: RenderNode, at o: CGPoint) {
        let was = transform; transform = CGAffineTransform(translationX: o.x, y: o.y).concatenating(was); defer { transform = was }
        children.append(l); putLayer(l)
    }
    /// `paint`: the whole style's brush and draw style. `area`: what its gradient spans, when `l` is one paragraph of a longer text.
    func addTextLayout(_ l: TextLayoutResult, origin: CGPoint, color: Color, alpha: Float = 1, clipSize: CGSize? = nil,
                       paint: TextPaint = TextPaint(), area: CGRect? = nil) {
        guard let h = l.rendered else { return }
        let area = area ?? CGRect(origin: .zero, size: l.paragraphSize)
        if !h.parts.isEmpty {
            for p in h.parts {
                addTextLayout(p.result, origin: CGPoint(x: origin.x, y: origin.y + p.top), color: color, alpha: alpha, paint: paint,
                              area: area.offsetBy(dx: 0, dy: -p.top))
            }
            return
        }
        DrawScope.drawBullets(l, self, origin: origin, color: color, alpha: alpha)
        // A composite brush is no one android.graphics.Shader: it is painted into a layer that the letters then cut.
        if let brush = paint.brush, case let placed = brush.placed(in: area.offsetBy(dx: origin.x, dy: origin.y)), placed.needsLayer {
            var plain = paint
            plain.brush = nil
            let was = alphaMultiplier
            alphaMultiplier *= Float(paint.alpha ?? 1) * alpha
            drawLayered(placed, bounds: area.offsetBy(dx: origin.x, dy: origin.y)) {
                addTextLayout(l, origin: origin, color: $0.start, alpha: 1, paint: plain, area: area)
            }
            alphaMultiplier = was
            return
        }
        // The spans' runtime shaders, with their uniforms of now: ShaderBrushSpan finds them by number while the text is drawn.
        for brush in h.shaders {
            if let s = brush.shader, s.runs { putShader(s, apply: false, from: .zero, local: brush.extra?.transform, by: area.origin) }
        }
        with { dx, dy in
            var fill = argb(l.spans.first?.color ?? color, alpha)
            // AndroidTextPaint.setBrush and setDrawStyle: the shader and stroke of the text that follows. Its places count
            // from the text's own corner.
            let style = paint.drawStyle ?? .fill, styled = paint.brush != nil || style != .fill
            if styled {
                if let brush = paint.brush {
                    let placed = brush.placed(in: area)
                    putGradient(placed, area, 0, 0)
                    // Black keeps only its alpha: the stops carry the colours and what the layer fades them by.
                    fill = Int32(bitPattern: Color(0, 0, 0, placed.shader?.runs == false ? 0 : Float(paint.alpha ?? 1) * alpha).toArgb())
                }
                putStroke(style)
                var cap: Int32 = 0
                if let st = style.strokeStyle { cap = st.cap == .round ? 1 : st.cap == .square ? 2 : 0 }
                put(Op.textStyle); put((style.strokeStyle.map { max($0.width, 0) * scale }) ?? -1); put(cap)
            }
            put(Op.text); put(h.id); put(((origin.x + dx) * scale).rounded()); put(((origin.y + dy) * scale).rounded())
            put(fill)
            if styled { endStroke(style) }
        }
    }
    func addText(_ string: String, origin: CGPoint, role: FontRole, size: CGFloat, color: Color) {
        let l = TextLayouter.shared.layout(TextLayoutInput(text: AnnotatedString(string), style: TextStyle(size: size, role: role),
            maxLines: 1, softWrap: false, constraints: Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity)))
        kept.append(l); addTextLayout(l, origin: origin, color: color)
    }
    var kept: [TextLayoutResult] = []
    func addRipple(_ id: Int32, at o: CGPoint, _ size: SIMD2<Int32>, radius: Int32, color: Int32) {
        with { dx, dy in put(Op.ripple); put(id); put(size.x); put(size.y); put(radius); put(color); put((o.x + dx) * scale); put((o.y + dy) * scale) }
    }
    /// A picture `size` pixels large, drawn by `content` only when Kotlin doesn't have it. `tint` replaces its colours.
    func addPicture(_ p: Picture, at o: CGPoint, _ size: SIMD2<Int32>, alpha: CGFloat, tint: Color?, _ content: () -> Void) {
        with { dx, dy in
            put(Op.picture); put(p.id); put(size.x); put(size.y); put(p.alphaOnly ? 1 : Int32(0)); put(((o.x + dx) * scale)); put((o.y + dy) * scale)
            put(alpha * CGFloat(alphaMultiplier)); put(tint == nil ? Int32(0) : 1); put(Int32(bitPattern: tint?.toArgb() ?? 0))
            let outer = (words, transform, clip, alphaMultiplier, colorFilter, blendMode, isAntiAlias)
            open += 1; defer { open -= 1 }
            words = []; transform = CGAffineTransform(translationX: -o.x, y: -o.y); clip = Recorder.noClip; alphaMultiplier = 1; colorFilter = nil; blendMode = .srcOver; isAntiAlias = true
            content()
            let inner = words
            (words, transform, clip, alphaMultiplier, colorFilter, blendMode, isAntiAlias) = outer
            put(Int32(inner.count)); words += inner
        }
    }
    /// `src` in the picture's pixels, `dst` in points.
    func addImage(_ image: ImageBitmap, src: CGRect, dst: CGRect, alpha: Float, colorFilter f: ColorFilter?, nearest: Bool) {
        guard src.width > 0, src.height > 0, dst.width > 0, dst.height > 0 else { return }
        with { dx, dy in
            put(Op.image); put(image.id)
            for v in [src.minX, src.minY, src.maxX, src.maxY] { put(Int32(v.rounded())) }
            // Whole pixels stay whole on their way through points.
            for v in [(dst.minX + dx) * scale, (dst.minY + dy) * scale, (dst.maxX + dx) * scale, (dst.maxY + dy) * scale] { let r = v.rounded(); put(abs(v - r) < 0.002 ? r : v) }
            put(CGFloat(alpha * alphaMultiplier)); put(nearest ? 1 : Int32(0))
            let filter = f?.inside(colorFilter) ?? colorFilter
            if let filter, let t = filter.tint {
                put(Int32(1)); put(Int32(2)); put(Int32(bitPattern: t.toArgb())); put(Int32(BlendMode.allCases.firstIndex(of: filter.blendMode)!))
            } else if let filter {
                put(Int32(2)); put(Int32(20)); for v in filter.matrix.values { put(CGFloat(v)) }
            } else { put(Int32(0)); put(Int32(0)) }
        }
    }
    func addNativeView(_ id: Int32, _ r: CGRect) { put(Op.view); put(id); put(r.minX * scale); put(r.minY * scale) }
}

/// A bitmap on Kotlin's side, kept as long as this is.
final class Picture {
    private static var next: Int32 = 1
    let id: Int32, alphaOnly: Bool
    init(alphaOnly: Bool) { self.alphaOnly = alphaOnly; id = Picture.next; Picture.next += 1 }
    deinit { Freed.lock.lock(); Freed.pictures.append(id); Freed.lock.unlock() }
}

/// Walks the layer tree: records dirty layers and writes changed properties. Nothing else reaches Kotlin.
final class FrameWriter {
    var out: [Int32] = []
    var recorded = 0, propsWritten = 0
    /// How many layers the last frame looked at.
    private(set) var visited = 0
    private var scale: CGFloat = 0
    let observer: OwnerObserver, atlas: GlyphAtlas
    init(observer: OwnerObserver, atlas: GlyphAtlas) { self.observer = observer; self.atlas = atlas }

    func build(roots: [RenderNode], scale: CGFloat) {
        out.removeAll(keepingCapacity: true); recorded = 0; propsWritten = 0; visited = 0
        // Everything is written in pixels.
        let all = scale != self.scale
        self.scale = scale
        for r in roots { visit(r, parentOrigin: .zero, scale: scale, all: all) }
        // Recorded, but drawn nowhere: it may still be read.
        let waiting = RenderNode.waiting; RenderNode.waiting = []
        for l in waiting { if let l = l.value, l.pending != nil { visit(l, parentOrigin: .zero, scale: scale, all: all) } }
        Freed.lock.lock(); defer { Freed.lock.unlock() }
        for id in Freed.layers { out.append(Op.freeLayer); out.append(id) }
        for id in Freed.texts { out.append(Op.freeText); out.append(id) }
        for id in Freed.pictures { out.append(Op.freePicture); out.append(id) }
        for id in Freed.edges { out.append(Op.freeEdges); out.append(id) }
        for id in Freed.shaders { out.append(Op.freeShader); out.append(id) }
        Freed.shaders.removeAll(keepingCapacity: true)
        for id in Freed.meshes { out.append(Op.freeMesh); out.append(id) }
        Freed.meshes.removeAll(keepingCapacity: true)
        Freed.edges.removeAll(keepingCapacity: true); Freed.layers.removeAll(keepingCapacity: true); Freed.pictures.removeAll(keepingCapacity: true); Freed.texts.removeAll(keepingCapacity: true)
    }
    /// Layers recorded or changed in this frame, while something votes for a frame rate.
    var changed: [RenderNode] = []
    #if os(Linux)
    /// For tests: the layers a frame would pass by although they have something to write. It changes nothing.
    func passedBy(_ roots: [RenderNode]) -> [Int32] {
        var found: [Int32] = [], seen = Set<Int32>()
        for r in roots { passedBy(r, in: nil, &found, &seen) }
        return found
    }
    private func passedBy(_ l: RenderNode, in parent: RenderNode?, _ found: inout [Int32], _ seen: inout Set<Int32>) {
        guard seen.insert(l.id).inserted else { return }
        if l.touched || l.always {
            // It has its turn only if the ones above it have theirs.
            if let parent, !parent.touched, !parent.always { found.append(l.id) }
        } else {
            let origin = parent?.bounds.origin ?? .zero
            func px(_ v: CGFloat) -> Int32 { Int32(bitPattern: Float((v * scale).rounded()).bitPattern) }
            let place = SIMD4(px(l.bounds.minX - origin.x), px(l.bounds.minY - origin.y), px(l.bounds.width), px(l.bounds.height))
            // Below one that moved the places are written with it.
            let moved = parent.map { $0.bounds.origin != $0.writtenOrigin } ?? false
            if l.resolved == nil || l.pending != nil || l.isDirty && l.node != nil || !moved && place != l.sent { found.append(l.id) }
        }
        for c in l.children { passedBy(c, in: l, &found, &seen) }
    }
    #endif
    /// `all`: the layers inside have their turn whether they changed or not.
    private func visit(_ l: RenderNode, parentOrigin: CGPoint, scale s: CGFloat, all: Bool) {
        l.followSource()
        l.beginVisit(); visited += 1
        let before = recorded + propsWritten
        var redrawn = false
        let b = l.bounds, parentOrigin = l.isRecorded ? b.origin : parentOrigin       // a GraphicsLayer is placed where it is drawn
        @inline(__always) func f(_ v: CGFloat) -> Int32 { Int32(bitPattern: Float(v).bitPattern) }
        @inline(__always) func px(_ v: CGFloat) -> Int32 { f((v * s).rounded()) }
        let rect = SIMD4(px(b.minX - parentOrigin.x), px(b.minY - parentOrigin.y), px(b.width), px(b.height))
        if l.resolved == nil || rect != l.sent {
            let p: GraphicsLayerScope
            var free: Path?
            func freeOutline(_ p: GraphicsLayerScope) -> Path? {
                guard p.clip || p.shadowElevation > 0,
                      let path = p.shape.genericPath(size: b.size, layoutDirection: l.node?.layoutDirection ?? .ltr) else { return nil }
                return Path(path)
            }
            if let r = l.resolved { p = r; free = freeOutline(r) } else {
                // A shape on the move is read here too, so that each step reaches the layer; so is a generic
                // shape, whose builder may read state (a carousel's mask).
                var still = l.propsBlock == nil && !l.props.shape.isMorphing
                if l.props.shape.isFreeForm { still = false }
                if still { p = l.props } else {
                    p = observer.layerProps(l) { let q = l.resolvedProps(); if q.shape.isMorphing { _ = q.shape.radii(for: b.size) }; free = freeOutline(q); return q }
                }
                l.resolved = p
            }
            l.sent = rect
            var depth: [Int32] = [f(p.rotationX), f(p.rotationY), f(p.cameraDistance), p.compositingStrategy == .offscreen ? 1 : p.compositingStrategy == .modulateAlpha ? 2 : 0,
                                  p.blendMode == .srcOver ? -1 : Int32(BlendMode.allCases.firstIndex(of: p.blendMode)!),
                                  px(p.outsets.left), px(p.outsets.top), px(p.outsets.right), px(p.outsets.bottom)]
            if let filter = p.colorFilter, let t = filter.tint {
                depth += [1, 2, Int32(bitPattern: t.toArgb()), Int32(BlendMode.allCases.firstIndex(of: filter.blendMode)!)]
            } else if let filter = p.colorFilter {
                depth += [2, 20] + filter.matrix.values.map { Int32(bitPattern: $0.bitPattern) }
            } else { depth += [0, 0] }
            if depth != l.sentDepth {
                l.sentDepth = depth
                out.append(Op.depth); out.append(l.id); out += depth
            }
            // A free-form outline goes ahead of the layer it is for.
            if let free {
                let r = Recorder(atlas: atlas, scale: s)
                r.putPath(free.cgPath, 0, 0)
                out.append(Op.outline); out += r.words
            }
            out.append(Op.props); out.append(l.id)
            out.append(rect.x); out.append(rect.y); out.append(rect.z); out.append(rect.w)
            out.append(f(p.translationX * s)); out.append(f(p.translationY * s)); out.append(f(p.scaleX)); out.append(f(p.scaleY)); out.append(f(p.rotationZ))
            out.append(f(b.width * p.transformOrigin.pivotFractionX * s)); out.append(f(b.height * p.transformOrigin.pivotFractionY * s))
            out.append(f(p.alpha))
            if p.clip, p.outlineRect != nil { out.append(f(-4)) } else if let v = p.scrollClipVertical { out.append(f(v ? -2 : -3)) } else { out.append(f(!p.clip ? -1 : free != nil ? 1 : p.shape.radii(for: b.size).max() == 0 && p.shape.radii(for: b.size).min() == 0 ? 0 : 1)) }
            out.append(f(p.shadowElevation * s))
            // The outline: what a shadow falls from, clipped or not.
            let corners = p.clip || p.shadowElevation > 0 ? p.shape.radii(for: b.size, l.node?.layoutDirection ?? .ltr) : .zero
            if p.clip, let o = p.outlineRect {          // -4: the four values are the clip rectangle
                for v in [o.minX, o.minY, o.maxX, o.maxY] { out.append(f((v * s).rounded())) }
            } else {
                for i in 0..<4 { out.append(f(free != nil ? .nan : CGFloat(corners[i]) * s)) }
            }
            out.append(Int32(bitPattern: p.ambientShadowColor.toArgb())); out.append(Int32(bitPattern: p.spotShadowColor.toArgb()))
            // A runtime shader's uniforms change inside the same effect.
            let shaderVersion = p.renderEffect?.shaderVersion
            if p.renderEffect != l.sentEffect || shaderVersion != l.sentShaderVersion {
                l.sentEffect = p.renderEffect; l.sentShaderVersion = shaderVersion
                let r = Recorder(atlas: atlas, scale: s); r.putEffect(p.renderEffect)
                out.append(Op.effect); out.append(l.id); out.append(Int32(r.words.count)); out += r.words
            }
            propsWritten += 1
        }
        if let words = l.pending {
            l.pending = nil; recorded += 1; redrawn = true
            out.append(Op.record); out.append(l.id); out.append(Int32(words.count)); out += words
        }
        if l.isDirty, let node = l.node {
            let r = Recorder(atlas: atlas, scale: s)
            r.node = node; r.layer = l; r.layerOrigin = b.origin
            observer.draw(l) {
                node.recordLayer(l, into: r, RecordContext(observer: observer, layer: l))
                #if os(Linux)
                r.endZ()        // a section left open ends with the recording
                #endif
            }
            l.isDirty = false; l.children = r.children; l.words = []; recorded += 1; redrawn = true
            out.append(Op.record); out.append(l.id); out.append(Int32(r.words.count)); out += r.words
        }
        if !FrameRateVotes.nodes.isEmpty, recorded + propsWritten != before { changed.append(l) }
        // Their places are written from this one's.
        let each = all || redrawn || b.origin != l.writtenOrigin
        l.writtenOrigin = b.origin
        for c in l.children {
            if redrawn { c.drawn(in: l) }
            if each || c.touched || c.always { visit(c, parentOrigin: b.origin, scale: s, all: all) }
        }
        l.endVisit()
    }
}

extension Recorder {
    /// A gradient after its length; 0 for none.
    package func putBrush(_ b: Brush?, _ size: CGSize) {
        guard let b else { put(Int32(0)); return }
        let at = words.count; put(Int32(0))
        putBrushShader(b, size)
        words[at] = Int32(words.count - at - 1)
    }
    /// A layer's own effect, innermost part first.
    func putEffect(_ e: RenderEffect?) {
        for e in e?.flattened ?? [] {
            switch e {
            case let .blur(x, y, edge): put(Int32(0)); put(x * scale); put(y * scale); put(Int32(edge.rawValue))
            case let .offset(x, y): put(Int32(1)); put(x * scale); put(y * scale)
            case .colorFilter(let f): put(Int32(2)); for v in f.matrix.values { put(CGFloat(v)) }
            case .progressiveBlur(let p):
                // ProgressiveBlurEffectV33.android.kt: kind, its length, decal, size, largest radius, the mask.
                guard let m = p.mask else { break }
                put(Int32(3)); let at = words.count; put(Int32(0))
                var kind: Int32 = 0
                if case .radial = m.source { kind = 2 } else if case .brush = m.source { kind = 3 } else if !m.twoPoint { kind = 1 }
                put(kind); put(p.isDecal ? 1 : Int32(0)); put(p.size.width * scale); put(p.size.height * scale); put(min(m.maxRadius * scale, 150))
                switch m.source {
                case let .linear(a, b):
                    put(a.x * scale); put(a.y * scale); put(b.x * scale); put(b.y * scale)
                    if m.twoPoint { put(CGFloat(m.intensities[0])); put(CGFloat(m.intensities[1])) }
                case let .radial(c, r): put(c.x * scale); put(c.y * scale); put(r * scale)
                case .brush(let b):
                    // The whole radius everywhere where there is no shader: one without AGSL, or two brushes in one.
                    let before = words.count
                    if b.shader.map(\.runs) != false { putBrush(b, p.size) }
                    // Nothing but the length, if anything: no shader.
                    if words.count <= before + 1 { words.removeSubrange(before...); putBrush(.solid(Color(1, 1, 1)), p.size) }
                }
                if kind == 1 || kind == 2 {
                    for v in m.intensities { put(CGFloat(v)) }
                    for v in m.positions { put(CGFloat(v)) }
                }
                words[at] = Int32(words.count - at - 1)
            case let .shader(s, name):
                // RenderEffect.createRuntimeShaderEffect. One without AGSL changes nothing.
                guard s.runs else { s.explain(); break }
                put(Int32(4)); let at = words.count; put(Int32(0))
                putString(name); putShader(s, apply: false, from: .zero, local: nil, by: .zero)
                words[at] = Int32(words.count - at - 1)
            case .chain: break
            }
        }
    }
}
#endif
