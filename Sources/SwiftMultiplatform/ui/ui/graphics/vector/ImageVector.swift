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

// androidx.compose.ui.graphics.vector: ImageVector, VectorGroup/VectorPath, PathParser,
// VectorPainter / rememberVectorPainter.

/// Compose's ImageVector: an immutable tree of groups and paths in a viewport.
public final class ImageVector: Hashable {
    public let name: String
    /// Intrinsic size in points (Compose: dp).
    public let defaultWidth: CGFloat
    public let defaultHeight: CGFloat
    public let viewportWidth: CGFloat
    public let viewportHeight: CGFloat
    public let tintColor: Color?
    public let root: VectorGroup
    public let autoMirror: Bool

    #if os(Android) || os(Linux)
    struct PictureKey: Hashable { let size: CGSize, alphaOnly: Bool, mirror: Bool }
    var pictures: [PictureKey: Picture] = [:]
    /// The colour, when every path has the same one.
    private(set) lazy var onlyColor: Color? = {
        var found: Color?, same = true
        func walk(_ g: VectorGroup) {
            for c in g.children {
                switch c {
                case .group(let sub): walk(sub)
                case .path(let p):
                    for b in [p.fill, p.stroke] {
                        guard let b else { continue }
                        guard b.kind == .solid else { same = false; continue }
                        let o = b.start.copy(alpha: 1)
                        if let f = found, f != o { same = false }
                        found = o
                    }
                }
            }
        }
        walk(root)
        return same ? found : nil
    }()
    #endif

    init(name: String, defaultWidth: CGFloat, defaultHeight: CGFloat, viewportWidth: CGFloat, viewportHeight: CGFloat,
         tintColor: Color?, root: VectorGroup, autoMirror: Bool) {
        self.name = name; self.defaultWidth = defaultWidth; self.defaultHeight = defaultHeight
        self.viewportWidth = viewportWidth; self.viewportHeight = viewportHeight
        self.tintColor = tintColor; self.root = root; self.autoMirror = autoMirror
    }

    public static func == (a: ImageVector, b: ImageVector) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }

    /// Compose's `ImageVector.Builder`.
    public final class Builder {
        let name: String
        let defaultWidth, defaultHeight, viewportWidth, viewportHeight: CGFloat
        let tintColor: Color?
        let autoMirror: Bool
        private var stack: [VectorGroup]

        public init(name: String = "", defaultWidth: CGFloat, defaultHeight: CGFloat,
                    viewportWidth: CGFloat, viewportHeight: CGFloat, tintColor: Color? = nil, autoMirror: Bool = false) {
            self.name = name; self.defaultWidth = defaultWidth; self.defaultHeight = defaultHeight
            self.viewportWidth = viewportWidth; self.viewportHeight = viewportHeight
            self.tintColor = tintColor; self.autoMirror = autoMirror
            stack = [VectorGroup(name: "root")]
        }

        @discardableResult
        public func addGroup(name: String = "", rotate: CGFloat = 0, pivotX: CGFloat = 0, pivotY: CGFloat = 0,
                             scaleX: CGFloat = 1, scaleY: CGFloat = 1, translationX: CGFloat = 0, translationY: CGFloat = 0,
                             clipPathData: [PathNode] = []) -> Builder {
            stack.append(VectorGroup(name: name, rotate: rotate, pivotX: pivotX, pivotY: pivotY, scaleX: scaleX,
                                     scaleY: scaleY, translationX: translationX, translationY: translationY,
                                     clipPathData: clipPathData))
            return self
        }

        @discardableResult
        public func clearGroup() -> Builder {
            guard stack.count > 1 else { return self }
            let g = stack.removeLast()
            stack[stack.count - 1].children.append(.group(g))
            return self
        }

        @discardableResult
        public func addPath(_ pathData: [PathNode], pathFillType: PathFillType = .nonZero, name: String = "",
                            fill: Brush? = nil, fillAlpha: CGFloat = 1, stroke: Brush? = nil, strokeAlpha: CGFloat = 1,
                            strokeLineWidth: CGFloat = 0, strokeLineCap: StrokeCap = .butt,
                            strokeLineJoin: StrokeJoin = .miter, strokeLineMiter: CGFloat = 4,
                            trimPathStart: CGFloat = 0, trimPathEnd: CGFloat = 1, trimPathOffset: CGFloat = 0) -> Builder {
            stack[stack.count - 1].children.append(.path(VectorPath(
                name: name, pathData: pathData, fillType: pathFillType, fill: fill, fillAlpha: fillAlpha,
                stroke: stroke, strokeAlpha: strokeAlpha, strokeLineWidth: strokeLineWidth, strokeLineCap: strokeLineCap,
                strokeLineJoin: strokeLineJoin, strokeLineMiter: strokeLineMiter,
                trimPathStart: trimPathStart, trimPathEnd: trimPathEnd, trimPathOffset: trimPathOffset)))
            return self
        }

        /// Kotlin's `path(fill = SolidColor(...)) { moveTo(...); lineTo(...) }` DSL.
        @discardableResult
        public func path(name: String = "", fill: Brush? = nil, fillAlpha: CGFloat = 1, stroke: Brush? = nil,
                         strokeAlpha: CGFloat = 1, strokeLineWidth: CGFloat = 0, strokeLineCap: StrokeCap = .butt,
                         strokeLineJoin: StrokeJoin = .miter, strokeLineMiter: CGFloat = 4,
                         pathFillType: PathFillType = .nonZero, _ build: (PathBuilder) -> Void) -> Builder {
            let b = PathBuilder(); build(b)
            return addPath(b.nodes, pathFillType: pathFillType, name: name, fill: fill, fillAlpha: fillAlpha, stroke: stroke,
                           strokeAlpha: strokeAlpha, strokeLineWidth: strokeLineWidth, strokeLineCap: strokeLineCap,
                           strokeLineJoin: strokeLineJoin, strokeLineMiter: strokeLineMiter)
        }

        @discardableResult
        public func group(name: String = "", rotate: CGFloat = 0, pivotX: CGFloat = 0, pivotY: CGFloat = 0,
                          scaleX: CGFloat = 1, scaleY: CGFloat = 1, translationX: CGFloat = 0, translationY: CGFloat = 0,
                          clipPathData: [PathNode] = [], _ build: (Builder) -> Void) -> Builder {
            addGroup(name: name, rotate: rotate, pivotX: pivotX, pivotY: pivotY, scaleX: scaleX, scaleY: scaleY,
                     translationX: translationX, translationY: translationY, clipPathData: clipPathData)
            build(self)
            return clearGroup()
        }

        public func build() -> ImageVector {
            while stack.count > 1 { clearGroup() }
            return ImageVector(name: name, defaultWidth: defaultWidth, defaultHeight: defaultHeight,
                               viewportWidth: viewportWidth, viewportHeight: viewportHeight, tintColor: tintColor,
                               root: stack[0], autoMirror: autoMirror)
        }
    }
}

public enum VectorNode {
    case group(VectorGroup)
    case path(VectorPath)
}

public struct VectorGroup {
    public var name: String
    public var rotate: CGFloat = 0
    public var pivotX: CGFloat = 0, pivotY: CGFloat = 0
    public var scaleX: CGFloat = 1, scaleY: CGFloat = 1
    public var translationX: CGFloat = 0, translationY: CGFloat = 0
    public var clipPathData: [PathNode] = []
    public var children: [VectorNode] = []
}

public struct VectorPath {
    public var name: String
    public var pathData: [PathNode]
    public var fillType: PathFillType
    public var fill: Brush?
    public var fillAlpha: CGFloat
    public var stroke: Brush?
    public var strokeAlpha: CGFloat
    public var strokeLineWidth: CGFloat
    public var strokeLineCap: StrokeCap
    public var strokeLineJoin: StrokeJoin
    public var strokeLineMiter: CGFloat
    public var trimPathStart: CGFloat
    public var trimPathEnd: CGFloat
    public var trimPathOffset: CGFloat
}

// MARK: - PathNode / PathBuilder / PathParser

/// Compose's PathNode (SVG path commands; `Relative*` variants are relative to the current point).
public enum PathNode: Equatable {
    case close
    case moveTo(CGFloat, CGFloat), relativeMoveTo(CGFloat, CGFloat)
    case lineTo(CGFloat, CGFloat), relativeLineTo(CGFloat, CGFloat)
    case horizontalTo(CGFloat), relativeHorizontalTo(CGFloat)
    case verticalTo(CGFloat), relativeVerticalTo(CGFloat)
    case curveTo(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)
    case relativeCurveTo(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)
    case reflectiveCurveTo(CGFloat, CGFloat, CGFloat, CGFloat)
    case relativeReflectiveCurveTo(CGFloat, CGFloat, CGFloat, CGFloat)
    case quadTo(CGFloat, CGFloat, CGFloat, CGFloat)
    case relativeQuadTo(CGFloat, CGFloat, CGFloat, CGFloat)
    case reflectiveQuadTo(CGFloat, CGFloat), relativeReflectiveQuadTo(CGFloat, CGFloat)
    case arcTo(horizontalEllipseRadius: CGFloat, verticalEllipseRadius: CGFloat, theta: CGFloat,
               isMoreThanHalf: Bool, isPositiveArc: Bool, arcStartX: CGFloat, arcStartY: CGFloat)
    case relativeArcTo(horizontalEllipseRadius: CGFloat, verticalEllipseRadius: CGFloat, theta: CGFloat,
                       isMoreThanHalf: Bool, isPositiveArc: Bool, arcStartDx: CGFloat, arcStartDy: CGFloat)
}

/// Compose's PathBuilder DSL.
public final class PathBuilder {
    public private(set) var nodes: [PathNode] = []
    public init() {}
    @discardableResult public func moveTo(_ x: CGFloat, _ y: CGFloat) -> PathBuilder { nodes.append(.moveTo(x, y)); return self }
    @discardableResult public func moveToRelative(_ dx: CGFloat, _ dy: CGFloat) -> PathBuilder { nodes.append(.relativeMoveTo(dx, dy)); return self }
    @discardableResult public func lineTo(_ x: CGFloat, _ y: CGFloat) -> PathBuilder { nodes.append(.lineTo(x, y)); return self }
    @discardableResult public func lineToRelative(_ dx: CGFloat, _ dy: CGFloat) -> PathBuilder { nodes.append(.relativeLineTo(dx, dy)); return self }
    @discardableResult public func horizontalLineTo(_ x: CGFloat) -> PathBuilder { nodes.append(.horizontalTo(x)); return self }
    @discardableResult public func horizontalLineToRelative(_ dx: CGFloat) -> PathBuilder { nodes.append(.relativeHorizontalTo(dx)); return self }
    @discardableResult public func verticalLineTo(_ y: CGFloat) -> PathBuilder { nodes.append(.verticalTo(y)); return self }
    @discardableResult public func verticalLineToRelative(_ dy: CGFloat) -> PathBuilder { nodes.append(.relativeVerticalTo(dy)); return self }
    @discardableResult public func curveTo(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x3: CGFloat, _ y3: CGFloat) -> PathBuilder {
        nodes.append(.curveTo(x1, y1, x2, y2, x3, y3)); return self
    }
    @discardableResult public func curveToRelative(_ dx1: CGFloat, _ dy1: CGFloat, _ dx2: CGFloat, _ dy2: CGFloat, _ dx3: CGFloat, _ dy3: CGFloat) -> PathBuilder {
        nodes.append(.relativeCurveTo(dx1, dy1, dx2, dy2, dx3, dy3)); return self
    }
    @discardableResult public func reflectiveCurveTo(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) -> PathBuilder {
        nodes.append(.reflectiveCurveTo(x1, y1, x2, y2)); return self
    }
    @discardableResult public func quadTo(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) -> PathBuilder {
        nodes.append(.quadTo(x1, y1, x2, y2)); return self
    }
    @discardableResult public func quadToRelative(_ dx1: CGFloat, _ dy1: CGFloat, _ dx2: CGFloat, _ dy2: CGFloat) -> PathBuilder {
        nodes.append(.relativeQuadTo(dx1, dy1, dx2, dy2)); return self
    }
    @discardableResult public func reflectiveQuadTo(_ x1: CGFloat, _ y1: CGFloat) -> PathBuilder { nodes.append(.reflectiveQuadTo(x1, y1)); return self }
    @discardableResult public func reflectiveQuadToRelative(_ dx1: CGFloat, _ dy1: CGFloat) -> PathBuilder {
        nodes.append(.relativeReflectiveQuadTo(dx1, dy1)); return self
    }
    @discardableResult public func reflectiveCurveToRelative(_ dx1: CGFloat, _ dy1: CGFloat, _ dx2: CGFloat, _ dy2: CGFloat) -> PathBuilder {
        nodes.append(.relativeReflectiveCurveTo(dx1, dy1, dx2, dy2)); return self
    }
    @discardableResult public func arcToRelative(_ a: CGFloat, _ b: CGFloat, _ theta: CGFloat, _ isMoreThanHalf: Bool,
                                                 _ isPositiveArc: Bool, _ dx1: CGFloat, _ dy1: CGFloat) -> PathBuilder {
        nodes.append(.relativeArcTo(horizontalEllipseRadius: a, verticalEllipseRadius: b, theta: theta,
                                    isMoreThanHalf: isMoreThanHalf, isPositiveArc: isPositiveArc, arcStartDx: dx1, arcStartDy: dy1))
        return self
    }
    @discardableResult public func arcTo(_ rx: CGFloat, _ ry: CGFloat, _ theta: CGFloat, _ isMoreThanHalf: Bool,
                                         _ isPositiveArc: Bool, _ x: CGFloat, _ y: CGFloat) -> PathBuilder {
        nodes.append(.arcTo(horizontalEllipseRadius: rx, verticalEllipseRadius: ry, theta: theta,
                            isMoreThanHalf: isMoreThanHalf, isPositiveArc: isPositiveArc, arcStartX: x, arcStartY: y))
        return self
    }
    @discardableResult public func close() -> PathBuilder { nodes.append(.close); return self }
}

/// Compose's `PathParser().parsePathString(d).toNodes()` / `addPathNodes(d)` for SVG/VectorDrawable data.
public func addPathNodes(_ pathData: String) -> [PathNode] { PathParser.parse(pathData) }

public final class PathParser {
    private var nodes: [PathNode] = []
    public init() {}
    public func clear() { nodes.removeAll(keepingCapacity: true) }
    @discardableResult public func parsePathString(_ pathData: String) -> PathParser { nodes += Self.parse(pathData); return self }
    @discardableResult public func addPathNodes(_ more: [PathNode]) -> PathParser { nodes += more; return self }
    public func toNodes() -> [PathNode] { nodes }
    public func toPath(_ target: Path = Path()) -> Path { nodes.toPath(target) }

    public static func parse(_ d: String) -> [PathNode] {
        var nodes: [PathNode] = []
        let chars = Array(d.utf8)
        var i = 0
        var cmd: UInt8 = 0
        func skipSeparators() { while i < chars.count, chars[i] == 32 || chars[i] == 44 || chars[i] == 9 || chars[i] == 10 || chars[i] == 13 { i += 1 } }
        func isCommand(_ c: UInt8) -> Bool { (c >= 65 && c <= 90 || c >= 97 && c <= 122) && c != 101 && c != 69 }
        func number() -> CGFloat? {
            skipSeparators()
            guard i < chars.count else { return nil }
            let start = i
            if chars[i] == 43 || chars[i] == 45 { i += 1 }
            var sawDot = false, sawDigit = false
            while i < chars.count {
                let c = chars[i]
                if c >= 48 && c <= 57 { sawDigit = true; i += 1 }
                else if c == 46 && !sawDot { sawDot = true; i += 1 }
                else if (c == 101 || c == 69) && sawDigit {
                    i += 1; if i < chars.count, chars[i] == 43 || chars[i] == 45 { i += 1 }
                } else { break }
            }
            guard sawDigit, let v = Double(String(decoding: chars[start..<i], as: UTF8.self)) else { i = start; return nil }
            return CGFloat(v)
        }
        func flag() -> Bool? {
            skipSeparators()
            guard i < chars.count, chars[i] == 48 || chars[i] == 49 else { return nil }
            defer { i += 1 }
            return chars[i] == 49
        }
        while true {
            skipSeparators()
            guard i < chars.count else { break }
            if isCommand(chars[i]) { cmd = chars[i]; i += 1 }
            else if cmd == 0 { i += 1; continue }
            let c = Character(UnicodeScalar(cmd))
            switch c {
            case "Z", "z": nodes.append(.close); cmd = 0
            case "M", "m":
                guard let x = number(), let y = number() else { cmd = 0; continue }
                nodes.append(c == "M" ? .moveTo(x, y) : .relativeMoveTo(x, y))
                cmd = c == "M" ? UInt8(ascii: "L") : UInt8(ascii: "l")   // implicit lineTo after moveTo
            case "L", "l":
                guard let x = number(), let y = number() else { cmd = 0; continue }
                nodes.append(c == "L" ? .lineTo(x, y) : .relativeLineTo(x, y))
            case "H", "h":
                guard let x = number() else { cmd = 0; continue }
                nodes.append(c == "H" ? .horizontalTo(x) : .relativeHorizontalTo(x))
            case "V", "v":
                guard let y = number() else { cmd = 0; continue }
                nodes.append(c == "V" ? .verticalTo(y) : .relativeVerticalTo(y))
            case "C", "c":
                guard let a = number(), let b = number(), let e = number(), let f = number(), let g = number(), let h = number()
                else { cmd = 0; continue }
                nodes.append(c == "C" ? .curveTo(a, b, e, f, g, h) : .relativeCurveTo(a, b, e, f, g, h))
            case "S", "s":
                guard let a = number(), let b = number(), let e = number(), let f = number() else { cmd = 0; continue }
                nodes.append(c == "S" ? .reflectiveCurveTo(a, b, e, f) : .relativeReflectiveCurveTo(a, b, e, f))
            case "Q", "q":
                guard let a = number(), let b = number(), let e = number(), let f = number() else { cmd = 0; continue }
                nodes.append(c == "Q" ? .quadTo(a, b, e, f) : .relativeQuadTo(a, b, e, f))
            case "T", "t":
                guard let a = number(), let b = number() else { cmd = 0; continue }
                nodes.append(c == "T" ? .reflectiveQuadTo(a, b) : .relativeReflectiveQuadTo(a, b))
            case "A", "a":
                guard let rx = number(), let ry = number(), let th = number(), let large = flag(), let sweep = flag(),
                      let x = number(), let y = number() else { cmd = 0; continue }
                nodes.append(c == "A"
                    ? .arcTo(horizontalEllipseRadius: rx, verticalEllipseRadius: ry, theta: th, isMoreThanHalf: large,
                             isPositiveArc: sweep, arcStartX: x, arcStartY: y)
                    : .relativeArcTo(horizontalEllipseRadius: rx, verticalEllipseRadius: ry, theta: th, isMoreThanHalf: large,
                                     isPositiveArc: sweep, arcStartDx: x, arcStartDy: y))
            default: cmd = 0
            }
        }
        return nodes
    }
}

public extension Array where Element == PathNode {
    /// Compose's `List<PathNode>.toPath()`.
    func toPath(_ target: Path = Path()) -> Path {
        let cg = CGMutablePath()
        var cur = CGPoint.zero, start = CGPoint.zero
        var lastCtrl: CGPoint?, lastQuad: CGPoint?
        func ensure() { if cg.isEmpty { cg.move(to: cur) } }
        for n in self {
            var ctrl: CGPoint? = nil, quad: CGPoint? = nil
            switch n {
            case .close: cg.closeSubpath(); cur = start
            case let .moveTo(x, y): cur = CGPoint(x: x, y: y); start = cur; cg.move(to: cur)
            case let .relativeMoveTo(dx, dy): cur = CGPoint(x: cur.x + dx, y: cur.y + dy); start = cur; cg.move(to: cur)
            case let .lineTo(x, y): ensure(); cur = CGPoint(x: x, y: y); cg.addLine(to: cur)
            case let .relativeLineTo(dx, dy): ensure(); cur = CGPoint(x: cur.x + dx, y: cur.y + dy); cg.addLine(to: cur)
            case let .horizontalTo(x): ensure(); cur.x = x; cg.addLine(to: cur)
            case let .relativeHorizontalTo(dx): ensure(); cur.x += dx; cg.addLine(to: cur)
            case let .verticalTo(y): ensure(); cur.y = y; cg.addLine(to: cur)
            case let .relativeVerticalTo(dy): ensure(); cur.y += dy; cg.addLine(to: cur)
            case let .curveTo(x1, y1, x2, y2, x3, y3):
                ensure(); let c2 = CGPoint(x: x2, y: y2)
                cg.addCurve(to: CGPoint(x: x3, y: y3), control1: CGPoint(x: x1, y: y1), control2: c2)
                cur = CGPoint(x: x3, y: y3); ctrl = c2
            case let .relativeCurveTo(a, b, c, d, e, f):
                ensure(); let c2 = CGPoint(x: cur.x + c, y: cur.y + d)
                let end = CGPoint(x: cur.x + e, y: cur.y + f)
                cg.addCurve(to: end, control1: CGPoint(x: cur.x + a, y: cur.y + b), control2: c2)
                cur = end; ctrl = c2
            case let .reflectiveCurveTo(x2, y2, x3, y3), let .relativeReflectiveCurveTo(x2, y2, x3, y3):
                ensure()
                let rel: Bool = { if case .relativeReflectiveCurveTo = n { return true }; return false }()
                let c1 = lastCtrl.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                let c2 = rel ? CGPoint(x: cur.x + x2, y: cur.y + y2) : CGPoint(x: x2, y: y2)
                let end = rel ? CGPoint(x: cur.x + x3, y: cur.y + y3) : CGPoint(x: x3, y: y3)
                cg.addCurve(to: end, control1: c1, control2: c2)
                cur = end; ctrl = c2
            case let .quadTo(x1, y1, x2, y2):
                ensure(); let c = CGPoint(x: x1, y: y1)
                cg.addQuadCurve(to: CGPoint(x: x2, y: y2), control: c); cur = CGPoint(x: x2, y: y2); quad = c
            case let .relativeQuadTo(a, b, c, d):
                ensure(); let q = CGPoint(x: cur.x + a, y: cur.y + b)
                let end = CGPoint(x: cur.x + c, y: cur.y + d)
                cg.addQuadCurve(to: end, control: q); cur = end; quad = q
            case let .reflectiveQuadTo(x, y), let .relativeReflectiveQuadTo(x, y):
                ensure()
                let rel: Bool = { if case .relativeReflectiveQuadTo = n { return true }; return false }()
                let q = lastQuad.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                let end = rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y)
                cg.addQuadCurve(to: end, control: q); cur = end; quad = q
            case let .arcTo(rx, ry, th, large, sweep, x, y):
                ensure(); let end = CGPoint(x: x, y: y)
                addSvgArc(cg, from: cur, to: end, rx: rx, ry: ry, phiDeg: th, large: large, sweep: sweep); cur = end
            case let .relativeArcTo(rx, ry, th, large, sweep, dx, dy):
                ensure(); let end = CGPoint(x: cur.x + dx, y: cur.y + dy)
                addSvgArc(cg, from: cur, to: end, rx: rx, ry: ry, phiDeg: th, large: large, sweep: sweep); cur = end
            }
            lastCtrl = ctrl; lastQuad = quad
        }
        target.reset()
        target.cgPathAppend(cg)
        return target
    }
}

extension Path {
    func cgPathAppend(_ p: CGPath) { addPath(Path(p)) }
}

/// SVG elliptical arc (endpoint parameterization, SVG spec F.6) as cubic Béziers.
func addSvgArc(_ path: CGMutablePath, from p0: CGPoint, to p1: CGPoint, rx rxIn: CGFloat, ry ryIn: CGFloat,
               phiDeg: CGFloat, large: Bool, sweep: Bool) {
    var rx = abs(rxIn), ry = abs(ryIn)
    guard rx > 0, ry > 0, p0 != p1 else { path.addLine(to: p1); return }
    #if os(Android) || os(Linux)
    // PathParser.kt's drawArc and arcToBezier: at most 45 degrees a curve.
    drawArc(path, p0, p1, rx, ry, phiDeg / 180 * .pi, large, sweep)
    #else
    let phi = phiDeg * .pi / 180, cp = cos(phi), sp = sin(phi)
    let dx = (p0.x - p1.x) / 2, dy = (p0.y - p1.y) / 2
    let x1 = cp * dx + sp * dy, y1 = -sp * dx + cp * dy
    let lambda = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
    if lambda > 1 { let s = lambda.squareRoot(); rx *= s; ry *= s }
    let num = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
    let den = rx * rx * y1 * y1 + ry * ry * x1 * x1
    var coef = den == 0 ? 0 : max(0, num / den).squareRoot()
    if large == sweep { coef = -coef }
    let cx1 = coef * rx * y1 / ry, cy1 = -coef * ry * x1 / rx
    let cx = cp * cx1 - sp * cy1 + (p0.x + p1.x) / 2, cy = sp * cx1 + cp * cy1 + (p0.y + p1.y) / 2
    func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
        let a = atan2(ux * vy - uy * vx, ux * vx + uy * vy); return a
    }
    let theta1 = angle(1, 0, (x1 - cx1) / rx, (y1 - cy1) / ry)
    var dTheta = angle((x1 - cx1) / rx, (y1 - cy1) / ry, (-x1 - cx1) / rx, (-y1 - cy1) / ry)
    if !sweep && dTheta > 0 { dTheta -= 2 * .pi } else if sweep && dTheta < 0 { dTheta += 2 * .pi }
    let segments = max(1, Int(ceil(abs(dTheta) / (.pi / 2))))
    let delta = dTheta / CGFloat(segments)
    let t = 4 / 3 * tan(delta / 4)
    var a1 = theta1
    func point(_ a: CGFloat) -> CGPoint {
        let ex = rx * cos(a), ey = ry * sin(a)
        return CGPoint(x: cx + cp * ex - sp * ey, y: cy + sp * ex + cp * ey)
    }
    func deriv(_ a: CGFloat) -> CGPoint {
        let ex = -rx * sin(a), ey = ry * cos(a)
        return CGPoint(x: cp * ex - sp * ey, y: sp * ex + cp * ey)
    }
    for _ in 0..<segments {
        let a2 = a1 + delta
        let s = point(a1), e = point(a2), d1 = deriv(a1), d2 = deriv(a2)
        path.addCurve(to: e, control1: CGPoint(x: s.x + t * d1.x, y: s.y + t * d1.y),
                      control2: CGPoint(x: e.x - t * d2.x, y: e.y - t * d2.y))
        a1 = a2
    }
    #endif
}
#if os(Android) || os(Linux)
private func drawArc(_ p: CGMutablePath, _ p0: CGPoint, _ p1: CGPoint, _ a: CGFloat, _ b: CGFloat, _ theta: CGFloat, _ isMoreThanHalf: Bool, _ isPositiveArc: Bool) {
    let cosTheta = cos(theta), sinTheta = sin(theta)
    let x0p = (p0.x * cosTheta + p0.y * sinTheta) / a, y0p = (-p0.x * sinTheta + p0.y * cosTheta) / b
    let x1p = (p1.x * cosTheta + p1.y * sinTheta) / a, y1p = (-p1.x * sinTheta + p1.y * cosTheta) / b
    let dx = x0p - x1p, dy = y0p - y1p, dsq = dx * dx + dy * dy
    if dsq == 0 { return }
    let disc = 1 / dsq - 1 / 4
    if disc < 0 {
        let adjust = CGFloat(Float(dsq.squareRoot() / 1.99999))
        return drawArc(p, p0, p1, a * adjust, b * adjust, theta, isMoreThanHalf, isPositiveArc)
    }
    let s = disc.squareRoot(), side: CGFloat = isMoreThanHalf == isPositiveArc ? 1 : -1
    let ux = (x0p + x1p) / 2 - side * s * dy, uy = (y0p + y1p) / 2 + side * s * dx
    let eta0 = atan2(y0p - uy, x0p - ux)
    var sweep = atan2(y1p - uy, x1p - ux) - eta0
    if isPositiveArc != (sweep >= 0) { sweep += sweep > 0 ? -2 * .pi : 2 * .pi }
    let cx = ux * a * cosTheta - uy * b * sinTheta, cy = ux * a * sinTheta + uy * b * cosTheta
    func tangent(_ sinEta: CGFloat, _ cosEta: CGFloat) -> CGPoint {
        CGPoint(x: -a * cosTheta * sinEta - b * sinTheta * cosEta, y: -a * sinTheta * sinEta + b * cosTheta * cosEta)
    }
    let numSegments = Int(ceil(abs(sweep * 4 / .pi)))
    guard numSegments > 0 else { return }
    let anglePerSegment = sweep / CGFloat(numSegments)
    var eta1 = eta0, e1 = p0, ep1 = tangent(sin(eta0), cos(eta0))
    for _ in 0..<numSegments {
        let eta2 = eta1 + anglePerSegment, sinEta2 = sin(eta2), cosEta2 = cos(eta2)
        let e2 = CGPoint(x: cx + a * cosTheta * cosEta2 - b * sinTheta * sinEta2, y: cy + a * sinTheta * cosEta2 + b * cosTheta * sinEta2)
        let ep2 = tangent(sinEta2, cosEta2), tanDiff2 = tan((eta2 - eta1) / 2)
        let alpha = sin(eta2 - eta1) * ((4 + 3 * tanDiff2 * tanDiff2).squareRoot() - 1) / 3
        p.addCurve(to: e2, control1: CGPoint(x: e1.x + alpha * ep1.x, y: e1.y + alpha * ep1.y), control2: CGPoint(x: e2.x - alpha * ep2.x, y: e2.y - alpha * ep2.y))
        eta1 = eta2; e1 = e2; ep1 = ep2
    }
}
#endif

// MARK: - VectorPainter

/// Compose's VectorPainter: draws an ImageVector scaled from its viewport to the requested size.
/// Paths are converted once and rasterized through the path mask cache.
public final class VectorPainter: Painter {
    public let imageVector: ImageVector
    private var alpha: CGFloat = 1
    private var colorFilter: ColorFilter?
    private var layoutDirection: LayoutDirection = .ltr
    private lazy var compiled: [(Path, VectorPath, CGAffineTransform)] = compile()
    /// The clip paths of the groups around each path, outermost first, in the viewport.
    private var clips: [[Path]] = []

    public init(_ imageVector: ImageVector) { self.imageVector = imageVector }

    public override var intrinsicSize: CGSize { CGSize(width: imageVector.defaultWidth, height: imageVector.defaultHeight) }
    public override func applyAlpha(_ alpha: CGFloat) -> Bool { self.alpha = alpha; return true }
    public override func applyColorFilter(_ colorFilter: ColorFilter?) -> Bool { self.colorFilter = colorFilter; return false }
    public override func applyLayoutDirection(_ d: LayoutDirection) -> Bool { layoutDirection = d; return true }

    private func compile() -> [(Path, VectorPath, CGAffineTransform)] {
        var out: [(Path, VectorPath, CGAffineTransform)] = []
        var around: [Path] = []
        func walk(_ g: VectorGroup, _ parent: CGAffineTransform) {
            // Group transform: translate(pivot+translation) · rotate · scale · translate(-pivot), as VectorDrawable.
            let t = CGAffineTransform(translationX: g.pivotX + g.translationX, y: g.pivotY + g.translationY)
                .rotated(by: g.rotate * .pi / 180).scaledBy(x: g.scaleX, y: g.scaleY)
                .translatedBy(x: -g.pivotX, y: -g.pivotY)
            let m = t.concatenating(parent)
            if !g.clipPathData.isEmpty { let c = g.clipPathData.toPath(); c.transform(m); around.append(c) }
            defer { if !g.clipPathData.isEmpty { around.removeLast() } }
            for c in g.children {
                switch c {
                case .group(let sub): walk(sub, m)
                case .path(let vp):
                    var p = vp.pathData.toPath()
                    p.fillType = vp.fillType
                    if vp.trimPathStart != 0 || vp.trimPathEnd != 1 || vp.trimPathOffset != 0 {
                        let pm = PathMeasure(); pm.setPath(p, forceClosed: false)
                        let trimmed = Path()
                        let len = pm.length
                        // As PathComponent.updateRenderPath: a part that goes past the end starts over.
                        let s = (vp.trimPathStart + vp.trimPathOffset).truncatingRemainder(dividingBy: 1) * len, e = (vp.trimPathEnd + vp.trimPathOffset).truncatingRemainder(dividingBy: 1) * len
                        if s > e { pm.getSegment(s, len, trimmed); pm.getSegment(0, e, trimmed) } else { pm.getSegment(s, e, trimmed) }
                        p = trimmed
                    }
                    out.append((p, vp, m))
                    clips.append(around)
                }
            }
        }
        walk(imageVector.root, .identity)
        return out
    }

    #if os(Android) || os(Linux)
    /// As Compose's VectorComponent: through a picture of its size, of transparency only when everything has one colour. Icons
    /// that look the same share theirs.
    public override func onDraw(_ scope: DrawScope) {
        let r = scope.recorder, w = (scope.size.width * r.scale).rounded(.up), h = (scope.size.height * r.scale).rounded(.up)
        let filter = r.colorFilter ?? colorFilter ?? imageVector.tintColor.map { .tint($0) }, tint = filter.map { $0.tintColor }
        if tint == .some(nil) || !(1...2048 ~= w) || !(1...2048 ~= h) { drawPaths(scope); return }
        let one = imageVector.onlyColor, key = ImageVector.PictureKey(size: scope.size, alphaOnly: one != nil, mirror: imageVector.autoMirror && layoutDirection == .rtl)
        if imageVector.pictures.count > 8 { imageVector.pictures.removeAll() }     // its size is being animated
        let p = imageVector.pictures[key] ?? Picture(alphaOnly: key.alphaOnly)
        imageVector.pictures[key] = p
        r.addPicture(p, at: scope.origin, SIMD2(Int32(w), Int32(h)), alpha: alpha, tint: (tint ?? nil) ?? one) {
            let saved = (alpha, colorFilter); alpha = 1; colorFilter = nil
            drawPaths(scope)
            (alpha, colorFilter) = saved
        }
    }
    #else
    public override func onDraw(_ scope: DrawScope) { drawPaths(scope) }
    #endif

    private func drawPaths(_ scope: DrawScope) {
        let sx = scope.size.width / imageVector.viewportWidth, sy = scope.size.height / imageVector.viewportHeight
        let mirror = imageVector.autoMirror && layoutDirection == .rtl
        let r = scope.recorder
        let savedFilter = r.colorFilter
        #if !(os(Android) || os(Linux))
        if colorFilter == nil, let tint = imageVector.tintColor { r.colorFilter = .tint(tint) }
        #endif
        scope.withTransform({ t in
            t = t.translatedBy(x: scope.origin.x, y: scope.origin.y)
            if mirror { t = t.translatedBy(x: scope.size.width, y: 0).scaledBy(x: -1, y: 1) }
            t = t.scaledBy(x: sx, y: sy).translatedBy(x: -scope.origin.x, y: -scope.origin.y)
        }) {
            for (i, (path, vp, m)) in compiled.enumerated() {
                let ends = clips[i].compactMap { scope.beginClipPath($0, clipOp: .intersect) }
                defer { for end in ends.reversed() { end() } }
                scope.withTransform({ t in
                    t = t.translatedBy(x: scope.origin.x, y: scope.origin.y).concatenating(.identity)
                    t = m.concatenating(t).translatedBy(x: -scope.origin.x, y: -scope.origin.y)
                }) {
                    if let fill = vp.fill {
                        scope.drawPath(path, brush: fill, alpha: vp.fillAlpha * alpha)
                    }
                    if let stroke = vp.stroke, vp.strokeLineWidth > 0 {
                        scope.drawPath(path, brush: stroke, alpha: vp.strokeAlpha * alpha,
                                       style: Stroke(width: vp.strokeLineWidth, miter: vp.strokeLineMiter,
                                                     cap: vp.strokeLineCap, join: vp.strokeLineJoin))
                    }
                }
            }
        }
        r.colorFilter = savedFilter
    }
}

/// Compose's `rememberVectorPainter(image)`.
public func rememberVectorPainter(_ image: ImageVector, file: StaticString = #fileID, line: UInt = #line,
                                  column: UInt = #column) -> VectorPainter {
    remember(image, file: file, line: line, column: column) { VectorPainter(image) }
}

/// Compose's `Image(imageVector, contentDescription, ...)`.
public func Image(imageVector: ImageVector, contentDescription: String?, modifier: Modifier = .empty,
                  alignment: Alignment = .center, contentScale: ContentScale = .fit, alpha: CGFloat = 1,
                  colorFilter: ColorFilter? = nil,
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let painter = rememberVectorPainter(imageVector, file: file, line: line, column: column)
    Image(painter: painter, contentDescription: contentDescription, modifier: modifier, alignment: alignment,
          contentScale: contentScale, alpha: alpha, colorFilter: colorFilter, file: file, line: line, column: column)
}
#endif
