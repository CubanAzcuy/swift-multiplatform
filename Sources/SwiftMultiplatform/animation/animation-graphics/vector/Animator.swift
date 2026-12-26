/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. One time runs through the whole animation and every property is read off it, where Compose has an animation for each property (its AnimatorAnimationSpecs). It shows the same, but turned back midway it goes on from where it is.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public let RepeatCountInfinite = -1

/// Android's animators: one that changes properties, or several together or one after the other.
public indirect enum Animator {
    /// Times in milliseconds. `repeatCount`: how often it plays again, or `RepeatCountInfinite`.
    case objectAnimator(duration: Int = 300, startDelay: Int = 0, repeatCount: Int = 0, repeatMode: RepeatMode = .restart, _ holders: [PropertyValuesHolder])
    case animatorSet([Animator], ordering: Ordering = .together)
    public enum Ordering { case together, sequentially }

    public var totalDuration: Int {
        switch self {
        case let .objectAnimator(duration, delay, count, _, _): return count == RepeatCountInfinite ? Int(Int32.max) : delay + duration * (count + 1)
        case let .animatorSet(all, ordering): return ordering == .together ? all.map(\.totalDuration).max() ?? 0 : all.reduce(0) { $0 + $1.totalDuration }
        }
    }
    func collectPropertyValues(_ out: inout [String: [Timestamp]], parentDelay: Int) {
        switch self {
        case let .objectAnimator(duration, delay, count, mode, holders):
            for h in holders { out[h.propertyName, default: []].append(Timestamp(timeMillis: parentDelay + delay, durationMillis: duration, repeatCount: count, repeatMode: mode, holder: h)) }
        case let .animatorSet(all, ordering):
            var delay = parentDelay
            for a in all {
                a.collectPropertyValues(&out, parentDelay: delay)
                if ordering == .sequentially { delay += a.totalDuration }
            }
        }
    }
}

public struct VectorKeyframe<T> {
    public let fraction: CGFloat, value: T, interpolator: Easing
    public init(_ fraction: CGFloat, _ value: T, _ interpolator: Easing = AccelerateDecelerateEasing) { self.fraction = fraction; self.value = value; self.interpolator = interpolator }
}

/// The values of a property: "rotation", "pivotX", "pivotY", "scaleX", "scaleY", "translateX", "translateY", "fillAlpha", "strokeAlpha", "strokeWidth",
/// "trimPathStart", "trimPathEnd" or "trimPathOffset" of numbers, "fillColor" or "strokeColor" of colours, "pathData" of paths with the same commands.
public struct PropertyValuesHolder {
    enum Values { case float([VectorKeyframe<CGFloat>]), color([VectorKeyframe<Color>]), path([VectorKeyframe<[PathNode]>]) }
    let propertyName: String, values: Values
    public init(_ propertyName: String, _ keyframes: [VectorKeyframe<CGFloat>]) { self.init(propertyName, .float(keyframes.sorted { $0.fraction < $1.fraction })) }
    public init(_ propertyName: String, _ keyframes: [VectorKeyframe<Color>]) { self.init(propertyName, .color(keyframes.sorted { $0.fraction < $1.fraction })) }
    public init(_ propertyName: String, _ keyframes: [VectorKeyframe<[PathNode]>]) { self.init(propertyName, .path(keyframes.sorted { $0.fraction < $1.fraction })) }
    public init(_ propertyName: String, from: CGFloat, to: CGFloat, interpolator: Easing = AccelerateDecelerateEasing) { self.init(propertyName, [VectorKeyframe(0, from, interpolator), VectorKeyframe(1, to, interpolator)]) }
    public init(_ propertyName: String, from: Color, to: Color, interpolator: Easing = AccelerateDecelerateEasing) { self.init(propertyName, [VectorKeyframe(0, from, interpolator), VectorKeyframe(1, to, interpolator)]) }
    public init(_ propertyName: String, from: [PathNode], to: [PathNode], interpolator: Easing = AccelerateDecelerateEasing) { self.init(propertyName, [VectorKeyframe(0, from, interpolator), VectorKeyframe(1, to, interpolator)]) }
    private init(_ propertyName: String, _ values: Values) {
        let known: Set<String>
        switch values {
        case .float: known = ["rotation", "pivotX", "pivotY", "scaleX", "scaleY", "translateX", "translateY", "fillAlpha", "strokeAlpha", "strokeWidth", "trimPathStart", "trimPathEnd", "trimPathOffset"]
        case .color: known = ["fillColor", "strokeColor"]
        case .path: known = ["pathData"]
        }
        precondition(known.contains(propertyName), "Unknown propertyName: \(propertyName)")
        self.propertyName = propertyName; self.values = values
    }
}

/// When a holder's values are played.
struct Timestamp {
    let timeMillis: Int, durationMillis: Int, repeatCount: Int, repeatMode: RepeatMode, holder: PropertyValuesHolder

    /// How far it is in the round that plays at `time`: 0 to 1.
    func fraction(_ time: Double) -> CGFloat {
        guard durationMillis > 0 else { return time < Double(timeMillis) ? 0 : 1 }
        let f = max(0, (time - Double(timeMillis)) / Double(durationMillis)), last = repeatCount == RepeatCountInfinite ? Double.infinity : Double(repeatCount)
        let round = min(max(0, f.rounded(.up) - 1), last), part = min(f - round, 1)
        return CGFloat(repeatMode == .reverse && round.truncatingRemainder(dividingBy: 2) == 1 ? 1 - part : part)
    }
}

/// The values of one property over the whole animation.
struct PropertyValues {
    let timestamps: [Timestamp]
    /// Each timestamp's frames with the ends they lack, made once: a value is read every frame.
    private let floats: [[VectorKeyframe<CGFloat>]], colors: [[VectorKeyframe<Color>]]
    init(_ all: [Timestamp]) {
        timestamps = all.enumerated().sorted { ($0.element.timeMillis, $0.offset) < ($1.element.timeMillis, $1.offset) }.map(\.element)
        floats = PropertyValues.closed(timestamps) { if case .float(let k) = $0.values { return k }; return [] }
        colors = PropertyValues.closed(timestamps) { if case .color(let k) = $0.values { return k }; return [] }
    }

    /// As a KeyframesSpec: the first value of all until the first frame, the last of all after the last.
    private static func closed<T>(_ timestamps: [Timestamp], _ frames: (PropertyValuesHolder) -> [VectorKeyframe<T>]) -> [[VectorKeyframe<T>]] {
        guard let first = timestamps.first.flatMap({ frames($0.holder).first }), let last = timestamps.last.flatMap({ frames($0.holder).last }) else { return [] }
        return timestamps.map { t in
            var all = frames(t.holder)
            if all.first.map({ $0.fraction > 0 }) ?? true { all.insert(VectorKeyframe(0, first.value, LinearEasing), at: 0) }
            if all[all.count - 1].fraction < 1 { all.append(VectorKeyframe(1, last.value, LinearEasing)) }
            return all
        }
    }

    private func at(_ time: Double) -> Timestamp { timestamps.last { Double($0.timeMillis) <= time } ?? timestamps[0] }
    /// A frame's easing leads to the next.
    private func value<T>(_ time: Double, _ closed: [[VectorKeyframe<T>]], _ lerp: (T, T, Float) -> T) -> T? {
        guard !closed.isEmpty else { return nil }
        let k = timestamps.lastIndex { Double($0.timeMillis) <= time } ?? 0
        let all = closed[k], f = timestamps[k].fraction(time)
        guard let i = all.lastIndex(where: { $0.fraction <= f }), i + 1 < all.count else { return all[all.count - 1].value }
        let a = all[i], b = all[i + 1]
        return lerp(a.value, b.value, a.interpolator.transform(Float((f - a.fraction) / (b.fraction - a.fraction))))
    }
    func float(_ time: Double) -> CGFloat? { value(time, floats) { $0 + ($1 - $0) * CGFloat($2) } }
    func color(_ time: Double) -> Color? { value(time, colors) { SwiftMultiplatform.lerp($0, $1, $2) } }
    /// A path's own way: the easing is that of the frame it goes to.
    func path(_ time: Double) -> [PathNode]? {
        let t = at(time), f = t.fraction(time)
        guard case .path(let k) = t.holder.values, let first = k.first else { return nil }
        guard k.count > 1 else { return first.value }
        let i = min(max((k.firstIndex { $0.fraction >= f } ?? k.count - 1) - 1, 0), k.count - 2), a = k[i], b = k[i + 1]
        return lerp(a.value, b.value, CGFloat(b.interpolator.transform(Float(min(max((f - a.fraction) / (b.fraction - a.fraction), 0), 1)))))
    }
}

/// The values at the time the transition has reached.
final class StateVectorConfig: VectorConfig {
    private var values: [String: PropertyValues]
    var time: () -> Double = { 0 }
    init(_ animators: [Animator]) {
        // All into one map, as in Compose: two animators of one property are both played.
        var all: [String: [Timestamp]] = [:]
        for a in animators { a.collectPropertyValues(&all, parentDelay: 0) }
        values = all.mapValues { PropertyValues($0) }
    }
    func getOrDefault<T>(_ property: VectorProperty<T>, _ defaultValue: T) -> T {
        guard let v = values[property.name] else { return defaultValue }
        if T.self == CGFloat.self { return v.float(time()) as? T ?? defaultValue }
        if T.self == [PathNode].self { return v.path(time()) as? T ?? defaultValue }
        guard let c = v.color(time()) else { return defaultValue }
        return Optional(Brush.solid(c)) as? T ?? defaultValue
    }
}

func lerp(_ start: [PathNode], _ stop: [PathNode], _ fraction: CGFloat) -> [PathNode] {
    precondition(start.count == stop.count, "start and stop paths have different numbers of nodes")
    return zip(start, stop).map { lerp($0, $1, fraction) }
}
private func lerp(_ start: PathNode, _ stop: PathNode, _ f: CGFloat) -> PathNode {
    func l(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * f }
    switch (start, stop) {
    case (.close, .close): return .close
    case let (.moveTo(a, b), .moveTo(x, y)): return .moveTo(l(a, x), l(b, y))
    case let (.relativeMoveTo(a, b), .relativeMoveTo(x, y)): return .relativeMoveTo(l(a, x), l(b, y))
    case let (.lineTo(a, b), .lineTo(x, y)): return .lineTo(l(a, x), l(b, y))
    case let (.relativeLineTo(a, b), .relativeLineTo(x, y)): return .relativeLineTo(l(a, x), l(b, y))
    case let (.horizontalTo(a), .horizontalTo(x)): return .horizontalTo(l(a, x))
    case let (.relativeHorizontalTo(a), .relativeHorizontalTo(x)): return .relativeHorizontalTo(l(a, x))
    case let (.verticalTo(a), .verticalTo(x)): return .verticalTo(l(a, x))
    case let (.relativeVerticalTo(a), .relativeVerticalTo(x)): return .relativeVerticalTo(l(a, x))
    case let (.curveTo(a, b, c, d, e, g), .curveTo(u, v, w, x, y, z)): return .curveTo(l(a, u), l(b, v), l(c, w), l(d, x), l(e, y), l(g, z))
    case let (.relativeCurveTo(a, b, c, d, e, g), .relativeCurveTo(u, v, w, x, y, z)): return .relativeCurveTo(l(a, u), l(b, v), l(c, w), l(d, x), l(e, y), l(g, z))
    case let (.reflectiveCurveTo(a, b, c, d), .reflectiveCurveTo(w, x, y, z)): return .reflectiveCurveTo(l(a, w), l(b, x), l(c, y), l(d, z))
    case let (.relativeReflectiveCurveTo(a, b, c, d), .relativeReflectiveCurveTo(w, x, y, z)): return .relativeReflectiveCurveTo(l(a, w), l(b, x), l(c, y), l(d, z))
    case let (.quadTo(a, b, c, d), .quadTo(w, x, y, z)): return .quadTo(l(a, w), l(b, x), l(c, y), l(d, z))
    case let (.relativeQuadTo(a, b, c, d), .relativeQuadTo(w, x, y, z)): return .relativeQuadTo(l(a, w), l(b, x), l(c, y), l(d, z))
    case let (.reflectiveQuadTo(a, b), .reflectiveQuadTo(x, y)): return .reflectiveQuadTo(l(a, x), l(b, y))
    case let (.relativeReflectiveQuadTo(a, b), .relativeReflectiveQuadTo(x, y)): return .relativeReflectiveQuadTo(l(a, x), l(b, y))
    case let (.arcTo(rx, ry, t, more, positive, x, y), .arcTo(rx1, ry1, t1, _, _, x1, y1)):
        return .arcTo(horizontalEllipseRadius: l(rx, rx1), verticalEllipseRadius: l(ry, ry1), theta: l(t, t1), isMoreThanHalf: more, isPositiveArc: positive, arcStartX: l(x, x1), arcStartY: l(y, y1))
    case let (.relativeArcTo(rx, ry, t, more, positive, x, y), .relativeArcTo(rx1, ry1, t1, _, _, x1, y1)):
        return .relativeArcTo(horizontalEllipseRadius: l(rx, rx1), verticalEllipseRadius: l(ry, ry1), theta: l(t, t1), isMoreThanHalf: more, isPositiveArc: positive, arcStartDx: l(x, x1), arcStartDy: l(y, y1))
    default: preconditionFailure("start and stop path nodes have different types")
    }
}
#endif
