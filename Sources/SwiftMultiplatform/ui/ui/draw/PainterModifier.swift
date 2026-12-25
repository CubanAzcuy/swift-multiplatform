/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.ui.draw.PainterModifier: Modifier.paint.

public extension Modifier {
    /// Compose's `Modifier.paint(painter, sizeToIntrinsics, alignment, contentScale, alpha, colorFilter)`:
    /// draws the painter behind the content; with `sizeToIntrinsics` the node is sized from the
    /// painter's intrinsic size (scaled by `contentScale` within the constraints).
    func paint(_ painter: Painter, sizeToIntrinsics: Bool = true, alignment: Alignment = .center,
               contentScale: ContentScale = .inside, alpha: CGFloat = 1, colorFilter: ColorFilter? = nil) -> Modifier {
        then(PainterElement(painter: painter, sizeToIntrinsics: sizeToIntrinsics, alignment: alignment,
                            contentScale: contentScale, alpha: alpha, colorFilter: colorFilter))
    }
}

struct PainterElement: ModifierNodeElement {
    let painter: Painter
    let sizeToIntrinsics: Bool
    let alignment: Alignment
    let contentScale: ContentScale
    let alpha: CGFloat
    let colorFilter: ColorFilter?

    func create() -> PainterNode {
        let n = PainterNode(); update(n); return n
    }

    /// Compose's Size.Unspecified equals itself; not-a-number doesn't.
    private static func same(_ a: CGSize, _ b: CGSize) -> Bool {
        (a.width == b.width || a.width.isNaN && b.width.isNaN) && (a.height == b.height || a.height.isNaN && b.height.isNaN)
    }

    func update(_ node: PainterNode) {
        let intrinsicsChanged = node.painter == nil || node.sizeToIntrinsics != sizeToIntrinsics
            || node.painter.map { !Self.same($0.intrinsicSize, painter.intrinsicSize) } ?? true
            || node.contentScale != contentScale
        node.painter = painter
        node.sizeToIntrinsics = sizeToIntrinsics
        node.alignment = alignment
        node.contentScale = contentScale
        node.alpha = alpha
        node.colorFilter = colorFilter
        if intrinsicsChanged { node.invalidateMeasurement() }
        node.invalidateDraw()
    }
}

final class PainterNode: ModifierNode, LayoutModifierNode, DrawModifierNode {
    /// `update` measures again when the size may change, and only draws again otherwise.
    override var shouldAutoInvalidate: Bool { false }
    var painter: Painter?
    var sizeToIntrinsics = true
    var alignment = Alignment.center
    var contentScale = ContentScale.inside
    var alpha: CGFloat = 1
    var colorFilter: ColorFilter?

    /// Compose's `intrinsicSize.isSpecified`: an infinite side counts as specified.
    private var useIntrinsicSize: Bool {
        guard sizeToIntrinsics, let s = painter?.intrinsicSize else { return false }
        return !(s.width.isNaN && s.height.isNaN)
    }
    /// Compose rounds to pixels.
    private static func whole(_ v: CGFloat) -> CGFloat {
        #if os(Android) || os(Linux)
        PixelGrid.round(v)
        #else
        v.rounded()
        #endif
    }
    private static func finite(_ v: CGFloat) -> Bool { !v.isNaN && v.isFinite }

    private func scaledSize(_ dst: CGSize) -> CGSize {
        guard useIntrinsicSize, let i = painter?.intrinsicSize else { return dst }
        let src = CGSize(width: Self.finite(i.width) ? i.width : dst.width, height: Self.finite(i.height) ? i.height : dst.height)
        guard dst.width != 0, dst.height != 0, src.width > 0, src.height > 0 else { return .zero }
        return src * contentScale.computeScaleFactor(src, dst)
    }

    private func modify(_ c: Constraints) -> Constraints {
        let bounded = c.hasBoundedWidth && c.hasBoundedHeight
        let fixed = c.hasFixedWidth && c.hasFixedHeight
        if (!useIntrinsicSize && bounded) || fixed {
            return Constraints(minW: c.maxW, maxW: c.maxW, minH: c.maxH, maxH: c.maxH)
        }
        guard let i = painter?.intrinsicSize else { return c }
        let iw = useIntrinsicSize && Self.finite(i.width) ? Self.whole(i.width) : c.minW
        let ih = useIntrinsicSize && Self.finite(i.height) ? Self.whole(i.height) : c.minH
        let scaled = scaledSize(CGSize(width: c.constrainWidth(iw), height: c.constrainHeight(ih)))
        var out = c
        out.minW = c.constrainWidth(Self.whole(scaled.width))
        out.minH = c.constrainHeight(Self.whole(scaled.height))
        return out
    }

    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        let p = measurable.measure(modify(constraints))
        return layout(p.width, p.height) { _ in p.placeRelative(x: 0, y: 0) }
    }

    func minIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat {
        guard useIntrinsicSize else { return m.minIntrinsicWidth(height) }
        let c = modify(Constraints(maxH: height))
        return max(c.minW, m.minIntrinsicWidth(height))
    }
    func maxIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat {
        guard useIntrinsicSize else { return m.maxIntrinsicWidth(height) }
        let c = modify(Constraints(maxH: height))
        return max(c.minW, m.maxIntrinsicWidth(height))
    }
    func minIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat {
        guard useIntrinsicSize else { return m.minIntrinsicHeight(width) }
        let c = modify(Constraints(maxW: width))
        return max(c.minH, m.minIntrinsicHeight(width))
    }
    func maxIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat {
        guard useIntrinsicSize else { return m.maxIntrinsicHeight(width) }
        let c = modify(Constraints(maxW: width))
        return max(c.minH, m.maxIntrinsicHeight(width))
    }

    func draw(_ scope: ContentDrawScope) {
        if let painter {
            let size = scope.size
            let i = painter.intrinsicSize
            // The painter's own size is what is scaled, also where it doesn't size the node.
            let src = CGSize(width: Self.finite(i.width) ? i.width : size.width,
                             height: Self.finite(i.height) ? i.height : size.height)
            let scaled = (size.width != 0 && size.height != 0 && src.width > 0 && src.height > 0)
                ? src * contentScale.computeScaleFactor(src, size) : .zero
            let pos = alignment.align(CGSize(width: Self.whole(scaled.width), height: Self.whole(scaled.height)),
                                      CGSize(width: Self.whole(size.width), height: Self.whole(size.height)), layoutDirection)
            scope.translate(left: pos.x, top: pos.y) {
                painter.draw(scope, size: scaled, alpha: alpha, colorFilter: colorFilter)
            }
        }
        scope.drawContent()
    }
}
#endif
