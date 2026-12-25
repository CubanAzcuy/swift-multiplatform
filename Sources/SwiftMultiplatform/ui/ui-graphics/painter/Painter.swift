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

// androidx.compose.ui.graphics.painter: Painter, BitmapPainter, ColorPainter, BrushPainter.

/// Compose's Painter: something drawable at a requested size, with an optional intrinsic size.
/// Subclass and override `onDraw`. Identity-compared (Compose remembers painters).
open class Painter: Equatable {
    /// Compose's `Size.Unspecified`.
    public static let unspecifiedSize = CGSize(width: CGFloat.nan, height: CGFloat.nan)

    private var layoutDirection: LayoutDirection = .ltr

    public init() {}

    /// Natural size in points, or `unspecifiedSize` (either dimension may be NaN/infinite).
    open var intrinsicSize: CGSize { Painter.unspecifiedSize }
    /// Draw into `scope` (its size is the requested size).
    open func onDraw(_ scope: DrawScope) {}
    /// Return true if the painter applies `alpha` itself; otherwise what it draws is faded as one picture.
    open func applyAlpha(_ alpha: CGFloat) -> Bool { false }
    /// Return true if the painter applies the filter itself; otherwise it is applied to what it draws.
    open func applyColorFilter(_ colorFilter: ColorFilter?) -> Bool { false }
    open func applyLayoutDirection(_ layoutDirection: LayoutDirection) -> Bool { false }

    /// Compose's `DrawScope.draw(size, alpha, colorFilter)` extension on Painter.
    public final func draw(_ scope: DrawScope, size: CGSize, alpha: CGFloat = 1, colorFilter: ColorFilter? = nil) {
        guard size.width > 0, size.height > 0 else { return }
        let r = scope.recorder
        let savedAlpha = r.alphaMultiplier, savedFilter = r.colorFilter
        let direction = scope.layoutDirection
        if direction != layoutDirection { _ = applyLayoutDirection(direction); layoutDirection = direction }
        let fade = !applyAlpha(alpha) && alpha != 1
        if !applyColorFilter(colorFilter), let colorFilter {
            #if os(Android) || os(Linux)
            r.colorFilter = colorFilter.inside(savedFilter)
            #else
            r.colorFilter = colorFilter
            #endif
        }
        if alpha > 0 {
            // As Compose's `withSaveLayer`: shapes that overlap don't show through each other. Where there is no layer
            // to draw into, each draw is faded instead.
            let end = fade ? scope.beginLayer(alpha: alpha, colorFilter: nil) : nil
            if fade, end == nil { r.alphaMultiplier *= Float(alpha) }
            scope.inset(left: 0, top: 0, right: scope.size.width - size.width, bottom: scope.size.height - size.height) { s in
                onDraw(s)
            }
            end?()
        }
        r.alphaMultiplier = savedAlpha
        r.colorFilter = savedFilter
    }

    /// Compose's `equals`: the same painter, unless a subclass compares what it draws.
    open func equals(_ other: Painter) -> Bool { self === other }
    public static func == (a: Painter, b: Painter) -> Bool { a.equals(b) }
}

/// Draws an ImageBitmap (or a sub-rectangle of it) scaled to the requested size.
public final class BitmapPainter: Painter {
    public let image: ImageBitmap
    public let srcOffset: CGPoint
    public let srcSize: CGSize
    public var filterQuality: FilterQuality
    private var alpha: CGFloat = 1
    private var colorFilter: ColorFilter?

    public init(_ image: ImageBitmap, srcOffset: CGPoint = .zero, srcSize: CGSize? = nil,
                filterQuality: FilterQuality = .low) {
        let size = srcSize ?? CGSize(width: image.width, height: image.height)
        precondition(srcOffset.x >= 0 && srcOffset.y >= 0 && size.width >= 0 && size.height >= 0
                     && size.width <= CGFloat(image.width) && size.height <= CGFloat(image.height))
        self.image = image
        self.srcOffset = srcOffset
        self.srcSize = srcSize ?? CGSize(width: image.width, height: image.height)
        self.filterQuality = filterQuality
    }

    /// Source pixels in points (pixels ÷ the bitmap's density, e.g. @3x assets).
    public override var intrinsicSize: CGSize {
        CGSize(width: srcSize.width / image.density, height: srcSize.height / image.density)
    }
    public override func equals(_ other: Painter) -> Bool {
        guard let o = other as? BitmapPainter else { return false }
        return o === self || o.image == image && o.srcOffset == srcOffset && o.srcSize == srcSize && o.filterQuality == filterQuality
    }
    public override func applyAlpha(_ alpha: CGFloat) -> Bool { self.alpha = alpha; return true }
    public override func applyColorFilter(_ colorFilter: ColorFilter?) -> Bool { self.colorFilter = colorFilter; return true }
    public override func onDraw(_ scope: DrawScope) {
        #if os(Android) || os(Linux)
        let size = CGSize(width: PixelGrid.round(scope.size.width), height: PixelGrid.round(scope.size.height))
        #else
        let size = scope.size
        #endif
        scope.drawImage(image, srcOffset: srcOffset, srcSize: srcSize, dstOffset: .zero, dstSize: size,
                        alpha: alpha, colorFilter: colorFilter, filterQuality: filterQuality)
    }
}

/// Fills the requested size with a color.
public final class ColorPainter: Painter {
    public let color: Color
    private var alpha: CGFloat = 1
    public init(_ color: Color) { self.color = color }
    public override func equals(_ other: Painter) -> Bool { (other as? ColorPainter)?.color == color }
    public override func applyAlpha(_ alpha: CGFloat) -> Bool { self.alpha = alpha; return true }
    public override func onDraw(_ scope: DrawScope) {
        scope.drawRect(color.copy(alpha: color.a * Float(alpha)))
    }
}

/// Fills the requested size with a brush.
public final class BrushPainter: Painter {
    public let brush: Brush
    private var alpha: CGFloat = 1
    private var colorFilter: ColorFilter?
    public init(_ brush: Brush) { self.brush = brush }
    public override func applyAlpha(_ alpha: CGFloat) -> Bool { self.alpha = alpha; return true }
    public override func applyColorFilter(_ colorFilter: ColorFilter?) -> Bool { self.colorFilter = colorFilter; return true }
    public override var intrinsicSize: CGSize { brush.intrinsicSize }
    public override func equals(_ other: Painter) -> Bool { (other as? BrushPainter)?.brush == brush }
    public override func onDraw(_ scope: DrawScope) { scope.drawRect(brush, alpha: alpha, colorFilter: colorFilter) }
}
#endif
