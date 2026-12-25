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
// Modified for SwiftMultiplatform: translated to Swift: shapes are drawn without a cached outline and shadows with our soft-edged rectangles (there are no shadow painters here); the drawing is shared with the styleable node; no shape semantics.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Background, foreground, border and shadows of one shape, read from `block` while drawing.
    func appearance(_ block: @escaping (AppearanceScope) -> Void) -> Modifier { then(AppearanceElement(block: block)) }

    func styleAppearance(_ styleResolver: StyleResolver) -> Modifier {
        appearance { scope in
            styleResolver.resolve { values in
                values.ifSet(shapeProperty) { scope.shape = $0 }
                values.ifSet(backgroundProperty) { scope.background = $0 }
                values.ifSet(foregroundProperty) { scope.foreground = $0 }
                values.ifSet(borderFillProperty) { scope.border = $0 }
                values.ifSet(borderWidthProperty) { scope.borderWidth = $0 }
                values.ifSet(dropShadowProperty) { scope.dropShadow = $0 }
                values.ifSet(innerShadowProperty) { scope.innerShadow = $0 }
            }
        }
    }
}

public final class AppearanceScope {
    public var background = StyleFill.None
    public var foreground = StyleFill.None
    public var borderWidth: Dp = .Unspecified
    public var border = StyleFill.None
    public var dropShadow = Shadows.None
    public var innerShadow = Shadows.None
    public var shape: Shape = RectangleShape
}

/// Never equal to another, as in Compose: a new block is always handed to the node.
struct AppearanceElement: ModifierNodeElement {
    let block: (AppearanceScope) -> Void
    private let token = Token()
    private final class Token {}
    init(block: @escaping (AppearanceScope) -> Void) { self.block = block }
    static func == (a: AppearanceElement, b: AppearanceElement) -> Bool { a.token === b.token }
    func create() -> AppearanceNode { AppearanceNode(block) }
    func update(_ node: AppearanceNode) {
        node.block = block
        node.invalidateDraw()
    }
    func inspectableProperties(_ info: inout InspectorInfo) { info.name = "appearance" }
}

final class AppearanceNode: ModifierNode, ObserverModifierNode, DrawModifierNode, SemanticsModifierNode {
    var block: (AppearanceScope) -> Void
    private var painter = StylePainter()
    init(_ block: @escaping (AppearanceScope) -> Void) {
        self.block = block
        super.init()
    }
    func onObservedReadsChanged() { invalidateDraw() }
    private var lastShape: Shape?
    func applySemantics(_ receiver: SemanticsPropertyReceiver) { if let lastShape { receiver.shape = lastShape } }

    func draw(_ scope: ContentDrawScope) {
        let values = AppearanceScope()
        observeReads { block(values) }
        let width = values.borderWidth
        lastShape = values.shape
        painter.draw(scope, background: values.background.asBrush(), foreground: values.foreground.asBrush(),
                     border: values.border.asBrush() ?? .solid(.black),
                     // Appearance.kt: a border needs half its width to round to a pixel, so no hairline here.
                     borderWidth: width.isNaN || width * PixelGrid.scale < 0.999 ? nil : width, shape: values.shape,
                     dropShadow: values.dropShadow, innerShadow: values.innerShadow, direction: layoutDirection)
    }
}

/// What `styleable` and `appearance` draw: drop shadows, background, content, foreground, border, inner shadows.
struct StylePainter {
    /// The clip of the inner shadows, kept while shape and bounds stay.
    private var clipShape: Shape?
    private var clipSize: CGSize = .zero
    private var clipDirection: LayoutDirection = .ltr
    private var clip: Path?

    mutating func draw(_ scope: ContentDrawScope, background: Brush?, foreground: Brush?, border: Brush, borderWidth: Dp?,
                       shape: Shape, dropShadow: Shadows, innerShadow: Shadows,
                       direction: LayoutDirection) {
        let rect = CGRect(origin: scope.origin, size: scope.size)
        for i in 0..<dropShadow.count {
            if let shadow = dropShadow[at: i] { drawDropShadow(scope, rect, shape, direction, shadow) }
        }
        if let background { scope.recorder.addShape(rect, shape: shape, brush: background, layoutDirection: direction) }
        scope.drawContent()
        if let foreground { scope.recorder.addShape(rect, shape: shape, brush: foreground, layoutDirection: direction) }
        if let borderWidth, !borderWidth.isNaN {
            let width = PixelGrid.border(borderWidth == 0 ? 1 / PixelGrid.scale : borderWidth, rect.size)
            scope.recorder.addShape(rect, shape: shape, brush: border, stroke: width, layoutDirection: direction)
        }
        if innerShadow.count > 0 {
            if clipShape != shape || clipSize != scope.size || clipDirection != direction {
                clipShape = shape
                clipSize = scope.size
                clipDirection = direction
                let path = Path()
                path.addOutline(shape.createOutline(size: scope.size, layoutDirection: direction))
                clip = path
            }
            guard let clip else { return }
            scope.clipPath(clip) {
                for i in 0..<innerShadow.count {
                    if let shadow = innerShadow[at: i] { drawInnerShadow(scope, rect, shape, direction, shadow) }
                }
            }
        }
    }
}

func drawDropShadow(_ scope: DrawScope, _ rect: CGRect, _ shape: Shape, _ direction: LayoutDirection, _ shadow: GraphicsShadow) {
#if os(Android) || os(Linux)
    // Compose's DropShadowPainter.
    ShadowRenderer(shape.createOutline(size: rect.size, layoutDirection: direction), shadow, inner: false)
        .drawShadow(scope, at: CGPoint(x: rect.minX + shadow.offset.x, y: rect.minY + shadow.offset.y), shadow: shadow,
                    alpha: max(0, min(1, shadow.alpha)), colorFilter: nil)
#else
    let spread = shadow.spread
    let brush = shadow.brush?.multipliedAlpha(shadow.alpha) ?? .solid(shadow.color.copy(alpha: shadow.color.a * shadow.alpha))
    if shape.isFreeForm, shape.genericPath(size: rect.size, layoutDirection: direction) != nil {
        // An outline that is a path: Compose's painter, its mask blurred once and kept.
        LayerGraphicsContext.shadows.renderer(shape, rect.size, direction, shadow, inner: false)
            .drawShadow(scope, at: CGPoint(x: rect.minX + shadow.offset.x, y: rect.minY + shadow.offset.y), shadow: shadow,
                        alpha: max(0, min(1, shadow.alpha)), colorFilter: nil)
        return
    }
    let at = rect.insetBy(dx: -spread, dy: -spread).offsetBy(dx: shadow.offset.x, dy: shadow.offset.y)
    var radii = shape.radii(for: rect.size, direction)
    for i in 0..<4 where radii[i] != 0 { radii[i] = max(0, abs(radii[i]) + Float(spread)) * (radii[i] < 0 ? -1 : 1) }
    scope.recorder.addRect(at, brush: brush, radii: radii, softEdge: max(0, shadow.radius), cornerStyle: shape.cornerStyle)
#endif
}

/// A blurred edge out of a few rings, each lighter than the whole: there is no inner blur in the renderer.
func drawInnerShadow(_ scope: DrawScope, _ rect: CGRect, _ shape: Shape, _ direction: LayoutDirection, _ shadow: GraphicsShadow) {
#if os(Android) || os(Linux)
    ShadowRenderer(shape.createOutline(size: rect.size, layoutDirection: direction), shadow, inner: true)
        .drawShadow(scope, at: rect.origin, shadow: shadow, alpha: max(0, min(1, shadow.alpha)), colorFilter: nil)
#else
    let radius = max(0, shadow.radius), spread = shadow.spread
    let steps = radius > 0 ? 8 : 1
    let alpha = 1 - pow(1 - max(0, min(1, shadow.color.a * shadow.alpha)), 1 / Float(steps))
    let brush = shadow.brush?.multipliedAlpha(1 - pow(1 - max(0, min(1, shadow.alpha)), 1 / Float(steps))) ?? .solid(shadow.color.copy(alpha: alpha))
    if shape.isFreeForm, shape.genericPath(size: rect.size, layoutDirection: direction) != nil {
        LayerGraphicsContext.shadows.renderer(shape, rect.size, direction, shadow, inner: true)
            .drawShadow(scope, at: rect.origin, shadow: shadow, alpha: max(0, min(1, shadow.alpha)), colorFilter: nil)
        return
    }
    let base = shape.radii(for: rect.size, direction)
    let corner = CGFloat(max(abs(base.x), abs(base.y), abs(base.z), abs(base.w)))
    // Wide enough to cover the shape's corners whatever the offset.
    let ring = 2 * (abs(shadow.offset.x) + abs(shadow.offset.y) + max(0, spread) + radius) + corner + 1
    for i in 0..<steps {
        let inset = spread + (steps == 1 ? 0 : radius * (CGFloat(i) / CGFloat(steps - 1) - 0.5))
        let hole = rect.insetBy(dx: min(inset, rect.width / 2), dy: min(inset, rect.height / 2))
            .offsetBy(dx: shadow.offset.x, dy: shadow.offset.y)
        var radii = base
        for k in 0..<4 { radii[k] = max(0, abs(radii[k]) - Float(inset)) + Float(ring) }
        scope.recorder.addRect(hole.insetBy(dx: -ring, dy: -ring), brush: brush, radii: radii, stroke: ring,
                               cornerStyle: shape.cornerStyle)
    }
#endif
}
#endif
