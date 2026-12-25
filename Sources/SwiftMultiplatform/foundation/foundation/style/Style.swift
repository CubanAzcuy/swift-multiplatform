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
// Modified for SwiftMultiplatform: translated to Swift: a style is a struct holding its blocks, so then() and equality are the joined lists (no CombinedStyle class); toCommonStyle() no longer writes transformOriginY into translationY.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// `Style { scope in scope.background(.red); scope.pressed { scope.alpha(0.7) } }`.
public struct Style: CustomStyle, Equatable {
    private final class Block {
        let run: (StyleScope) -> Void
        init(_ run: @escaping (StyleScope) -> Void) { self.run = run }
    }
    private let blocks: [Block]
    private init(blocks: [Block]) { self.blocks = blocks }
    public init(_ block: @escaping (StyleScope) -> Void) { blocks = [Block(block)] }
    public init(_ style1: Style, _ style2: Style, _ styles: Style...) { blocks = ([style1, style2] + styles).flatMap(\.blocks) }
    public init(styles: [Style]) { blocks = styles.flatMap(\.blocks) }
    /// The empty style (Kotlin's `Style` companion).
    public static var Empty: Style { Style(blocks: []) }
    public var isEmpty: Bool { blocks.isEmpty }

    public func applyStyle(_ scope: StyleScope) { for block in blocks { block.run(scope) } }
    public func then(_ other: Style) -> Style { Style(blocks: blocks + other.blocks) }
    public static func == (a: Style, b: Style) -> Bool { a.blocks.elementsEqual(b.blocks, by: ===) }

    public func toCommonStyle() -> CommonStyle {
        CommonStyle { scope in applyStyle(StyleScopeOnCommonStyle(scope)) }
    }
}

/// A StyleScope over a CommonStyleScope: what a style sets becomes the built-in style properties.
private final class StyleScopeOnCommonStyle: StyleScope, CommonStyleScope {
    private let base: CommonStyleScope
    init(_ base: CommonStyleScope) { self.base = base }

    var density: CGFloat { base.density }
    var fontScale: CGFloat { base.fontScale }
    var state: StyleState { base.state }
    func currentValue<T>(_ local: CompositionLocal<T>) -> T { base.currentValue(local) }
    func provide<T>(_ property: ProvidableStyleProperty<T>, _ value: T) { base.provide(property, value) }
    func state<T>(_ key: StyleStateKey<T>, _ block: () -> Void, active: (StyleStateKey<T>, StyleState) -> Bool) {
        base.state(key, block, active: active)
    }
    func animate(toSpec: AnimationSpec, fromSpec: AnimationSpec, _ block: () -> Void) {
        base.animate(toSpec: toSpec, fromSpec: fromSpec, block)
    }
    func provideNestedStyle(_ key: NestedStyleKey, _ style: CommonStyle) { base.provideNestedStyle(key, style) }
    func applyNestedStyle(_ key: NestedStyleKey) { base.applyNestedStyle(key) }
    func styleLayer(_ block: () -> Void) { base.styleLayer(block) }

    func contentPaddingStart(_ value: Dp) { provide(contentPaddingStartProperty, value) }
    func contentPaddingEnd(_ value: Dp) { provide(contentPaddingEndProperty, value) }
    func contentPaddingTop(_ value: Dp) { provide(contentPaddingTopProperty, value) }
    func contentPaddingBottom(_ value: Dp) { provide(contentPaddingBottomProperty, value) }
    func externalPaddingStart(_ value: Dp) { provide(externalPaddingStartProperty, value) }
    func externalPaddingEnd(_ value: Dp) { provide(externalPaddingEndProperty, value) }
    func externalPaddingTop(_ value: Dp) { provide(externalPaddingTopProperty, value) }
    func externalPaddingBottom(_ value: Dp) { provide(externalPaddingBottomProperty, value) }
    func width(_ value: Dp) { provide(widthProperty, Breadth(value)) }
    func height(_ value: Dp) { provide(heightProperty, Breadth(value)) }
    func width(fraction: CGFloat) { provide(widthProperty, Breadth(fraction: fraction)) }
    func height(fraction: CGFloat) { provide(heightProperty, Breadth(fraction: fraction)) }
    func left(_ value: Dp) { provide(leftProperty, value) }
    func top(_ value: Dp) { provide(topProperty, value) }
    func right(_ value: Dp) { provide(rightProperty, value) }
    func bottom(_ value: Dp) { provide(bottomProperty, value) }
    func minWidth(_ value: Dp) { provide(minWidthProperty, value) }
    func minHeight(_ value: Dp) { provide(minHeightProperty, value) }
    func maxWidth(_ value: Dp) { provide(maxWidthProperty, value) }
    func maxHeight(_ value: Dp) { provide(maxHeightProperty, value) }
    func alpha(_ value: CGFloat) { provide(alphaProperty, value) }
    func scaleX(_ value: CGFloat) { provide(scaleXProperty, value) }
    func scaleY(_ value: CGFloat) { provide(scaleYProperty, value) }
    func translationX(_ value: CGFloat) { provide(translationXProperty, value) }
    func translationY(_ value: CGFloat) { provide(translationYProperty, value) }
    func rotationX(_ value: CGFloat) { provide(rotationXProperty, value) }
    func rotationY(_ value: CGFloat) { provide(rotationYProperty, value) }
    func rotationZ(_ value: CGFloat) { provide(rotationZProperty, value) }
    func transformOriginX(_ value: CGFloat) { provide(transformOriginXProperty, value) }
    func transformOriginY(_ value: CGFloat) { provide(transformOriginYProperty, value) }
    func colorFilter(_ value: ColorFilter?) { provide(colorFilterProperty, value) }
    func clip(_ value: Bool) { provide(clipProperty, value) }
    func zIndex(_ value: CGFloat) { provide(zIndexProperty, value) }
    func borderWidth(_ value: Dp) { provide(borderWidthProperty, value) }
    func borderColor(_ value: Color) { provide(borderFillProperty, StyleFill(value)) }
    func borderBrush(_ value: Brush) { provide(borderFillProperty, StyleFill(value)) }
    func background(_ color: Color) { provide(backgroundProperty, StyleFill(color)) }
    func background(_ value: Brush) { provide(backgroundProperty, StyleFill(value)) }
    func foreground(_ value: Color) { provide(foregroundProperty, StyleFill(value)) }
    func foreground(_ value: Brush) { provide(foregroundProperty, StyleFill(value)) }
    func shape(_ value: Shape) { provide(shapeProperty, value) }
    func dropShadow(_ value: GraphicsShadow...) { provide(dropShadowProperty, Shadows(value)) }
    func innerShadow(_ value: GraphicsShadow...) { provide(innerShadowProperty, Shadows(value)) }
    func textStyle(_ value: TextStyle) {
        if let brush = value.brush { contentBrush(brush) } else if let color = value.color, color.isSpecified { contentColor(color) }
        if let v = value.textDecoration { textDecoration(v) }
        if let v = value.fontFamily { fontFamily(v) }
        if let v = value.paragraph.textIndent { textIndent(v) }
        if value.given.contains(.size) { fontSize(value.fontSize) }
        if value.lineHeight.isSpecified { lineHeight(value.lineHeight) }
        if value.letterSpacing.isSpecified { letterSpacing(value.letterSpacing) }
        if let v = value.baselineShift { baselineShift(v) }
        if value.given.contains(.weight) { fontWeight(value.fontWeight) }
        if value.given.contains(.italic) { fontStyle(value.fontStyle) }
        if value.textDirection != .unspecified { textDirection(value.textDirection) }
        if value.textAlign != .unspecified { textAlign(value.textAlign) }
        if let v = value.paragraph.lineBreak { lineBreak(v) }
        if value.paragraph.hyphens.isSpecified { hyphens(value.paragraph.hyphens) }
        if let motion = value.paragraph.textMotion { textMotion(motion) }
        if let v = value.fontSynthesis { fontSynthesis(v) }
    }
    func contentColor(_ value: Color) { provide(contentFillLocal, StyleFill(value)) }
    func contentBrush(_ value: Brush) { provide(contentFillLocal, StyleFill(value)) }
    func textDecoration(_ value: TextDecoration) { provide(textDecorationLocal, value) }
    func fontFamily(_ value: FontFamily) { provide(fontFamilyLocal, value) }
    func textIndent(_ value: TextIndent) {
        provide(textIndentFirstLineLocal, value.firstLine)
        provide(textIndentRestLineLocal, value.restLine)
    }
    func fontSize(_ value: TextUnit) { provide(fontSizeLocal, value) }
    func lineHeight(_ value: TextUnit) { provide(lineHeightLocal, value) }
    func letterSpacing(_ value: TextUnit) { provide(letterSpacingLocal, value) }
    func baselineShift(_ value: BaselineShift) { provide(baselineShiftLocal, value) }
    func fontWeight(_ value: FontWeight) { provide(fontWeightLocal, value) }
    func fontStyle(_ value: FontStyle) { provide(fontStyleLocal, value) }
    func textDirection(_ value: TextDirection) { provide(textDirectionLocal, value) }
    func textAlign(_ value: TextAlign) { provide(textAlignLocal, value) }
    func lineBreak(_ value: LineBreak) { provide(lineBreakLocal, value) }
    func hyphens(_ value: Hyphens) { provide(hyphensLocal, value) }
    func textMotion(_ value: TextMotion) { provide(textMotionLocal, value) }
    func fontSynthesis(_ value: FontSynthesis) { provide(fontSynthesisLocal, value) }
}
#endif
