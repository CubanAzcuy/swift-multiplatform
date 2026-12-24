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

/// The theme's corner shapes.
public struct MaterialShapes: Equatable {
    public var extraSmall, small, medium, large, extraLarge, largeIncreased, extraLargeIncreased, extraExtraLarge: Shape
    public init(extraSmall: Shape = .rounded(4), small: Shape = .rounded(8), medium: Shape = .rounded(12), large: Shape = .rounded(16), extraLarge: Shape = .rounded(28),
                largeIncreased: Shape = .rounded(20), extraLargeIncreased: Shape = .rounded(32), extraExtraLarge: Shape = .rounded(48)) {
        self.extraSmall = extraSmall; self.small = small; self.medium = medium; self.large = large; self.extraLarge = extraLarge
        self.largeIncreased = largeIncreased; self.extraLargeIncreased = extraLargeIncreased; self.extraExtraLarge = extraExtraLarge
    }
    enum Token { case cornerNone, cornerExtraSmall, cornerExtraSmallTop, cornerSmall, cornerMedium, cornerLarge, cornerLargeIncreased, cornerExtraLarge, cornerExtraLargeTop, cornerExtraLargeIncreased, cornerExtraExtraLarge, cornerFull }
    private func top(_ s: Shape) -> Shape {
        guard case let .rounded(ts, te, _, _, percent, absolute) = s.kind else { return s }
        return Shape(kind: .rounded(topStart: ts, topEnd: te, bottomEnd: 0, bottomStart: 0, percent: percent, absolute: absolute))
    }
    func fromToken(_ t: Token) -> Shape {
        switch t {
        case .cornerNone: return .rectangle
        case .cornerExtraSmall: return extraSmall
        case .cornerExtraSmallTop: return top(extraSmall)
        case .cornerExtraLargeTop: return top(extraLarge)
        case .cornerSmall: return small
        case .cornerMedium: return medium
        case .cornerLarge: return large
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
