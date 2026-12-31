#if os(Android) || os(Linux) || os(WASI)
#if os(Android)   // Android only
@_exported import Android
#elseif os(WASI)
@_exported import WASILibc
#else
@_exported import Glibc
#endif

// Stand-ins for the few Apple types the shared UI code uses.

public typealias CFTimeInterval = Double
// WASI's libc has the clocks as pointers that Swift does not bring in; Swift's own clock and gettimeofday do there.
#if os(WASI)
@inline(__always) func monotonicClock() -> timespec { let n = DispatchTime.now().uptimeNanoseconds; return timespec(tv_sec: Int64(n / 1_000_000_000), tv_nsec: Int(n % 1_000_000_000)) }
@inline(__always) func wallClock() -> timespec { var v = timeval(); gettimeofday(&v, nil); return timespec(tv_sec: v.tv_sec, tv_nsec: Int(v.tv_usec) * 1000) }
#else
@inline(__always) func monotonicClock() -> timespec { var t = timespec(); clock_gettime(CLOCK_MONOTONIC, &t); return t }
@inline(__always) func wallClock() -> timespec { var t = timespec(); clock_gettime(CLOCK_REALTIME, &t); return t }
#endif
public func CACurrentMediaTime() -> CFTimeInterval {
    let t = monotonicClock()
    return Double(t.tv_sec) + Double(t.tv_nsec) / 1e9
}

public struct CGAffineTransform: Equatable, Hashable {
    public var a, b, c, d, tx, ty: CGFloat
    public init(a: CGFloat, b: CGFloat, c: CGFloat, d: CGFloat, tx: CGFloat, ty: CGFloat) {
        self.a = a; self.b = b; self.c = c; self.d = d; self.tx = tx; self.ty = ty
    }
    public init() { self.init(a: 1, b: 0, c: 0, d: 1, tx: 0, ty: 0) }
    public init(translationX x: CGFloat, y: CGFloat) { self.init(a: 1, b: 0, c: 0, d: 1, tx: x, ty: y) }
    public init(scaleX x: CGFloat, y: CGFloat) { self.init(a: x, b: 0, c: 0, d: y, tx: 0, ty: 0) }
    public init(rotationAngle r: CGFloat) { self.init(a: cos(r), b: sin(r), c: -sin(r), d: cos(r), tx: 0, ty: 0) }
    public static let identity = CGAffineTransform()
    public var isIdentity: Bool { self == .identity }
    /// self, then `t`.
    public func concatenating(_ t: CGAffineTransform) -> CGAffineTransform {
        CGAffineTransform(a: a * t.a + b * t.c, b: a * t.b + b * t.d, c: c * t.a + d * t.c, d: c * t.b + d * t.d,
                          tx: tx * t.a + ty * t.c + t.tx, ty: tx * t.b + ty * t.d + t.ty)
    }
    public func translatedBy(x: CGFloat, y: CGFloat) -> CGAffineTransform { CGAffineTransform(translationX: x, y: y).concatenating(self) }
    public func scaledBy(x: CGFloat, y: CGFloat) -> CGAffineTransform { CGAffineTransform(scaleX: x, y: y).concatenating(self) }
    public func rotated(by r: CGFloat) -> CGAffineTransform { CGAffineTransform(rotationAngle: r).concatenating(self) }
    public func inverted() -> CGAffineTransform {
        let k = a * d - b * c
        guard k != 0 else { return self }
        return CGAffineTransform(a: d / k, b: -b / k, c: -c / k, d: a / k, tx: (c * ty - d * tx) / k, ty: (b * tx - a * ty) / k)
    }
}

public extension CGPoint {
    func applying(_ t: CGAffineTransform) -> CGPoint { CGPoint(x: x * t.a + y * t.c + t.tx, y: x * t.b + y * t.d + t.ty) }
}
public extension CGSize {
    func applying(_ t: CGAffineTransform) -> CGSize { CGSize(width: width * t.a + height * t.c, height: width * t.b + height * t.d) }
}
public extension CGRect {
    func applying(_ t: CGAffineTransform) -> CGRect {
        if isNull || t.isIdentity { return self }   // the null rect stays null: inf * 0 would make NaN
        let p = [CGPoint(x: minX, y: minY), CGPoint(x: maxX, y: minY), CGPoint(x: minX, y: maxY), CGPoint(x: maxX, y: maxY)].map { $0.applying(t) }
        let x = p.map(\.x), y = p.map(\.y)
        return CGRect(x: x.min()!, y: y.min()!, width: x.max()! - x.min()!, height: y.max()! - y.min()!)
    }
}

public enum CGPathElementType: Int32 { case moveToPoint, addLineToPoint, addQuadCurveToPoint, addCurveToPoint, closeSubpath }
public struct CGPathElement { public let type: CGPathElementType; public let points: UnsafeMutablePointer<CGPoint> }
public enum CGLineCap { case butt, round, square }
public enum CGLineJoin { case miter, round, bevel }
public enum CGPathFillRule { case winding, evenOdd }

public class CGPath: Hashable {
    public enum Verb: Hashable { case move(CGPoint), line(CGPoint), quad(CGPoint, CGPoint), cubic(CGPoint, CGPoint, CGPoint), close }
    public internal(set) var verbs: [Verb] = []
    public private(set) var currentPoint = CGPoint.zero
    /// Rounded rectangles among the verbs, by their first verb, so that a platform can draw them with its own call.
    /// Radii go clockwise from the top left.
    public struct Round { public var rect: CGRect, radii: [CGFloat], count: Int }
    public internal(set) var rounds: [Int: Round] = [:]
    private var start = CGPoint.zero
    public init() {}
    public func copy() -> CGPath { mutableCopy()! }
    public convenience init(rect: CGRect, transform: UnsafePointer<CGAffineTransform>?) { self.init(); rectVerbs(rect) }
    public convenience init(ellipseIn r: CGRect, transform: UnsafePointer<CGAffineTransform>?) { self.init(); ellipseVerbs(r) }
    public convenience init(roundedRect r: CGRect, cornerWidth w: CGFloat, cornerHeight h: CGFloat, transform: UnsafePointer<CGAffineTransform>?) {
        self.init(); roundVerbs(r, w, h)
    }
    public static func == (a: CGPath, b: CGPath) -> Bool { a.verbs == b.verbs }
    public func hash(into h: inout Hasher) { h.combine(verbs) }
    public var isEmpty: Bool { verbs.isEmpty }

    func add(_ v: Verb) {
        verbs.append(v)
        switch v {
        case .move(let p): currentPoint = p; start = p
        case .line(let p): currentPoint = p
        case .quad(_, let p): currentPoint = p
        case .cubic(_, _, let p): currentPoint = p
        case .close: currentPoint = start
        }
    }
    func rectVerbs(_ r: CGRect) {
        add(.move(CGPoint(x: r.minX, y: r.minY))); add(.line(CGPoint(x: r.maxX, y: r.minY)))
        add(.line(CGPoint(x: r.maxX, y: r.maxY))); add(.line(CGPoint(x: r.minX, y: r.maxY))); add(.close)
    }
    func ellipseVerbs(_ r: CGRect) { roundVerbs(r, r.width / 2, r.height / 2) }
    func roundVerbs(_ r: CGRect, _ w: CGFloat, _ h: CGFloat) {
        let k: CGFloat = 0.5522847498
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        add(.move(p(r.minX + w, r.minY))); add(.line(p(r.maxX - w, r.minY)))
        add(.cubic(p(r.maxX - w + w * k, r.minY), p(r.maxX, r.minY + h - h * k), p(r.maxX, r.minY + h)))
        add(.line(p(r.maxX, r.maxY - h)))
        add(.cubic(p(r.maxX, r.maxY - h + h * k), p(r.maxX - w + w * k, r.maxY), p(r.maxX - w, r.maxY)))
        add(.line(p(r.minX + w, r.maxY)))
        add(.cubic(p(r.minX + w - w * k, r.maxY), p(r.minX, r.maxY - h + h * k), p(r.minX, r.maxY - h)))
        add(.line(p(r.minX, r.minY + h)))
        add(.cubic(p(r.minX, r.minY + h - h * k), p(r.minX + w - w * k, r.minY), p(r.minX + w, r.minY)))
        add(.close)
    }

    public func applyWithBlock(_ body: (UnsafePointer<CGPathElement>) -> Void) {
        var pts = [CGPoint](repeating: .zero, count: 3)
        pts.withUnsafeMutableBufferPointer { b in
            for v in verbs {
                let t: CGPathElementType
                switch v {
                case .move(let p): b[0] = p; t = .moveToPoint
                case .line(let p): b[0] = p; t = .addLineToPoint
                case let .quad(c, p): b[0] = c; b[1] = p; t = .addQuadCurveToPoint
                case let .cubic(c1, c2, p): b[0] = c1; b[1] = c2; b[2] = p; t = .addCurveToPoint
                case .close: t = .closeSubpath
                }
                var e = CGPathElement(type: t, points: b.baseAddress!)
                withUnsafePointer(to: &e) { body($0) }
            }
        }
    }
    /// Bounds of the control points (Apple's version is tight around curves).
    public var boundingBoxOfPath: CGRect {
        var lo = CGPoint(x: CGFloat.infinity, y: .infinity), hi = CGPoint(x: -CGFloat.infinity, y: -.infinity)
        func p(_ q: CGPoint) { lo.x = min(lo.x, q.x); lo.y = min(lo.y, q.y); hi.x = max(hi.x, q.x); hi.y = max(hi.y, q.y) }
        for v in verbs {
            switch v {
            case .move(let a), .line(let a): p(a)
            case let .quad(a, b): p(a); p(b)
            case let .cubic(a, b, c): p(a); p(b); p(c)
            case .close: break
            }
        }
        return verbs.isEmpty ? .null : CGRect(x: lo.x, y: lo.y, width: hi.x - lo.x, height: hi.y - lo.y)
    }
    public var boundingBox: CGRect { boundingBoxOfPath }
    public func mutableCopy() -> CGMutablePath? { let m = CGMutablePath(); m.addPath(self); return m }
    public func mutableCopy(using t: UnsafePointer<CGAffineTransform>?) -> CGMutablePath? { copy(using: t) as? CGMutablePath }
    public func copy(using t: UnsafePointer<CGAffineTransform>?) -> CGPath? {
        let m = CGMutablePath(); m.addPath(self, transform: t?.pointee ?? .identity); return m
    }
}

public final class CGMutablePath: CGPath {
    public func move(to p: CGPoint) { add(.move(p)) }
    public func addLine(to p: CGPoint) { add(.line(p)) }
    public func addLines(between p: [CGPoint]) { for (i, q) in p.enumerated() { add(i == 0 ? .move(q) : .line(q)) } }
    public func addQuadCurve(to p: CGPoint, control c: CGPoint) { add(.quad(c, p)) }
    public func addCurve(to p: CGPoint, control1 a: CGPoint, control2 b: CGPoint) { add(.cubic(a, b, p)) }
    public func closeSubpath() { if !isEmpty { add(.close) } }
    public func addRect(_ r: CGRect) { rectVerbs(r) }
    public func addEllipse(in r: CGRect) { ellipseVerbs(r) }
    /// Says that the verbs from `start` on are this rounded rectangle.
    public func markRound(from start: Int, _ rect: CGRect, radii: [CGFloat]) { rounds[start] = Round(rect: rect, radii: radii, count: verbs.count - start) }
    public func addPath(_ p: CGPath, transform t: CGAffineTransform = .identity) {
        if !p.rounds.isEmpty, t.a == 1, t.b == 0, t.c == 0, t.d == 1 {
            let base = verbs.count
            for (i, r) in p.rounds { rounds[base + i] = Round(rect: r.rect.offsetBy(dx: t.tx, dy: t.ty), radii: r.radii, count: r.count) }
        }
        for v in p.verbs {
            switch v {
            case .move(let a): add(.move(a.applying(t)))
            case .line(let a): add(.line(a.applying(t)))
            case let .quad(a, b): add(.quad(a.applying(t), b.applying(t)))
            case let .cubic(a, b, c): add(.cubic(a.applying(t), b.applying(t), c.applying(t)))
            case .close: add(.close)
            }
        }
    }
    /// Corner arc between two tangents, exact for right angles (all the shared code uses).
    public func addArc(tangent1End e: CGPoint, tangent2End f: CGPoint, radius: CGFloat) {
        guard radius > 0 else { addLine(to: e); return }
        let k: CGFloat = 0.5522847498, s = currentPoint
        addCurve(to: f, control1: CGPoint(x: s.x + (e.x - s.x) * k, y: s.y + (e.y - s.y) * k),
                 control2: CGPoint(x: f.x + (e.x - f.x) * k, y: f.y + (e.y - f.y) * k))
    }
    public func addArc(center c: CGPoint, radius r: CGFloat, startAngle a0: CGFloat, endAngle a1: CGFloat, clockwise: Bool, transform t: CGAffineTransform = .identity) {
        var sweep = a1 - a0
        if clockwise { while sweep > 0 { sweep -= 2 * .pi } } else { while sweep < 0 { sweep += 2 * .pi } }
        addRelativeArc(center: c, radius: r, startAngle: a0, delta: sweep, transform: t)
    }
    public func addRelativeArc(center c: CGPoint, radius r: CGFloat, startAngle a0: CGFloat, delta: CGFloat, transform t: CGAffineTransform = .identity) {
        guard a0.isFinite, delta.isFinite else { return }   // Skia draws nothing for them
        let n = max(1, Int((abs(delta) / (.pi / 2)).rounded(.up))), step = delta / CGFloat(n), k = 4 / 3 * tan(step / 4)
        func at(_ a: CGFloat) -> CGPoint { CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a)) }
        let s = at(a0).applying(t)
        add(isEmpty ? .move(s) : .line(s))
        for i in 0..<n {
            let a = a0 + CGFloat(i) * step, b = a + step, p = at(a), q = at(b)
            addCurve(to: q.applying(t), control1: CGPoint(x: p.x - k * r * sin(a), y: p.y + k * r * cos(a)).applying(t),
                     control2: CGPoint(x: q.x + k * r * sin(b), y: q.y - k * r * cos(b)).applying(t))
        }
    }
}

public struct simd_float4x4: Equatable {
    public var columns: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)
    public init(columns: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)) { self.columns = columns }
    public init(_ a: SIMD4<Float>, _ b: SIMD4<Float>, _ c: SIMD4<Float>, _ d: SIMD4<Float>) { columns = (a, b, c, d) }
    public init(diagonal v: SIMD4<Float>) {
        columns = (SIMD4(v.x, 0, 0, 0), SIMD4(0, v.y, 0, 0), SIMD4(0, 0, v.z, 0), SIMD4(0, 0, 0, v.w))
    }
    public static func == (a: Self, b: Self) -> Bool { a.columns == b.columns }
    public static func * (m: Self, v: SIMD4<Float>) -> SIMD4<Float> {
        m.columns.0 * v.x + m.columns.1 * v.y + m.columns.2 * v.z + m.columns.3 * v.w
    }
    public static func * (a: Self, b: Self) -> Self { Self(a * b.columns.0, a * b.columns.1, a * b.columns.2, a * b.columns.3) }
    public subscript(i: Int) -> SIMD4<Float> {
        get { switch i { case 0: columns.0; case 1: columns.1; case 2: columns.2; case 3: columns.3; default: preconditionFailure("column \(i)") } }
        set { switch i { case 0: columns.0 = newValue; case 1: columns.1 = newValue; case 2: columns.2 = newValue; default: columns.3 = newValue } }
    }
    public var inverse: Self {
        var m = self, r = Self(diagonal: SIMD4(repeating: 1))
        for i in 0..<4 {   // Gauss-Jordan on columns
            var p = i
            for j in i..<4 where abs(m[j][i]) > abs(m[p][i]) { p = j }
            if p != i { let a = m[i]; m[i] = m[p]; m[p] = a; let b = r[i]; r[i] = r[p]; r[p] = b }
            let k = m[i][i]
            guard k != 0 else { return self }
            m[i] = m[i] / k; r[i] = r[i] / k
            for j in 0..<4 where j != i { let f = m[j][i]; m[j] = m[j] - m[i] * f; r[j] = r[j] - r[i] * f }
        }
        return r
    }
    public var determinant: Float {
        var m = self, d: Float = 1
        for i in 0..<4 {
            var p = i
            for j in i..<4 where abs(m[j][i]) > abs(m[p][i]) { p = j }
            if p != i { let a = m[i]; m[i] = m[p]; m[p] = a; d = -d }
            if m[i][i] == 0 { return 0 }
            d *= m[i][i]
            for j in i..<4 where j > i { m[j] = m[j] - m[i] * (m[j][i] / m[i][i]) }
        }
        return d
    }
}
public let matrix_identity_float4x4 = simd_float4x4(diagonal: SIMD4(repeating: 1))
public func simd_reduce_max(_ v: SIMD4<Float>) -> Float { v.max() }
public func simd_abs(_ v: SIMD4<Float>) -> SIMD4<Float> { SIMD4(abs(v.x), abs(v.y), abs(v.z), abs(v.w)) }
public func simd_min(_ a: SIMD4<Float>, _ b: SIMD4<Float>) -> SIMD4<Float> { pointwiseMin(a, b) }
public func simd_max(_ a: SIMD4<Float>, _ b: SIMD4<Float>) -> SIMD4<Float> { pointwiseMax(a, b) }

public enum UIAccessibility {
    public static let isReduceMotionEnabled = false, isVoiceOverRunning = false, isSwitchControlRunning = false, isDarkerSystemColorsEnabled = false
    public static let voiceOverStatusDidChangeNotification = Notification.Name("a11y.1"), switchControlStatusDidChangeNotification = Notification.Name("a11y.2")
}

// Path operations, stroking and dashing are not done here: what Compose draws goes to the platform's Path.op and path effects.
public extension CGPath {
    @available(*, unavailable, message: "Not on Android or Linux: use Path.op or PathEffect")
    func union(_ o: CGPath, using: CGPathFillRule = .winding) -> CGPath { self }
    @available(*, unavailable, message: "Not on Android or Linux: use Path.op or PathEffect")
    func intersection(_ o: CGPath, using: CGPathFillRule = .winding) -> CGPath { self }
    @available(*, unavailable, message: "Not on Android or Linux: use Path.op or PathEffect")
    func subtracting(_ o: CGPath, using: CGPathFillRule = .winding) -> CGPath { self }
    @available(*, unavailable, message: "Not on Android or Linux: use Path.op or PathEffect")
    func symmetricDifference(_ o: CGPath, using: CGPathFillRule = .winding) -> CGPath { self }
    /// Whether a point is inside: how often the outline goes around it, each open part closed first.
    func contains(_ q: CGPoint, using rule: CGPathFillRule = .winding, transform t: CGAffineTransform = .identity) -> Bool {
        var winding = 0, crossings = 0, start = CGPoint.zero, at = CGPoint.zero
        func edge(_ a: CGPoint, _ b: CGPoint) {
            guard (a.y <= q.y) != (b.y <= q.y) else { return }
            if a.x + (q.y - a.y) / (b.y - a.y) * (b.x - a.x) > q.x { crossings += 1; winding += b.y > a.y ? 1 : -1 }
        }
        func line(_ p: CGPoint) { edge(at, p); at = p }
        func curve(_ n: Int, _ f: (CGFloat) -> CGPoint) { for i in 1...n { line(f(CGFloat(i) / CGFloat(n))) } }
        for v in verbs {
            switch v {
            case .move(let p): if at != start { line(start) }; at = p.applying(t); start = at
            case .line(let p): line(p.applying(t))
            case let .quad(c, p):
                let a = at, c = c.applying(t), p = p.applying(t)
                curve(24) { k in let u = 1 - k; return CGPoint(x: u * u * a.x + 2 * u * k * c.x + k * k * p.x, y: u * u * a.y + 2 * u * k * c.y + k * k * p.y) }
            case let .cubic(c, d, p):
                let a = at, c = c.applying(t), d = d.applying(t), p = p.applying(t)
                curve(32) { k in
                    let u = 1 - k, w0 = u * u * u, w1 = 3 * u * u * k, w2 = 3 * u * k * k, w3 = k * k * k
                    return CGPoint(x: w0 * a.x + w1 * c.x + w2 * d.x + w3 * p.x, y: w0 * a.y + w1 * c.y + w2 * d.y + w3 * p.y)
                }
            case .close: line(start)
            }
        }
        if at != start { line(start) }
        return rule == .evenOdd ? crossings % 2 != 0 : winding != 0
    }
    @available(*, unavailable, message: "Not on Android or Linux: use Path.op or PathEffect")
    func copy(strokingWithWidth: CGFloat, lineCap: CGLineCap, lineJoin: CGLineJoin, miterLimit: CGFloat, transform: CGAffineTransform = .identity) -> CGPath { self }
    @available(*, unavailable, message: "Not on Android or Linux: use Path.op or PathEffect")
    func copy(dashingWithPhase: CGFloat, lengths: [CGFloat], transform: CGAffineTransform = .identity) -> CGPath { self }
}

public struct UIKeyModifierFlags: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let alphaShift = Self(rawValue: 1 << 16), shift = Self(rawValue: 1 << 17), control = Self(rawValue: 1 << 18)
    public static let alternate = Self(rawValue: 1 << 19), command = Self(rawValue: 1 << 20)
}
/// USB HID usages, as UIKit numbers them.
public enum UIKeyboardHIDUsage: Int {
    case keyboardA = 4, keyboardC = 6, keyboardV = 25, keyboardX = 27, keyboardZ = 29, keyboardReturnOrEnter = 40, keyboardEscape = 41
    case keyboardDeleteOrBackspace = 42, keyboardTab = 43, keyboardSpacebar = 44, keyboardHome = 74, keyboardPageUp = 75, keyboardDeleteForward = 76
    case keyboardEnd = 77, keyboardPageDown = 78, keyboardRightArrow = 79, keyboardLeftArrow = 80, keyboardDownArrow = 81, keyboardUpArrow = 82
}
public final class UIKey { public var characters = "", charactersIgnoringModifiers = ""; public var keyCode = UIKeyboardHIDUsage.keyboardA; public var modifierFlags: UIKeyModifierFlags = [] }

/// Rotation about a unit axis.
public func axisRotation(_ r: Float, _ u: SIMD3<Float>) -> simd_float4x4 {
    let c = cos(r), s = sin(r), k = 1 - c
    return simd_float4x4(SIMD4(c + u.x * u.x * k, u.y * u.x * k + u.z * s, u.z * u.x * k - u.y * s, 0),
                         SIMD4(u.x * u.y * k - u.z * s, c + u.y * u.y * k, u.z * u.y * k + u.x * s, 0),
                         SIMD4(u.x * u.z * k + u.y * s, u.y * u.z * k - u.x * s, c + u.z * u.z * k, 0), SIMD4(0, 0, 0, 1))
}

public func simd_dot(_ a: SIMD4<Float>, _ b: SIMD4<Float>) -> Float { (a * b).sum() }
public func simd_clamp(_ v: SIMD4<Float>, _ lo: SIMD4<Float>, _ hi: SIMD4<Float>) -> SIMD4<Float> { pointwiseMin(pointwiseMax(v, lo), hi) }
#endif
