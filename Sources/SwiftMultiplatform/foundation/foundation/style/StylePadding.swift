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
// Modified for SwiftMultiplatform: translated to Swift: there is no PaddingValues type, so the padding is a node of its own that asks the resolver while measuring.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    __consuming func styleContentPadding(_ styleResolver: StyleResolver) -> Modifier {
        then(StylePaddingElement(resolver: styleResolver, kind: .content))
    }
    __consuming func styleExternalPadding(_ styleResolver: StyleResolver) -> Modifier {
        then(StylePaddingElement(resolver: styleResolver, kind: .external))
    }
    __consuming func styleBorderPadding(_ styleResolver: StyleResolver) -> Modifier {
        then(StylePaddingElement(resolver: styleResolver, kind: .border))
    }
}

enum StylePaddingKind { case content, external, border }

struct StylePaddingElement: ModifierNodeElement {
    let resolver: StyleResolver
    let kind: StylePaddingKind
    static func == (a: StylePaddingElement, b: StylePaddingElement) -> Bool { a.resolver === b.resolver && a.kind == b.kind }
    func create() -> StylePaddingNode { StylePaddingNode(resolver, kind) }
    func update(_ node: StylePaddingNode) {
        node.resolver = resolver
        node.kind = kind
        node.invalidateMeasurement()
    }
}

final class StylePaddingNode: ModifierNode, LayoutModifierNode, ObserverModifierNode {
    var resolver: StyleResolver
    var kind: StylePaddingKind
    init(_ resolver: StyleResolver, _ kind: StylePaddingKind) {
        self.resolver = resolver
        self.kind = kind
        super.init()
    }

    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        var start: Dp = 0, top: Dp = 0, end: Dp = 0, bottom: Dp = 0
        observeReads {
            resolver.resolve { values in
                switch kind {
                case .content:
                    start = values.value(contentPaddingStartProperty); end = values.value(contentPaddingEndProperty)
                    top = values.value(contentPaddingTopProperty); bottom = values.value(contentPaddingBottomProperty)
                case .external:
                    start = values.value(externalPaddingStartProperty); end = values.value(externalPaddingEndProperty)
                    top = values.value(externalPaddingTopProperty); bottom = values.value(externalPaddingBottomProperty)
                case .border:
                    if let width = values.getOrNull(borderWidthProperty) {
                        let scale = values.density
                        let border = width == 0 ? 1 / scale : width.isNaN ? 0 : (width * scale - 1e-4).rounded(.up) / scale
                        start = border; end = border; top = border; bottom = border
                    }
                }
            }
        }
        let rtl = layoutDirection == .rtl
        let left = PixelGrid.dimension(rtl ? end : start), right = PixelGrid.dimension(rtl ? start : end)
        let above = PixelGrid.dimension(top), below = PixelGrid.dimension(bottom)
        let placeable = measurable.measure(constraints.offset(horizontal: -(left + right), vertical: -(above + below)))
        return layout(constraints.constrainWidth(placeable.width + left + right),
                      constraints.constrainHeight(placeable.height + above + below)) { _ in
            placeable.place(x: left, y: above)
        }
    }

    func onObservedReadsChanged() { invalidateMeasurement() }
}
#endif
