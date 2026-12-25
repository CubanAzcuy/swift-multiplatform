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
// Modified for SwiftMultiplatform: translated to Swift: the saved values are arrays of plain values. Bullets and inline content are not saved, as in Compose.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension AnnotatedString {
    /// Keeps the text with its span and paragraph styles, spoken forms, links and string annotations.
    static var Saver: SwiftMultiplatformRuntime.Saver<AnnotatedString, Any> {
        SwiftMultiplatformRuntime.Saver(save: { saveAnnotatedString($0) }, restore: { restoreAnnotatedString($0) })
    }
}

public extension TextFieldValue {
    /// Keeps the text with its styles, and the selection.
    static var Saver: SwiftMultiplatformRuntime.Saver<TextFieldValue, Any> {
        SwiftMultiplatformRuntime.Saver(
            save: { [saveAnnotatedString($0.annotatedString), $0.selection.start, $0.selection.end] as [Any] },
            restore: { saved in
                guard let l = saved as? [Any], l.count == 3, let text = restoreAnnotatedString(l[0]), let a = l[1] as? Int, let b = l[2] as? Int else { return nil }
                return TextFieldValue(annotatedString: text, selection: TextRange(a, b))
            })
    }
}

/// What stands for a value that is not there.
private let absent = "\u{0}none"

private func save<T>(_ value: T?, _ with: (T) -> Any) -> Any { value.map(with) ?? absent }
private func restore<T>(_ saved: Any, _ with: (Any) -> T?) -> T? { saved as? String == absent ? nil : with(saved) }

func saveAnnotatedString(_ a: AnnotatedString) -> Any {
    func ranges<T>(_ list: [AnnotatedString.Range<T>], _ marker: Int, _ item: (T) -> Any) -> [Any] {
        list.map { [marker, item($0.item), $0.start, $0.end, $0.tag] as [Any] }
    }
    var all: [Any] = []
    all += ranges(a.spanStyles, 1, saveSpanStyle)
    all += ranges(a.paragraphStyles, 0, saveParagraphStyle)
    all += ranges(a.ttsAnnotations, 2) { $0.verbatim }
    for l in a.linkAnnotations {
        let item: Any, marker: Int
        switch l.item {
        case .url(let url, let styles): marker = 4; item = [url, save(styles, saveLinkStyles)] as [Any]
        case .clickable(let tag, let styles, _): marker = 5; item = [tag, save(styles, saveLinkStyles)] as [Any]
        }
        all.append([marker, item, l.start, l.end, l.tag] as [Any])
    }
    all += ranges(a.stringAnnotations, 6) { $0 }
    return [a.text, all, a.annotationOrder.filter { $0 != 4 }.map { Int($0) }] as [Any]      // bullets (4) are not saved
}

func restoreAnnotatedString(_ saved: Any) -> AnnotatedString? {
    guard let list = saved as? [Any], list.count == 3, let order = list[2] as? [Int], let text = list[0] as? String, let ranges = list[1] as? [Any] else { return nil }
    var spans: [AnnotatedString.Range<SpanStyle>] = [], paragraphs: [AnnotatedString.Range<ParagraphStyle>] = []
    var tts: [AnnotatedString.Range<TtsAnnotation>] = [], links: [AnnotatedString.Range<LinkAnnotation>] = []
    var strings: [AnnotatedString.Range<String>] = []
    for entry in ranges {
        guard let r = entry as? [Any], r.count == 5, let marker = r[0] as? Int, let start = r[2] as? Int, let end = r[3] as? Int,
              let tag = r[4] as? String else { continue }
        func range<T>(_ item: T) -> AnnotatedString.Range<T> { AnnotatedString.Range(item, start: start, end: end, tag: tag) }
        switch marker {
        case 0: if let v = restoreParagraphStyle(r[1]) { paragraphs.append(range(v)) }
        case 1: if let v = restoreSpanStyle(r[1]) { spans.append(range(v)) }
        case 2: if let v = r[1] as? String { tts.append(range(.verbatim(v))) }
        case 4, 5:
            guard let p = r[1] as? [Any], p.count == 2, let s = p[0] as? String else { continue }
            let styles = restore(p[1], restoreLinkStyles)
            links.append(range(marker == 4 ? .url(s, styles: styles) : .clickable(tag: s, styles: styles, onClick: nil)))
        case 6: if let v = r[1] as? String { strings.append(range(v)) }
        default: break
        }
    }
    var out = AnnotatedString(text, spanStyles: spans, paragraphStyles: paragraphs, stringAnnotations: strings, linkAnnotations: links, ttsAnnotations: tts)
    // The order names every range: kept only if all of them came back.
    if order.count == spans.count + paragraphs.count + strings.count + links.count + tts.count { out.annotationOrder = order.map { UInt8($0) } }
    return out
}

private func saveColor(_ c: Color) -> Any { [c.r, c.g, c.b, c.a] }
private func restoreColor(_ s: Any) -> Color? { (s as? [Float]).flatMap { $0.count == 4 ? Color($0[0], $0[1], $0[2], $0[3]) : nil } }

private func saveUnit(_ u: TextUnit) -> Any {
    switch u {
    case .unspecified: return [0.0, 0.0]
    case .sp(let v): return [1.0, Double(v)]
    case .em(let v): return [2.0, Double(v)]
    }
}
private func restoreUnit(_ s: Any) -> TextUnit {
    guard let a = s as? [Double], a.count == 2 else { return .unspecified }
    return a[0] == 1 ? .sp(CGFloat(a[1])) : a[0] == 2 ? .em(CGFloat(a[1])) : .unspecified
}

private func saveShadow(_ s: Shadow) -> Any { [saveColor(s.color), Double(s.offset.x), Double(s.offset.y), Double(s.blurRadius)] as [Any] }
private func restoreShadow(_ s: Any) -> Shadow? {
    guard let a = s as? [Any], a.count == 4, let c = restoreColor(a[0]), let x = a[1] as? Double, let y = a[2] as? Double, let blur = a[3] as? Double else { return nil }
    return Shadow(color: c, offset: CGPoint(x: x, y: y), blurRadius: CGFloat(blur))
}

/// The font family is not saved, as in Compose.
private func saveSpanStyle(_ s: SpanStyle) -> Any {
    [save(s.color, saveColor), saveUnit(s.fontSize), save(s.fontWeight) { $0.weight }, save(s.fontStyle) { $0 == .italic },
     save(s.fontSynthesis) { $0.value }, save(s.fontFeatureSettings) { $0 }, saveUnit(s.letterSpacing),
     save(s.baselineShift) { Double($0.multiplier) }, save(s.textGeometricTransform) { [Double($0.scaleX), Double($0.skewX)] },
     save(s.localeList) { $0.tags }, save(s.background, saveColor), save(s.textDecoration) { $0.rawValue }, save(s.shadow, saveShadow)] as [Any]
}
private func restoreSpanStyle(_ saved: Any) -> SpanStyle? {
    guard let l = saved as? [Any], l.count == 13 else { return nil }
    return SpanStyle(
        color: restore(l[0], restoreColor), fontSize: restoreUnit(l[1]),
        fontWeight: restore(l[2]) { ($0 as? Int).map { FontWeight($0) } },
        fontStyle: restore(l[3]) { ($0 as? Bool).map { $0 ? .italic : .normal } },
        fontFeatureSettings: restore(l[5]) { $0 as? String }, letterSpacing: restoreUnit(l[6]),
        baselineShift: restore(l[7]) { ($0 as? Double).map { BaselineShift(CGFloat($0)) } },
        background: restore(l[10], restoreColor),
        textDecoration: restore(l[11]) { ($0 as? Int).map { TextDecoration(rawValue: $0) } },
        shadow: restore(l[12], restoreShadow),
        localeList: restore(l[9]) { ($0 as? [String]).map { LocaleList(tags: $0) } },
        textGeometricTransform: restore(l[8]) { ($0 as? [Double]).map { TextGeometricTransform(scaleX: CGFloat($0[0]), skewX: CGFloat($0[1])) } },
        fontSynthesis: restore(l[4]) { ($0 as? Int).map { FontSynthesis.valueOf($0) } })
}

private func saveLinkStyles(_ s: TextLinkStyles) -> Any {
    [save(s.style, saveSpanStyle), save(s.focusedStyle, saveSpanStyle), save(s.hoveredStyle, saveSpanStyle), save(s.pressedStyle, saveSpanStyle)]
}
private func restoreLinkStyles(_ saved: Any) -> TextLinkStyles? {
    guard let l = saved as? [Any], l.count == 4 else { return nil }
    return TextLinkStyles(style: restore(l[0], restoreSpanStyle), focusedStyle: restore(l[1], restoreSpanStyle),
                          hoveredStyle: restore(l[2], restoreSpanStyle), pressedStyle: restore(l[3], restoreSpanStyle))
}

private let textDirections: [TextDirection] = [.unspecified, .ltr, .rtl, .content, .contentOrLtr, .contentOrRtl]
private let hyphenations: [Hyphens] = [.unspecified, .none, .auto]

private func saveParagraphStyle(_ p: ParagraphStyle) -> Any {
    [TextAlign.values().firstIndex(of: p.textAlign).map { $0 + 1 } ?? 0, textDirections.firstIndex(of: p.textDirection) ?? 0,
     saveUnit(p.lineHeight), save(p.textIndent) { [saveUnit($0.firstLine), saveUnit($0.restLine)] },
     save(p.platformStyle?.paragraphStyle) { ($0.includeFontPadding ? 1 : 2) + $0.emojiSupportMatch.value * 4 },
     save(p.lineHeightStyle) { [Double($0.alignment.topRatio), $0.trim.rawValue, lineHeightModes.firstIndex(of: $0.mode) ?? 0] as [Any] },
     save(p.lineBreak) { [$0.strategy.rawValue, $0.strictness.rawValue, $0.wordBreak.rawValue] },
     hyphenations.firstIndex(of: p.hyphens) ?? 0, save(p.textMotion) { $0.animated ? 1 : 2 }] as [Any]
}
private let lineHeightModes: [LineHeightStyle.Mode] = [.fixed, .minimum, .tight, .perLine]
private func restoreParagraphStyle(_ saved: Any) -> ParagraphStyle? {
    guard let l = saved as? [Any], l.count == 9, let align = l[0] as? Int, let direction = l[1] as? Int, let hyphens = l[7] as? Int else { return nil }
    return ParagraphStyle(
        textAlign: TextAlign.valueOf(align), textDirection: textDirections[direction], lineHeight: restoreUnit(l[2]),
        textIndent: restore(l[3]) { ($0 as? [Any]).map { TextIndent(firstLine: restoreUnit($0[0]), restLine: restoreUnit($0[1])) } },
        lineHeightStyle: restore(l[5]) { s in
            guard let a = s as? [Any], a.count == 3, let ratio = a[0] as? Double, let trim = a[1] as? Int, let mode = a[2] as? Int else { return nil }
            return LineHeightStyle(alignment: LineHeightStyle.Alignment(topRatio: CGFloat(ratio)), trim: LineHeightStyle.Trim(rawValue: trim), mode: lineHeightModes[mode])
        },
        lineBreak: restore(l[6]) { s in
            (s as? [Int]).map { LineBreak(strategy: .init(rawValue: $0[0]), strictness: .init(rawValue: $0[1]), wordBreak: .init(rawValue: $0[2])) }
        },
        hyphens: hyphenations[hyphens],
        platformStyle: restore(l[4]) { ($0 as? Int).map { n in
            var p = PlatformParagraphStyle(includeFontPadding: n & 3 == 1)
            p.emojiSupportMatch = [EmojiSupportMatch.Default, .None, .All][(n >> 2) % 3]
            return PlatformTextStyle(paragraphStyle: p)
        } },
        textMotion: restore(l[8]) { ($0 as? Int).map { $0 == 1 ? .Animated : .Static } })
}
#endif
