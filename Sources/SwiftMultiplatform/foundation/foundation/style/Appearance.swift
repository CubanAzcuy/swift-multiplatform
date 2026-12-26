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
// Modified for SwiftMultiplatform: translated to Swift: shapes are drawn without a cached outline and shadows with our soft-edged rectangles (there are no shadow painters here); the drawing is shared with the styleable node.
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
    __consuming func appearance(_ block: @escaping (AppearanceScope) -> Void) -> Modifier { then(AppearanceElement(block: block)) }

    __consuming func styleAppearance(_ styleResolver: StyleResolver) -> Modifier {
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
    /// The clip of the inner shadows (Android, Linux), kept while shape and bounds stay.
    private var clipShape: Shape?
    private var clipSize: CGSize = .zero
    private var clipDirection: LayoutDirection = .ltr
    private var clip: Path?

    private static func visible(_ b: Brush?) -> Brush? { if let b, b.kind == .solid, !b.start.isSpecified { nil } else { b } }

    mutating func draw(_ scope: ContentDrawScope, background: Brush?, foreground: Brush?, border: Brush, borderWidth: Dp?,
                       shape: Shape, dropShadow: Shadows, innerShadow: Shadows,
                       direction: LayoutDirection) {
        let rect = CGRect(origin: scope.origin, size: scope.size)
        // `Color.unspecified` is no fill, as in Compose.
        let background = StylePainter.visible(background), foreground = StylePainter.visible(foreground)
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
        #if !(os(Android) || os(Linux))
        for i in 0..<innerShadow.count {
            if let shadow = innerShadow[at: i] { drawInnerShadow(scope, rect, shape, direction, shadow) }
        }
        #else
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
        #endif
    }
}

#if !(os(Android) || os(Linux))
/// Compose's two shadow painters: a rectangle with one corner radius by the fragment shader, another outline as a mask blurred
/// once and kept.
private func drawGaussianShadow(_ scope: DrawScope, _ rect: CGRect, _ shape: Shape, _ direction: LayoutDirection, _ shadow: GraphicsShadow, inner: Bool) {
    let alpha = max(0, min(1, shadow.alpha))
    let at = inner ? rect.origin : CGPoint(x: rect.minX + shadow.offset.x, y: rect.minY + shadow.offset.y)
    if let corner = ShadowRenderer.simpleCorner(shape, rect.size, direction) {
        let brush = shadow.brush?.multipliedAlpha(alpha) ?? .solid(shadow.color.copy(alpha: shadow.color.a * alpha))
        ShadowRenderer.gaussian(scope, CGRect(origin: at, size: rect.size), corner: corner, cornerStyle: shape.cornerStyle,
                                shadow: shadow, offset: shadow.offset, brush: brush, inner: inner)
    } else {
        LayerGraphicsContext.shadows.renderer(shape, rect.size, direction, shadow, inner: inner)
            .drawShadow(scope, at: at, shadow: shadow, alpha: alpha, colorFilter: nil)
    }
}
#endif

func drawDropShadow(_ scope: DrawScope, _ rect: CGRect, _ shape: Shape, _ direction: LayoutDirection, _ shadow: GraphicsShadow) {
#if os(Android) || os(Linux)
    // Compose's DropShadowPainter.
    ShadowRenderer(shape.createOutline(size: rect.size, layoutDirection: direction), shadow, inner: false)
        .drawShadow(scope, at: CGPoint(x: rect.minX + shadow.offset.x, y: rect.minY + shadow.offset.y), shadow: shadow,
                    alpha: max(0, min(1, shadow.alpha)), colorFilter: nil)
#else
    drawGaussianShadow(scope, rect, shape, direction, shadow, inner: false)
#endif
}

func drawInnerShadow(_ scope: DrawScope, _ rect: CGRect, _ shape: Shape, _ direction: LayoutDirection, _ shadow: GraphicsShadow) {
#if os(Android) || os(Linux)
    ShadowRenderer(shape.createOutline(size: rect.size, layoutDirection: direction), shadow, inner: true)
        .drawShadow(scope, at: rect.origin, shadow: shadow, alpha: max(0, min(1, shadow.alpha)), colorFilter: nil)
#else
    drawGaussianShadow(scope, rect, shape, direction, shadow, inner: true)
#endif
}
#endif
