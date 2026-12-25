/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. A struct where Compose has an interface; a shape made of these is measured in points.
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif

/// The size of one corner of a shape.
public struct CornerSize: Equatable, CustomStringConvertible {
    private final class Custom {
        let toPx: (CGSize, CGFloat) -> CGFloat
        init(_ toPx: @escaping (CGSize, CGFloat) -> CGFloat) { self.toPx = toPx }
    }
    private enum Kind { case dp(Dp), px(CGFloat), percent(Int), fraction(CGFloat), custom(Custom), zero }
    private let kind: Kind

    public init(size: Dp) { kind = .dp(size) }
    public init(px: CGFloat) { kind = .px(px) }
    /// A share of the shape's shorter side, 0 to 100.
    public init(percent: Int) {
        precondition(percent >= 0 && percent <= 100, "The percent should be in the range of [0, 100]")
        kind = .percent(percent)
    }
    /// Any other rule: the shape's size in pixels and the density give the corner in pixels.
    public init(toPx: @escaping (_ shapeSize: CGSize, _ density: CGFloat) -> CGFloat) { kind = .custom(Custom(toPx)) }
    /// A percent with a fraction, of the shape factories that take one.
    init(exactPercent: CGFloat) { kind = .fraction(exactPercent) }
    private init() { kind = .zero }
    public static let Zero = CornerSize()

    public func toPx(shapeSize: CGSize, density: CGFloat) -> CGFloat {
        switch kind {
        case .dp(let size): return size * density
        case .px(let size): return size
        case .percent(let percent): return min(shapeSize.width, shapeSize.height) * (CGFloat(percent) / 100)
        case .fraction(let percent): return min(shapeSize.width, shapeSize.height) * percent / 100
        case .custom(let custom): return custom.toPx(shapeSize, density)
        case .zero: return 0
        }
    }

    public static func == (a: CornerSize, b: CornerSize) -> Bool {
        switch (a.kind, b.kind) {
        case let (.dp(x), .dp(y)): return x == y
        case let (.px(x), .px(y)): return x == y
        case let (.percent(x), .percent(y)): return x == y
        case let (.fraction(x), .fraction(y)): return x == y
        case let (.custom(x), .custom(y)): return x === y
        case (.zero, .zero): return true
        default: return false
        }
    }

    public var description: String {
        switch kind {
        case .dp(let size): return "CornerSize(size = \(size).dp)"
        case .px(let size): return "CornerSize(size = \(size).px)"
        case .percent(let percent): return "CornerSize(size = \(percent)%)"
        case .fraction(let percent): return "CornerSize(size = \(percent)%)"
        case .custom: return "CornerSize(custom)"
        case .zero: return "ZeroCornerSize"
        }
    }
}

public let ZeroCornerSize = CornerSize.Zero

private func sized(_ ts: CornerSize, _ te: CornerSize, _ be: CornerSize, _ bs: CornerSize, cut: Bool, absolute: Bool) -> Shape {
    Shape(kind: .sized([ts, te, be, bs], cut: cut, absolute: absolute))
}

public func RoundedCornerShape(corner: CornerSize) -> Shape { sized(corner, corner, corner, corner, cut: false, absolute: false) }
public func RoundedCornerShape(topStart: CornerSize, topEnd: CornerSize, bottomEnd: CornerSize, bottomStart: CornerSize) -> Shape {
    sized(topStart, topEnd, bottomEnd, bottomStart, cut: false, absolute: false)
}
public func AbsoluteRoundedCornerShape(corner: CornerSize) -> Shape { sized(corner, corner, corner, corner, cut: false, absolute: true) }
public func AbsoluteRoundedCornerShape(topLeft: CornerSize, topRight: CornerSize, bottomRight: CornerSize, bottomLeft: CornerSize) -> Shape {
    sized(topLeft, topRight, bottomRight, bottomLeft, cut: false, absolute: true)
}
public func CutCornerShape(corner: CornerSize) -> Shape { sized(corner, corner, corner, corner, cut: true, absolute: false) }
public func CutCornerShape(topStart: CornerSize, topEnd: CornerSize, bottomEnd: CornerSize, bottomStart: CornerSize) -> Shape {
    sized(topStart, topEnd, bottomEnd, bottomStart, cut: true, absolute: false)
}
public func AbsoluteCutCornerShape(corner: CornerSize) -> Shape { sized(corner, corner, corner, corner, cut: true, absolute: true) }
public func AbsoluteCutCornerShape(topLeft: CornerSize, topRight: CornerSize, bottomRight: CornerSize, bottomLeft: CornerSize) -> Shape {
    sized(topLeft, topRight, bottomRight, bottomLeft, cut: true, absolute: true)
}
#endif
