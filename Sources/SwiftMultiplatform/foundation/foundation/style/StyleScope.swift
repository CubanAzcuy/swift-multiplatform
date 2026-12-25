/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift: fractions of size are width(fraction:), PaddingValues are EdgeInsets.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public protocol StyleStateScope {
    var state: StyleState { get }
    /// Runs `block` as part of the style when `active` answers true for `key`.
    func state<T>(_ key: StyleStateKey<T>, _ block: () -> Void, active: (StyleStateKey<T>, StyleState) -> Bool)
}

public extension StyleStateScope {
    func state(_ key: StyleStateKey<Bool>, _ block: () -> Void) { state(key, block) { key, state in state[key] } }
}

public protocol ContentPaddingScope {
    func contentPaddingStart(_ value: Dp)
    func contentPaddingEnd(_ value: Dp)
    func contentPaddingTop(_ value: Dp)
    func contentPaddingBottom(_ value: Dp)
}

public extension ContentPaddingScope {
    func contentPaddingHorizontal(_ value: Dp) { contentPaddingStart(value); contentPaddingEnd(value) }
    func contentPaddingVertical(_ value: Dp) { contentPaddingTop(value); contentPaddingBottom(value) }
    func contentPadding(_ value: Dp) { contentPaddingHorizontal(value); contentPaddingVertical(value) }
    func contentPadding(start: Dp, top: Dp, end: Dp, bottom: Dp) {
        contentPaddingStart(start); contentPaddingTop(top); contentPaddingEnd(end); contentPaddingBottom(bottom)
    }
    func contentPadding(horizontal: Dp, vertical: Dp) { contentPaddingHorizontal(horizontal); contentPaddingVertical(vertical) }
}

public protocol ExternalPaddingScope {
    func externalPaddingStart(_ value: Dp)
    func externalPaddingEnd(_ value: Dp)
    func externalPaddingTop(_ value: Dp)
    func externalPaddingBottom(_ value: Dp)
}

public extension ExternalPaddingScope {
    func externalPaddingHorizontal(_ value: Dp) { externalPaddingStart(value); externalPaddingEnd(value) }
    func externalPaddingVertical(_ value: Dp) { externalPaddingTop(value); externalPaddingBottom(value) }
    func externalPadding(_ value: Dp) { externalPaddingHorizontal(value); externalPaddingVertical(value) }
    func externalPadding(start: Dp, top: Dp, end: Dp, bottom: Dp) {
        externalPaddingStart(start); externalPaddingTop(top); externalPaddingEnd(end); externalPaddingBottom(bottom)
    }
    func externalPadding(horizontal: Dp, vertical: Dp) { externalPaddingHorizontal(horizontal); externalPaddingVertical(vertical) }
}

public extension ExternalPaddingScope where Self: CustomStyleScope {
    /// Padding values as `Modifier.padding(EdgeInsets)` has them: left and right are sides of the screen.
    func externalPadding(_ paddingValues: EdgeInsets) {
        let rtl = currentValue(LocalLayoutDirection) == .rtl
        externalPadding(start: rtl ? paddingValues.right : paddingValues.left, top: paddingValues.top,
                        end: rtl ? paddingValues.left : paddingValues.right, bottom: paddingValues.bottom)
    }
}

public extension ContentPaddingScope where Self: CustomStyleScope {
    /// Padding values as `Modifier.padding(EdgeInsets)` has them: left and right are sides of the screen.
    func contentPadding(_ paddingValues: EdgeInsets) {
        let rtl = currentValue(LocalLayoutDirection) == .rtl
        contentPadding(start: rtl ? paddingValues.right : paddingValues.left, top: paddingValues.top,
                       end: rtl ? paddingValues.left : paddingValues.right, bottom: paddingValues.bottom)
    }
}

public protocol BorderScope {
    func borderWidth(_ value: Dp)
    func borderColor(_ value: Color)
    func borderBrush(_ value: Brush)
}

public extension BorderScope {
    func border(_ width: Dp, _ color: Color) { borderWidth(width); borderColor(color) }
    func border(_ width: Dp, _ brush: Brush) { borderWidth(width); borderBrush(brush) }
}

public protocol SizeScope {
    func width(_ value: Dp)
    func height(_ value: Dp)
    /// A fraction (0...1) of the space offered.
    func width(fraction: CGFloat)
    func height(fraction: CGFloat)
}

public extension SizeScope {
    func size(_ width: Dp, _ height: Dp) { self.width(width); self.height(height) }
    func size(_ value: Dp) { width(value); height(value) }
    func size(_ value: DpSize) { width(value.width); height(value.height) }
    func fillHeight() { height(fraction: 1) }
    func fillWidth() { width(fraction: 1) }
    func fillSize() { width(fraction: 1); height(fraction: 1) }
}

public protocol PositionScope {
    func left(_ value: Dp)
    func top(_ value: Dp)
    func right(_ value: Dp)
    func bottom(_ value: Dp)
}

public protocol MinSizeScope {
    func minWidth(_ value: Dp)
    func minHeight(_ value: Dp)
}

public extension MinSizeScope {
    func minSize(_ size: DpSize) { minWidth(size.width); minHeight(size.height) }
    func minSize(_ width: Dp, _ height: Dp) { minWidth(width); minHeight(height) }
}

public protocol MaxSizeScope {
    func maxWidth(_ value: Dp)
    func maxHeight(_ value: Dp)
}

public extension MaxSizeScope {
    func maxSize(_ size: DpSize) { maxWidth(size.width); maxHeight(size.height) }
    func maxSize(_ width: Dp, _ height: Dp) { maxWidth(width); maxHeight(height) }
}

public protocol AlphaScope {
    func alpha(_ value: CGFloat)
}

public protocol ScaleScope {
    func scaleX(_ value: CGFloat)
    func scaleY(_ value: CGFloat)
}

public extension ScaleScope {
    func scale(_ value: CGFloat) { scaleX(value); scaleY(value) }
    func scale(_ x: CGFloat, _ y: CGFloat) { scaleX(x); scaleY(y) }
}

public protocol TranslationScope {
    func translationX(_ value: CGFloat)
    func translationY(_ value: CGFloat)
}

public extension TranslationScope {
    func translation(_ x: CGFloat, _ y: CGFloat) { translationX(x); translationY(y) }
    func translation(_ offset: CGPoint) { translationX(offset.x); translationY(offset.y) }
}

public protocol RotationScope {
    func rotationX(_ value: CGFloat)
    func rotationY(_ value: CGFloat)
    func rotationZ(_ value: CGFloat)
}

public extension RotationScope {
    func rotation(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) { rotationX(x); rotationY(y); rotationZ(z) }
}

public protocol ColorFilterScope {
    func colorFilter(_ value: ColorFilter?)
}

public protocol TransformOriginScope {
    func transformOriginX(_ value: CGFloat)
    func transformOriginY(_ value: CGFloat)
}

public extension TransformOriginScope {
    func transformOrigin(_ value: TransformOrigin) { transformOriginX(value.pivotFractionX); transformOriginY(value.pivotFractionY) }
}

public protocol ClipScope {
    func clip(_ value: Bool)
}

public extension ClipScope {
    func clip() { clip(true) }
}

public protocol ZIndexScope {
    func zIndex(_ value: CGFloat)
}

public protocol BackgroundScope {
    func background(_ color: Color)
    func background(_ value: Brush)
}

public protocol ForegroundScope {
    func foreground(_ value: Color)
    func foreground(_ value: Brush)
}

public protocol ShapeScope {
    func shape(_ value: Shape)
}

/// Compose's ShadowScope of styles. The name without Style is the one of `Modifier.dropShadow`.
public protocol StyleShadowScope {
    func dropShadow(_ value: GraphicsShadow...)
    func innerShadow(_ value: GraphicsShadow...)
}

public protocol AnimateStyleScope {
    /// Properties set in `block` move with `toSpec` when they take effect and with `fromSpec` when they stop.
    func animate(toSpec: AnimationSpec, fromSpec: AnimationSpec, _ block: () -> Void)
}

public extension AnimateStyleScope {
    func animate(_ block: () -> Void) { animate(toSpec: DefaultSpringSpec, fromSpec: DefaultSpringSpec, block) }
    func animate(_ spec: AnimationSpec, _ block: () -> Void) { animate(toSpec: spec, fromSpec: spec, block) }
}

public protocol TextStyleScope {
    func textStyle(_ value: TextStyle)
}

public protocol ContentColorScope {
    func contentColor(_ value: Color)
    func contentBrush(_ value: Brush)
}

public protocol TextDecorationScope {
    func textDecoration(_ value: TextDecoration)
}

public protocol FontFamilyScope {
    func fontFamily(_ value: FontFamily)
}

public protocol TextIndentScope {
    func textIndent(_ value: TextIndent)
}

public protocol FontSizeScope {
    func fontSize(_ value: TextUnit)
}

public protocol LineHeightScope {
    func lineHeight(_ value: TextUnit)
}

public protocol LetterSpacingScope {
    func letterSpacing(_ value: TextUnit)
}

public protocol BaselineShiftScope {
    func baselineShift(_ value: BaselineShift)
}

public protocol FontWeightScope {
    func fontWeight(_ value: FontWeight)
}

public protocol FontStyleScope {
    func fontStyle(_ value: FontStyle)
}

public protocol TextDirectionScope {
    func textDirection(_ value: TextDirection)
}

public protocol TextAlignScope {
    func textAlign(_ value: TextAlign)
}

public protocol LineBreakScope {
    func lineBreak(_ value: LineBreak)
}

public protocol HyphensScope {
    func hyphens(_ value: Hyphens)
}

public protocol TextMotionScope {
    func textMotion(_ value: TextMotion)
}

public protocol FontSynthesisScope {
    func fontSynthesis(_ value: FontSynthesis)
}

public protocol LayoutStyleScope: ContentPaddingScope, ExternalPaddingScope, SizeScope, PositionScope, MinSizeScope, MaxSizeScope {}

public protocol LayerStyleScope: AlphaScope, ScaleScope, TranslationScope, RotationScope, TransformOriginScope, ColorFilterScope,
    ClipScope, ZIndexScope {}

public protocol DrawStyleScope: BorderScope, BackgroundScope, ForegroundScope, ShapeScope, StyleShadowScope {}

public protocol TextStyleStyleScope: TextStyleScope, ContentColorScope, TextDecorationScope, FontFamilyScope, TextIndentScope,
    FontSizeScope, LineHeightScope, LetterSpacingScope, BaselineShiftScope, FontWeightScope, FontStyleScope, TextDirectionScope,
    TextAlignScope, LineBreakScope, HyphensScope, TextMotionScope, FontSynthesisScope {}

/// What a `Style { }` block is given.
public protocol StyleScope: CustomStyleScope, StyleStateScope, AnimateStyleScope, LayoutStyleScope, LayerStyleScope, DrawStyleScope,
    TextStyleStyleScope {}

public extension StyleScope {
    func apply(_ style: Style) { style.applyStyle(self) }
}
#endif
