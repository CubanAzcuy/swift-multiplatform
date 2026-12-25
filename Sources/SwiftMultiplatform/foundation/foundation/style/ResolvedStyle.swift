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
// Modified for SwiftMultiplatform: translated to Swift: values are kept in points (layout here is in points, so nothing is converted by density when resolving); animated properties are one bit set; no fontSynthesis.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Runs a Style for a `styleable` node: the values it set, those before, and the animations between them.
final class ResolvedStyle: StyleScope {
    private var currentDensity = Density(density: 1)
    private var node: StyleOuterNode?
    private var properties: StyleableProperties?
    private var previous: StyleableProperties?
    private var inFlightAnimationProperties: StyleableProperties?
    private var fromProperties: StyleableProperties?
    private var toSpecs: [Int: AnimationSpec] = [:]
    private var fromSpecs: [Int: AnimationSpec] = [:]
    private var previousFromSpecs: [Int: AnimationSpec] = [:]
    /// Ids set inside an `animate` block. Kept from one build to the next.
    private var animated: UInt64 = 0
    private var defaultToSpec: AnimationSpec?
    private var defaultFromSpec: AnimationSpec?
    private var animations: StyleableAnimations?

    func build(_ style: Style, _ node: StyleOuterNode, _ density: Density) {
        startBuild(node, density)
        style.applyStyle(self)
        doneBuild()
    }

    func close() {
        animations?.close()
        animations = nil
    }

    var animatingFlags: Int { animations?.phaseFlags ?? 0 }

    private func lerpInto(_ ids: UInt64, _ target: inout StyleableProperties) {
        guard let animations, let from = fromProperties ?? previous, let to = properties else { return }
        lerp(from, to, animations, ids, &target)
    }

    /// The values now: what the style set, with the animating ones of `flags`' phases on their way.
    func resolveInto(_ flags: Int, _ target: inout StyleableProperties) {
        target = properties ?? StyleableProperties()
        guard let animations, let from = fromProperties ?? previous else { return }
        let to = target
        if animations.isEmpty {
            fromProperties = nil
            self.animations = nil
            return
        }
        let ids = widenColorsAndBrushes(animations.inFlight()) & propertiesFor(flags: flags)
        if ids == 0 { return }
        lerp(from, to, animations, ids, &target)
    }

    var values: StyleableProperties { properties ?? StyleableProperties() }

    var density: CGFloat { currentDensity.density }
    var fontScale: CGFloat { currentDensity.fontScale }
    var state: StyleState { node!.state }
    func currentValue<T>(_ local: CompositionLocal<T>) -> T { node!.currentValueOf(local) }

    func contentPaddingStart(_ value: Dp) { record(StyleId.contentPaddingStart); properties?.set_contentPaddingStart(value) }
    func contentPaddingEnd(_ value: Dp) { record(StyleId.contentPaddingEnd); properties?.set_contentPaddingEnd(value) }
    func contentPaddingTop(_ value: Dp) { record(StyleId.contentPaddingTop); properties?.set_contentPaddingTop(value) }
    func contentPaddingBottom(_ value: Dp) { record(StyleId.contentPaddingBottom); properties?.set_contentPaddingBottom(value) }
    func externalPaddingStart(_ value: Dp) { record(StyleId.externalPaddingStart); properties?.set_externalPaddingStart(value) }
    func externalPaddingEnd(_ value: Dp) { record(StyleId.externalPaddingEnd); properties?.set_externalPaddingEnd(value) }
    func externalPaddingTop(_ value: Dp) { record(StyleId.externalPaddingTop); properties?.set_externalPaddingTop(value) }
    func externalPaddingBottom(_ value: Dp) { record(StyleId.externalPaddingBottom); properties?.set_externalPaddingBottom(value) }
    func borderWidth(_ value: Dp) { record(StyleId.borderWidth); properties?.set_borderWidth(value) }
    func borderColor(_ value: Color) {
        record(StyleId.borderColor); record(StyleId.borderBrush); properties?.set_borderColor(value)
    }
    func borderBrush(_ value: Brush) {
        record(StyleId.borderColor); record(StyleId.borderBrush); properties?.set_borderBrush(value)
    }
    func width(_ value: Dp) { record(StyleId.width); properties?.set_width(value) }
    func height(_ value: Dp) { record(StyleId.height); properties?.set_height(value) }
    func width(fraction: CGFloat) { record(StyleId.widthFraction); properties?.set_widthFraction(fraction) }
    func height(fraction: CGFloat) { record(StyleId.heightFraction); properties?.set_heightFraction(fraction) }
    func left(_ value: Dp) { record(StyleId.left); properties?.set_left(value) }
    func top(_ value: Dp) { record(StyleId.top); properties?.set_top(value) }
    func right(_ value: Dp) { record(StyleId.right); properties?.set_right(value) }
    func bottom(_ value: Dp) { record(StyleId.bottom); properties?.set_bottom(value) }
    func minWidth(_ value: Dp) { record(StyleId.minWidth); properties?.set_minWidth(value) }
    func minHeight(_ value: Dp) { record(StyleId.minHeight); properties?.set_minHeight(value) }
    func maxWidth(_ value: Dp) { record(StyleId.maxWidth); properties?.set_maxWidth(value) }
    func maxHeight(_ value: Dp) { record(StyleId.maxHeight); properties?.set_maxHeight(value) }
    func alpha(_ value: CGFloat) { record(StyleId.alpha); properties?.set_alpha(value) }
    func scaleX(_ value: CGFloat) { record(StyleId.scaleX); properties?.set_scaleX(value) }
    func scaleY(_ value: CGFloat) { record(StyleId.scaleY); properties?.set_scaleY(value) }
    func translationX(_ value: CGFloat) { record(StyleId.translationX); properties?.set_translationX(value) }
    func translationY(_ value: CGFloat) { record(StyleId.translationY); properties?.set_translationY(value) }
    func rotationX(_ value: CGFloat) { record(StyleId.rotationX); properties?.set_rotationX(value) }
    func rotationY(_ value: CGFloat) { record(StyleId.rotationY); properties?.set_rotationY(value) }
    func rotationZ(_ value: CGFloat) { record(StyleId.rotationZ); properties?.set_rotationZ(value) }
    func transformOriginX(_ value: CGFloat) { record(StyleId.transformOriginX); properties?.set_transformOriginX(value) }
    func transformOriginY(_ value: CGFloat) { record(StyleId.transformOriginY); properties?.set_transformOriginY(value) }
    func colorFilter(_ value: ColorFilter?) { record(StyleId.colorFilter); properties?.set_colorFilter(value) }
    func clip(_ value: Bool) { record(StyleId.clip); properties?.set_clip(value) }
    func zIndex(_ value: CGFloat) { record(StyleId.zIndex); properties?.set_zIndex(value) }
    func background(_ color: Color) {
        record(StyleId.backgroundColor); record(StyleId.backgroundBrush); properties?.set_backgroundColor(color)
    }
    func background(_ value: Brush) {
        record(StyleId.backgroundColor); record(StyleId.backgroundBrush); properties?.set_backgroundBrush(value)
    }
    func foreground(_ value: Color) {
        record(StyleId.foregroundColor); record(StyleId.foregroundBrush); properties?.set_foregroundColor(value)
    }
    func foreground(_ value: Brush) {
        record(StyleId.foregroundColor); record(StyleId.foregroundBrush); properties?.set_foregroundBrush(value)
    }
    func shape(_ value: Shape) { record(StyleId.shape); properties?.set_shape(value) }
    func dropShadow(_ value: GraphicsShadow...) { record(StyleId.dropShadow); properties?.set_dropShadow(Shadows(value)) }
    func innerShadow(_ value: GraphicsShadow...) { record(StyleId.innerShadow); properties?.set_innerShadow(Shadows(value)) }

    func animate(toSpec: AnimationSpec, fromSpec: AnimationSpec, _ block: () -> Void) {
        let previousToSpec = defaultToSpec, previousFromSpec = defaultFromSpec
        defaultToSpec = toSpec
        defaultFromSpec = fromSpec
        block()
        defaultToSpec = previousToSpec
        defaultFromSpec = previousFromSpec
    }

    func textStyle(_ value: TextStyle) {
        if let color = value.color, color.isSpecified { contentColor(color) }
        if let brush = value.brush { contentBrush(brush) }
        if value.given.contains(.size) { fontSize(value.fontSize) }
        if value.letterSpacing.isSpecified { letterSpacing(value.letterSpacing) }
        if value.given.contains(.italic) { fontStyle(value.fontStyle) }
        if let v = value.baselineShift, v.isSpecified { baselineShift(v) }
        if value.given.contains(.weight) { fontWeight(value.fontWeight) }
        if let v = value.textDecoration { textDecoration(v) }
        if let v = value.fontFamily { fontFamily(v) }
        if let v = value.paragraph.textIndent { textIndent(v) }
        if value.lineHeight.isSpecified { lineHeight(value.lineHeight) }
        if let v = value.paragraph.lineBreak { lineBreak(v) }
        if value.paragraph.hyphens.isSpecified { hyphens(value.paragraph.hyphens) }
        if let motion = value.paragraph.textMotion { textMotion(motion) }
        if let v = value.fontSynthesis { fontSynthesis(v) }
        if value.textDirection != .unspecified { textDirection(value.textDirection) }
        if value.textAlign != .unspecified { textAlign(value.textAlign) }
    }

    func contentColor(_ value: Color) {
        record(StyleId.contentColor); record(StyleId.contentBrush); properties?.set_contentColor(value)
    }
    func contentBrush(_ value: Brush) {
        record(StyleId.contentColor); record(StyleId.contentBrush); properties?.set_contentBrush(value)
    }
    func textDecoration(_ value: TextDecoration) { record(StyleId.textDecoration); properties?.set_textDecoration(value) }
    func fontFamily(_ value: FontFamily) { record(StyleId.fontFamily); properties?.set_fontFamily(value) }
    func textIndent(_ value: TextIndent) { record(StyleId.textIndent); properties?.set_textIndent(value) }
    func fontSize(_ value: TextUnit) { record(StyleId.fontSize); properties?.set_fontSize(value) }
    func lineHeight(_ value: TextUnit) { record(StyleId.lineHeight); properties?.set_lineHeight(value) }
    func letterSpacing(_ value: TextUnit) { record(StyleId.letterSpacing); properties?.set_letterSpacing(value) }
    func baselineShift(_ value: BaselineShift) { record(StyleId.baselineShift); properties?.set_baselineShift(value) }
    func lineBreak(_ value: LineBreak) { record(StyleId.lineBreak); properties?.set_lineBreak(value) }
    func fontStyle(_ value: FontStyle) { record(StyleId.fontStyle); properties?.set_fontStyle(value) }
    func textAlign(_ value: TextAlign) { record(StyleId.textAlign); properties?.set_textAlign(value) }
    func textDirection(_ value: TextDirection) { record(StyleId.textDirection); properties?.set_textDirection(value) }
    func hyphens(_ value: Hyphens) { record(StyleId.hyphens); properties?.set_hyphens(value) }
    func textMotion(_ value: TextMotion) { record(StyleId.textMotion); properties?.set_textMotion(value) }
    func fontSynthesis(_ value: FontSynthesis) { record(StyleId.fontSynthesis); properties?.set_fontSynthesis(value) }
    func fontWeight(_ value: FontWeight) { record(StyleId.fontWeight); properties?.set_fontWeight(value) }

    func state<T>(_ key: StyleStateKey<T>, _ block: () -> Void, active: (StyleStateKey<T>, StyleState) -> Bool) {
        if active(key, state) { block() }
    }

    /// Keeps where the running animations are, for the ones this build starts over.
    func prepareBuild() {
        inFlightAnimationProperties = nil
        guard let animations, properties != nil else { return }
        let inFlight = animations.inFlight()
        if inFlight != 0 {
            var now = StyleableProperties()
            lerpInto(inFlight, &now)
            inFlightAnimationProperties = now
        }
    }

    private func startBuild(_ node: StyleOuterNode, _ density: Density) {
        self.node = node
        currentDensity = density
        previous = properties
        properties = StyleableProperties()
        previousFromSpecs = [:]
    }

    private func doneBuild() {
        let node = self.node!
        self.node = nil
        if animations?.isEmpty ?? true && animated == 0 { return }
        guard let properties, let previous else { return }
        let effective = widenColorsAndBrushes(animated)
        let changes = previous.diffSet(properties, effective)
        if changes == 0 { return }
        let animations = self.animations ?? StyleableAnimations()
        self.animations = animations
        let started = animations.recordAnimations(effective, animationSet(changed: changes), toSpecs, fromSpecs, previousFromSpecs, node)
        if started != 0 {
            var from = fromProperties ?? StyleableProperties()
            let ids = widenColorsAndBrushes(started)
            from.clear(ids)
            previous.copy(into: &from, ids)
            inFlightAnimationProperties?.copy(into: &from, ids)
            fromProperties = from
            inFlightAnimationProperties = nil
        }
        if animations.isEmpty { self.animations = nil }
    }

    private func record(_ id: Int) {
        let isAnimated = animated & bit(id) != 0
        let to = defaultToSpec ?? (isAnimated ? toSpecs[id] ?? DefaultSpringSpec : nil)
        let from = defaultFromSpec ?? (isAnimated ? fromSpecs[id] ?? DefaultSpringSpec : nil)
        if to != nil && from != nil { animated |= bit(id) } else { animated &= ~bit(id) }
        if let to, to != DefaultSpringSpec { toSpecs[id] = to } else if !toSpecs.isEmpty { toSpecs[id] = nil }
        if let from, from != DefaultSpringSpec {
            fromSpecs[id] = from
        } else if !fromSpecs.isEmpty, let old = fromSpecs.removeValue(forKey: id) {
            previousFromSpecs[id] = old
        }
    }

    func provide<T>(_ property: ProvidableStyleProperty<T>, _ value: T) {
        preconditionFailure("Cannot use style properties when using the styleable() modifier")
    }
}
#endif
