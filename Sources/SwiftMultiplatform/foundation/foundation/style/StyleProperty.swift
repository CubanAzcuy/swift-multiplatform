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
// Modified for SwiftMultiplatform: translated to Swift: the sealed Breadth, Fill and Shadows are enums.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Unspecified blends as transparent, as Compose's packed colour does.
func styleLerp(_ a: Color, _ b: Color, _ t: Float) -> Color {
    lerp(a.isSpecified ? a : .clear, b.isSpecified ? b : .clear, t)
}

private func defaultInterpolate<T>(_ a: T, _ b: T, _ t: Float) -> T {
    func half() -> T { t < 0.5 ? a : b }
    if let x = a as? Interpolatable { return x.lerp(b, t) as? T ?? half() }
    if let x = a as? CGFloat, let y = b as? CGFloat { return (x + (y - x) * CGFloat(t)) as? T ?? half() }
    if let x = a as? Float, let y = b as? Float { return (x + (y - x) * t) as? T ?? half() }
    if let x = a as? Int, let y = b as? Int { return lerp(x, y, t) as? T ?? half() }
    if let x = a as? Color, let y = b as? Color { return styleLerp(x, y, t) as? T ?? half() }
    if let x = a as? TextUnit, let y = b as? TextUnit { return styleLerp(x, y, t) as? T ?? half() }
    return half()
}

func styleLerp(_ a: TextUnit, _ b: TextUnit, _ t: Float) -> TextUnit {
    a.isSpecified && b.isSpecified && a.type == b.type ? lerp(a, b, t) : t < 0.5 ? a : b
}

public func stylePropertyOf<T>(_ name: String, _ interpolate: ((T, T, Float) -> T)? = nil,
                               _ defaultValue: @escaping () -> T) -> ProvidableStyleProperty<T> {
    ProvidableObjectStyleProperty(name, false, interpolate ?? { defaultInterpolate($0, $1, $2) }, defaultValue)
}

public func styleLocalOf<T>(_ name: String, _ interpolate: ((T, T, Float) -> T)? = nil,
                            _ defaultValue: @escaping () -> T) -> ProvidableStyleProperty<T> {
    ProvidableObjectStyleProperty(name, true, interpolate ?? { defaultInterpolate($0, $1, $2) }, defaultValue)
}

public protocol StylePropertyAccessorScope {
    /// Kotlin's `property.value`.
    func value<T>(_ property: StyleProperty<T>) -> T
    /// Kotlin's `property.isSet`.
    func isSet(_ property: AnyStyleProperty) -> Bool
    func getOrNull<T>(_ property: StyleProperty<T>) -> T?
    func anySet(_ properties: Set<AnyStyleProperty>) -> Bool
}

public extension StylePropertyAccessorScope {
    func ifSet<T>(_ property: StyleProperty<T>, _ block: (T) -> Void) {
        if let v = getOrNull(property) { block(v) }
    }
    func ifSetAs<R, T>(_ property: StyleProperty<T>, _ block: (R) -> Void) {
        if let v = getOrNull(property) as? R { block(v) }
    }
    func getOrElse<T>(_ property: StyleProperty<T>, _ defaultValue: () -> T) -> T {
        isSet(property) ? value(property) : defaultValue()
    }
}

public protocol StylePropertyProviderScope {
    /// Kotlin's `property.provide(value)`.
    func provide<T>(_ property: ProvidableStyleProperty<T>, _ value: T)
}

/// The part of a property that doesn't depend on its value's type.
public class AnyStyleProperty: Hashable, CustomStringConvertible {
    public let name: String
    public let isLocal: Bool
    fileprivate init(_ name: String, _ isLocal: Bool) { self.name = name; self.isLocal = isLocal }
    public static func == (a: AnyStyleProperty, b: AnyStyleProperty) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
    public var description: String { "\(name) \(isLocal ? "local" : "property")" }
    func lerpAny(_ a: Any, _ b: Any, _ t: Float) -> Any { t < 0.5 ? a : b }
    var anyDefaultValue: Any { preconditionFailure("a property has a type") }
}

public class StyleProperty<T>: AnyStyleProperty {
    public let defaultValue: () -> T
    public init(_ name: String, isLocal: Bool, defaultValue: @escaping () -> T) {
        self.defaultValue = defaultValue
        super.init(name, isLocal)
    }
    open func lerp(_ a: T, _ b: T, _ t: Float) -> T { t < 0.5 ? a : b }
    override func lerpAny(_ a: Any, _ b: Any, _ t: Float) -> Any { lerp(a as! T, b as! T, t) }
    override var anyDefaultValue: Any { defaultValue() }
}

public class ProvidableStyleProperty<T>: StyleProperty<T> {}

private final class ProvidableObjectStyleProperty<T>: ProvidableStyleProperty<T> {
    let interpolate: (T, T, Float) -> T
    init(_ name: String, _ local: Bool, _ interpolate: @escaping (T, T, Float) -> T, _ defaultValue: @escaping () -> T) {
        self.interpolate = interpolate
        super.init(name, isLocal: local, defaultValue: defaultValue)
    }
    override func lerp(_ a: T, _ b: T, _ t: Float) -> T { interpolate(a, b, t) }
}

/// Equality of two values of a style property, whatever their type.
func styleValuesEqual(_ a: Any, _ b: Any) -> Bool {
    func open<E: Equatable>(_ x: E) -> Bool { (b as? E) == x }
    if let e = a as? any Equatable { return open(e) }
    return type(of: a) is AnyClass && (a as AnyObject) === (b as AnyObject)
}

/// A width or height: a distance, a part of the space offered, or nothing.
public enum Breadth: Equatable, Interpolatable {
    case distance(Dp)
    case fraction(CGFloat)
    case None
    public init(_ value: Dp) { self = .distance(value) }
    public init(fraction: CGFloat) { self = .fraction(fraction) }

    public func lerp(_ other: Any?, _ t: Float) -> Any? {
        guard let b = other as? Breadth else { return nil }
        var from = self, to = b
        if case .None = from { if case .distance = b { from = .distance(0) } else if case .fraction = b { from = .fraction(0) } }
        if case .None = to { if case .distance = self { to = .distance(0) } else if case .fraction = self { to = .fraction(0) } }
        let f = CGFloat(t)
        switch (from, to) {
        case let (.distance(x), .distance(y)):
            let a = x.isNaN || x < 0 ? 0 : x, b = y.isNaN || y < 0 ? 0 : y
            return Breadth.distance(a + (b - a) * f)
        case let (.fraction(x), .fraction(y)): return Breadth.fraction(x + (y - x) * f)
        default: return nil
        }
    }
}

/// A colour, a brush, or nothing (Compose's `Fill`, a name the draw style `Fill` has here).
public enum StyleFill: Equatable, Interpolatable {
    case color(Color)
    case brush(Brush)
    case None
    public init(_ color: Color) { self = .color(color) }
    public init(_ brush: Brush) { self = .brush(brush) }

    public func asColor() -> Color {
        switch self {
        case .color(let c): return c
        case .brush(let b): return b.kind == .solid ? b.start : .unspecified
        case .None: return .unspecified
        }
    }
    public func asBrush() -> Brush? {
        switch self {
        case .color(let c): return .solid(c)
        case .brush(let b): return b
        case .None: return nil
        }
    }
    public func lerp(_ other: Any?, _ t: Float) -> Any? {
        let fill: StyleFill
        switch other {
        case let f as StyleFill: fill = f
        case let c as Color: fill = .color(c)
        case let b as Brush: fill = .brush(b)
        default: return nil
        }
        func colorOnly(_ f: StyleFill) -> Color? {
            switch f {
            case .color(let c): return c
            case .None: return .clear
            case .brush: return nil
            }
        }
        if let a = colorOnly(self), let b = colorOnly(fill) { return StyleFill.color(styleLerp(a, b, t)) }
        return StyleFill.brush(styleLerp(asBrush() ?? .solid(.clear), fill.asBrush() ?? .solid(.clear), t))
    }
}

/// One shadow, several, or none.
public enum Shadows: Equatable, Interpolatable {
    case simple(GraphicsShadow)
    case compound([GraphicsShadow])
    case None
    public init(_ shadow: GraphicsShadow) { self = .simple(shadow) }
    public init(_ shadows: [GraphicsShadow]) { self = shadows.count == 1 ? .simple(shadows[0]) : .compound(shadows) }

    var count: Int {
        switch self { case .simple: return 1; case .compound(let s): return s.count; case .None: return 0 }
    }
    subscript(at i: Int) -> GraphicsShadow? {
        switch self {
        case .simple(let s): return i == 0 ? s : nil
        case .compound(let s): return i < s.count ? s[i] : nil
        case .None: return nil
        }
    }
    public func lerp(_ other: Any?, _ t: Float) -> Any? {
        guard let other = other as? Shadows else { return t < 0.5 ? self : other }
        return styleLerp(self, other, t)
    }
}

/// One shadow against one needs no array.
func styleLerp(_ a: Shadows, _ b: Shadows, _ t: Float) -> Shadows {
    let n = max(a.count, b.count)
    if n == 0 { return .None }
    if n == 1 { return lerp(a[at: 0], b[at: 0], t).map { .simple($0) } ?? .None }
    return .compound((0..<n).compactMap { lerp(a[at: $0], b[at: $0], t) })
}

/// Gradients of one kind blend; a colour blends with a gradient as a gradient of that colour; else half way.
func styleLerp(_ a: Brush, _ b: Brush, _ t: Float) -> Brush {
    func half() -> Brush { t < 0.5 ? a : b }
    if a.kind == .solid && b.kind == .solid { return .solid(styleLerp(a.start, b.start, t)) }
    func flat(_ color: Color, like g: Brush) -> Brush {
        var r = Brush(kind: g.kind, start: color, end: color, from: g.from, to: g.to)
        r.stops = g.stops?.map { ColorStop($0.offset, color) }
        r.tileMode = g.tileMode; r.absolute = g.absolute; r.open = g.open
        return r
    }
    let x = a.kind == .solid ? flat(a.start, like: b) : a, y = b.kind == .solid ? flat(b.start, like: a) : b
    guard x.kind == y.kind, x.kind == .linear || x.kind == .radial || x.kind == .sweep,
          x.absolute == y.absolute, x.open == y.open, x.tileMode == y.tileMode else { return half() }
    func mix(_ p: SIMD2<Float>, _ q: SIMD2<Float>) -> SIMD2<Float> {
        SIMD2(p.x == q.x ? p.x : p.x + (q.x - p.x) * t, p.y == q.y ? p.y : p.y + (q.y - p.y) * t)
    }
    // As Compose: the shorter list of stops repeats its last one.
    var stops: [ColorStop]?
    if x.stops != nil || y.stops != nil {
        let s = x.stops ?? [ColorStop(0, x.start), ColorStop(1, x.end)], o = y.stops ?? [ColorStop(0, y.start), ColorStop(1, y.end)]
        stops = (0..<max(s.count, o.count)).map { i in
            let p = s[min(i, s.count - 1)], q = o[min(i, o.count - 1)]
            return ColorStop(p.offset + (q.offset - p.offset) * t, styleLerp(p.color, q.color, t))
        }
    }
    var r = Brush(kind: x.kind, start: styleLerp(x.start, y.start, t), end: styleLerp(x.end, y.end, t),
                  from: mix(x.from, y.from), to: mix(x.to, y.to))
    r.stops = stops; r.tileMode = x.tileMode; r.absolute = x.absolute; r.open = x.open
    return r
}
#endif
