/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from compose-placeholder's material3 module, both files in one. The themed
// `Modifier.placeholder` takes no colour, so it and the plain one can't be taken for each other; its highlight is the gradient.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

public extension PlaceholderDefaults {
    /// The content colour, faint, on `backgroundColor`: the colour of a themed placeholder.
    static func color(backgroundColor: Color = MaterialThemeValues.colorScheme.surface, contentColor: Color? = nil,
                      contentAlpha: Float = 0.1) -> Color {
        (contentColor ?? contentColorFor(backgroundColor)).copy(alpha: contentAlpha).compositeOver(backgroundColor)
    }

    static func fadeHighlightColor(backgroundColor: Color = MaterialThemeValues.colorScheme.surface, alpha: Float = 0.3) -> Color {
        backgroundColor.copy(alpha: alpha)
    }

    static func shimmerHighlightColor(backgroundColor: Color = MaterialThemeValues.colorScheme.inverseSurface, alpha: Float = 0.75) -> Color {
        backgroundColor.copy(alpha: alpha)
    }
}

public extension PlaceholderHighlight {
    /// `fade` in the theme's colour.
    static func fade(animationSpec: AnimationSpec = PlaceholderDefaults.fadeAnimationSpec) -> PlaceholderHighlight {
        fade(highlightColor: PlaceholderDefaults.fadeHighlightColor(), animationSpec: animationSpec)
    }

    /// `shimmer` in the theme's colour.
    static func shimmer(animationSpec: AnimationSpec = PlaceholderDefaults.shimmerAnimationSpec,
                        progressForMaxAlpha: Float = 0.6) -> PlaceholderHighlight {
        shimmer(highlightColor: PlaceholderDefaults.shimmerHighlightColor(), animationSpec: animationSpec,
                progressForMaxAlpha: progressForMaxAlpha)
    }
}

public extension Modifier {
    /// A placeholder in the theme's colour and, without a `shape`, the theme's small shape. Call it in composition.
    __consuming func placeholder(visible: Bool, shape: Shape? = nil,
                                 highlight: PlaceholderHighlight? = PlaceholderHighlight.gradient(),
                                 placeholderFadeTransitionSpec: AnimationSpec = .spring(),
                                 contentFadeTransitionSpec: AnimationSpec = .spring()) -> Modifier {
        placeholder(visible: visible, color: PlaceholderDefaults.color(), shape: shape ?? MaterialThemeValues.shapes.small,
                    highlight: highlight, placeholderFadeTransitionSpec: placeholderFadeTransitionSpec,
                    contentFadeTransitionSpec: contentFadeTransitionSpec)
    }
}
#endif
