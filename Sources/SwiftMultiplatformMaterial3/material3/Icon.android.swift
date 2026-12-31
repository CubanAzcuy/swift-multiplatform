/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The Apple half is cupertino/Icon.swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A picture in one colour, the content colour unless `tint` says otherwise. `Color.unspecified` keeps the picture's own colours.
@_disfavoredOverload
public func Icon(imageVector: ImageVector, contentDescription: String?, modifier: Modifier = .empty, tint: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [imageVector, contentDescription as Any, modifier, tint as Any]) {
        Icon(painter: rememberVectorPainter(imageVector, file: file, line: line, column: column), contentDescription: contentDescription, modifier: modifier, tint: tint, file: file, line: line, column: column)
    }
}

@_disfavoredOverload
public func Icon(bitmap: ImageBitmap, contentDescription: String?, modifier: Modifier = .empty, tint: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [bitmap, contentDescription as Any, modifier, tint as Any]) {
        let painter = remember(ObjectIdentifier(bitmap), file: file, line: line, column: column) { BitmapPainter(bitmap) }
        Icon(painter: painter, contentDescription: contentDescription, modifier: modifier, tint: tint, file: file, line: line, column: column)
    }
}

@_disfavoredOverload
public func Icon(painter: Painter, contentDescription: String?, modifier: Modifier = .empty, tint: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [painter, contentDescription as Any, modifier, tint as Any]) {
        let color = tint ?? LocalContentColor.current, size = painter.intrinsicSize
        var m = modifier
        if !size.isSpecified || (size.width.isInfinite && size.height.isInfinite) { m = m.size(SmallIconButtonTokens.iconSize) }
        if LocalRedactionReasons.current.contains(.placeholder) {      // a box instead of the picture
            let c = color.isSpecified ? color : LocalContentColor.current
            m = m.drawWithContent { s in s.drawRoundRect(c.copy(alpha: c.alpha * Redaction.alpha), topLeft: .zero, size: s.size, cornerRadius: 2) }
        }
        m = m.paint(painter, contentScale: .fit, colorFilter: color.isSpecified ? .tint(color) : nil)
        if let contentDescription { m = m.semantics(file: file, line: line, column: column) { $0.contentDescription = contentDescription; $0.role = .image } }
        Box(m, file: file, line: line, column: column) {}
    }
}

/// Compose's `Icon(painter, tint: ColorProducer?)`: the tint is asked for while drawing, so a changing one recomposes nothing.
@_disfavoredOverload
public func Icon(painter: Painter, tint: ColorProducer?, contentDescription: String?, modifier: Modifier = .empty,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    // A new painter each time: another lambda must draw again, and lambdas can't be compared.
    let tinted = TintedPainter(painter)
    tinted.tint = tint
    Icon(painter: tinted, contentDescription: contentDescription, modifier: modifier, tint: Color.unspecified, file: file, line: line, column: column)
}

/// A painter in the colour `tint` gives when it is drawn.
private final class TintedPainter: Painter {
    let base: Painter
    var tint: ColorProducer?
    init(_ base: Painter) { self.base = base; super.init() }
    override var intrinsicSize: CGSize { base.intrinsicSize }
    private var alpha: CGFloat = 1
    override func applyAlpha(_ alpha: CGFloat) -> Bool { self.alpha = alpha; return true }
    override func onDraw(_ scope: DrawScope) {
        let color = tint?()
        base.draw(scope, size: scope.size, alpha: alpha, colorFilter: color.flatMap { $0.isSpecified ? .tint($0) : nil })
    }
}
#endif
