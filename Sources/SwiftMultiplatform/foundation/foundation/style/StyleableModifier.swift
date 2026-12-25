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
// Modified for SwiftMultiplatform: translated to Swift: the drawing is on the inner node, since a node here draws in its own outer bounds (Compose draws a layout node's drawing inside it); shapes are drawn without a cached outline, shadows by our soft-edged rectangles.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

struct StyleElement: ModifierNodeElement {
    let styleState: StyleState?
    let style: Style
    static func == (a: StyleElement, b: StyleElement) -> Bool { a.style == b.style && a.styleState === b.styleState }
    func create() -> StyleOuterNode { StyleOuterNode(styleState, style) }
    func update(_ node: StyleOuterNode) {
        node.style = style
        node.use(styleState)
    }
    func inspectableProperties(_ info: inout InspectorInfo) {
        info.name = "style"
        info.properties = [("style", style), ("styleState", styleState as Any)]
    }
}

struct StyleInnerElement: ModifierNodeElement {
    static func == (a: StyleInnerElement, b: StyleInnerElement) -> Bool { true }
    func create() -> StyleInnerNode { StyleInnerNode() }
    func update(_ node: StyleInnerNode) {}
}

/// Resolves the style, and lays out what is outside the border: external padding, size, position and the layer.
final class StyleOuterNode: ModifierNode, LayoutModifierNode, CompositionLocalConsumerModifierNode, ObserverModifierNode {
    weak var innerNode: StyleInnerNode?
    /// What changed is invalidated where the style is resolved (Compose's shouldAutoInvalidate = false).
    override var shouldAutoInvalidate: Bool { false }
    var style: Style { didSet { resolveStyleAndInvalidate() } }
    private let overrideScope: TaskScope?
    var animationScope: TaskScope { overrideScope ?? coroutineScope }
    private let builder = ResolvedStyle()
    private(set) var resolved = StyleableProperties()
    private let ownState = MutableStyleState(nil)
    private(set) var state: StyleState
    private var currentInteractionSource: InteractionSource?
    private var stopInteractions: (() -> Void)?
    private var painter = StylePainter()
    private var isResolved = false

    init(_ styleState: StyleState?, _ style: Style, _ overrideScope: TaskScope? = nil) {
        self.style = style
        self.overrideScope = overrideScope
        state = styleState ?? ownState
        super.init()
    }

    func use(_ styleState: StyleState?) {
        let next = styleState ?? ownState
        if state !== next {
            state = next
            resolveStyleAndInvalidate()
            innerNode?.invalidateDraw()
        }
    }

    func resolveAnimatedStyle(_ flags: Int) -> StyleableProperties {
        if builder.animatingFlags & flags == 0 { return resolved }
        var properties = StyleableProperties()
        builder.resolveInto(flags, &properties)
        return properties
    }

    private func currentLayoutStyle() -> StyleableProperties { resolveAnimatedStyle(OuterLayoutFlag | LayerFlag) }

    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        // The first time, here: at attach the chain is not complete and the composition locals may not be reachable.
        if !isResolved {
            isResolved = true
            resolveStyleAndInvalidate(initial: true)
        }
        let resolved = currentLayoutStyle()
        func offset(_ id: Int, _ value: CGFloat) -> CGFloat { resolved.has(id) && !value.isNaN ? value : 0 }
        let start = offset(StyleId.externalPaddingStart, resolved.externalPaddingStart) + offset(StyleId.left, resolved.left)
        let end = offset(StyleId.externalPaddingEnd, resolved.externalPaddingEnd) + offset(StyleId.right, resolved.right)
        let top = offset(StyleId.externalPaddingTop, resolved.externalPaddingTop) + offset(StyleId.top, resolved.top)
        let bottom = offset(StyleId.externalPaddingBottom, resolved.externalPaddingBottom) + offset(StyleId.bottom, resolved.bottom)
        let horizontal = PixelGrid.dimension(start + end), vertical = PixelGrid.dimension(top + bottom)
        func size(_ id: Int, _ value: CGFloat) -> CGFloat? { resolved.has(id) ? PixelGrid.dimension(value) : nil }
        let width = styleAxis(max(0, constraints.minWidth - horizontal), max(0, constraints.maxWidth + horizontal),
                              min: size(StyleId.minWidth, resolved.minWidth), max: size(StyleId.maxWidth, resolved.maxWidth),
                              fixed: size(StyleId.width, resolved.width),
                              fraction: resolved.has(StyleId.widthFraction) ? resolved.widthFraction : nil,
                              bounded: constraints.hasBoundedWidth, both: resolved.has(StyleId.left) && resolved.has(StyleId.right))
        let height = styleAxis(max(0, constraints.minHeight - vertical), max(0, constraints.maxHeight + vertical),
                               min: size(StyleId.minHeight, resolved.minHeight), max: size(StyleId.maxHeight, resolved.maxHeight),
                               fixed: size(StyleId.height, resolved.height),
                               fraction: resolved.has(StyleId.heightFraction) ? resolved.heightFraction : nil,
                               bounded: constraints.hasBoundedHeight, both: resolved.has(StyleId.top) && resolved.has(StyleId.bottom))
        let placeable = measurable.measure(Constraints(minW: width.0, maxW: width.1, minH: height.0, maxH: height.1))
        return layout(placeable.width + horizontal, placeable.height + vertical) { [weak self] _ in
            guard let self else { return }
            let style = currentLayoutStyle()
            let fromRight = !style.has(StyleId.left) && style.has(StyleId.right) && constraints.hasBoundedWidth
            let fromBottom = style.has(StyleId.bottom) && !style.has(StyleId.top) && constraints.hasBoundedHeight
            let x = fromRight ? constraints.maxWidth - placeable.width - PixelGrid.dimension(end) : PixelGrid.dimension(start)
            let y = fromBottom ? constraints.maxHeight - placeable.height - PixelGrid.dimension(bottom) : PixelGrid.dimension(top)
            if style.phaseFlags & LayerFlag != 0 {
                placeable.placeWithLayer(x: x, y: y) { [weak self] scope in self?.updateLayer(&scope) }
            } else {
                placeable.place(x: x, y: y)
            }
        }
    }

    private func updateLayer(_ scope: inout GraphicsLayerScope) {
        let resolved = resolveAnimatedStyle(LayerFlag)
        // What isn't set keeps the layer's own default.
        scope.alpha = resolved.alpha
        scope.scaleX = resolved.scaleX
        scope.scaleY = resolved.scaleY
        scope.translationX = resolved.translationX
        scope.translationY = resolved.translationY
        scope.rotationX = resolved.rotationX
        scope.rotationY = resolved.rotationY
        scope.rotationZ = resolved.rotationZ
        scope.renderEffect = resolved.colorFilter.map { .createColorFilterEffect($0) }
        scope.transformOrigin = TransformOrigin(resolved.transformOriginX, resolved.transformOriginY)
        scope.clip = resolved.clip
        scope.shape = resolved.shape
    }

    /// The drawing, asked for by the inner node: its bounds are those inside the external padding.
    func draw(_ scope: ContentDrawScope) {
        let resolved = resolveAnimatedStyle(DrawFlag)
        let border: Dp? = resolved.has(StyleId.borderWidth) ? resolved.borderWidth : nil
        painter.draw(scope,
                     background: resolved.backgroundBrush ?? (resolved.has(StyleId.backgroundColor) ? .solid(resolved.backgroundColor) : nil),
                     foreground: resolved.foregroundBrush ?? (resolved.has(StyleId.foregroundColor) ? .solid(resolved.foregroundColor) : nil),
                     border: resolved.borderBrush ?? .solid(resolved.has(StyleId.borderColor) ? resolved.borderColor : .black),
                     borderWidth: border, shape: resolved.shape, dropShadow: resolved.dropShadow, innerShadow: resolved.innerShadow,
                     direction: layoutDirection)
    }

    func resolveStyleAndInvalidate(initial: Bool = false) {
        guard isAttached && isResolved else { return }
        let prev = resolved
        var next = StyleableProperties()
        let density = requireDensity()
        var animationChanges = 0
        builder.prepareBuild()
        observeReads {
            builder.build(style, self, density)
            builder.resolveInto(0, &next)
            resolved = next
            animationChanges = builder.animatingFlags
        }
        if state.interactionSource !== currentInteractionSource { updateInteractionSources() }
        if initial { return }
        let changes = animationChanges | prev.diff(next)
        if changes & InnerLayoutFlag != 0 { innerNode?.invalidateMeasurement() }
        if changes & OuterLayoutFlag != 0 { invalidateMeasurement() }
        if changes & DrawFlag != 0 { innerNode?.invalidateDraw() }
        if changes & LayerFlag != 0 { invalidatePlacement() }
        if changes & TextLayoutFlag != 0 { invalidateMeasurementForSubtree() }
        if changes & TextDrawFlag != 0 { invalidateDrawForSubtree() }
    }

    func onObservedReadsChanged() { resolveStyleAndInvalidate() }
    override func onDensityChange() { resolveStyleAndInvalidate() }

    private func updateInteractionSources() {
        stopInteractions?()
        stopInteractions = nil
        currentInteractionSource = state.interactionSource
        if let source = currentInteractionSource { stopInteractions = (state as? MutableStyleState)?.processInteractions(source) }
    }

    override func onDetach() {
        stopInteractions?()
        stopInteractions = nil
        currentInteractionSource = nil
        isResolved = false
        builder.close()
    }
}

/// Lays out what is inside the border (content padding and the border itself), and draws the style.
final class StyleInnerNode: ModifierNode, LayoutModifierNode, DrawModifierNode {
    private weak var found: StyleOuterNode?
    override var shouldAutoInvalidate: Bool { false }

    /// The nearest StyleOuterNode before this one in the chain; looked for when first needed, as the chain is complete then.
    private var outerNode: StyleOuterNode? {
        if let found, found.isAttached, found.owner === owner { return found }
        var outer: StyleOuterNode?
        for node in owner?.allModifierNodes ?? [] {
            if node === self { break }
            if let node = node as? StyleOuterNode { outer = node }
        }
        outer?.innerNode = self
        found = outer
        return outer
    }

    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        let resolved = outerNode?.resolveAnimatedStyle(InnerLayoutFlag) ?? StyleableProperties()
        var border: CGFloat = 0
        if resolved.has(StyleId.borderWidth) {
            let width = resolved.borderWidth, scale = requireDensity().density
            border = width == 0 ? 1 / scale : width.isNaN ? 0 : (width * scale - 1e-4).rounded(.up) / scale
        }
        func padding(_ id: Int, _ value: CGFloat) -> CGFloat { (resolved.has(id) ? value : 0) + border }
        let start = padding(StyleId.contentPaddingStart, resolved.contentPaddingStart)
        let end = padding(StyleId.contentPaddingEnd, resolved.contentPaddingEnd)
        let top = padding(StyleId.contentPaddingTop, resolved.contentPaddingTop)
        let bottom = padding(StyleId.contentPaddingBottom, resolved.contentPaddingBottom)
        let horizontal = PixelGrid.dimension(start + end), vertical = PixelGrid.dimension(top + bottom)
        let placeable = measurable.measure(constraints.offset(horizontal: -horizontal, vertical: -vertical))
        return layout(constraints.constrainWidth(placeable.width + horizontal),
                      constraints.constrainHeight(placeable.height + vertical)) { _ in
            placeable.place(x: PixelGrid.dimension(start), y: PixelGrid.dimension(top))
        }
    }

    func draw(_ scope: ContentDrawScope) {
        if let outerNode { outerNode.draw(scope) } else { scope.drawContent() }
    }
}

/// The range a style's size leaves of the range offered (both axes work alike).
func styleAxis(_ minOffered: CGFloat, _ maxOffered: CGFloat, min minSize: CGFloat?, max maxSize: CGFloat?, fixed: CGFloat?,
               fraction: CGFloat?, bounded: Bool, both: Bool) -> (CGFloat, CGFloat) {
    func clamp(_ v: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat { Swift.min(Swift.max(v, low), high) }
    var styleMax = maxSize.map { Swift.max($0, 0) } ?? .infinity
    var styleMin = minSize.map { clamp($0, 0, styleMax) } ?? 0
    if let fixed {
        styleMin = clamp(fixed, styleMin, styleMax)
        styleMax = styleMin
    }
    var low = styleMin == 0 ? minOffered : clamp(styleMin, minOffered, maxOffered)
    var high = styleMax == .infinity ? maxOffered : clamp(styleMax, low, maxOffered)
    if fixed == nil {
        if let fraction, bounded {
            let size = clamp(PixelGrid.dimension(high * fraction), low, high)
            low = size
            high = size
        } else if both && bounded {
            low = high
        }
    }
    return (low, high)
}
#endif
