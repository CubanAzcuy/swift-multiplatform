/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift, with the values of ShapeTokens. Named MaterialShapes because Shapes is taken here.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The corner shapes of the baseline theme.
public enum ShapeDefaults {
    public static let ExtraSmall = Shape.rounded(4), Small = Shape.rounded(8), Medium = Shape.rounded(12), Large = Shape.rounded(16)
    public static let LargeIncreased = Shape.rounded(20), ExtraLarge = Shape.rounded(28), ExtraLargeIncreased = Shape.rounded(32), ExtraExtraLarge = Shape.rounded(48)
}

/// The theme's corner shapes.
public struct MaterialShapes: Equatable {
    public var extraSmall, small, medium, large, extraLarge, largeIncreased, extraLargeIncreased, extraExtraLarge: Shape
    public init(extraSmall: Shape = ShapeDefaults.ExtraSmall, small: Shape = ShapeDefaults.Small, medium: Shape = ShapeDefaults.Medium, large: Shape = ShapeDefaults.Large,
                extraLarge: Shape = ShapeDefaults.ExtraLarge, largeIncreased: Shape = ShapeDefaults.LargeIncreased, extraLargeIncreased: Shape = ShapeDefaults.ExtraLargeIncreased,
                extraExtraLarge: Shape = ShapeDefaults.ExtraExtraLarge) {
        self.extraSmall = extraSmall; self.small = small; self.medium = medium; self.large = large; self.extraLarge = extraLarge
        self.largeIncreased = largeIncreased; self.extraLargeIncreased = extraLargeIncreased; self.extraExtraLarge = extraExtraLarge
    }
    enum Token { case cornerNone, cornerExtraSmall, cornerExtraSmallTop, cornerSmall, cornerMedium, cornerLarge, cornerLargeTop, cornerLargeEnd, cornerLargeStart, cornerLargeIncreased, cornerExtraLarge, cornerExtraLargeTop, cornerExtraLargeIncreased, cornerExtraExtraLarge, cornerFull }
    /// `CornerBasedShape.top()`, `end()` and `start()`: the other side's corners are square.
    private func keeping(_ s: Shape, topStart: Bool, topEnd: Bool, bottomEnd: Bool, bottomStart: Bool) -> Shape {
        func k(_ v: CGFloat, _ on: Bool) -> CGFloat { on ? v : 0 }
        switch s.kind {
        case let .rounded(ts, te, be, bs, percent, absolute):
            return Shape(kind: .rounded(topStart: k(ts, topStart), topEnd: k(te, topEnd), bottomEnd: k(be, bottomEnd), bottomStart: k(bs, bottomStart), percent: percent, absolute: absolute))
        case let .cut(ts, te, be, bs, percent, absolute):
            return Shape(kind: .cut(topStart: k(ts, topStart), topEnd: k(te, topEnd), bottomEnd: k(be, bottomEnd), bottomStart: k(bs, bottomStart), percent: percent, absolute: absolute))
        default: return s
        }
    }
    private func top(_ s: Shape) -> Shape { keeping(s, topStart: true, topEnd: true, bottomEnd: false, bottomStart: false) }
    func fromToken(_ t: Token) -> Shape {
        switch t {
        case .cornerNone: return .rectangle
        case .cornerExtraSmall: return extraSmall
        case .cornerExtraSmallTop: return top(extraSmall)
        case .cornerExtraLargeTop: return top(extraLarge)
        case .cornerSmall: return small
        case .cornerMedium: return medium
        case .cornerLarge: return large
        case .cornerLargeTop: return top(large)
        case .cornerLargeEnd: return keeping(large, topStart: false, topEnd: true, bottomEnd: true, bottomStart: false)
        case .cornerLargeStart: return keeping(large, topStart: true, topEnd: false, bottomEnd: false, bottomStart: true)
        case .cornerLargeIncreased: return largeIncreased
        case .cornerExtraLarge: return extraLarge
        case .cornerExtraLargeIncreased: return extraLargeIncreased
        case .cornerExtraExtraLarge: return extraExtraLarge
        case .cornerFull: return .circle
        }
    }
}
let LocalMaterialShapes = staticCompositionLocalOf { MaterialShapes() }
#endif
