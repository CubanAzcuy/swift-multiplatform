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
// Modified for SwiftMultiplatform: translated to Swift; no fontSynthesis (the port has no such types).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The properties a collected style has set, with their values.
struct StyleProperties {
    var properties: [AnyStyleProperty: Any] = [:]
    subscript<T>(property: StyleProperty<T>) -> T {
        get { properties[property] as? T ?? property.defaultValue() }
        set { properties[property] = newValue }
    }
    func contains(_ property: AnyStyleProperty) -> Bool { properties[property] != nil }
    mutating func clear() { properties.removeAll(keepingCapacity: true) }

    func diff(into changes: inout Set<AnyStyleProperty>, _ other: StyleProperties) {
        changes.removeAll(keepingCapacity: true)
        for (property, value) in properties {
            if let old = other.properties[property], styleValuesEqual(value, old) { continue }
            changes.insert(property)
        }
        for property in other.properties.keys where !contains(property) { changes.insert(property) }
    }
}

private func dp(_ name: String) -> ProvidableStyleProperty<Dp> {
    stylePropertyOf(name, { a, b, t in
        let x = a.isNaN || a < 0 ? 0 : a, y = b.isNaN || b < 0 ? 0 : b
        return x + (y - x) * CGFloat(t)
    }) { 0 }
}
private func number(_ name: String, _ value: CGFloat) -> ProvidableStyleProperty<CGFloat> {
    stylePropertyOf(name, { a, b, t in a + (b - a) * CGFloat(t) }) { value }     // typed: no casts on each frame
}

let contentPaddingStartProperty = dp("contentPaddingStart")
let contentPaddingEndProperty = dp("contentPaddingEnd")
let contentPaddingTopProperty = dp("contentPaddingTop")
let contentPaddingBottomProperty = dp("contentPaddingBottom")
let externalPaddingStartProperty = dp("externalPaddingStart")
let externalPaddingEndProperty = dp("externalPaddingEnd")
let externalPaddingTopProperty = dp("externalPaddingTop")
let externalPaddingBottomProperty = dp("externalPaddingBottom")
let widthProperty = stylePropertyOf("width") { Breadth.None }
let heightProperty = stylePropertyOf("height") { Breadth.None }
let leftProperty = dp("left")
let rightProperty = dp("right")
let topProperty = dp("top")
let bottomProperty = dp("bottom")
let minWidthProperty = dp("minWidth")
let maxWidthProperty = dp("maxWidth")
let minHeightProperty = dp("minHeight")
let maxHeightProperty = dp("maxHeight")
let borderFillProperty = stylePropertyOf("borderFill") { StyleFill.None }
let borderWidthProperty = dp("borderWidth")
let backgroundProperty = stylePropertyOf("background") { StyleFill.None }
let foregroundProperty = stylePropertyOf("foreground") { StyleFill.None }
let clipProperty = stylePropertyOf("clip") { false }
let shapeProperty = stylePropertyOf("shape", { a, b, t in styleLerp(a, b, t) }) { RectangleShape }
let dropShadowProperty = stylePropertyOf("dropShadow") { Shadows.None }
let innerShadowProperty = stylePropertyOf("innerShadow") { Shadows.None }
let alphaProperty = number("alpha", 1)
let scaleXProperty = number("scaleX", 1)
let scaleYProperty = number("scaleY", 1)
let translationXProperty = number("translationX", 0)
let translationYProperty = number("translationY", 0)
let rotationXProperty = number("rotationX", 0)
let rotationYProperty = number("rotationY", 0)
let rotationZProperty = number("rotationZ", 0)
let transformOriginXProperty = number("transformOriginX", TransformOrigin.center.pivotFractionX)
let transformOriginYProperty = number("transformOriginY", TransformOrigin.center.pivotFractionY)
let cameraDistanceProperty = number("cameraDistance", 1)
let zIndexProperty = number("zIndex", 0)
let colorFilterProperty: ProvidableStyleProperty<ColorFilter?> = stylePropertyOf("colorFilter") { nil }
let contentFillLocal = styleLocalOf("contentFill") { StyleFill.None }

public extension StylePropertyAccessorScope {
    var contentFill: StyleFill { value(contentFillLocal) }
    var contentColor: Color { value(contentFillLocal).asColor() }
    var contentBrush: Brush? { value(contentFillLocal).asBrush() }
}

let fontFamilyLocal = styleLocalOf("fontFamily") { FontFamily.Default }
let textIndentFirstLineLocal = styleLocalOf("textIndentFirstLine") { TextUnit.Unspecified }
let textIndentRestLineLocal = styleLocalOf("textIndentRestLine") { TextUnit.Unspecified }
let fontSizeLocal = styleLocalOf("fontSize") { TextUnit.Unspecified }
let lineHeightLocal = styleLocalOf("lineHeight") { TextUnit.Unspecified }
let baselineShiftLocal = styleLocalOf("baselineShift") { BaselineShift.None }
let lineBreakLocal: ProvidableStyleProperty<LineBreak?> = styleLocalOf("lineBreak") { nil }
let textDecorationLocal = styleLocalOf("textDecoration") { TextDecoration.None }
let letterSpacingLocal = styleLocalOf("letterSpacing") { TextUnit.Unspecified }
let fontStyleLocal = styleLocalOf("fontStyle") { FontStyle.Normal }
let textAlignLocal = styleLocalOf("textAlign") { TextAlign.Unspecified }
let textDirectionLocal = styleLocalOf("textDirection") { TextDirection.unspecified }
let hyphensLocal = styleLocalOf("hyphens") { Hyphens.Unspecified }
let textMotionLocal = styleLocalOf("textMotion", { a, b, _ in a == b ? a : TextMotion.Animated }) { TextMotion.Static }
let fontSynthesisLocal = styleLocalOf("fontSynthesis") { FontSynthesis.None }
let fontWeightLocal = styleLocalOf("fontWeight", { a, b, t in lerp(a, b, t) }) { FontWeight.normal }
#endif
