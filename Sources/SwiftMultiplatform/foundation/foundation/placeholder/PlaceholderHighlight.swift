/*
 * Copyright 2021 The Android Open Source Project
 * Copyright 2023 Eliezer Graber
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      https://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift from compose-placeholder. The interface and its two classes are one value,
// and `gradient`, one opaque gradient that only moves, is ours and the default.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What moves or fades over a placeholder while it waits.
public struct PlaceholderHighlight: Equatable {
    enum Kind: Equatable {
        case gradient(Color?)
        case shimmer(Color, progressForMaxAlpha: Float)
        case fade(Color)
    }
    let kind: Kind
    /// How the progress goes from 0 to 1. Nil: nothing moves.
    public let animationSpec: AnimationSpec?

    /// One opaque gradient, from the placeholder's colour to `highlightColor` and back, that moves from left to right.
    /// Nothing is blended while it draws, which is cheap on a slow device. Without a colour it is a lighter placeholder colour.
    public static func gradient(highlightColor: Color? = nil,
                                animationSpec: AnimationSpec = PlaceholderDefaults.gradientAnimationSpec) -> PlaceholderHighlight {
        PlaceholderHighlight(kind: .gradient(highlightColor), animationSpec: animationSpec)
    }

    /// A blended circle that grows from the top left corner, fading in up to `progressForMaxAlpha` and then out.
    public static func shimmer(highlightColor: Color, animationSpec: AnimationSpec = PlaceholderDefaults.shimmerAnimationSpec,
                               progressForMaxAlpha: Float = 0.6) -> PlaceholderHighlight {
        PlaceholderHighlight(kind: .shimmer(highlightColor, progressForMaxAlpha: progressForMaxAlpha), animationSpec: animationSpec)
    }

    /// A colour that fades in and out over the placeholder.
    public static func fade(highlightColor: Color, animationSpec: AnimationSpec = PlaceholderDefaults.fadeAnimationSpec) -> PlaceholderHighlight {
        PlaceholderHighlight(kind: .fade(highlightColor), animationSpec: animationSpec)
    }

    /// The alpha the highlight is drawn with. The gradient is always drawn in full.
    public func alpha(progress: Float) -> Float {
        switch kind {
        case .gradient: return 1
        case .fade: return progress
        case let .shimmer(_, peak):
            return progress <= peak ? progress / peak : 1 - (progress - peak) / (1 - peak)
        }
    }

    /// The brush of a blended highlight. The gradient has its own, `gradientBrush`.
    func brush(progress: Float, size: CGSize) -> Brush? {
        switch kind {
        case .gradient: return nil
        case let .fade(color): return .solid(color)
        case let .shimmer(color, _):
            return .radialGradient([color.copy(alpha: 0), color, color.copy(alpha: 0)], center: .zero,
                                   radius: max(max(size.width, size.height) * CGFloat(progress) * 2, 0.01))
        }
    }

    /// The gradient as wide as the placeholder, at the left edge. It is made once and moved with `moved(_:by:)`.
    /// It is opaque when `color` is.
    func gradientBrush(color: Color, size: CGSize) -> Brush? {
        guard case let .gradient(highlight) = kind else { return nil }
        let middle = (highlight ?? Color(1, 1, 1, 0.35)).compositeOver(color)
        return .horizontalGradient([color, middle, color], startX: 0, endX: size.width)
    }

    /// `brush` moved for `progress`: from wholly left of the placeholder to wholly right of it. Outside it, its ends give the colour.
    func moved(_ brush: Brush, progress: Float, width: CGFloat) -> Brush {
        let x = Float(width) * (2 * progress - 1)
        return brush.moved(SIMD2(x, 0), SIMD2(x + Float(width), 0))
    }
}
#endif
