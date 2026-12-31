/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Named MaterialShapes as in the phone's Material: Shapes is the basic theme's here.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Android TV's Material corner shapes.
public struct MaterialShapes: Equatable {
    public var extraSmall, small, medium, large, extraLarge: Shape
    public init(extraSmall: Shape = ShapeDefaults.ExtraSmall, small: Shape = ShapeDefaults.Small, medium: Shape = ShapeDefaults.Medium, large: Shape = ShapeDefaults.Large,
                extraLarge: Shape = ShapeDefaults.ExtraLarge) {
        self.extraSmall = extraSmall; self.small = small; self.medium = medium; self.large = large; self.extraLarge = extraLarge
    }
    public func copy(extraSmall: Shape? = nil, small: Shape? = nil, medium: Shape? = nil, large: Shape? = nil, extraLarge: Shape? = nil) -> MaterialShapes {
        MaterialShapes(extraSmall: extraSmall ?? self.extraSmall, small: small ?? self.small, medium: medium ?? self.medium, large: large ?? self.large, extraLarge: extraLarge ?? self.extraLarge)
    }
    func fromToken(_ value: ShapeKeyTokens) -> Shape {
        switch value {
        case .cornerExtraLarge: return extraLarge
        case .cornerExtraLargeTop: return top(extraLarge)
        case .cornerExtraSmall: return extraSmall
        case .cornerExtraSmallTop: return top(extraSmall)
        case .cornerFull: return .circle
        case .cornerLarge: return large
        case .cornerLargeEnd: return large.copy(topStart: .Zero, bottomStart: .Zero)
        case .cornerLargeTop: return top(large)
        case .cornerMedium: return medium
        case .cornerNone: return .rectangle
        case .cornerSmall: return small
        }
    }
    private func top(_ s: Shape) -> Shape { s.copy(bottomEnd: .Zero, bottomStart: .Zero) }
}

public enum ShapeDefaults {
    public static let ExtraSmall = ShapeTokens.CornerExtraSmall, Small = ShapeTokens.CornerSmall, Medium = ShapeTokens.CornerMedium, Large = ShapeTokens.CornerLarge, ExtraLarge = ShapeTokens.CornerExtraLarge
}
extension ShapeKeyTokens { var shape: Shape { LocalMaterialShapes.current.fromToken(self) } }
let LocalMaterialShapes = staticCompositionLocalOf { MaterialShapes() }
#endif
