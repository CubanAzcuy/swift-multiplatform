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
// Modified for SwiftMultiplatform: translated to Swift, with the same parameters as the iOS-style Text, so shared screens compile with
// both. A `size` or `role` of their own drops the style's line height and spacing, which belong to its size.
// Not here yet: the theme's link colours.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Text styles and the content colour for what is inside.
func ProvideContentColorTextStyle(_ color: Color, _ style: TextStyle, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    CompositionLocalProvider(LocalContentColor.provides(color), file: file, line: line, column: column) { ProvideTextStyle(style, content: content) }
}

/// Text in the theme's current style (`LocalTextStyle`) and content colour.
@_disfavoredOverload
public func Text(_ string: String, modifier: Modifier = .empty, style: TextStyle? = nil, size: CGFloat? = nil,
                 role: FontRole? = nil, fontWeight: FontWeight? = nil, italic: Bool? = nil, fontDesign: FontDesign? = nil,
                 color: Color? = nil, fontSize: TextUnit = .unspecified, fontFamily: FontFamily? = nil,
                 letterSpacing: TextUnit = .unspecified, textDecoration: TextDecoration? = nil,
                 textAlign: TextAlign = .unspecified, lineHeight: TextUnit = .unspecified,
                 overflow: TextOverflow = .clip, softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1,
                 onTextLayout: ((TextLayoutResult) -> Void)? = nil, autoSize: TextAutoSize? = nil,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [string, modifier, style as Any, size as Any, role as Any, fontWeight as Any, italic as Any, fontDesign as Any, color as Any, fontSize, fontFamily as Any, letterSpacing, textDecoration as Any, textAlign, lineHeight, overflow, softWrap, maxLines, minLines, SameFunction(onTextLayout), autoSize as Any]) {
        Text(AnnotatedString(string), modifier: modifier, style: style, size: size, role: role, fontWeight: fontWeight, italic: italic, fontDesign: fontDesign,
             color: color, fontSize: fontSize, fontFamily: fontFamily, letterSpacing: letterSpacing, textDecoration: textDecoration, textAlign: textAlign,
             lineHeight: lineHeight, overflow: overflow, softWrap: softWrap, maxLines: maxLines, minLines: minLines, onTextLayout: onTextLayout,
             autoSize: autoSize, file: file, line: line, column: column)
    }
}

@_disfavoredOverload
public func Text(_ text: AnnotatedString, modifier: Modifier = .empty, style: TextStyle? = nil, size: CGFloat? = nil,
                 role: FontRole? = nil, fontWeight: FontWeight? = nil, italic: Bool? = nil, fontDesign: FontDesign? = nil,
                 color: Color? = nil, fontSize: TextUnit = .unspecified, fontFamily: FontFamily? = nil,
                 letterSpacing: TextUnit = .unspecified, textDecoration: TextDecoration? = nil,
                 textAlign: TextAlign = .unspecified, lineHeight: TextUnit = .unspecified,
                 overflow: TextOverflow = .clip, softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1,
                 onTextLayout: ((TextLayoutResult) -> Void)? = nil, autoSize: TextAutoSize? = nil,
                 inlineContent: [String: InlineTextContent] = [:],
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [text, modifier, style as Any, size as Any, role as Any, fontWeight as Any, italic as Any, fontDesign as Any, color as Any, fontSize, fontFamily as Any, letterSpacing, textDecoration as Any, textAlign, lineHeight, overflow, softWrap, maxLines, minLines, SameFunction(onTextLayout), autoSize as Any, inlineContent]) {
        var s = style ?? LocalTextStyle.current
        if let size, size != s.size { s.size = size; s.spSize = true; s.letterSpacing = .unspecified; s.paragraph.lineHeight = .unspecified }
        if let role { s.role = role }
        s = s.copy(fontWeight: fontWeight, italic: italic, design: fontDesign, fontSize: fontSize, fontFamily: fontFamily, letterSpacing: letterSpacing,
                   textDecoration: textDecoration, textAlign: textAlign, lineHeight: lineHeight)
        let resolved = color ?? s.color ?? LocalContentColor.current
        if LocalRedactionReasons.current.contains(.placeholder) {      // bars instead of the letters
            let box = remember(file: file, line: line, column: column) { TextLayoutBox() }
            return BasicText(text, modifier: modifier.drawBehind { Redaction.bars($0, box.layout, resolved) }, style: s, onTextLayout: { box.layout = $0; onTextLayout?($0) },
                             overflow: overflow, softWrap: softWrap, maxLines: maxLines, minLines: minLines, color: { .transparent }, autoSize: autoSize, file: file, line: line, column: column)
        }
        BasicText(withThemeLinkStyles(text), modifier: modifier, style: s, onTextLayout: onTextLayout, overflow: overflow, softWrap: softWrap, maxLines: maxLines, minLines: minLines,
                  color: { resolved }, autoSize: autoSize, inlineContent: inlineContent, file: file, line: line, column: column)
    }
}

/// None given, or empty ones that only carry a listener; empty ones of the app's turn styling off.
private func wantsThemeStyles(_ s: TextLinkStyles?) -> Bool { s.map { $0.isEmpty && $0.listener != nil } ?? true }

/// Links without styles of their own take the theme's: the primary colour and an underline.
func withThemeLinkStyles(_ text: AnnotatedString) -> AnnotatedString {
    if !text.linkAnnotations.contains(where: { wantsThemeStyles($0.item.styles) }) { return text }
    let styles = TextLinkStyles(style: SpanStyle(color: LocalMaterialColorScheme.current.primary, textDecoration: .underline))
    let links = text.linkAnnotations.map { link -> AnnotatedString.Range<LinkAnnotation> in
        var item = link.item
        if wantsThemeStyles(link.item.styles) {
            var own = styles
            own.listener = link.item.styles?.listener
            switch link.item {
            case .url(let url, _): item = .url(url, styles: own)
            case .clickable(let tag, _, let onClick): item = .clickable(tag: tag, styles: own, onClick: onClick)
            }
        }
        return AnnotatedString.Range(item, start: link.start, end: link.end, tag: link.tag)
    }
    return AnnotatedString(text.text, spanStyles: text.spanStyles, paragraphStyles: text.paragraphStyles,
                           stringAnnotations: text.stringAnnotations, linkAnnotations: links,
                                  bulletAnnotations: text.bulletAnnotations, ttsAnnotations: text.ttsAnnotations)
}

/// Compose's `Text(color: ColorProducer)`: the colour is asked for while drawing.
@_disfavoredOverload
public func Text(_ text: AnnotatedString, color: @escaping ColorProducer, modifier: Modifier = .empty, style: TextStyle? = nil,
                 fontSize: TextUnit = .unspecified, fontWeight: FontWeight? = nil, italic: Bool? = nil, fontDesign: FontDesign? = nil,
                 fontFamily: FontFamily? = nil, letterSpacing: TextUnit = .unspecified, textDecoration: TextDecoration? = nil,
                 textAlign: TextAlign = .unspecified, lineHeight: TextUnit = .unspecified,
                 overflow: TextOverflow = .clip, softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1,
                 onTextLayout: ((TextLayoutResult) -> Void)? = nil, autoSize: TextAutoSize? = nil, inlineContent: [String: InlineTextContent] = [:],
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let s = (style ?? LocalTextStyle.current).copy(fontWeight: fontWeight, italic: italic, design: fontDesign, fontSize: fontSize, fontFamily: fontFamily,
                                                   letterSpacing: letterSpacing, textDecoration: textDecoration, textAlign: textAlign, lineHeight: lineHeight)
    BasicText(withThemeLinkStyles(text), modifier: modifier, style: s, onTextLayout: onTextLayout, overflow: overflow,
              softWrap: softWrap, maxLines: maxLines, minLines: minLines, color: color, autoSize: autoSize, inlineContent: inlineContent,
              file: file, line: line, column: column)
}

@_disfavoredOverload
public func Text(_ string: String, color: @escaping ColorProducer, modifier: Modifier = .empty, style: TextStyle? = nil,
                 fontSize: TextUnit = .unspecified, fontWeight: FontWeight? = nil, italic: Bool? = nil, fontDesign: FontDesign? = nil,
                 fontFamily: FontFamily? = nil, letterSpacing: TextUnit = .unspecified, textDecoration: TextDecoration? = nil,
                 textAlign: TextAlign = .unspecified, lineHeight: TextUnit = .unspecified,
                 overflow: TextOverflow = .clip, softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1,
                 onTextLayout: ((TextLayoutResult) -> Void)? = nil, autoSize: TextAutoSize? = nil,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    Text(AnnotatedString(string), color: color, modifier: modifier, style: style, fontSize: fontSize, fontWeight: fontWeight, italic: italic,
         fontDesign: fontDesign, fontFamily: fontFamily, letterSpacing: letterSpacing, textDecoration: textDecoration, textAlign: textAlign, lineHeight: lineHeight, overflow: overflow, softWrap: softWrap, maxLines: maxLines,
         minLines: minLines, onTextLayout: onTextLayout, autoSize: autoSize, file: file, line: line, column: column)
}

/// The style for `Text` inside `content`, on top of the current one.
public func ProvideTextStyle(_ value: TextStyle, content: @escaping () -> Void) {
    CompositionLocalProvider(LocalTextStyle.provides(LocalTextStyle.current.merge(value)), content: content)
}
#endif
