/*
 * Copyright 2021 The Android Open Source Project
 * Copyright 2023 Eliezer Graber
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      https://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift from compose-placeholder. The default highlight is one opaque gradient,
// which is made once for a size and its colours and then only moved.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The animations of `Modifier.placeholder` and its highlights.
public enum PlaceholderDefaults {
    public static let fadeAnimationSpec = infiniteRepeatable(.tween(durationMillis: 600, delayMillis: 200), repeatMode: .reverse)
    public static let shimmerAnimationSpec = infiniteRepeatable(.tween(durationMillis: 1700, delayMillis: 200), repeatMode: .restart)
    public static let gradientAnimationSpec = infiniteRepeatable(.tween(durationMillis: 1700, delayMillis: 200), repeatMode: .restart)
}

public extension Modifier {
    /// Draws `color` in `shape` in place of the content while `visible`, for content that is still loading. The two cross-fade when
    /// `visible` changes. `highlight` moves over the placeholder; nil leaves it still.
    __consuming func placeholder(visible: Bool, color: Color, shape: Shape = .rectangle,
                                 highlight: PlaceholderHighlight? = PlaceholderHighlight.gradient(),
                                 placeholderFadeTransitionSpec: AnimationSpec = .spring(),
                                 contentFadeTransitionSpec: AnimationSpec = .spring()) -> Modifier {
        adding(.node(AnyNodeElement(PlaceholderElement(visible: visible, color: color, shape: shape, highlight: highlight,
                                                       placeholderSpec: placeholderFadeTransitionSpec,
                                                       contentSpec: contentFadeTransitionSpec))))
    }
}

private struct PlaceholderElement: ModifierNodeElement {
    let visible: Bool
    let color: Color
    let shape: Shape
    let highlight: PlaceholderHighlight?
    let placeholderSpec: AnimationSpec
    let contentSpec: AnimationSpec

    func create() -> PlaceholderNode { PlaceholderNode(self) }
    func update(_ node: PlaceholderNode) { node.update(self) }
    func inspectableProperties(_ info: inout InspectorInfo) {
        info.name = "placeholder"
        info.properties = [("visible", visible), ("color", color), ("highlight", highlight as Any), ("shape", shape)]
    }
}

private final class PlaceholderNode: ModifierNode, DrawModifierNode {
    private var element: PlaceholderElement
    private var placeholderAlpha: Float
    private var contentAlpha: Float
    private var progress: Float = 0
    private let placeholderAnimation: Animatable<Float>
    private let contentAnimation: Animatable<Float>
    private let highlightAnimation = Animatable(Float(0), converter: .float, clock: nil)
    private var placeholderJob: Task<Void, Never>?
    private var contentJob: Task<Void, Never>?
    private var highlightJob: Task<Void, Never>?
    /// The gradient at the left edge, kept while the size is the same.
    private var gradient: (size: CGSize, brush: Brush)?

    init(_ element: PlaceholderElement) {
        self.element = element
        placeholderAlpha = element.visible ? 1 : 0
        contentAlpha = element.visible ? 0 : 1
        placeholderAnimation = Animatable(element.visible ? 1 : 0, converter: .float, clock: nil)
        contentAnimation = Animatable(element.visible ? 0 : 1, converter: .float, clock: nil)
        super.init()
    }

    func update(_ new: PlaceholderElement) {
        let old = element
        element = new
        if old.color != new.color || old.highlight != new.highlight { gradient = nil }
        if old.highlight != new.highlight { stopHighlight() }
        if old.visible != new.visible { fade() }
        startHighlight()
        invalidateDraw()
    }

    override func onAttach() {
        fade()
        startHighlight()
    }

    override func onDetach() {
        placeholderJob?.cancel()
        contentJob?.cancel()
        stopHighlight()
    }

    private func fade() {
        placeholderJob?.cancel()
        contentJob?.cancel()
        let visible = element.visible, placeholderSpec = element.placeholderSpec, contentSpec = element.contentSpec
        let placeholder = placeholderAnimation, content = contentAnimation
        placeholderJob = coroutineScope.launch { [weak self] in
            _ = await placeholder.animateTo(visible ? 1 : 0, animationSpec: placeholderSpec, block: { a in
                self?.placeholderAlpha = a.value
                self?.invalidateDraw()
            })
        }
        contentJob = coroutineScope.launch { [weak self] in
            _ = await content.animateTo(visible ? 0 : 1, animationSpec: contentSpec, block: { a in
                self?.contentAlpha = a.value
                self?.invalidateDraw()
            })
        }
    }

    private func startHighlight() {
        guard highlightJob == nil, element.visible || placeholderAlpha >= 0.01, let spec = element.highlight?.animationSpec else { return }
        let animation = highlightAnimation
        highlightJob = coroutineScope.launch { [weak self] in
            animation.snapTo(0)
            _ = await animation.animateTo(1, animationSpec: spec, block: { a in
                guard let self else { return }
                self.progress = a.value
                // Faded out: there is nothing left to move.
                if !self.element.visible && self.placeholderAlpha < 0.01 { self.stopHighlight() }
                self.invalidateDraw()
            })
        }
    }

    private func stopHighlight() {
        highlightJob?.cancel()
        highlightJob = nil
        progress = 0
    }

    func draw(_ scope: ContentDrawScope) {
        // A layer only while the two cross-fade.
        if contentAlpha >= 0.99 {
            scope.drawContent()
        } else if contentAlpha > 0.01 {
            let end = scope.beginLayer(alpha: CGFloat(contentAlpha), colorFilter: nil)
            scope.drawContent()
            end?()
        }
        if placeholderAlpha >= 0.99 {
            drawPlaceholder(scope)
        } else if placeholderAlpha > 0.01 {
            let end = scope.beginLayer(alpha: CGFloat(placeholderAlpha), colorFilter: nil)
            drawPlaceholder(scope)
            end?()
        }
    }

    private func drawPlaceholder(_ scope: DrawScope) {
        let size = scope.size
        let outline = element.shape == .rectangle ? nil
            : scope.resolved(element.shape).createOutline(size: size, layoutDirection: scope.layoutDirection)
        if let highlight = element.highlight, let base = gradientBase(highlight, size) {
            // The gradient has the placeholder colour at its ends, so it is the only thing to draw.
            fill(scope, outline, highlight.moved(base, progress: progress, width: size.width), alpha: 1)
            return
        }
        fill(scope, outline, .solid(element.color), alpha: 1)
        if let highlight = element.highlight, let brush = highlight.brush(progress: progress, size: size) {
            fill(scope, outline, brush, alpha: CGFloat(highlight.alpha(progress: progress)))
        }
    }

    private func gradientBase(_ highlight: PlaceholderHighlight, _ size: CGSize) -> Brush? {
        if let gradient, gradient.size == size { return gradient.brush }
        guard let brush = highlight.gradientBrush(color: element.color, size: size) else { return nil }
        gradient = (size, brush)
        return brush
    }

    private func fill(_ scope: DrawScope, _ outline: Outline?, _ brush: Brush, alpha: CGFloat) {
        if let outline {
            scope.drawOutline(outline, brush: brush, alpha: alpha)
        } else {
            scope.drawRect(brush, alpha: alpha)
        }
    }
}
#endif
