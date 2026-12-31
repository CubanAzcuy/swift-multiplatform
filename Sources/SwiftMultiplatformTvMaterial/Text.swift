/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Text in the theme's current style (`LocalTextStyle`) and content colour. A layer of its own, so that a card that grows doesn't lay its letters out again.
public func Text(_ text: String, modifier: Modifier = .empty, color: Color? = nil, fontSize: TextUnit = .unspecified, italic: Bool? = nil, fontWeight: FontWeight? = nil, fontFamily: FontFamily? = nil,
                 letterSpacing: TextUnit = .unspecified, textDecoration: TextDecoration? = nil, textAlign: TextAlign = .unspecified, lineHeight: TextUnit = .unspecified,
                 overflow: TextOverflow = .clip, softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1, onTextLayout: ((TextLayoutResult) -> Void)? = nil, style: TextStyle? = nil,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [text, modifier, color as Any, fontSize, italic as Any, fontWeight as Any, fontFamily as Any, letterSpacing, textDecoration as Any, textAlign, lineHeight,
                                              overflow, softWrap, maxLines, minLines, SameFunction(onTextLayout), style as Any]) {
        let s = resolved(style, color, fontSize, italic, fontWeight, fontFamily, letterSpacing, textDecoration, textAlign, lineHeight)
        BasicText(text, modifier: modifier.graphicsLayer(compositingStrategy: .offscreen), style: s, onTextLayout: onTextLayout, overflow: overflow, softWrap: softWrap,
                  maxLines: maxLines, minLines: minLines, file: file, line: line, column: column)
    }
}

public func Text(_ text: AnnotatedString, modifier: Modifier = .empty, color: Color? = nil, fontSize: TextUnit = .unspecified, italic: Bool? = nil, fontWeight: FontWeight? = nil, fontFamily: FontFamily? = nil,
                 letterSpacing: TextUnit = .unspecified, textDecoration: TextDecoration? = nil, textAlign: TextAlign = .unspecified, lineHeight: TextUnit = .unspecified,
                 overflow: TextOverflow = .clip, softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1, inlineContent: [String: InlineTextContent] = [:],
                 onTextLayout: ((TextLayoutResult) -> Void)? = nil, style: TextStyle? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [text, modifier, color as Any, fontSize, italic as Any, fontWeight as Any, fontFamily as Any, letterSpacing, textDecoration as Any, textAlign, lineHeight,
                                              overflow, softWrap, maxLines, minLines, SameFunction(inlineContent), SameFunction(onTextLayout), style as Any]) {
        let s = resolved(style, color, fontSize, italic, fontWeight, fontFamily, letterSpacing, textDecoration, textAlign, lineHeight)
        BasicText(text, modifier: modifier.graphicsLayer(compositingStrategy: .offscreen), style: s, onTextLayout: onTextLayout, overflow: overflow, softWrap: softWrap,
                  maxLines: maxLines, minLines: minLines, inlineContent: inlineContent, file: file, line: line, column: column)
    }
}

private func resolved(_ style: TextStyle?, _ color: Color?, _ fontSize: TextUnit, _ italic: Bool?, _ fontWeight: FontWeight?, _ fontFamily: FontFamily?, _ letterSpacing: TextUnit,
                      _ textDecoration: TextDecoration?, _ textAlign: TextAlign, _ lineHeight: TextUnit) -> TextStyle {
    let style = style ?? LocalTextStyle.current
    var s = style.copy(fontWeight: fontWeight, italic: italic, fontSize: fontSize, fontFamily: fontFamily, letterSpacing: letterSpacing, textDecoration: textDecoration, textAlign: textAlign, lineHeight: lineHeight)
    s.color = [color, style.color].lazy.compactMap { $0 }.first(where: \.isSpecified) ?? LocalContentColor.current
    return s
}
#endif
