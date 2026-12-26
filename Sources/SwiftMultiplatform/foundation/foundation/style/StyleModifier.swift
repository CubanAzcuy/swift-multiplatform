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
// Modified for SwiftMultiplatform: translated to Swift; Kotlin's styleable(styleState) without a style, which only throws, is left out.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Lays out, draws and layers this element by what `style` sets, and resolves it again when what it read changes.
    __consuming func styleable(_ styleState: StyleState? = nil, _ style: Style) -> Modifier {
        style.isEmpty ? self : then(StyleElement(styleState: styleState, style: style)).then(StyleInnerElement())
    }
    /// Kotlin's vararg styles, for two and three (the generator of `Modifier.` starters can't forward a list of any length).
    __consuming func styleable(_ styleState: StyleState?, _ style1: Style, _ style2: Style) -> Modifier {
        styleable(styleState, style1.then(style2))
    }
    __consuming func styleable(_ styleState: StyleState?, _ style1: Style, _ style2: Style, _ style3: Style) -> Modifier {
        styleable(styleState, style1.then(style2).then(style3))
    }
    /// Any number of them, each over the ones before.
    __consuming func styleable(_ styleState: StyleState?, _ styles: [Style]) -> Modifier {
        guard let first = styles.first else { return self }
        return styleable(styleState, styles.dropFirst().reduce(first) { $0.then($1) })
    }
    /// The same, for a component that reads its own properties from a StyleResolver.
    __consuming func styleable(_ styleResolver: StyleResolver) -> Modifier {
        self.styleResolver(styleResolver)
            .styleExternalPadding(styleResolver)
            .styleGraphicsLayer(styleResolver)
            .stylePlacement(styleResolver)
            .styleAppearance(styleResolver)
            .styleBorderPadding(styleResolver)
            .styleContentPadding(styleResolver)
    }
}
#endif
