/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Modifier.shadow is in Modifier.swift; what draws the two shadows is shared with styles (Appearance.swift). One node serves the four modifiers.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's ShadowScope, of the block forms of `dropShadow` and `innerShadow`. In points, as everywhere here.
public final class ShadowScope {
    public let density: CGFloat
    /// How soft the edge is, and how far the shadow grows on every side.
    public var radius: CGFloat = 0, spread: CGFloat = 0
    public var color = Color.black { didSet { if !color.isSpecified { color = .black } } }
    /// In place of the colour.
    public var brush: Brush?
    public var alpha: Float = 1
    public var blendMode: BlendMode = .srcOver
    public var offset = CGPoint.zero
    init(density: CGFloat) { self.density = density }
    var shadow: GraphicsShadow {
        GraphicsShadow(radius: radius, color: color, spread: spread, offset: DpOffset(x: offset.x, y: offset.y), alpha: alpha, brush: brush, blendMode: blendMode)
    }
}
public typealias DropShadowScope = ShadowScope
public typealias InnerShadowScope = ShadowScope

public extension Modifier {
    /// A shadow of `shape` behind the element, as design tools have it. Nothing is clipped, and the shape is not cut out of it.
    __consuming func dropShadow(_ shape: Shape, _ shadow: GraphicsShadow) -> Modifier { then(ShadowElement(shape: shape, shadow: shadow, block: nil, inner: false)) }
    /// The block runs while drawing: a state it reads changes only the shadow.
    __consuming func dropShadow(_ shape: Shape, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ block: @escaping (DropShadowScope) -> Void) -> Modifier {
        then(ShadowElement(shape: shape, shadow: nil, block: memoLambda(file, line, column, block), inner: false))
    }
    /// A shadow along the inside of `shape`'s edge, under the content: put it after the background.
    __consuming func innerShadow(_ shape: Shape, _ shadow: GraphicsShadow) -> Modifier { then(ShadowElement(shape: shape, shadow: shadow, block: nil, inner: true)) }
    __consuming func innerShadow(_ shape: Shape, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ block: @escaping (InnerShadowScope) -> Void) -> Modifier {
        then(ShadowElement(shape: shape, shadow: nil, block: memoLambda(file, line, column, block), inner: true))
    }
}

struct ShadowElement: ModifierNodeElement {
    let shape: Shape, shadow: GraphicsShadow?, block: LambdaBox<(ShadowScope) -> Void>?, inner: Bool
    /// The box stays when the block captured other values; this doesn't.
    let generation: Int
    init(shape: Shape, shadow: GraphicsShadow?, block: LambdaBox<(ShadowScope) -> Void>?, inner: Bool) {
        self.shape = shape; self.shadow = shadow; self.block = block; self.inner = inner; generation = block?.generation ?? 0
    }
    func create() -> ShadowNode { ShadowNode(self) }
    func update(_ n: ShadowNode) { n.spec = self; n.owner?.invalidateDraw(of: n) }
    func inspectableProperties(_ info: inout InspectorInfo) {
        info.name = inner ? "innerShadow" : "dropShadow"
        info.properties.append(("shape", shape))
        if let shadow { info.properties.append((inner ? "innerShadow" : "dropShadow", shadow)) } else if let block { info.properties.append(("block", block)) }
    }
}

final class ShadowNode: ModifierNode, DrawModifierNode {
    var spec: ShadowElement
    private var clip: (shape: Shape, size: CGSize, direction: LayoutDirection, path: Path)?
    init(_ s: ShadowElement) { spec = s }

    func draw(_ scope: ContentDrawScope) {
        let shadow: GraphicsShadow
        if let s = spec.shadow { shadow = s } else {
            let s = ShadowScope(density: PixelGrid.scale)
            spec.block?.fn(s)
            shadow = s.shadow
        }
        let rect = CGRect(origin: scope.origin, size: scope.size), direction = requireLayoutDirection()
        let old = scope.recorder.blendMode
        scope.recorder.blendMode = shadow.blendMode
        if !spec.inner { drawDropShadow(scope, rect, spec.shape, direction, shadow) }
        else if scope.size.width > 0, scope.size.height > 0 {
            #if !(os(Android) || os(Linux))
            drawInnerShadow(scope, rect, spec.shape, direction, shadow)
            #else
            if clip == nil || clip!.shape != spec.shape || clip!.size != scope.size || clip!.direction != direction {
                let p = Path()
                p.addOutline(spec.shape.createOutline(size: scope.size, layoutDirection: direction))
                clip = (spec.shape, scope.size, direction, p)
            }
            scope.clipPath(clip!.path) { drawInnerShadow(scope, rect, spec.shape, direction, shadow) }
            #endif
        }
        scope.recorder.blendMode = old
        scope.drawContent()
    }
}
#endif
