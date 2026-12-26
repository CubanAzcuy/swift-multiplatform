/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the bullet is drawn by the text's own drawing instead of an Android span.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's Bullet: the mark in front of a list item, `width` by `height` with `padding` to the text (sp or em).
public struct Bullet: Hashable {
    public var shape: Shape
    public var width: TextUnit
    public var height: TextUnit
    public var padding: TextUnit
    public var brush: Brush?
    /// nil: not given.
    public var alpha: CGFloat?
    public var drawStyle: DrawStyle

    public init(shape: Shape, width: TextUnit, height: TextUnit, padding: TextUnit, brush: Brush? = nil, alpha: CGFloat? = nil,
                drawStyle: DrawStyle = .fill) {
        self.shape = shape; self.width = width; self.height = height; self.padding = padding
        self.brush = brush; self.alpha = alpha; self.drawStyle = drawStyle
    }
    public func copy(shape: Shape? = nil, width: TextUnit? = nil, height: TextUnit? = nil, padding: TextUnit? = nil,
                     brush: Brush?? = nil, alpha: CGFloat?? = nil, drawStyle: DrawStyle? = nil) -> Bullet {
        Bullet(shape: shape ?? self.shape, width: width ?? self.width, height: height ?? self.height, padding: padding ?? self.padding,
               brush: brush ?? self.brush, alpha: alpha ?? self.alpha, drawStyle: drawStyle ?? self.drawStyle)
    }
    public func hash(into h: inout Hasher) { h.combine(width); h.combine(height); h.combine(padding); h.combine(brush); h.combine(drawStyle) }

    public static let DefaultIndentation = TextUnit.em(1)
    public static let DefaultSize = TextUnit.em(0.25)
    public static let DefaultPadding = TextUnit.em(0.25)
    public static let Default = Bullet(shape: CircleShape, width: DefaultSize, height: DefaultSize, padding: DefaultPadding)

    /// resolveBulletTextUnitToPx, in points: unspecified is the font size.
    static func length(_ unit: TextUnit, _ fontSize: CGFloat) -> CGFloat { unit.toPoints(fontSize: fontSize) ?? fontSize }
    /// The room the mark and the space behind it need.
    func room(_ fontSize: CGFloat) -> CGFloat { (Bullet.length(width, fontSize) + Bullet.length(padding, fontSize)).rounded() }
}

/// What an item's text is moved further by where its indent has no room for the mark (BulletSpan.getLeadingMargin).
func bulletExtraIndent(_ text: AnnotatedString, _ start: Int, _ end: Int, indent: CGFloat, fontSize: CGFloat) -> CGFloat {
    var extra: CGFloat = 0
    for b in text.bulletAnnotations where b.start >= start && (b.start < end || b.start == start) {
        extra = max(extra, b.item.room(fontSize) - indent.rounded())
    }
    return extra
}

extension TextLayoutResult {
    /// Where each bullet goes, from the layout's origin: beside the first line of its item (BulletSpan.drawLeadingMargin).
    var bulletPlaces: [(rect: CGRect, bullet: Bullet, rtl: Bool)] {
        guard !layoutInput.text.bulletAnnotations.isEmpty, lineCount > 0 else { return [] }
        let text = layoutInput.text
        return text.bulletAnnotations.compactMap { a in
            let line = getLineForOffset(a.start)
            guard getLineStart(line) == a.start else { return nil }
            var p = layoutInput.style.paragraph
            for r in text.paragraphStyles where r.start <= a.start && r.end > a.start { p = p.merge(r.item) }
            let size = layoutInput.style.size, b = a.item
            let w = Bullet.length(b.width, size), h = Bullet.length(b.height, size)
            let indent = p.textIndent?.firstLine.toPoints(fontSize: size) ?? 0
            let x = max(indent.rounded() - b.room(size), 0)
            let rtl = getParagraphDirection(a.start) == .rtl
            let y = (getLineTop(line) + getLineBottom(line)) / 2 - h / 2
            return (CGRect(x: rtl ? multiParagraphWidth - x - w : x, y: y, width: w, height: h), b, rtl)
        }
    }
}

extension DrawScope {
    /// BulletSpan's drawing, with the text's colour where the bullet has no brush.
    static func drawBullets(_ layout: TextLayoutResult, _ recorder: Recorder, origin: CGPoint, color: Color, alpha: Float) {
        for place in layout.bulletPlaces {
            let b = place.bullet, rect = place.rect.offsetBy(dx: origin.x, dy: origin.y)
            var brush = b.brush ?? .solid(color)
            brush = brush.multipliedAlpha(Float(b.alpha ?? 1) * alpha)
            var stroke: CGFloat = 0
            if let s = b.drawStyle.strokeStyle { stroke = max(s.width, 1 / recorder.scale) }
            recorder.addShape(rect, shape: b.shape, brush: brush, stroke: stroke, layoutDirection: place.rtl ? .rtl : .ltr)
        }
    }
}
#endif
