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

// MARK: - Shapes

/// Compose's Shape for clip/background/border/shadow. Rectangles, rounded, cut and continuous corners
/// are rendered analytically (SDF), so any size is crisp; `GenericShape` outlines are path masks.
public struct Shape: Equatable {
    package enum Kind: Equatable {
        case rectangle
        case rounded(topStart: CGFloat, topEnd: CGFloat, bottomEnd: CGFloat, bottomStart: CGFloat, percent: Bool, absolute: Bool)
        case cut(topStart: CGFloat, topEnd: CGFloat, bottomEnd: CGFloat, bottomStart: CGFloat, percent: Bool, absolute: Bool)
        case circle
        /// iOS continuous corners (`cornerCurve = .continuous`).
        case continuous(radius: CGFloat, percent: Bool)
        case generic(GenericOutline)
        /// An app's own `CustomShape`.
        case custom(CustomOutline)
        /// Continuous corners concentric with the container's (Concentric.swift). `radii` (tl, tr, br, bl; physical) are
        /// nil until the drawing node resolves them.
        case concentric(minimum: CGFloat, radii: SIMD4<Float>?)
        /// Rounded or cut corners each with its own CornerSize (topStart, topEnd, bottomEnd, bottomStart).
        case sized([CornerSize], cut: Bool, absolute: Bool)
        /// Continuous corners of different radii (tl, tr, br, bl).
        case continuousCorners(SIMD4<Float>)
        #if os(Android) || os(Linux)
        /// On its way from one shape to another (material3's AnimatedShape). Read while drawing, so nothing recomposes.
        case morphing(ShapeMorph)
        #endif
    }
    package let kind: Kind
    package init(kind: Kind) { self.kind = kind }

    /// Compose's CircleShape is RoundedCornerShape(50 percent): the two are equal.
    public static func == (a: Shape, b: Shape) -> Bool {
        if a.kind == b.kind || (a.isHalfRounded && b.isHalfRounded) { return true }
        // One made by `copy` or from `CornerSize`s: by its four corners, as Compose compares them.
        guard a.isSized || b.isSized, let x = a.corners, let y = b.corners else { return false }
        return x.cut == y.cut && x.absolute == y.absolute && x.sizes == y.sizes
    }
    private var isSized: Bool { if case .sized = kind { true } else { false } }
    private var isHalfRounded: Bool {
        switch kind {
        case .circle: return true
        case let .rounded(ts, te, be, bs, percent, _): return percent && ts == 50 && te == 50 && be == 50 && bs == 50
        default: return false
        }
    }

    public static let rectangle = Shape(kind: .rectangle)
    public static let circle = Shape(kind: .circle)

    /// Radii in points.
    public static func rounded(_ r: CGFloat) -> Shape { rounded(topStart: r, topEnd: r, bottomEnd: r, bottomStart: r) }
    public static func rounded(topStart: CGFloat = 0, topEnd: CGFloat = 0, bottomEnd: CGFloat = 0, bottomStart: CGFloat = 0) -> Shape {
        Shape(kind: .rounded(topStart: topStart, topEnd: topEnd, bottomEnd: bottomEnd, bottomStart: bottomStart, percent: false, absolute: false))
    }
    /// Radius as a percentage of the shorter side (RoundedCornerShape(percent)).
    public static func rounded(percent: CGFloat) -> Shape {
        Shape(kind: .rounded(topStart: percent, topEnd: percent, bottomEnd: percent, bottomStart: percent, percent: true, absolute: false))
    }
    /// iOS continuous (squircle) corners, as `UIView.layer.cornerCurve = .continuous`.
    public static func continuous(_ radius: CGFloat) -> Shape { Shape(kind: .continuous(radius: radius, percent: false)) }
    public static func continuous(percent: CGFloat) -> Shape { Shape(kind: .continuous(radius: percent, percent: true)) }

    /// Corner radii (tl, tr, br, bl) in points for a given size; circle = half the short side. Cut corners
    /// are negative. Start/end corners swap in RTL unless the shape is absolute.
    package func radii(for size: CGSize, _ layoutDirection: LayoutDirection = .ltr) -> SIMD4<Float> {
        let half = Float(min(size.width, size.height) / 2)
        func corners(_ ts: CGFloat, _ te: CGFloat, _ be: CGFloat, _ bs: CGFloat, _ percent: Bool, _ absolute: Bool) -> SIMD4<Float> {
            let scale: CGFloat = percent ? min(size.width, size.height) / 100 : 1
            // As CornerBasedShape: only a side whose two corners don't fit together is scaled down.
            var v = simd_max(SIMD4(Float(ts * scale), Float(te * scale), Float(be * scale), Float(bs * scale)), .zero)
            if v.x + v.w > half * 2 { let f = half * 2 / (v.x + v.w); v.x *= f; v.w *= f }
            if v.y + v.z > half * 2 { let f = half * 2 / (v.y + v.z); v.y *= f; v.z *= f }
            if layoutDirection == .rtl && !absolute { v = SIMD4(v.y, v.x, v.w, v.z) }
            return v
        }
        switch kind {
        #if os(Android) || os(Linux)
        case .morphing(let m): return m.radii(for: size, layoutDirection)
        #endif
        case .rectangle, .generic: return .zero
        case .custom(let c): return c.radii(c.outline(size, layoutDirection), size) ?? .zero
        case .circle: return SIMD4(repeating: half)
        case let .rounded(ts, te, be, bs, percent, absolute): return corners(ts, te, be, bs, percent, absolute)
        case let .cut(ts, te, be, bs, percent, absolute): return -corners(ts, te, be, bs, percent, absolute)
        case let .sized(c, cut, absolute):
            let density = PixelGrid.scale, px = CGSize(width: size.width * density, height: size.height * density)
            let v = c.map { $0.toPx(shapeSize: px, density: density) / density }
            return (cut ? -1 : 1) * corners(v[0], v[1], v[2], v[3], false, absolute)
        case let .continuous(r, percent):
            let v = Float(percent ? r * min(size.width, size.height) / 100 : r)
            return SIMD4(repeating: min(max(v, 0), half))
        case let .continuousCorners(r): return simd_clamp(r, .zero, SIMD4(repeating: half))
        case let .concentric(minimum, radii):
            return simd_clamp(radii ?? SIMD4(repeating: Float(minimum)), .zero, SIMD4(repeating: half))
        }
    }

    /// May need a path: its outline is only known for a size.
    package var isFreeForm: Bool {
        switch kind {
        case .generic, .custom: return true
        default: return false
        }
    }

    /// 1 for continuous corners (shader corner style), else 0.
    package var cornerStyle: Float {
        switch kind {
        case .continuous, .concentric, .continuousCorners: return 1
        default: return 0
        }
    }

    /// Outline path for generic shapes (nil when the SDF draws the shape).
    func genericPath(size: CGSize, layoutDirection: LayoutDirection) -> CGPath? { freeOutline(size: size, layoutDirection: layoutDirection)?.cgPath }

    func freeOutline(size: CGSize, layoutDirection: LayoutDirection) -> Path? {
        if case .custom(let c) = kind {
            // A rectangle or circular corners that fill the bounds are drawn as the built-in shapes are.
            let o = c.outline(size, layoutDirection)
            if c.radii(o, size) != nil { return nil }
            if case .generic(let p) = o { return p }
            if case .rounded(_, _, _, _, _, let oval?) = o { return oval.path }
            let p = Path(); p.addOutline(o)
            return p
        }
        guard case .generic(let g) = kind else { return nil }
        let p = Path()
        g.builder(p, size, layoutDirection)
        if !p.cgPath.isEmpty { p.close() }        // GenericShape.createOutline closes it
        return p
    }

    /// BorderLogic.kt's ring of a round rect with oval corners: it without one `width` smaller, its radii smaller by as much.
    /// Filled even-odd. The whole round rect when `width` leaves nothing inside.
    static func ovalBorder(_ r: RoundRect, _ width: CGFloat) -> CGPath {
        let p = Path()
        p.addRoundRect(r)
        if width * 2 < min(r.width, r.height) {
            func shrink(_ c: CornerRadius) -> CornerRadius { CornerRadius(max(0, c.x - width), max(0, c.y - width)) }
            p.addRoundRect(RoundRect(left: r.left + width, top: r.top + width, right: r.right - width, bottom: r.bottom - width,
                                     topLeftCornerRadius: shrink(r.topLeftCornerRadius), topRightCornerRadius: shrink(r.topRightCornerRadius),
                                     bottomRightCornerRadius: shrink(r.bottomRightCornerRadius), bottomLeftCornerRadius: shrink(r.bottomLeftCornerRadius)))
        }
        return p.cgPath
    }

    /// Compose's `Shape.createOutline(size, layoutDirection, density)`.
    public func createOutline(size: CGSize, layoutDirection: LayoutDirection = .ltr) -> Outline {
        switch kind {
        case .rectangle: return .rectangle(CGRect(origin: .zero, size: size))
        case .custom(let c): return c.outline(size, layoutDirection)
        case .generic:
            let p = Path(); if case .generic(let g) = kind { g.builder(p, size, layoutDirection) }
            if !p.cgPath.isEmpty { p.close() }
            return .generic(p)
        default:
            let r = radii(for: size, layoutDirection)
            if r == .zero { return .rectangle(CGRect(origin: .zero, size: size)) }      // as CornerBasedShape
            if r.min() < 0 || cornerStyle > 0 {
                let p = Path(); p.cgPath.addPath(outlinePath(size: size, radii: r)); return .generic(p)
            }
            return .rounded(CGRect(origin: .zero, size: size), topLeft: CGFloat(r.x), topRight: CGFloat(r.y),
                            bottomRight: CGFloat(r.z), bottomLeft: CGFloat(r.w))
        }
    }

    /// Path of the SDF shapes (cut corners as chamfers; continuous approximated by UIBezierPath).
    func outlinePath(size: CGSize, radii r: SIMD4<Float>) -> CGPath {
        let rect = CGRect(origin: .zero, size: size)
        if cornerStyle > 0 && r == SIMD4(repeating: r.x) {      // unequal corners fall through to circular arcs
#if os(Android) || os(Linux)
            return CGPath(roundedRect: rect, cornerWidth: CGFloat(r.x), cornerHeight: CGFloat(r.x), transform: nil)   // UIKit corners are continuous
#else
            return UIBezierPath(roundedRect: rect, cornerRadius: CGFloat(r.x)).cgPath   // UIKit corners are continuous
#endif
        }
        let p = CGMutablePath()
        let c = [r.x, r.y, r.z, r.w].map { CGFloat(abs($0)) }
        let cut = [r.x, r.y, r.z, r.w].map { $0 < 0 }
        p.move(to: CGPoint(x: c[0], y: 0))
        p.addLine(to: CGPoint(x: size.width - c[1], y: 0))
        if cut[1] { p.addLine(to: CGPoint(x: size.width, y: c[1])) }
        else { p.addArc(tangent1End: CGPoint(x: size.width, y: 0), tangent2End: CGPoint(x: size.width, y: c[1]), radius: c[1]) }
        p.addLine(to: CGPoint(x: size.width, y: size.height - c[2]))
        if cut[2] { p.addLine(to: CGPoint(x: size.width - c[2], y: size.height)) }
        else { p.addArc(tangent1End: CGPoint(x: size.width, y: size.height), tangent2End: CGPoint(x: size.width - c[2], y: size.height), radius: c[2]) }
        p.addLine(to: CGPoint(x: c[3], y: size.height))
        if cut[3] { p.addLine(to: CGPoint(x: 0, y: size.height - c[3])) }
        else { p.addArc(tangent1End: CGPoint(x: 0, y: size.height), tangent2End: CGPoint(x: 0, y: size.height - c[3]), radius: c[3]) }
        p.addLine(to: CGPoint(x: 0, y: c[0]))
        if cut[0] { p.addLine(to: CGPoint(x: c[0], y: 0)) }
        else { p.addArc(tangent1End: .zero, tangent2End: CGPoint(x: c[0], y: 0), radius: c[0]) }
        p.closeSubpath()
        return p
    }
}

#if os(Android) || os(Linux)
/// Two shapes and how far it is from the first to the second.
extension Shape { var isMorphing: Bool { if case .morphing = kind { return true } else { return false } } }
package final class ShapeMorph: Equatable {
    package var start: Shape, target: Shape
    let progress: () -> Float
    package init(start: Shape, target: Shape, progress: @escaping () -> Float) { self.start = start; self.target = target; self.progress = progress }
    package static func == (a: ShapeMorph, b: ShapeMorph) -> Bool { a === b }
    func radii(for size: CGSize, _ d: LayoutDirection) -> SIMD4<Float> {
        let p = progress(), a = start.radii(for: size, d), b = target.radii(for: size, d)
        // Rounded and cut corners have nothing in between.
        if min(a.min(), b.min()) < 0, max(a.max(), b.max()) > 0 { return b }
        let v = a + (b - a) * p, half = Float(min(size.width, size.height) / 2)
        return simd_clamp(v, SIMD4(repeating: b.min() < 0 || a.min() < 0 ? -half : 0), SIMD4(repeating: half * 2))
    }
}
#endif

/// Compose's `Shape` as an app implements it: `createOutline` for a size. Turn it into a `Shape` with `Shape(yours)` or
/// `yours.shape`; drawing, clipping, borders and shadows then ask it. Shapes that are equal draw the same.
/// Sizes are in points, so `density` is 1.
public protocol CustomShape: Equatable {
    func createOutline(size: CGSize, layoutDirection: LayoutDirection, density: Density) -> Outline
}
public extension CustomShape {
    var shape: Shape { Shape(self) }
}
public extension Shape {
    init(_ custom: some CustomShape) { self.init(kind: .custom(CustomOutline(custom))) }
    /// The app's shape this was made of.
    var custom: (any CustomShape)? { if case .custom(let c) = kind { return c.value } else { return nil } }
}

/// A `CustomShape` of any type, compared by its own `==`.
package final class CustomOutline: Equatable {
    let value: any CustomShape
    private let same: (any CustomShape) -> Bool
    init<S: CustomShape>(_ value: S) { self.value = value; same = { ($0 as? S) == value } }
    package static func == (a: CustomOutline, b: CustomOutline) -> Bool { a === b || a.same(b.value) }
    func outline(_ size: CGSize, _ layoutDirection: LayoutDirection) -> Outline {
        value.createOutline(size: size, layoutDirection: layoutDirection, density: Density(density: 1))
    }
    /// The corners when `outline` is a rectangle, rounded or not, over the whole of `size`.
    func radii(_ outline: Outline, _ size: CGSize) -> SIMD4<Float>? {
        switch outline {
        case .rectangle(let r) where r == CGRect(origin: .zero, size: size): return .zero
        case let .rounded(r, tl, tr, br, bl, nil) where r == CGRect(origin: .zero, size: size):
            return SIMD4(Float(tl), Float(tr), Float(br), Float(bl))
        default: return nil
        }
    }
}

/// Identity box for a GenericShape builder.
package final class GenericOutline: Equatable {
    let builder: (Path, CGSize, LayoutDirection) -> Void
    init(_ b: @escaping (Path, CGSize, LayoutDirection) -> Void) { builder = b }
    package static func == (a: GenericOutline, b: GenericOutline) -> Bool { a === b }
}

/// Compose's Outline.
public enum Outline {
    case rectangle(CGRect)
    /// `oval` is set when a corner's radii differ: the four numbers are then the horizontal ones only.
    case rounded(CGRect, topLeft: CGFloat, topRight: CGFloat, bottomRight: CGFloat, bottomLeft: CGFloat, oval: Oval? = nil)
    case generic(Path)

    /// Compose's `Outline.Rounded.roundRectPath`: a round rect with oval corners and its path, built once.
    public final class Oval {
        public let roundRect: RoundRect
        let path: Path
        init(_ roundRect: RoundRect) { self.roundRect = roundRect; path = Path(outline: roundRect) }
    }

    /// Compose's `Outline.Rounded(roundRect)`.
    public static func Rounded(_ roundRect: RoundRect) -> Outline {
        let c = [roundRect.topLeftCornerRadius, roundRect.topRightCornerRadius, roundRect.bottomRightCornerRadius, roundRect.bottomLeftCornerRadius]
        return .rounded(roundRect.boundingRect, topLeft: c[0].x, topRight: c[1].x, bottomRight: c[2].x, bottomLeft: c[3].x,
                        oval: c.allSatisfy({ $0.x == $0.y }) ? nil : Oval(roundRect))
    }
    /// The `roundRect` of a rounded outline.
    public var roundRect: RoundRect? {
        guard case let .rounded(r, tl, tr, br, bl, oval) = self else { return nil }
        if let oval { return oval.roundRect }
        return RoundRect(rect: r, topLeft: CornerRadius(tl, tl), topRight: CornerRadius(tr, tr), bottomRight: CornerRadius(br, br), bottomLeft: CornerRadius(bl, bl))
    }

    #if os(Android) || os(Linux)
    /// The outline as a path (Compose's `Path.addOutline`).
    package var path: Path {
        let p = Path()
        switch self {
        case .rectangle(let r): p.addRect(r)
        case .rounded(_, _, _, _, _, let oval?): return oval.path
        case let .rounded(r, tl, tr, br, bl, _): p.addRoundRect(r, topLeft: tl, topRight: tr, bottomRight: br, bottomLeft: bl)
        case .generic(let g): return g
        }
        return p
    }
    #endif
    public var bounds: CGRect {
        switch self {
        case .rectangle(let r): return r
        case .rounded(let r, _, _, _, _, _): return r
        case .generic(let p): return p.getBounds()
        }
    }
}

/// Compose's `GenericShape { size, layoutDirection -> moveTo(...) }`: the builder fills `path`.
/// Create it once (outside composition or remembered): shapes compare by identity.
public func GenericShape(_ builder: @escaping (_ path: Path, _ size: CGSize, _ layoutDirection: LayoutDirection) -> Void) -> Shape {
    Shape(kind: .generic(GenericOutline(builder)))
}

public func CutCornerShape(_ size: CGFloat) -> Shape { CutCornerShape(topStart: size, topEnd: size, bottomEnd: size, bottomStart: size) }
public func CutCornerShape(percent: CGFloat) -> Shape {
    precondition(percent >= 0 && percent <= 100, "The percent should be in the range of [0, 100]")
    return Shape(kind: .cut(topStart: percent, topEnd: percent, bottomEnd: percent, bottomStart: percent, percent: true, absolute: false))
}
public func CutCornerShape(topStart: CGFloat = 0, topEnd: CGFloat = 0, bottomEnd: CGFloat = 0, bottomStart: CGFloat = 0) -> Shape {
    Shape(kind: .cut(topStart: topStart, topEnd: topEnd, bottomEnd: bottomEnd, bottomStart: bottomStart, percent: false, absolute: false))
}
public func AbsoluteRoundedCornerShape(topLeft: CGFloat = 0, topRight: CGFloat = 0, bottomRight: CGFloat = 0, bottomLeft: CGFloat = 0) -> Shape {
    Shape(kind: .rounded(topStart: topLeft, topEnd: topRight, bottomEnd: bottomRight, bottomStart: bottomLeft, percent: false, absolute: true))
}
public func AbsoluteRoundedCornerShape(_ size: CGFloat) -> Shape { AbsoluteRoundedCornerShape(topLeft: size, topRight: size, bottomRight: size, bottomLeft: size) }
public func AbsoluteCutCornerShape(topLeft: CGFloat = 0, topRight: CGFloat = 0, bottomRight: CGFloat = 0, bottomLeft: CGFloat = 0) -> Shape {
    Shape(kind: .cut(topStart: topLeft, topEnd: topRight, bottomEnd: bottomRight, bottomStart: bottomLeft, percent: false, absolute: true))
}
public func AbsoluteCutCornerShape(_ size: CGFloat) -> Shape { AbsoluteCutCornerShape(topLeft: size, topRight: size, bottomRight: size, bottomLeft: size) }
/// iOS: `ContinuousRoundedRectangle(16)` (SwiftUI's `RoundedRectangle(style: .continuous)`).
public func ContinuousRoundedCornerShape(_ radius: CGFloat) -> Shape { .continuous(radius) }

public let RectangleShape = Shape.rectangle
public let CircleShape = Shape.circle
public func RoundedCornerShape(_ radius: CGFloat) -> Shape { .rounded(radius) }
public func RoundedCornerShape(percent: CGFloat) -> Shape {
    precondition(percent >= 0 && percent <= 100, "The percent should be in the range of [0, 100]")
    return .rounded(percent: percent)
}
public func RoundedCornerShape(topStart: CGFloat = 0, topEnd: CGFloat = 0, bottomEnd: CGFloat = 0, bottomStart: CGFloat = 0) -> Shape {
    .rounded(topStart: topStart, topEnd: topEnd, bottomEnd: bottomEnd, bottomStart: bottomStart)
}

// MARK: - Brush

/// Compose's TileMode: how a gradient continues outside 0...1.
public enum TileMode: Int, Equatable {
    case clamp = 0, repeated = 1, mirror = 2, decal = 3
    public static let Clamp = TileMode.clamp
    public static let Repeated = TileMode.repeated
    public static let Mirror = TileMode.mirror
    public static let Decal = TileMode.decal

    /// Decal needs Android 12; before that it is drawn as clamp.
    public func isSupported() -> Bool {
        #if os(Android) || os(Linux)
        return self != .decal || android_get_device_api_level() >= 31
        #else
        return true
        #endif
    }
}

/// One gradient stop (Compose's `Pair<Float, Color>` color stop).
public struct ColorStop: Equatable, Hashable {
    public var offset: Float
    public var color: Color
    public init(_ offset: Float, _ color: Color) { self.offset = offset; self.color = color }
}

/// Solid color or gradient, evaluated per pixel in the shader. As in Compose a gradient's places are in the drawing's own
/// coordinates (points from its top left corner), and infinity is its far edge.
/// Two evenly spaced stops interpolate directly; other stop lists sample a shared ramp texture.
/// Compose's `ShaderBrush(shader)`: fills with a RuntimeShader (`float4 effect(float2 p, Content content,
/// constant Uniforms& u)`; `p` in layer points, `content` is the shape's coverage, usually ignored).
public func ShaderBrush(_ shader: RuntimeShader) -> Brush { .shader(shader) }

public struct Brush: Equatable {
    package enum Kind: Equatable {
        case solid, linear, radial, sweep, shader
        /// A picture (ImageShader), two brushes (Brush.composite), an app's own (CustomShaderBrush).
        case image, composite, custom
    }
    package let kind: Kind
    package let start: Color
    package let end: Color
    /// Linear: axis start/end. Radial/sweep: `from` = center, `to.x` = radius in points (0 = auto).
    package let from: SIMD2<Float>
    package let to: SIMD2<Float>
    package var stops: [ColorStop]? = nil
    package var tileMode: TileMode = .clamp
    /// ShaderBrush: a RuntimeShader colours the shape (output × coverage).
    package var shader: RuntimeShader? = nil
    var image: ImageBitmap? = nil
    var tileModeY: TileMode = .clamp
    /// Transforms, composites and apps' own brushes (ShaderBrush.swift).
    package var extra: BrushExtra? = nil
    /// `from` and `to` are places in what is drawn, not fractions of the shape.
    package var absolute = false
    /// They count from the corner of an area that isn't known yet, and may be infinite: `placed(in:)`.
    package var open = false

    /// Its places in `area`, which is what the gradient belongs to: the whole drawing, not the shape that is filled (ShaderBrush.applyTo).
    package func placed(in area: CGRect) -> Brush {
        if let extra, extra.transform != nil || (open && (extra.custom != nil || extra.composite != nil)) { return placedExtra(extra, in: area) }
        guard open else { return self }
        func x(_ v: Float) -> Float { v.isInfinite ? Float(area.maxX) : Float(area.minX) + v }
        func y(_ v: Float) -> Float { v.isInfinite ? Float(area.maxY) : Float(area.minY) + v }
        func point(_ p: SIMD2<Float>) -> SIMD2<Float> { p.x == -.infinity ? SIMD2(Float(area.midX), Float(area.midY)) : SIMD2(x(p.x), y(p.y)) }
        var b = moved(point(from), kind == .linear ? point(to) : SIMD2(to.x.isInfinite ? Float(min(area.width, area.height) / 2) : to.x, 0))
        b.open = false; b.absolute = true
        return b
    }
    /// The same seen from a space that `t` maps to this one (a line is drawn as a turned rectangle).
    package func seen(through t: CGAffineTransform) -> Brush {
        guard absolute else { return self }
        let i = t.inverted()
        func p(_ v: SIMD2<Float>) -> SIMD2<Float> { let q = CGPoint(x: CGFloat(v.x), y: CGFloat(v.y)).applying(i); return SIMD2(Float(q.x), Float(q.y)) }
        return moved(p(from), kind == .linear ? p(to) : to)
    }
    #if !(os(Android) || os(Linux))
    /// In fractions of `rect`, as the shaders want it.
    package func fractions(of rect: CGRect) -> Brush {
        let b = placed(in: rect)
        guard b.absolute else { return b }
        func u(_ v: SIMD2<Float>) -> SIMD2<Float> {
            SIMD2((v.x - Float(rect.minX)) / max(Float(rect.width), 0.001), (v.y - Float(rect.minY)) / max(Float(rect.height), 0.001))
        }
        var c = b.moved(u(b.from), b.kind == .linear ? u(b.to) : SIMD2(max(b.to.x, 0.01), 0))
        c.absolute = false
        return c
    }
    #endif
    package func moved(_ from: SIMD2<Float>, _ to: SIMD2<Float>) -> Brush {
        var b = Brush(kind: kind, start: start, end: end, from: from, to: to, stops: stops, tileMode: tileMode)
        b.shader = shader; b.absolute = absolute; b.open = open
        b.image = image; b.tileModeY = tileModeY; b.extra = extra
        return b
    }

    package init(kind: Kind, start: Color, end: Color, from: SIMD2<Float>, to: SIMD2<Float>,
         stops: [ColorStop]? = nil, tileMode: TileMode = .clamp) {
        self.kind = kind; self.start = start; self.end = end; self.from = from; self.to = to
        self.tileMode = tileMode
        // Two stops at 0 and 1 need no ramp.
        if let st = stops, !(st.count == 2 && st[0].offset == 0 && st[1].offset == 1) { self.stops = st }
    }

    /// A centre; `Offset.Unspecified`, like none, is the middle.
    private static func place(_ p: CGPoint?) -> SIMD2<Float> {
        guard let p, p.isSpecified else { return SIMD2(-.infinity, -.infinity) }
        return SIMD2(Float(p.x), Float(p.y))
    }
    private static func evenStops(_ colors: [Color]) -> [ColorStop] {
        guard colors.count > 1 else { return colors.map { ColorStop(0, $0) } }
        return colors.enumerated().map { ColorStop(Float($0.offset) / Float(colors.count - 1), $0.element) }
    }
    private static func make(_ kind: Kind, _ stops: [ColorStop], _ from: SIMD2<Float>, _ to: SIMD2<Float>, _ tile: TileMode) -> Brush {
        let st = stops.isEmpty ? [ColorStop(0, .clear), ColorStop(1, .clear)] : (stops.count == 1 ? [stops[0], ColorStop(1, stops[0].color)] : stops)
        var b = Brush(kind: kind, start: st.first!.color, end: st.last!.color, from: from, to: to, stops: st, tileMode: tile)
        b.open = true
        return b
    }

    public static func solid(_ c: Color) -> Brush { Brush(kind: .solid, start: c, end: c, from: .zero, to: .zero) }
    /// Compose's `ShaderBrush(shader)`.
    public static func shader(_ s: RuntimeShader) -> Brush {
        #if os(Android) || os(Linux)
        // The shape's colour only gives the paint its alpha; a shader that cannot run here leaves nothing to see.
        let white = Color(1, 1, 1, s.runs ? 1 : 0)
        if !s.runs { s.explain() }
        var b = Brush(kind: .shader, start: white, end: white, from: .zero, to: .zero)
        // As AGSL has it: coordinates count from the corner of what is drawn, wherever that is.
        b.open = true
        #else
        var b = Brush(kind: .shader, start: Color(1, 1, 1), end: Color(1, 1, 1), from: .zero, to: .zero)
        #endif
        b.shader = s
        return b
    }

    /// Vertical axis from `startY` to `endY`, all the way down unless told otherwise.
    public static func verticalGradient(_ colors: [Color], startY: CGFloat = 0, endY: CGFloat = .infinity, tileMode: TileMode = .clamp) -> Brush {
        make(.linear, evenStops(colors), SIMD2(0, Float(startY)), SIMD2(0, Float(endY)), tileMode)
    }
    public static func verticalGradient(colorStops: [ColorStop], startY: CGFloat = 0, endY: CGFloat = .infinity, tileMode: TileMode = .clamp) -> Brush {
        make(.linear, colorStops, SIMD2(0, Float(startY)), SIMD2(0, Float(endY)), tileMode)
    }
    public static func horizontalGradient(_ colors: [Color], startX: CGFloat = 0, endX: CGFloat = .infinity, tileMode: TileMode = .clamp) -> Brush {
        make(.linear, evenStops(colors), SIMD2(Float(startX), 0), SIMD2(Float(endX), 0), tileMode)
    }
    public static func horizontalGradient(colorStops: [ColorStop], startX: CGFloat = 0, endX: CGFloat = .infinity, tileMode: TileMode = .clamp) -> Brush {
        make(.linear, colorStops, SIMD2(Float(startX), 0), SIMD2(Float(endX), 0), tileMode)
    }
    /// From corner to corner unless told otherwise.
    public static func linearGradient(_ colors: [Color], start: CGPoint = .zero, end: CGPoint = CGPoint(x: CGFloat.infinity, y: CGFloat.infinity),
                                      tileMode: TileMode = .clamp) -> Brush {
        make(.linear, evenStops(colors), SIMD2(Float(start.x), Float(start.y)), SIMD2(Float(end.x), Float(end.y)), tileMode)
    }
    public static func linearGradient(colorStops: [ColorStop], start: CGPoint = .zero, end: CGPoint = CGPoint(x: CGFloat.infinity, y: CGFloat.infinity),
                                      tileMode: TileMode = .clamp) -> Brush {
        make(.linear, colorStops, SIMD2(Float(start.x), Float(start.y)), SIMD2(Float(end.x), Float(end.y)), tileMode)
    }
    /// In the middle and as far as the nearer edge unless told otherwise.
    public static func radialGradient(_ colors: [Color], center: CGPoint? = nil, radius: CGFloat? = nil,
                                      tileMode: TileMode = .clamp) -> Brush {
        make(.radial, evenStops(colors), place(center), SIMD2(Float(radius ?? .infinity), 0), tileMode)
    }
    public static func radialGradient(colorStops: [ColorStop], center: CGPoint? = nil, radius: CGFloat? = nil,
                                      tileMode: TileMode = .clamp) -> Brush {
        make(.radial, colorStops, place(center), SIMD2(Float(radius ?? .infinity), 0), tileMode)
    }
    /// Angle 0 at 3 o'clock, clockwise, as in Compose.
    public static func sweepGradient(_ colors: [Color], center: CGPoint? = nil) -> Brush {
        make(.sweep, evenStops(colors), place(center), .zero, .clamp)
    }
    public static func sweepGradient(colorStops: [ColorStop], center: CGPoint? = nil) -> Brush {
        make(.sweep, colorStops, place(center), .zero, .clamp)
    }

    /// The length of a gradient with finite places; NaN where it follows what is drawn (Brush.intrinsicSize).
    public var intrinsicSize: CGSize {
        switch kind {
        case .linear:
            return CGSize(width: from.x.isFinite && to.x.isFinite ? CGFloat(abs(from.x - to.x)) : .nan,
                          height: from.y.isFinite && to.y.isFinite ? CGFloat(abs(from.y - to.y)) : .nan)
        case .radial where to.x.isFinite && to.x > 0: return CGSize(width: CGFloat(to.x) * 2, height: CGFloat(to.x) * 2)
        default: return .Unspecified
        }
    }

    /// Same brush with every color's alpha scaled.
    func multipliedAlpha(_ k: Float) -> Brush {
        guard k != 1 else { return self }
        if kind == .composite || kind == .custom {
            var b = self
            b.changeExtra { $0.fade *= k }
            return b
        }
        if kind == .image {
            var b = self
            b = Brush(kind: kind, start: start.copy(alpha: start.a * k), end: end, from: from, to: to, tileMode: tileMode)
            b.image = image; b.tileModeY = tileModeY; b.extra = extra; b.absolute = absolute; b.open = open
            return b
        }
        var b = Brush(kind: kind, start: start.copy(alpha: start.a * k), end: end.copy(alpha: end.a * k), from: from, to: to,
                     stops: stops?.map { ColorStop($0.offset, $0.color.copy(alpha: $0.color.a * k)) }, tileMode: tileMode)
        b.absolute = absolute; b.open = open; b.extra = extra; b.shader = shader; b.image = image; b.tileModeY = tileModeY
        return b
    }
}

/// Compose's `SolidColor(color)` brush.
public func SolidColor(_ color: Color) -> Brush { .solid(color) }

// MARK: - Layer properties

public struct TransformOrigin: Equatable {
    public var pivotFractionX: CGFloat
    public var pivotFractionY: CGFloat
    public init(_ x: CGFloat, _ y: CGFloat) { pivotFractionX = x; pivotFractionY = y }
    public static let center = TransformOrigin(0.5, 0.5)
}

public enum CompositingStrategy: Equatable {
    /// Offscreen when alpha < 1 or a render effect is set.
    case auto
    /// Always rasterize to an offscreen texture first (needed for blend-mode masking; clips to bounds).
    case offscreen
    /// Multiply alpha into each draw instead of using a buffer (cheaper; wrong for overlapping content).
    case modulateAlpha
    public static let Auto = CompositingStrategy.auto, Offscreen = CompositingStrategy.offscreen,
        ModulateAlpha = CompositingStrategy.modulateAlpha
}


/// Properties of a graphics layer (Compose's GraphicsLayerScope). Draw phase only: changing these
/// never re-runs composition, layout, or the layer's recording.
public struct GraphicsLayerScope: Equatable {
    public static let DefaultCameraDistance: CGFloat = 8, DefaultShadowColor = Color(0, 0, 0)
    /// In a `graphicsLayer { }` block: how large the layer is, such as for `$0.translationY = $0.size.height`.
    public internal(set) var size = CGSize.zero
    /// Pixels in a point.
    public var density: CGFloat { PixelGrid.scale }
    public var scaleX: CGFloat = 1
    public var scaleY: CGFloat = 1
    public var alpha: CGFloat = 1
    public var translationX: CGFloat = 0
    public var translationY: CGFloat = 0
    public var rotationX: CGFloat = 0
    public var rotationY: CGFloat = 0
    public var rotationZ: CGFloat = 0
    /// How far the camera is from the picture, in Compose's unit: 72 points. Larger is flatter.
    public var cameraDistance: CGFloat = 8
    public var transformOrigin: TransformOrigin = .center
    public var shape: Shape = .rectangle
    public var clip = false
    #if os(Android) || os(Linux)
    /// With `clip`: clips to this rectangle of the layer instead of all of it (a carousel item's mask).
    package var outlineRect: CGRect? = nil
    #endif
    /// Scroll containers clip along their scroll axis only and leave 30 dp at the sides, so shadows of their
    /// contents aren't cut off (Compose's clipScrollableContainer). nil: an ordinary clip.
    var scrollClipVertical: Bool? = nil
    /// How far beyond the bounds a rectangular clip lets its content show (what grows with the focus at the edge of a list).
    var clipReach: CGSize = .zero
    /// Elevation in points: an ambient + spot shadow of `shape` is drawn behind the layer (Compose/Android
    /// semantics; the spot shadow matches a CALayer shadow with radius = elevation, offset y = elevation / 2).
    public var shadowElevation: CGFloat = 0
    /// Compose's `ambientShadowColor` (default black; alpha scaled by Android's ambient shadow alpha 0.039).
    public var ambientShadowColor = Color(0, 0, 0)
    /// Compose's `spotShadowColor` (default black; alpha scaled by Android's spot shadow alpha 0.19).
    public var spotShadowColor = Color(0, 0, 0)
    /// Leaves the shadow out inside the shape, so a translucent surface (glass) isn't darkened by its own shadow.
    package var shadowOutsideOnly = false
    /// Sets both shadow colours (compat with the earlier single `shadowColor`).
    public var shadowColor: Color {
        get { spotShadowColor }
        set { ambientShadowColor = newValue; spotShadowColor = newValue }
    }
    /// Android's theme shadow alphas (`ambientShadowAlpha`, `spotShadowAlpha`).
    public static let ambientShadowAlpha: Float = 0.039
    public static let spotShadowAlpha: Float = 0.19
    public var compositingStrategy: CompositingStrategy = .auto
    public var renderEffect: RenderEffect?
    /// How the layer is blended with what is behind it. Anything but `srcOver` draws the layer offscreen first.
    public var blendMode: BlendMode = .srcOver
    /// Applied to the layer as a whole, after `renderEffect`. Draws the layer offscreen first.
    public var colorFilter: ColorFilter?
    /// How far the offscreen buffer of the layer reaches beyond its bounds, so that what is drawn there isn't cut off when the layer is
    /// composited offscreen (alpha, blend mode, colour filter, render effect). Does not move or enlarge the layout or the clip.
    public var outsets: LayerOutsets = .zero
    public init() {}

    var needsOffscreen: Bool {
        if clip, shape.isFreeForm { return true }   // exact generic clip = mask at composite
        if blendMode != .srcOver || colorFilter != nil { return true }
        switch compositingStrategy {
        case .offscreen: return true
        case .modulateAlpha: return renderEffect != nil
        case .auto: return alpha < 1 || renderEffect != nil
        }
    }

    /// Local transform about the transform origin, in points, for a layer of `size`.
    func matrix(size: CGSize) -> simd_float4x4 {
        let px = Float(size.width * transformOrigin.pivotFractionX)
        let py = Float(size.height * transformOrigin.pivotFractionY)
        var m = translation4(px + Float(translationX), py + Float(translationY), 0)
        if rotationX != 0 || rotationY != 0 {
            var p = matrix_identity_float4x4
            p.columns.2.w = -1 / Float(cameraDistance * 72)          // perspective like View.setCameraDistance
            m = m * p
        }
        m = m * rotation4(Float(rotationX) * .pi / 180, axis: SIMD3(1, 0, 0))
        m = m * rotation4(Float(rotationY) * .pi / 180, axis: SIMD3(0, 1, 0))
        m = m * rotation4(Float(rotationZ) * .pi / 180, axis: SIMD3(0, 0, 1))
        m = m * scale4(Float(scaleX), Float(scaleY))
        return m * translation4(-px, -py, 0)
    }
}

func translation4(_ x: Float, _ y: Float, _ z: Float) -> simd_float4x4 {
    var m = matrix_identity_float4x4
    m.columns.3 = SIMD4(x, y, z, 1)
    return m
}

func scale4(_ x: Float, _ y: Float) -> simd_float4x4 {
    simd_float4x4(diagonal: SIMD4(x, y, 1, 1))
}

func rotation4(_ angle: Float, axis: SIMD3<Float>) -> simd_float4x4 {
#if os(Android) || os(Linux)
    angle == 0 ? matrix_identity_float4x4 : axisRotation(angle, axis)
#else
    angle == 0 ? matrix_identity_float4x4 : simd_float4x4(simd_quatf(angle: angle, axis: axis))
#endif
}
#endif

#if canImport(UIKit) || os(Android) || os(Linux)
public extension DrawScope {
    func drawOutline(_ outline: Outline, color: Color, alpha: CGFloat = 1, style: DrawStyle = .fill,
                     colorFilter: ColorFilter? = nil, blendMode: BlendMode = .srcOver) {
        drawOutline(outline, brush: .solid(color), alpha: alpha, style: style, colorFilter: colorFilter, blendMode: blendMode)
    }
    func drawOutline(_ outline: Outline, brush: Brush, alpha: CGFloat = 1, style: DrawStyle = .fill,
                     colorFilter: ColorFilter? = nil, blendMode: BlendMode = .srcOver) {
        faded(1, colorFilter) {
            let b = brush.multipliedAlpha(Float(alpha))
            switch outline {
            case .rectangle(let r): drawRect(b, topLeft: r.origin, size: r.size, style: style, blendMode: blendMode)
            case .rounded(_, _, _, _, _, let oval?): drawPath(oval.path, brush: b, style: style, blendMode: blendMode)
            case let .rounded(r, tl, tr, br, bl, _) where tl == tr && tr == br && br == bl:
                drawRoundRect(b, topLeft: r.origin, size: r.size, cornerRadius: tl, style: style, blendMode: blendMode)
            case let .rounded(r, tl, tr, br, bl, _) where style == .fill && max(tl, tr, br, bl) <= min(r.width, r.height) / 2:
                fillRounded(r, b, radii: SIMD4(Float(tl), Float(tr), Float(br), Float(bl)), blendMode: blendMode)
            case .rounded: let p = Path(); p.addOutline(outline); drawPath(p, brush: b, style: style, blendMode: blendMode)
            case .generic(let p): drawPath(p, brush: b, style: style, blendMode: blendMode)
            }
        }
    }
}

public extension GraphicsCanvas {
    func drawOutline(_ outline: Outline, _ paint: Paint) {
        switch outline {
        case .rectangle(let r): drawRect(r, paint)
        case .rounded(_, _, _, _, _, let oval?): drawPath(oval.path, paint)
        case let .rounded(r, tl, tr, br, bl, _) where tl == tr && tr == br && br == bl:
            drawRoundRect(left: r.left, top: r.top, right: r.right, bottom: r.bottom, radiusX: tl, radiusY: tl, paint)
        case .rounded: let p = Path(); p.addOutline(outline); drawPath(p, paint)
        case .generic(let p): drawPath(p, paint)
        }
    }
}
#endif
