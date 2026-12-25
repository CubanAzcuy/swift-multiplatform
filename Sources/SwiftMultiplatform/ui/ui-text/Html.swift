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
// Modified for SwiftMultiplatform: translated to Swift for every platform: a small tag reader, which takes badly formed markup as TagSoup does, and Android's Html.fromHtml rules (compact mode) stand for TagSoup and Spanned.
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
    /// `isEnded`: still open for the markup, its style already set (a `del`, see closeBlock).
    private typealias Element = (tag: String, start: Int, end: (inout HtmlReader, Int) -> Void, isEnded: Bool)
    private var open: [Element] = []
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
            if scalar == " " || scalar == "\n" || scalar == "\r" {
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
            // Anything but a space after `<` begins a tag for TagSoup, a digit too.
            if s[i] == "<", i + 1 < s.count, !s[i + 1].properties.isWhitespace {
                if s[i + 1] == "<" { i += 1; continue }         // only the last of several counts
                characters(decodeEntities(text)); text = ""
                let raw = Array("<![CDATA[".unicodeScalars)
                if s[i...].starts(with: raw) {
                    var j = i + raw.count
                    while j < s.count, !(j + 2 < s.count && s[j] == "]" && s[j + 1] == "]" && s[j + 2] == ">") { j += 1 }
                    var content = ""
                    content.unicodeScalars.append(contentsOf: s[(i + raw.count)..<j])
                    if j < s.count { characters(content) }          // one that never ends is dropped
                    i = j + 3
                    continue
                }
                if i + 3 < s.count, s[i + 1] == "!", s[i + 2] == "-", s[i + 3] == "-" {
                    var j = i + 4
                    while j + 2 < s.count, !(s[j] == "-" && s[j + 1] == "-" && s[j + 2] == ">") { j += 1 }
                    i = j + 3
                    continue
                }
                var j = i + 1
                var quote: Unicode.Scalar?
                // A quote counts only where an attribute's value begins: `title=it's` is a plain value.
                var valueNext = false
                while j < s.count {
                    if let q = quote { if s[j] == q { quote = nil } }
                    else if valueNext && (s[j] == "\"" || s[j] == "'") { quote = s[j]; valueNext = false }
                    else if s[j] == ">" { break }
                    else if s[j] == "=" { valueNext = true }
                    else if !s[j].properties.isWhitespace { valueNext = false }
                    j += 1
                }
                let inside = Array(s[(i + 1)..<min(j, s.count)])
                tag(inside)
                i = j + 1
                // The content of script and style is text as it stands, up to their own end tag.
                if let raw = ["script", "style"].first(where: { opens(inside, $0) }) {
                    let close = Array(("</" + raw).unicodeScalars)
                    var k = min(i, s.count)
                    while k < s.count, !(k + close.count <= s.count && zip(close, s[k..<(k + close.count)]).allSatisfy { $0.properties.lowercaseMapping == $1.properties.lowercaseMapping }) { k += 1 }
                    var content = ""
                    content.unicodeScalars.append(contentsOf: s[min(i, k)..<k])
                    characters(content)
                    i = k
                }
            } else {
                text.unicodeScalars.append(s[i]); i += 1
            }
        }
        characters(decodeEntities(text))
    }

    /// Whether the tag's inside is a start tag of `name` that does not close itself.
    private func opens(_ s: [Unicode.Scalar], _ name: String) -> Bool {
        var word = ""
        word.unicodeScalars.append(contentsOf: s.prefix { !$0.properties.isWhitespace && $0 != "/" })
        return word.lowercased() == name && s.last != "/"
    }

    private mutating func tag(_ s: [Unicode.Scalar]) {
        guard let first = s.first, first != "!", first != "?" else { return }
        let closing = first == "/"
        var i = closing ? 1 : 0
        func isSpace(_ c: Unicode.Scalar) -> Bool { c.properties.isWhitespace }
        func word(_ stop: (Unicode.Scalar) -> Bool) -> String {
            var w = ""
            while i < s.count, !stop(s[i]) { w.unicodeScalars.append(s[i]); i += 1 }
            return w
        }
        if closing {
            // Everything up to the `>` is the name; none ends what was opened last.
            let name = tagName(s.dropFirst())
            if let name = name.isEmpty ? open.last?.tag : name { end(name) }
            return
        }
        let name = tagName(word { isSpace($0) || $0 == "/" }.unicodeScalars)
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

    private mutating func push(_ tag: String, _ end: @escaping (inout HtmlReader, Int) -> Void) { open.append((tag, units, end, false)) }
    private mutating func span(_ tag: String, _ style: SpanStyle) {
        push(tag) { r, start in if start < r.units { r.builder.addStyle(style, start: start, end: r.units) } }
    }
    private mutating func block(_ tag: String, _ css: String, _ style: SpanStyle? = nil) {
        newline()
        let align: TextAlign? = cssValue(css, "text-align").flatMap { ["start": .start, "center": .center, "end": .end][$0] }
        push(tag) { r, start in
            // A heading's characters, not the line end behind them (Html.endHeading).
            if let style, start < r.units { r.builder.addStyle(style, start: start, end: r.units) }
            r.newline()
            guard start < r.units else { return }
            if let align { r.builder.addStyle(ParagraphStyle(textAlign: align), start: start, end: r.units) }
        }
    }

    private mutating func start(_ name: String, _ attributes: [(String, String)]) {
        func attribute(_ key: String) -> String? { attributes.first { $0.0 == key }?.1 }
        let css = attribute("style") ?? ""
        // A paragraph or a heading holds no block: TagSoup ends it first.
        // The inline elements around it end before it and begin again inside.
        let isBlockLevel = isBlock(name) || name == "li" || name == "ul" || name == "ol"
        let inline = isBlockLevel ? endInline() : []
        if isBlockLevel { endOpen { $0 == "p" || isHeading($0) } }
        defer { begin(inline) }
        if name == "a" { endOpen { $0 == "a" } }        // no link in a link
        switch name {
        case "br": push(name) { r, _ in r.put("\n") }
        case "p":
            let style = cssStyle(css)
            block(name, css, style)
            if style?.textDecoration != nil { paragraphStrikes.insert(open.count - 1) }
        case "div", "blockquote": block(name, css)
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
        case "span": span(name, cssStyle(css) ?? SpanStyle())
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

    /// Html.startCssStyle, of a `span` and a `p`.
    private func cssStyle(_ css: String) -> SpanStyle? {
        let color = cssValue(css, "color").flatMap(htmlColor), background = cssValue(css, "background", "background-color").flatMap(htmlColor)
        let decoration: TextDecoration? = cssValue(css, "text-decoration") == "line-through" ? TextDecoration.lineThrough : nil
        if color == nil && background == nil && decoration == nil { return nil }
        return SpanStyle(color: color, background: background, textDecoration: decoration)
    }

    private mutating func end(_ name: String) {
        if name == "ul" { if bulletIndentation > 0 { commitBullet(); bulletIndentation -= 1 }; return }      // a stray one closes nothing
        if name == "li" { commitBullet(); return }
        guard let i = open.lastIndex(where: { $0.tag == name }) else { return }
        guard isBlock(name) || holdsBlocks(name) else { close(i); return }
        // What is still open inside a block ends with it; TagSoup starts the inline elements again.
        var inline: [Element] = []
        while open.count > i + 1 {
            inline = endInline() + inline
            guard open.count > i + 1, let last = open.last else { break }
            if last.tag == "del" { inline.insert(last, at: 0) }
            closeBlock(open.count - 1)
        }
        if open.count > i { closeBlock(i) }
        begin(inline)
    }
    /// Ends the inline elements up to the innermost other one; those that begin again, outermost first.
    private mutating func endInline() -> [Element] {
        var ended: [Element] = []
        while let last = open.last, endingForGood.contains(last.tag) || restarting.contains(last.tag) {
            if restarting.contains(last.tag) { ended.insert(last, at: 0) }
            close(open.count - 1)
        }
        return ended
    }
    private mutating func begin(_ elements: [Element]) {
        for e in elements { open.append((e.tag, units, e.end, false)) }
    }
    private mutating func close(_ i: Int) {
        let element = open.remove(at: i)
        if !element.isEnded { element.end(&self, element.start) }
        else if let del = open.lastIndex(where: { $0.tag == "del" && !$0.isEnded }) { endStrike(del) }     // the last one still open
    }
    /// Html.endCssStyle: a paragraph's end sets the last strikethrough that is open, whoever began it: its own, or that of a `del`
    /// around it.
    private mutating func closeBlock(_ i: Int) {
        if open[i].tag == "p", !paragraphStrikes.contains(i), let del = open[..<i].lastIndex(where: { $0.tag == "del" && !$0.isEnded }) {
            endStrike(del)
        }
        paragraphStrikes.remove(i)
        close(i)
    }
    private mutating func endStrike(_ i: Int) {
        let del = open[i]
        open[i].isEnded = true
        del.end(&self, del.start)
    }
    /// The places in `open` of paragraphs with a strikethrough of their own.
    private var paragraphStrikes: Set<Int> = []
    /// Ends what matches, up to the innermost element that may hold blocks.
    private mutating func endOpen(_ matches: (String) -> Bool) {
        while let i = open.lastIndex(where: { matches($0.tag) || holdsBlocks($0.tag) }), matches(open[i].tag) { closeBlock(i) }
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

/// Html's patterns for `style`, `(?:\s+|\A)key\s*:\s*(\S*)\b`: the property stands first or after a space, in small letters, and its value
/// runs to the next space (so of `color:red;background:blue` neither is read).
private func cssValue(_ style: String, _ keys: String...) -> String? {
    let s = Array(style.unicodeScalars)
    func isSpace(_ i: Int) -> Bool { s[i].properties.isWhitespace }
    func isWord(_ i: Int) -> Bool { i < s.count && s[i].isASCII && (s[i].properties.isAlphabetic || s[i].properties.numericType != nil || s[i] == "_") }
    for start in s.indices where start == 0 || isSpace(start - 1) {
        for key in keys where s[start...].starts(with: key.unicodeScalars) {
            var i = start + key.unicodeScalars.count
            while i < s.count, isSpace(i) { i += 1 }
            guard i < s.count, s[i] == ":" else { continue }
            i += 1
            while i < s.count, isSpace(i) { i += 1 }
            var end = i
            while end < s.count, !isSpace(end) { end += 1 }
            while end > i, isWord(end - 1) == isWord(end) { end -= 1 }
            guard end > i else { continue }
            var value = ""
            value.unicodeScalars.append(contentsOf: s[i..<end])
            return value.lowercased()
        }
    }
    return nil
}

/// Without what no name has (TagSoup's makeName).
private func tagName(_ s: some Sequence<Unicode.Scalar>) -> String {
    var name = ""
    name.unicodeScalars.append(contentsOf: s.filter { $0.properties.isAlphabetic || $0.properties.numericType != nil || "-_.:".unicodeScalars.contains($0) })
    return name.lowercased()
}

/// The inline elements TagSoup begins again after a block cut them off (F_RESTART).
private let restarting: Set<String> = ["b", "strong", "i", "em", "cite", "dfn", "u", "s", "strike", "big", "small", "tt", "sub", "sup"]
/// Inline by name, but blocks may stand inside.
private func holdsBlocks(_ name: String) -> Bool { name == "del" || name == "annotation" }
/// Those it does not.
private let endingForGood: Set<String> = ["a", "font", "span"]
private func isHeading(_ name: String) -> Bool { name.count == 2 && name.first == "h" && ("1"..."6").contains(name.last ?? "0") }
private func isBlock(_ name: String) -> Bool { name == "p" || name == "div" || name == "blockquote" || isHeading(name) }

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
        "black": 0x000000, "darkgray": 0x444444, "darkgrey": 0x444444, "gray": 0x888888, "grey": 0x888888, "lightgray": 0xCCCCCC,
        "lightgrey": 0xCCCCCC, "white": 0xFFFFFF, "red": 0xFF0000, "green": 0x00FF00, "blue": 0x0000FF, "yellow": 0xFFFF00,
        "cyan": 0x00FFFF, "magenta": 0xFF00FF, "aqua": 0x00FFFF, "fuchsia": 0xFF00FF, "lime": 0x00FF00, "maroon": 0x800000,
        "navy": 0x000080, "olive": 0x808000, "purple": 0x800080, "silver": 0xC0C0C0, "teal": 0x008080,
    ]
    let name = s.trimmingCharacters(in: .whitespaces).lowercased()
    let value = names[name] ?? (name.hasPrefix("#") ? Int(name.dropFirst(), radix: 16)
                                : name.hasPrefix("0x") ? Int(name.dropFirst(2), radix: 16)
                                : name.hasPrefix("0") && name.count > 1 ? Int(name.dropFirst(), radix: 8) : Int(name))
    // Android reads it into an Int: with a high alpha it is no colour.
    return value.flatMap { $0 > Int(Int32.max) ? nil : $0 }.map { Color(Float(($0 >> 16) & 0xFF) / 255, Float(($0 >> 8) & 0xFF) / 255, Float($0 & 0xFF) / 255, 1) }
}

/// HTML 4's named entities, which TagSoup knows, as "name hex;".
private let htmlEntities: [String: String] = {
    let table = """
        AElig C6;Aacute C1;Acirc C2;Agrave C0;Alpha 391;Aring C5;Atilde C3;Auml C4;Beta 392;Ccedil C7;Chi 3A7;Dagger 2021;Delta 394;ETH D0;Eacute C9;Ecirc CA;\
        Egrave C8;Epsilon 395;Eta 397;Euml CB;Gamma 393;Iacute CD;Icirc CE;Igrave CC;Iota 399;Iuml CF;Kappa 39A;Lambda 39B;Mu 39C;Ntilde D1;Nu 39D;OElig 152;\
        Oacute D3;Ocirc D4;Ograve D2;Omega 3A9;Omicron 39F;Oslash D8;Otilde D5;Ouml D6;Phi 3A6;Pi 3A0;Prime 2033;Psi 3A8;Rho 3A1;Scaron 160;Sigma 3A3;THORN DE;\
        Tau 3A4;Theta 398;Uacute DA;Ucirc DB;Ugrave D9;Upsilon 3A5;Uuml DC;Xi 39E;Yacute DD;Yuml 178;Zeta 396;aacute E1;acirc E2;acute B4;aelig E6;agrave E0;\
        alefsym 2135;alpha 3B1;amp 26;and 2227;ang 2220;apos 27;aring E5;asymp 2248;atilde E3;auml E4;bdquo 201E;beta 3B2;brvbar A6;bull 2022;cap 2229;\
        ccedil E7;cedil B8;cent A2;chi 3C7;circ 2C6;clubs 2663;cong 2245;copy A9;crarr 21B5;cup 222A;curren A4;dArr 21D3;dagger 2020;darr 2193;deg B0;\
        delta 3B4;diams 2666;divide F7;eacute E9;ecirc EA;egrave E8;empty 2205;emsp 2003;ensp 2002;epsilon 3B5;equiv 2261;eta 3B7;eth F0;euml EB;euro 20AC;\
        exist 2203;fnof 192;forall 2200;frac12 BD;frac14 BC;frac34 BE;frasl 2044;gamma 3B3;ge 2265;gt 3E;hArr 21D4;harr 2194;hearts 2665;hellip 2026;iacute ED;\
        icirc EE;iexcl A1;igrave EC;image 2111;infin 221E;int 222B;iota 3B9;iquest BF;isin 2208;iuml EF;kappa 3BA;lArr 21D0;lambda 3BB;lang 2329;laquo AB;\
        larr 2190;lceil 2308;ldquo 201C;le 2264;lfloor 230A;lowast 2217;loz 25CA;lrm 200E;lsaquo 2039;lsquo 2018;lt 3C;macr AF;mdash 2014;micro B5;middot B7;\
        minus 2212;mu 3BC;nabla 2207;nbsp A0;ndash 2013;ne 2260;ni 220B;not AC;notin 2209;nsub 2284;ntilde F1;nu 3BD;oacute F3;ocirc F4;oelig 153;ograve F2;\
        oline 203E;omega 3C9;omicron 3BF;oplus 2295;or 2228;ordf AA;ordm BA;oslash F8;otilde F5;otimes 2297;ouml F6;para B6;part 2202;permil 2030;perp 22A5;\
        phi 3C6;pi 3C0;piv 3D6;plusmn B1;pound A3;prime 2032;prod 220F;prop 221D;psi 3C8;quot 22;rArr 21D2;radic 221A;rang 232A;raquo BB;rarr 2192;rceil 2309;\
        rdquo 201D;real 211C;reg AE;rfloor 230B;rho 3C1;rlm 200F;rsaquo 203A;rsquo 2019;sbquo 201A;scaron 161;sdot 22C5;sect A7;shy AD;sigma 3C3;sigmaf 3C2;\
        sim 223C;spades 2660;sub 2282;sube 2286;sum 2211;sup 2283;sup1 B9;sup2 B2;sup3 B3;supe 2287;szlig DF;tau 3C4;there4 2234;theta 3B8;thetasym 3D1;\
        thinsp 2009;thorn FE;tilde 2DC;times D7;trade 2122;uArr 21D1;uacute FA;uarr 2191;ucirc FB;ugrave F9;uml A8;upsih 3D2;upsilon 3C5;uuml FC;weierp 2118;\
        xi 3BE;yacute FD;yen A5;yuml FF;zeta 3B6;zwj 200D;zwnj 200C;
        """
    var out: [String: String] = [:]
    for entry in table.split(separator: ";") {
        let pair = entry.split(separator: " ")
        if pair.count == 2, let code = UInt32(pair[1], radix: 16), let scalar = Unicode.Scalar(code) { out[String(pair[0])] = String(Character(scalar)) }
    }
    return out
}()

/// TagSoup's entities: the name is the run of letters and digits (after `#`, a number), with or without its `;`.
private func decodeEntities(_ s: String) -> String {
    guard s.contains("&") else { return s }
    var out = "", rest = Substring(s)
    while let amp = rest.firstIndex(of: "&") {
        out += rest[..<amp]
        rest = rest[rest.index(after: amp)...]
        var end = rest.startIndex
        if end < rest.endIndex, rest[end] == "#" { end = rest.index(after: end) }
        while end < rest.endIndex, rest[end].isASCII, rest[end].isLetter || rest[end].isNumber { end = rest.index(after: end) }
        let name = String(rest[..<end])
        var decoded = htmlEntities[name]
        if name.hasPrefix("#") {
            let hex = name.dropFirst().first == "x" || name.dropFirst().first == "X"
            let code = UInt32(name.dropFirst(hex ? 2 : 1), radix: hex ? 16 : 10)
            decoded = code.flatMap { Unicode.Scalar(windows1252[$0] ?? $0) }.map { String(Character($0)) }
        }
        if let decoded {
            out += decoded
            rest = rest[end...]
            if rest.first == ";" { rest = rest.dropFirst() }
        } else {
            out += "&"
        }
    }
    return out + rest
}

/// Numbers 80-9F are meant as Windows-1252, and TagSoup reads them so.
private let windows1252: [UInt32: UInt32] = [
    0x80: 0x20AC, 0x82: 0x201A, 0x83: 0x192, 0x84: 0x201E, 0x85: 0x2026, 0x86: 0x2020, 0x87: 0x2021, 0x88: 0x2C6, 0x89: 0x2030,
    0x8A: 0x160, 0x8B: 0x2039, 0x8C: 0x152, 0x8E: 0x17D, 0x91: 0x2018, 0x92: 0x2019, 0x93: 0x201C, 0x94: 0x201D, 0x95: 0x2022,
    0x96: 0x2013, 0x97: 0x2014, 0x98: 0x2DC, 0x99: 0x2122, 0x9A: 0x161, 0x9B: 0x203A, 0x9C: 0x153, 0x9E: 0x17E, 0x9F: 0x178,
]
#endif
