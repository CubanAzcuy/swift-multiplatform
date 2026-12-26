/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Sizes and dp are points, so there is no Density, and Matrix is
// CGAffineTransform. A PolygonShape gives a Shape through `shape`, as Shape is a struct here.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

private typealias PolygonRounding = CornerRounding

/// A shape made from a RoundedPolygon that fits the size it is drawn at. Remember it: `shape` compares by identity.
public class PolygonShape {
    /// The corner of a PolygonShape: a radius in dp, or a fraction of the shape's smaller side.
    public struct CornerRounding: Equatable {
        enum Unit { case dp, fraction }
        let value: CGFloat
        let unit: Unit
        let smoothing: Float
        public static let Unrounded = CornerRounding(value: 0, unit: .dp, smoothing: 0)
        public static func dp(_ radius: CGFloat, smoothing: Float = 0) -> CornerRounding {
            precondition(radius >= 0, "radius must be non-negative, was \(radius).")
            requireValidSmoothing(smoothing)
            return CornerRounding(value: radius, unit: .dp, smoothing: smoothing)
        }
        public static func fraction(_ fraction: CGFloat, smoothing: Float = 0) -> CornerRounding {
            precondition((0...1).contains(fraction), "fraction must be in the range 0..1, was \(fraction).")
            requireValidSmoothing(smoothing)
            return CornerRounding(value: fraction, unit: .fraction, smoothing: smoothing)
        }
    }

    private var cachedBaseSize: CGSize?
    private var cachedBaseLayoutDirection: LayoutDirection?
    private var cachedBaseVersion = 0
    private var cachedBasePolygon: RoundedPolygon?
    private var transformation: PolygonTransformation?
    private var cachedOutlinePolygon: RoundedPolygon?
    private var cachedOutline: CGPath?
    /// Weakly: it holds this one, for as long as a copy of the shape is in use.
    private weak var cachedShape: GenericOutline?

    // Compose's BuilderPolygonShape is this class itself; the other kinds are subclasses.
    private var builder: ((PolygonShapeScope) -> PolygonShapeGeometry)?
    private let builderScope = PolygonShapeScope()
    private var lastGeometry: PolygonShapeGeometry?
    private var version = 0

    fileprivate init() {}
    /// `PolygonShape { scope in scope.polygon(numVertices: 5) }`.
    public init(_ builder: @escaping (PolygonShapeScope) -> PolygonShapeGeometry) { self.builder = builder }

    fileprivate func buildPolygon(_ size: CGSize, _ layoutDirection: LayoutDirection) -> RoundedPolygon {
        lastGeometry!.toRoundedPolygon()    // contentVersion has run
    }
    fileprivate func copyBase() -> PolygonShape { PolygonShape(builder!) }
    fileprivate func contentVersion(_ size: CGSize, _ layoutDirection: LayoutDirection) -> Int {
        guard let builder else { return 0 }
        builderScope.size = size
        builderScope.layoutDirection = layoutDirection
        let geometry = builder(builderScope)
        if geometry != lastGeometry {
            lastGeometry = geometry
            version += 1
        }
        return version
    }

    public func transform(_ block: @escaping (PolygonShapeTransformScope) -> Void) {
        if let current = transformation { current.setTransformBlock(block) } else { transformation = PolygonTransformation(block) }
        cachedOutline = nil
        cachedShape = nil
    }

    public func copy() -> PolygonShape {
        let copy = copyBase()
        copy.transformation = transformation?.copy()
        return copy
    }

    private func resolveBasePolygon(_ size: CGSize, _ layoutDirection: LayoutDirection) -> RoundedPolygon {
        let version = contentVersion(size, layoutDirection)
        if let cached = cachedBasePolygon, size == cachedBaseSize, layoutDirection == cachedBaseLayoutDirection, version == cachedBaseVersion {
            return cached
        }
        let polygon = buildPolygon(size, layoutDirection)
        cachedBaseSize = size
        cachedBaseLayoutDirection = layoutDirection
        cachedBaseVersion = version
        cachedBasePolygon = polygon
        return polygon
    }

    func resolvePolygon(_ size: CGSize, _ layoutDirection: LayoutDirection) -> RoundedPolygon {
        let base = resolveBasePolygon(size, layoutDirection)
        return transformation?.resolve(base, size, layoutDirection) ?? base
    }

    private func outline(_ size: CGSize, _ layoutDirection: LayoutDirection) -> CGPath {
        // All corners fall together at no size, which RoundedPolygon does not take.
        guard size.width > 0, size.height > 0 else { return CGMutablePath() }
        let polygon = resolvePolygon(size, layoutDirection)
        if let cached = cachedOutline, polygon === cachedOutlinePolygon { return cached }
        let path = polygon.asComposePath().cgPath
        cachedOutlinePolygon = polygon
        cachedOutline = path
        return path
    }

    public func createOutline(size: CGSize, layoutDirection: LayoutDirection = .ltr) -> Outline {
        let path = Path()
        path.cgPath.addPath(outline(size, layoutDirection))
        return .generic(path)
    }

    /// This as a `Shape`, for clip, background and border.
    public var shape: Shape {
        if let cachedShape { return Shape(kind: .generic(cachedShape)) }
        let outline = GenericOutline { path, size, layoutDirection in path.cgPath.addPath(self.outline(size, layoutDirection)) }
        cachedShape = outline
        return Shape(kind: .generic(outline))
    }

    public static func regularPolygon(numVertices: Int, rounding: CornerRounding = .Unrounded) -> PolygonShape {
        precondition(numVertices >= 3, "A polygon requires at least 3 vertices, had \(numVertices).")
        return RegularPolygonShape(numVertices, rounding)
    }

    public static func star(numPoints: Int, innerRadiusRatio: CGFloat = 0.5, outerRounding: CornerRounding = .Unrounded,
                            innerRounding: CornerRounding? = nil) -> PolygonShape {
        precondition(numPoints >= 2, "A star requires at least 2 points, had \(numPoints).")
        precondition(innerRadiusRatio > 0 && innerRadiusRatio < 1, "innerRadiusRatio must be in the range (0, 1) but was \(innerRadiusRatio).")
        return StarPolygonShape(numPoints, innerRadiusRatio, outerRounding, innerRounding ?? outerRounding)
    }

    public static func pill(smoothing: Float = 0) -> PolygonShape {
        requireValidSmoothing(smoothing)
        return PillPolygonShape(smoothing)
    }

    public static func pillStar(numPoints: Int, innerRadiusRatio: CGFloat = 0.5, vertexSpacing: CGFloat = 0.5, startLocation: CGFloat = 0,
                                outerRounding: CornerRounding = .Unrounded, innerRounding: CornerRounding? = nil) -> PolygonShape {
        precondition(numPoints >= 2, "A star requires at least 2 points, had \(numPoints).")
        precondition(innerRadiusRatio > 0 && innerRadiusRatio < 1, "innerRadiusRatio must be in the range (0, 1) but was \(innerRadiusRatio).")
        precondition((0...1).contains(vertexSpacing), "vertexSpacing must be in the range 0..1, was \(vertexSpacing).")
        precondition((0...1).contains(startLocation), "startLocation must be in the range 0..1, was \(startLocation).")
        return PillStarPolygonShape(numPoints, innerRadiusRatio, vertexSpacing, startLocation, outerRounding, innerRounding ?? outerRounding)
    }

    public static func circle(numVertices: Int = 8) -> PolygonShape { CirclePolygonShape(numVertices) }

    public static func rectangle(_ rounding: CornerRounding) -> PolygonShape {
        RectanglePolygonShape(rounding, rounding, rounding, rounding, absolute: false)
    }

    public static func rectangle(topStartRounding: CornerRounding = .Unrounded, topEndRounding: CornerRounding = .Unrounded,
                                 bottomEndRounding: CornerRounding = .Unrounded, bottomStartRounding: CornerRounding = .Unrounded) -> PolygonShape {
        RectanglePolygonShape(topStartRounding, topEndRounding, bottomEndRounding, bottomStartRounding, absolute: false)
    }

    public static func absoluteRectangle(topLeftRounding: CornerRounding = .Unrounded, topRightRounding: CornerRounding = .Unrounded,
                                         bottomRightRounding: CornerRounding = .Unrounded, bottomLeftRounding: CornerRounding = .Unrounded) -> PolygonShape {
        RectanglePolygonShape(topLeftRounding, topRightRounding, bottomRightRounding, bottomLeftRounding, absolute: true)
    }
}

public final class PolygonShapeTransformScope {
    public fileprivate(set) var size: CGSize = .zero
    public fileprivate(set) var layoutDirection: LayoutDirection = .ltr
    private var basePolygon: RoundedPolygon?
    private var centerX: CGFloat = 0
    private var centerY: CGFloat = 0
    fileprivate var matrix = CGAffineTransform.identity

    fileprivate func reset(_ basePolygon: RoundedPolygon, _ size: CGSize, _ layoutDirection: LayoutDirection) {
        self.basePolygon = basePolygon
        self.size = size
        self.layoutDirection = layoutDirection
        centerX = CGFloat(basePolygon.centerX)
        centerY = CGFloat(basePolygon.centerY)
        matrix = .identity
    }

    private func around(_ pivot: CGPoint?, _ t: CGAffineTransform) {
        let p = pivot ?? CGPoint(x: centerX, y: centerY)
        matrix = matrix.concatenating(CGAffineTransform(translationX: -p.x, y: -p.y)).concatenating(t)
            .concatenating(CGAffineTransform(translationX: p.x, y: p.y))
    }

    public func rotate(_ degrees: CGFloat, pivot: CGPoint? = nil) {
        if degrees == 0 { return }
        around(pivot, CGAffineTransform(rotationAngle: degrees * .pi / 180))
    }

    public func translate(x: CGFloat = 0, y: CGFloat = 0) {
        matrix.tx += x
        matrix.ty += y
    }

    public func scale(_ scaleX: CGFloat, _ scaleY: CGFloat? = nil, pivot: CGPoint? = nil) {
        let scaleY = scaleY ?? scaleX
        if scaleX == 1 && scaleY == 1 { return }
        around(pivot, CGAffineTransform(scaleX: scaleX, y: scaleY))
    }

    public func transform(_ matrix: CGAffineTransform) {
        if !matrix.isIdentity { around(nil, matrix) }
    }

    public func scaleToFit(_ contentScale: ContentScale = .Fit, alignment: Alignment = .center) {
        guard let polygon = basePolygon else { return }
        var minX = CGFloat.greatestFiniteMagnitude, minY = CGFloat.greatestFiniteMagnitude
        var maxX = -CGFloat.greatestFiniteMagnitude, maxY = -CGFloat.greatestFiniteMagnitude
        if matrix.isIdentity {
            let b = polygon.calculateBounds(approximate: true)
            (minX, minY, maxX, maxY) = (CGFloat(b[0]), CGFloat(b[1]), CGFloat(b[2]), CGFloat(b[3]))
        } else {
            for c in polygon.cubics {
                for i in 0..<3 {    // anchor0, control0, control1
                    let q: CGPoint
                    switch i {
                    case 0: q = CGPoint(x: CGFloat(c.anchor0X), y: CGFloat(c.anchor0Y))
                    case 1: q = CGPoint(x: CGFloat(c.control0X), y: CGFloat(c.control0Y))
                    default: q = CGPoint(x: CGFloat(c.control1X), y: CGFloat(c.control1Y))
                    }
                    let p = q.applying(matrix)
                    minX = min(minX, p.x); minY = min(minY, p.y); maxX = max(maxX, p.x); maxY = max(maxY, p.y)
                }
            }
        }
        let width = maxX - minX, height = maxY - minY
        if width <= 0 || height <= 0 { return }
        let factor = contentScale.computeScaleFactor(CGSize(width: width, height: height), size)
        let position = alignment.exact(CGSize(width: width * factor.scaleX, height: height * factor.scaleY), size, layoutDirection)
        let offsetX = position.x - minX * factor.scaleX, offsetY = position.y - minY * factor.scaleY
        if factor.scaleX == 1 && factor.scaleY == 1 && offsetX == 0 && offsetY == 0 { return }
        matrix = matrix.concatenating(CGAffineTransform(a: factor.scaleX, b: 0, c: 0, d: factor.scaleY, tx: offsetX, ty: offsetY))
        centerX = centerX * factor.scaleX + offsetX
        centerY = centerY * factor.scaleY + offsetY
    }
}

public final class PolygonShapeScope {
    public fileprivate(set) var size: CGSize = .zero
    public fileprivate(set) var layoutDirection: LayoutDirection = .ltr

    public func polygon(numVertices: Int, radius: CGFloat? = nil, center: CGPoint? = nil,
                        rounding: PolygonShape.CornerRounding = .Unrounded) -> PolygonShapeGeometry {
        let radius = radius ?? min(size.width, size.height) / 2, center = center ?? CGPoint(x: size.width / 2, y: size.height / 2)
        return PolygonShapeGeometry(regularPolygonVertices(numVertices, radius, center), center, rounding, nil,
                                    CGSize(width: radius, height: radius))
    }

    public func polygon(numVertices: Int, perVertexRounding: [PolygonShape.CornerRounding], radius: CGFloat? = nil,
                        center: CGPoint? = nil) -> PolygonShapeGeometry {
        let radius = radius ?? min(size.width, size.height) / 2, center = center ?? CGPoint(x: size.width / 2, y: size.height / 2)
        return PolygonShapeGeometry(regularPolygonVertices(numVertices, radius, center), center, .Unrounded, perVertexRounding,
                                    CGSize(width: radius, height: radius))
    }

    public func polygon(vertices: [CGPoint], center: CGPoint? = nil, rounding: PolygonShape.CornerRounding = .Unrounded) -> PolygonShapeGeometry {
        PolygonShapeGeometry(vertices: vertices, center: center, rounding: rounding)
    }

    public func polygon(vertices: [CGPoint], perVertexRounding: [PolygonShape.CornerRounding], center: CGPoint? = nil) -> PolygonShapeGeometry {
        PolygonShapeGeometry(vertices: vertices, perVertexRounding: perVertexRounding, center: center)
    }

    private func regularPolygonVertices(_ numVertices: Int, _ radius: CGFloat, _ center: CGPoint) -> [CGPoint] {
        precondition(numVertices >= 3, "A polygon requires at least 3 vertices, had \(numVertices).")
        return (0..<numVertices).map { i in
            let angle = CGFloat.pi / CGFloat(numVertices) * 2 * CGFloat(i)
            return CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
        }
    }
}

public struct PolygonShapeGeometry: Equatable {
    public let vertices: [CGPoint]
    /// When nil, a quarter of the vertices' average, as RoundedPolygon computes it. Give it for custom vertices you turn or scale.
    public let center: CGPoint?
    public let rounding: PolygonShape.CornerRounding
    public let perVertexRounding: [PolygonShape.CornerRounding]?
    let roundingReference: CGSize?

    public init(vertices: [CGPoint], center: CGPoint? = nil, rounding: PolygonShape.CornerRounding = .Unrounded) {
        self.init(vertices, center, rounding, nil, nil)
    }

    public init(vertices: [CGPoint], perVertexRounding: [PolygonShape.CornerRounding], center: CGPoint? = nil) {
        self.init(vertices, center, .Unrounded, perVertexRounding, nil)
    }

    fileprivate init(_ vertices: [CGPoint], _ center: CGPoint?, _ rounding: PolygonShape.CornerRounding,
                     _ perVertexRounding: [PolygonShape.CornerRounding]?, _ roundingReference: CGSize?) {
        precondition(vertices.count >= 3, "A polygon requires at least 3 vertices, had \(vertices.count).")
        precondition(perVertexRounding == nil || perVertexRounding!.count == vertices.count,
                     "perVertexRounding and vertices must have the same size.")
        self.vertices = vertices; self.center = center; self.rounding = rounding
        self.perVertexRounding = perVertexRounding; self.roundingReference = roundingReference
    }

    fileprivate func toRoundedPolygon() -> RoundedPolygon {
        let reference = roundingReference ?? vertexBounds(vertices)
        return RoundedPolygon(vertices: vertices.flatMap { [Float($0.x), Float($0.y)] },
                              rounding: rounding.toRoundedPolygonRounding(reference),
                              perVertexRounding: perVertexRounding?.map { $0.toRoundedPolygonRounding(reference) },
                              centerX: center.map { Float($0.x) }, centerY: center.map { Float($0.y) })
    }
}

private func requireValidSmoothing(_ smoothing: Float) {
    precondition(smoothing >= 0 && smoothing <= 1, "smoothing must be in the range 0..1, was \(smoothing).")
}

private func vertexBounds(_ vertices: [CGPoint]) -> CGSize {
    let xs = vertices.map(\.x), ys = vertices.map(\.y)
    return CGSize(width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
}

private extension PolygonShape.CornerRounding {
    func toRoundedPolygonRounding(_ reference: CGSize) -> PolygonRounding {
        if value == 0 { return .Unrounded }
        let radius = unit == .dp ? value : value * min(reference.width, reference.height)
        return PolygonRounding(radius: Float(radius), smoothing: smoothing)
    }
}

private final class PolygonTransformation {
    private var transformBlock: (PolygonShapeTransformScope) -> Void
    private let scope = PolygonShapeTransformScope()
    private var cachedBasePolygon: RoundedPolygon?
    private var cachedMatrix = CGAffineTransform.identity
    private var cachedTransformedPolygon: RoundedPolygon?

    init(_ transformBlock: @escaping (PolygonShapeTransformScope) -> Void) { self.transformBlock = transformBlock }

    func setTransformBlock(_ block: @escaping (PolygonShapeTransformScope) -> Void) {
        transformBlock = block
        cachedTransformedPolygon = nil
    }

    func copy() -> PolygonTransformation { PolygonTransformation(transformBlock) }

    func resolve(_ basePolygon: RoundedPolygon, _ size: CGSize, _ layoutDirection: LayoutDirection) -> RoundedPolygon {
        scope.reset(basePolygon, size, layoutDirection)
        transformBlock(scope)
        let matrix = scope.matrix
        if matrix.isIdentity { return basePolygon }
        if let cached = cachedTransformedPolygon, basePolygon === cachedBasePolygon, matrix == cachedMatrix { return cached }
        let transformed = basePolygon.transformed { x, y in
            let p = CGPoint(x: CGFloat(x), y: CGFloat(y)).applying(matrix)
            return (Float(p.x), Float(p.y))
        }
        cachedBasePolygon = basePolygon
        cachedMatrix = matrix
        cachedTransformedPolygon = transformed
        return transformed
    }
}

extension RoundedPolygon {
    func asComposePath(_ path: Path = Path()) -> Path {
        path.rewind()
        guard let first = cubics.first else { return path }
        path.moveTo(CGFloat(first.anchor0X), CGFloat(first.anchor0Y))
        for c in cubics {
            path.cubicTo(CGFloat(c.control0X), CGFloat(c.control0Y), CGFloat(c.control1X), CGFloat(c.control1Y), CGFloat(c.anchor1X), CGFloat(c.anchor1Y))
        }
        path.close()
        return path
    }
}

private final class PillStarPolygonShape: PolygonShape {
    private let numPoints: Int
    private let innerRadiusRatio, vertexSpacing, startLocation: CGFloat
    private let outerRounding, innerRounding: PolygonShape.CornerRounding
    init(_ numPoints: Int, _ innerRadiusRatio: CGFloat, _ vertexSpacing: CGFloat, _ startLocation: CGFloat,
         _ outerRounding: PolygonShape.CornerRounding, _ innerRounding: PolygonShape.CornerRounding) {
        self.numPoints = numPoints; self.innerRadiusRatio = innerRadiusRatio; self.vertexSpacing = vertexSpacing
        self.startLocation = startLocation; self.outerRounding = outerRounding; self.innerRounding = innerRounding
        super.init()
    }
    override func copyBase() -> PolygonShape {
        PillStarPolygonShape(numPoints, innerRadiusRatio, vertexSpacing, startLocation, outerRounding, innerRounding)
    }
    override func buildPolygon(_ size: CGSize, _ layoutDirection: LayoutDirection) -> RoundedPolygon {
        let inset = min(size.width, size.height) / 2, width = size.width - inset, height = size.height - inset
        let radius = min(width, height), reference = CGSize(width: radius, height: radius)
        return RoundedPolygon.pillStar(width: Float(width), height: Float(height), numVerticesPerRadius: numPoints,
                                       innerRadiusRatio: Float(innerRadiusRatio), rounding: outerRounding.toRoundedPolygonRounding(reference),
                                       innerRounding: innerRounding.toRoundedPolygonRounding(reference), vertexSpacing: Float(vertexSpacing),
                                       startLocation: Float(startLocation), centerX: Float(size.width / 2), centerY: Float(size.height / 2))
    }
}

private final class RegularPolygonShape: PolygonShape {
    private let numVertices: Int
    private let rounding: PolygonShape.CornerRounding
    init(_ numVertices: Int, _ rounding: PolygonShape.CornerRounding) { self.numVertices = numVertices; self.rounding = rounding; super.init() }
    override func copyBase() -> PolygonShape { RegularPolygonShape(numVertices, rounding) }
    override func buildPolygon(_ size: CGSize, _ layoutDirection: LayoutDirection) -> RoundedPolygon {
        let radius = min(size.width, size.height) / 2
        return RoundedPolygon(numVertices: numVertices, radius: Float(radius), centerX: Float(size.width / 2), centerY: Float(size.height / 2),
                              rounding: rounding.toRoundedPolygonRounding(CGSize(width: radius, height: radius)))
    }
}

private final class StarPolygonShape: PolygonShape {
    private let numPoints: Int
    private let innerRadiusRatio: CGFloat
    private let outerRounding, innerRounding: PolygonShape.CornerRounding
    init(_ numPoints: Int, _ innerRadiusRatio: CGFloat, _ outerRounding: PolygonShape.CornerRounding, _ innerRounding: PolygonShape.CornerRounding) {
        self.numPoints = numPoints; self.innerRadiusRatio = innerRadiusRatio
        self.outerRounding = outerRounding; self.innerRounding = innerRounding
        super.init()
    }
    override func copyBase() -> PolygonShape { StarPolygonShape(numPoints, innerRadiusRatio, outerRounding, innerRounding) }
    override func buildPolygon(_ size: CGSize, _ layoutDirection: LayoutDirection) -> RoundedPolygon {
        let radius = min(size.width, size.height) / 2, reference = CGSize(width: radius, height: radius)
        return RoundedPolygon.star(numVerticesPerRadius: numPoints, radius: Float(radius), innerRadius: Float(radius * innerRadiusRatio),
                                   rounding: outerRounding.toRoundedPolygonRounding(reference),
                                   innerRounding: innerRounding.toRoundedPolygonRounding(reference),
                                   centerX: Float(size.width / 2), centerY: Float(size.height / 2))
    }
}

private final class PillPolygonShape: PolygonShape {
    private let smoothing: Float
    init(_ smoothing: Float) { self.smoothing = smoothing; super.init() }
    override func copyBase() -> PolygonShape { PillPolygonShape(smoothing) }
    override func buildPolygon(_ size: CGSize, _ layoutDirection: LayoutDirection) -> RoundedPolygon {
        RoundedPolygon.pill(width: Float(size.width), height: Float(size.height), smoothing: smoothing,
                            centerX: Float(size.width / 2), centerY: Float(size.height / 2))
    }
}

private final class CirclePolygonShape: PolygonShape {
    private let numVertices: Int
    init(_ numVertices: Int) { self.numVertices = numVertices; super.init() }
    override func copyBase() -> PolygonShape { CirclePolygonShape(numVertices) }
    override func buildPolygon(_ size: CGSize, _ layoutDirection: LayoutDirection) -> RoundedPolygon {
        RoundedPolygon.circle(numVertices: numVertices, radius: Float(min(size.width, size.height) / 2),
                              centerX: Float(size.width / 2), centerY: Float(size.height / 2))
    }
}

private final class RectanglePolygonShape: PolygonShape {
    private let topStart, topEnd, bottomEnd, bottomStart: PolygonShape.CornerRounding
    private let absolute: Bool
    init(_ topStart: PolygonShape.CornerRounding, _ topEnd: PolygonShape.CornerRounding, _ bottomEnd: PolygonShape.CornerRounding,
         _ bottomStart: PolygonShape.CornerRounding, absolute: Bool) {
        self.topStart = topStart; self.topEnd = topEnd; self.bottomEnd = bottomEnd; self.bottomStart = bottomStart
        self.absolute = absolute
        super.init()
    }
    override func copyBase() -> PolygonShape { RectanglePolygonShape(topStart, topEnd, bottomEnd, bottomStart, absolute: absolute) }
    override func buildPolygon(_ size: CGSize, _ layoutDirection: LayoutDirection) -> RoundedPolygon {
        let rtl = !absolute && layoutDirection == .rtl
        let corners = [rtl ? bottomStart : bottomEnd, rtl ? bottomEnd : bottomStart, rtl ? topEnd : topStart, rtl ? topStart : topEnd]
        return RoundedPolygon.rectangle(width: Float(size.width), height: Float(size.height),
                                        perVertexRounding: corners.map { $0.toRoundedPolygonRounding(size) },
                                        centerX: Float(size.width / 2), centerY: Float(size.height / 2))
    }
}

public extension Shape {
    /// Compose's `RoundedCornerShape.toPolygonShape()` and the cut and absolute ones: for morphing.
    func toPolygonShape() -> PolygonShape {
        // Compose has this on the rounded and cut corner shapes only; another has no corners to morph from.
        precondition(!isFreeForm, "toPolygonShape() needs a rectangle, rounded or cut corner shape")
        return CornerShapePolygonShape(self)
    }
}

private final class CornerShapePolygonShape: PolygonShape {
    private let source: Shape
    init(_ source: Shape) { self.source = source; super.init() }
    override func copyBase() -> PolygonShape { CornerShapePolygonShape(source) }
    override func buildPolygon(_ size: CGSize, _ layoutDirection: LayoutDirection) -> RoundedPolygon {
        let r = source.radii(for: size, layoutDirection)    // scaled and swapped for right-to-left; cut ones negative
        let topLeft = abs(r.x), topRight = abs(r.y), bottomRight = abs(r.z), bottomLeft = abs(r.w)
        let width = Float(size.width), height = Float(size.height)
        if r.min() >= 0 {
            return RoundedPolygon(vertices: [width, height, 0, height, 0, 0, width, 0],
                                  perVertexRounding: [bottomRight, bottomLeft, topLeft, topRight].map { PolygonRounding(radius: $0) },
                                  centerX: width / 2, centerY: height / 2)
        }
        var vertices: [Float] = []
        for (x, y) in [(topLeft, 0), (width - topRight, 0), (width, topRight), (width, height - bottomRight),
                       (width - bottomRight, height), (bottomLeft, height), (0, height - bottomLeft), (0, topLeft)] {
            if vertices.count >= 2 && vertices[vertices.count - 2] == x && vertices[vertices.count - 1] == y { continue }
            vertices += [x, y]
        }
        if vertices.count >= 4 && vertices[0] == vertices[vertices.count - 2] && vertices[1] == vertices[vertices.count - 1] {
            vertices.removeLast(2)
        }
        return RoundedPolygon(vertices: vertices, centerX: width / 2, centerY: height / 2)
    }
}
#endif
