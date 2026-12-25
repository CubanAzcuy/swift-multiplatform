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
// Modified for SwiftMultiplatform: translated to Swift for every platform: a small tag reader and Android's Html.fromHtml rules (compact mode) stand for TagSoup and Spanned.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension AnnotatedString {
    /// The text of a piece of HTML with its styles and links: b, i, u, s, big, small, sub, sup, tt, font, span style,
    /// h1-h6, p, div, br, ul/li, a, img (a placeholder character) and Compose's `<annotation key="value">`.
    static func fromHtml(_ htmlString: String, linkStyles: TextLinkStyles? = nil,
                         linkInteractionListener: ((LinkAnnotation) -> Void)? = nil) -> AnnotatedString {
        var reader = HtmlReader(linkStyles: linkStyles, linkInteractionListener: linkInteractionListener)
        reader.read(htmlString)
        return reader.finish()
    }
}

private struct HtmlReader {
    let linkStyles: TextLinkStyles?
    let linkInteractionListener: ((LinkAnnotation) -> Void)?
    private let builder = AnnotatedString.Builder()
    private var units = 0
    private var last: Character = "\n"
    /// Elements still open: what each does when it ends, given where the text then is.
    private var open: [(tag: String, start: Int, end: (inout HtmlReader, Int) -> Void)] = []
    private var bulletIndentation = 0
    private var bulletStart: (level: Int, start: Int)?
    init(linkStyles: TextLinkStyles?, linkInteractionListener: ((LinkAnnotation) -> Void)?) {
        self.linkStyles = linkStyles; self.linkInteractionListener = linkInteractionListener
    }

    private mutating func put(_ s: String) {
        builder.append(s); units += s.utf16.count
        if let c = s.unicodeScalars.last { last = Character(c) }
    }
    /// Text between tags: a run of spaces and line ends is one space, none at the start of a line.
    private mutating func characters(_ s: String) {
        var out = "", previous = last
        for scalar in s.unicodeScalars {
            var c = Character(scalar)
            if scalar == " " || scalar == "\n" || scalar == "\r" || scalar == "\t" {
                if previous == " " || previous == "\n" { continue }
                c = " "
            }
            out.append(c); previous = c
        }
        if !out.isEmpty { put(out) }
    }
    /// A block element's edge: the text ends with a line end, unless there is no text yet.
    private mutating func newline() {
        if units > 0 && last != "\n" { put("\n") }
    }

    mutating func read(_ html: String) {
        let s = Array(html.unicodeScalars)
        var i = 0, text = ""
        while i < s.count {
            if s[i] == "<", i + 1 < s.count, s[i + 1].properties.isAlphabetic || s[i + 1] == "/" || s[i + 1] == "!" {
                characters(decodeEntities(text)); text = ""
                if i + 3 < s.count, s[i + 1] == "!", s[i + 2] == "-", s[i + 3] == "-" {
                    var j = i + 4
                    while j + 2 < s.count, !(s[j] == "-" && s[j + 1] == "-" && s[j + 2] == ">") { j += 1 }
                    i = j + 3
                    continue
                }
                var j = i + 1
                var quote: Unicode.Scalar?
                while j < s.count {
                    if let q = quote { if s[j] == q { quote = nil } }
                    else if s[j] == "\"" || s[j] == "'" { quote = s[j] }
                    else if s[j] == ">" { break }
                    j += 1
                }
                tag(Array(s[(i + 1)..<min(j, s.count)]))
                i = j + 1
            } else {
                text.unicodeScalars.append(s[i]); i += 1
            }
        }
        characters(decodeEntities(text))
    }

    private mutating func tag(_ s: [Unicode.Scalar]) {
        guard let first = s.first, first != "!" else { return }
        let closing = first == "/"
        var i = closing ? 1 : 0
        func isSpace(_ c: Unicode.Scalar) -> Bool { c.properties.isWhitespace }
        func word(_ stop: (Unicode.Scalar) -> Bool) -> String {
            var w = ""
            while i < s.count, !stop(s[i]) { w.unicodeScalars.append(s[i]); i += 1 }
            return w
        }
        let name = word { isSpace($0) || $0 == "/" }.lowercased()
        if closing { end(name); return }
        var attributes: [(String, String)] = []
        var selfClosing = false
        while i < s.count {
            if isSpace(s[i]) { i += 1; continue }
            if s[i] == "/" { selfClosing = true; i += 1; continue }
            selfClosing = false
            let key = word { isSpace($0) || $0 == "=" || $0 == "/" }.lowercased()
            while i < s.count, isSpace(s[i]) { i += 1 }
            var value = ""
            if i < s.count, s[i] == "=" {
                i += 1
                while i < s.count, isSpace(s[i]) { i += 1 }
                if i < s.count, s[i] == "\"" || s[i] == "'" {
                    let q = s[i]; i += 1
                    value = word { $0 == q }; i += 1
                } else {
                    value = word { isSpace($0) }
                }
            }
            if !key.isEmpty { attributes.append((key, decodeEntities(value))) }
        }
        start(name, attributes)
        if selfClosing || name == "br" || name == "img" { end(name) }
    }

    private mutating func push(_ tag: String, _ end: @escaping (inout HtmlReader, Int) -> Void) { open.append((tag, units, end)) }
    private mutating func span(_ tag: String, _ style: SpanStyle) {
        push(tag) { r, start in if start < r.units { r.builder.addStyle(style, start: start, end: r.units) } }
    }
    private mutating func block(_ tag: String, _ css: [String: String], _ style: SpanStyle? = nil) {
        newline()
        let align: TextAlign? = css["text-align"].flatMap { ["start": .start, "center": .center, "end": .end][$0] }
        push(tag) { r, start in
            r.newline()
            guard start < r.units else { return }
            if let align { r.builder.addStyle(ParagraphStyle(textAlign: align), start: start, end: r.units) }
            if let style { r.builder.addStyle(style, start: start, end: r.units) }
        }
    }

    private mutating func start(_ name: String, _ attributes: [(String, String)]) {
        func attribute(_ key: String) -> String? { attributes.first { $0.0 == key }?.1 }
        var css: [String: String] = [:]
        for declaration in (attribute("style") ?? "").split(separator: ";") {
            let pair = declaration.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
            if pair.count == 2 { css[pair[0]] = pair[1] }
        }
        switch name {
        case "br": push(name) { r, _ in r.put("\n") }
        case "p", "div", "blockquote": block(name, css)
        case "h1", "h2", "h3", "h4", "h5", "h6":
            let sizes: [CGFloat] = [1.5, 1.4, 1.3, 1.2, 1.1, 1]
            let level = Int(name.dropFirst()) ?? 1
            block(name, css, SpanStyle(fontSize: .em(sizes[level - 1]), fontWeight: .bold))
        case "strong", "b": span(name, SpanStyle(fontWeight: .bold))
        case "em", "cite", "dfn", "i": span(name, SpanStyle(fontStyle: .italic))
        case "big": span(name, SpanStyle(fontSize: .em(1.25)))
        case "small": span(name, SpanStyle(fontSize: .em(0.8)))
        case "tt": span(name, SpanStyle(fontFamily: .Monospace))
        case "u": span(name, SpanStyle(textDecoration: TextDecoration.underline))
        case "del", "s", "strike": span(name, SpanStyle(textDecoration: TextDecoration.lineThrough))
        case "sub": span(name, SpanStyle(baselineShift: .Subscript))
        case "sup": span(name, SpanStyle(baselineShift: .Superscript))
        case "font":
            var style = SpanStyle(color: attribute("color").flatMap(htmlColor))
            if let face = attribute("face"), !face.isEmpty { style.fontFamily = htmlFontFamily(face) }
            span(name, style)
        case "span":
            let decoration: TextDecoration? = css["text-decoration"] == "line-through" ? TextDecoration.lineThrough : nil
            span(name, SpanStyle(color: (css["color"] ?? css["foreground"]).flatMap(htmlColor),
                                 background: (css["background-color"] ?? css["background"]).flatMap(htmlColor),
                                 textDecoration: decoration))
        case "a":
            let url = attribute("href"), styles = linkStyles, listener = linkInteractionListener
            push(name) { r, start in
                if let url, start < r.units { r.builder.addLink(.Url(url, styles: styles, linkInteractionListener: listener), start: start, end: r.units) }
            }
        case "img": put("\u{FFFC}")
        case "annotation":
            let pairs = attributes.filter { !$0.0.isEmpty && !$0.1.isEmpty }
            push(name) { r, start in
                if start < r.units { for (key, value) in pairs { r.builder.addStringAnnotation(tag: key, annotation: value, start: start, end: r.units) } }
            }
        case "ul": commitBullet(); bulletIndentation += 1
        case "li": commitBullet(); bulletStart = (bulletIndentation, units)
        default: break
        }
    }

    private mutating func end(_ name: String) {
        if name == "ul" { commitBullet(); bulletIndentation -= 1; return }
        if name == "li" { commitBullet(); return }
        guard let i = open.lastIndex(where: { $0.tag == name }) else { return }
        let element = open.remove(at: i)
        element.end(&self, element.start)
    }

    private mutating func commitBullet() {
        if let b = bulletStart, b.start < units {
            let indentation = TextUnit.em(Bullet.DefaultIndentation.value * CGFloat(b.level))
            builder.addStyle(ParagraphStyle(textIndent: TextIndent(firstLine: indentation, restLine: indentation)), start: b.start, end: units)
            builder.addBullet(.Default, start: b.start, end: units)
        }
        bulletStart = nil
    }

    mutating func finish() -> AnnotatedString {
        commitBullet()
        while let element = open.last { end(element.tag) }
        return builder.toAnnotatedString()
    }
}

private func htmlFontFamily(_ face: String) -> FontFamily {
    switch face {
    case "cursive": return .Cursive
    case "monospace": return .Monospace
    case "sans-serif": return .SansSerif
    case "serif": return .Serif
    default: return FontFamily(Font(face))
    }
}

/// Android's Html colours: the names, #rrggbb and plain numbers; always opaque.
private func htmlColor(_ s: String) -> Color? {
    let names: [String: Int] = [
        "black": 0x000000, "darkgray": 0xA9A9A9, "darkgrey": 0xA9A9A9, "gray": 0x808080, "grey": 0x808080, "lightgray": 0xD3D3D3,
        "lightgrey": 0xD3D3D3, "white": 0xFFFFFF, "red": 0xFF0000, "green": 0x008000, "blue": 0x0000FF, "yellow": 0xFFFF00,
        "cyan": 0x00FFFF, "magenta": 0xFF00FF, "aqua": 0x00FFFF, "fuchsia": 0xFF00FF, "lime": 0x00FF00, "maroon": 0x800000,
        "navy": 0x000080, "olive": 0x808000, "purple": 0x800080, "silver": 0xC0C0C0, "teal": 0x008080,
    ]
    let name = s.trimmingCharacters(in: .whitespaces).lowercased()
    let value = names[name] ?? (name.hasPrefix("#") ? Int(name.dropFirst(), radix: 16)
                                : name.hasPrefix("0x") ? Int(name.dropFirst(2), radix: 16) : Int(name))
    return value.map { Color(Float(($0 >> 16) & 0xFF) / 255, Float(($0 >> 8) & 0xFF) / 255, Float($0 & 0xFF) / 255, 1) }
}

private let htmlEntities: [String: String] = [
    "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{A0}", "copy": "\u{A9}", "reg": "\u{AE}",
    "trade": "\u{2122}", "hellip": "\u{2026}", "mdash": "\u{2014}", "ndash": "\u{2013}", "lsquo": "\u{2018}", "rsquo": "\u{2019}",
    "sbquo": "\u{201A}", "ldquo": "\u{201C}", "rdquo": "\u{201D}", "bdquo": "\u{201E}", "laquo": "\u{AB}", "raquo": "\u{BB}",
    "bull": "\u{2022}", "middot": "\u{B7}", "deg": "\u{B0}", "plusmn": "\u{B1}", "times": "\u{D7}", "divide": "\u{F7}",
    "euro": "\u{20AC}", "pound": "\u{A3}", "yen": "\u{A5}", "cent": "\u{A2}", "sect": "\u{A7}", "para": "\u{B6}",
    "frac12": "\u{BD}", "frac14": "\u{BC}", "frac34": "\u{BE}", "larr": "\u{2190}", "rarr": "\u{2192}", "uarr": "\u{2191}",
    "darr": "\u{2193}", "auml": "\u{E4}", "ouml": "\u{F6}", "uuml": "\u{FC}", "Auml": "\u{C4}", "Ouml": "\u{D6}", "Uuml": "\u{DC}",
    "szlig": "\u{DF}", "eacute": "\u{E9}", "egrave": "\u{E8}", "agrave": "\u{E0}", "aacute": "\u{E1}", "ccedil": "\u{E7}",
    "ntilde": "\u{F1}", "iacute": "\u{ED}", "oacute": "\u{F3}", "uacute": "\u{FA}", "shy": "\u{AD}", "zwj": "\u{200D}", "zwnj": "\u{200C}",
]

private func decodeEntities(_ s: String) -> String {
    guard s.contains("&") else { return s }
    var out = "", rest = Substring(s)
    while let amp = rest.firstIndex(of: "&") {
        out += rest[..<amp]
        rest = rest[rest.index(after: amp)...]
        if let semi = rest.prefix(10).firstIndex(of: ";") {
            let name = String(rest[..<semi])
            var decoded = htmlEntities[name]
            if name.hasPrefix("#") {
                let hex = name.dropFirst().first == "x" || name.dropFirst().first == "X"
                let code = UInt32(name.dropFirst(hex ? 2 : 1), radix: hex ? 16 : 10)
                decoded = code.flatMap { Unicode.Scalar($0) }.map { String(Character($0)) }
            }
            if let decoded {
                out += decoded
                rest = rest[rest.index(after: semi)...]
                continue
            }
        }
        out += "&"
    }
    return out + rest
}
#endif
