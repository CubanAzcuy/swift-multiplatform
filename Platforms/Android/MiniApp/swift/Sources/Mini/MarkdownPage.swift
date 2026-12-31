#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// A long markdown file with mixed styles in one paragraph, code blocks that scroll sideways, quotes and tables.
/// Markdown.kt parses and shows it the same way. The Lab app compiles this file too, and has a `MarkdownBlock` of its own, as well
/// as a file named Markdown.swift.
enum BlockKind: Int { case h1, h2, h3, text, bullet, quote, code, table }
struct Block { let id: Int; let kind: BlockKind; let text: String; var rows: [[String]] = [] }
nonisolated(unsafe) var blocks: [Block] = []

func parseMarkdown(_ s: String) -> [Block] {
    var out: [Block] = [], code: [String]? = nil, table: [[String]] = []
    func add(_ k: BlockKind, _ t: String, _ rows: [[String]] = []) { out.append(Block(id: out.count, kind: k, text: t, rows: rows)) }
    for sub in s.split(separator: "\n", omittingEmptySubsequences: false) {
        let l = String(sub)
        if l.hasPrefix("```") { if let c = code { add(.code, c.joined(separator: "\n")); code = nil } else { code = [] }; continue }
        if code != nil { code!.append(l); continue }
        if l.hasPrefix("|") {
            if !l.hasPrefix("|-") { table.append(l.split(separator: "|").map { String($0.dropFirst().dropLast()) }) }
            continue
        }
        if !table.isEmpty { add(.table, "", table); table = [] }
        if l.isEmpty { continue }
        if l.hasPrefix("### ") { add(.h3, String(l.dropFirst(4))) } else if l.hasPrefix("## ") { add(.h2, String(l.dropFirst(3))) }
        else if l.hasPrefix("# ") { add(.h1, String(l.dropFirst(2))) } else if l.hasPrefix("- ") { add(.bullet, String(l.dropFirst(2))) }
        else if l.hasPrefix("> ") { add(.quote, String(l.dropFirst(2))) } else { add(.text, l) }
    }
    return out
}

let boldSpan = SpanStyle(fontWeight: .bold), italicSpan = SpanStyle(fontStyle: .italic)
let codeSpan = SpanStyle(fontSize: 14.sp, fontFamily: .Monospace, background: Color(0xFFECE6F0))
let linkSpan = SpanStyle(color: Color(0xFF0B57D0), textDecoration: .underline)

func inline(_ s: String) -> AnnotatedString {
    let u = Array(s.utf16); var o: [UInt16] = [], spans: [AnnotatedString.Range<SpanStyle>] = [], i = 0
    let star = UInt16(42), tick = UInt16(96), open = UInt16(91), close = UInt16(93), paren = UInt16(41)
    func find(_ c: UInt16, _ from: Int, double: Bool = false) -> Int? {
        var j = from
        while j < u.count { if u[j] == c && (!double || (j + 1 < u.count && u[j + 1] == c)) { return j }; j += 1 }
        return nil
    }
    func span(_ st: SpanStyle, _ a: Int, _ b: Int) { spans.append(.init(st, start: o.count, end: o.count + b - a)); o += u[a..<b] }
    while i < u.count {
        if u[i] == star, i + 1 < u.count, u[i + 1] == star, let e = find(star, i + 2, double: true) { span(boldSpan, i + 2, e); i = e + 2 }
        else if u[i] == star, let e = find(star, i + 1) { span(italicSpan, i + 1, e); i = e + 1 }
        else if u[i] == tick, let e = find(tick, i + 1) { span(codeSpan, i + 1, e); i = e + 1 }
        else if u[i] == open, let e = find(close, i + 1), let p = find(paren, e) { span(linkSpan, i + 1, e); i = p + 1 }
        else { o.append(u[i]); i += 1 }
    }
    return AnnotatedString(String(decoding: o, as: UTF16.self), spanStyles: spans)
}

/// The characters the page shows, without the bullets. The four speed test apps must count the same.
func shownCharacters(_ all: [Block]) -> Int {
    var n = 0
    for b in all {
        switch b.kind {
        case .h1, .h2, .h3, .code: n += b.text.utf16.count
        case .text, .bullet, .quote: n += inline(b.text).text.utf16.count
        case .table:
            for cells in b.rows { for c in cells { n += c.utf16.count } }
        }
    }
    return n
}

/// The speed test's scroll, one step a frame: 360 points a second (6 a frame at 60), down to the end and back.
final class AutoScroll {
    private var last: Int64 = 0, down = true

    func frame(_ nanos: Int64, _ list: LazyListState) {
        let step = last == 0 ? 0 : CGFloat(nanos - last) * 360 / 1e9
        last = nanos
        if down ? !list.canScrollForward : !list.canScrollBackward { down.toggle() }
        list.scrollBy(down ? step : -step)
    }
}

@Composable
func DocumentBlock(_ b: Block) {
    let pad = Modifier.empty.fillMaxWidth().padding(horizontal: 16)
    let body = TextStyle(size: 16).copy(color: ink)
    switch b.kind {
    case .h1: BasicText(b.text, modifier: pad, style: TextStyle(size: 28, role: .bold).copy(color: ink))
    case .h2: BasicText(b.text, modifier: pad.padding(top: 12), style: TextStyle(size: 22, role: .bold).copy(color: ink))
    case .h3: BasicText(b.text, modifier: pad.padding(top: 4), style: TextStyle(size: 18, role: .semibold).copy(color: ink))
    case .text: BasicText(remember(b.id) { inline(b.text) }, modifier: pad, style: body)
    case .bullet:
        Row(pad, spacing: 8) {
            BasicText("•", style: body)
            BasicText(remember(b.id) { inline(b.text) }, modifier: Modifier.empty.weight(1), style: body)
        }
    case .quote:
        Box(pad.drawBehind { d in d.drawRect(Color(0xFFCAC4D0), size: CGSize(width: 4, height: d.size.height)) }.padding(start: 16)) {
            BasicText(remember(b.id) { inline(b.text) }, style: TextStyle(size: 16).copy(color: soft))
        }
    case .code:
        Box(pad.clip(.rounded(8)).background(Color(0xFFECE6F0)).horizontalScroll(rememberScrollState()).padding(12)) {
            BasicText(b.text, style: TextStyle(size: 13, role: .mono).copy(color: ink), softWrap: false)
        }
    case .table:
        Column(pad.border(1, Color(0xFFCAC4D0))) {
            for (r, cells) in b.rows.enumerated() {
                Row(Modifier.empty.fillMaxWidth().background(r % 2 == 0 ? Color(0xFFF3EDF7) : .white)) {
                    for c in cells { BasicText(c, modifier: Modifier.empty.weight(1).padding(8), style: TextStyle(size: 14, role: r == 0 ? .bold : .regular).copy(color: ink)) }
                }
            }
        }
    }
}

@Composable
func Markdown(autoScroll: Bool = false) {
    let list = rememberLazyListState()
    let scroll = remember { AutoScroll() }
    LaunchedEffect(autoScroll) { _ in
        while autoScroll, !Task.isCancelled { _ = try? await withFrameNanos { scroll.frame($0, list) } }
    }
    Column(Modifier.empty.fillMaxSize().background(.white)) {
        if !autoScroll { Header() }
        LazyColumn(Modifier.empty.fillMaxWidth().weight(1), state: list, spacing: 10) { scope in
            scope.items(blocks, key: { $0.id }, contentType: { $0.kind }) { b in rowBodies += 1; DocumentBlock(b) }
        }
    }
}
