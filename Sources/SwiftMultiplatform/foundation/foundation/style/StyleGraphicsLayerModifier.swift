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
// Modified for SwiftMultiplatform: translated to Swift; a layer's colour filter is a render effect here; the camera distance is set only when the style set it (Kotlin's property default of 1 would replace the layer's 8).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// A graphics layer that exists only while `layerRequired` answers true (asked when placing).
    __consuming func graphicsLayer(layerRequired: (() -> Bool)?, block: @escaping (inout GraphicsLayerScope) -> Void) -> Modifier {
        then(StyleGraphicsLayerElement(layerRequired: layerRequired, block: block))
    }

    __consuming func styleGraphicsLayer(_ styleResolver: StyleResolver) -> Modifier {
        graphicsLayer(layerRequired: {
            styleResolver.resolve { $0.anySet(graphicsLayerPropertySet) || $0.value(clipProperty) }
        }) { scope in
            styleResolver.resolve { values in
                scope.clip = values.value(clipProperty)
                scope.shape = values.value(shapeProperty)
                scope.alpha = values.value(alphaProperty)
                scope.translationX = values.value(translationXProperty)
                scope.translationY = values.value(translationYProperty)
                scope.transformOrigin = TransformOrigin(values.value(transformOriginXProperty), values.value(transformOriginYProperty))
                scope.rotationX = values.value(rotationXProperty)
                scope.rotationY = values.value(rotationYProperty)
                scope.rotationZ = values.value(rotationZProperty)
                scope.scaleX = values.value(scaleXProperty)
                scope.scaleY = values.value(scaleYProperty)
                values.ifSet(cameraDistanceProperty) { scope.cameraDistance = $0 }
                scope.renderEffect = values.value(colorFilterProperty).map { .createColorFilterEffect($0) }
            }
        }
    }
}

private let graphicsLayerPropertySet: Set<AnyStyleProperty> = [
    alphaProperty, translationXProperty, translationYProperty, transformOriginXProperty, transformOriginYProperty,
    rotationXProperty, rotationYProperty, rotationZProperty, scaleXProperty, scaleYProperty, cameraDistanceProperty,
    colorFilterProperty,
]

/// Never equal to another, as closures in Compose's chain.
struct StyleGraphicsLayerElement: ModifierNodeElement {
    let layerRequired: (() -> Bool)?
    let block: (inout GraphicsLayerScope) -> Void
    private let token = Token()
    private final class Token {}
    init(layerRequired: (() -> Bool)?, block: @escaping (inout GraphicsLayerScope) -> Void) {
        self.layerRequired = layerRequired
        self.block = block
    }
    static func == (a: StyleGraphicsLayerElement, b: StyleGraphicsLayerElement) -> Bool { a.token === b.token }
    func create() -> StyleGraphicsLayerNode { StyleGraphicsLayerNode(layerRequired, block) }
    func update(_ node: StyleGraphicsLayerNode) {
        node.layerRequired = layerRequired
        node.block = block
        node.invalidatePlacement()
    }
    func inspectableProperties(_ info: inout InspectorInfo) { info.name = "graphicsLayer" }
}

final class StyleGraphicsLayerNode: ModifierNode, LayoutModifierNode, ObserverModifierNode {
    var layerRequired: (() -> Bool)?
    var block: (inout GraphicsLayerScope) -> Void
    init(_ layerRequired: (() -> Bool)?, _ block: @escaping (inout GraphicsLayerScope) -> Void) {
        self.layerRequired = layerRequired
        self.block = block
        super.init()
    }

    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        let placeable = measurable.measure(constraints)
        return layout(placeable.width, placeable.height) { [weak self] _ in
            guard let self else { return }
            var useLayer = true
            if let layerRequired { observeReads { useLayer = layerRequired() } }
            if useLayer {
                placeable.placeWithLayer(x: 0, y: 0) { [weak self] scope in self?.block(&scope) }
            } else {
                placeable.place(x: 0, y: 0)
            }
        }
    }

    func onObservedReadsChanged() { invalidatePlacement() }
}
#endif
