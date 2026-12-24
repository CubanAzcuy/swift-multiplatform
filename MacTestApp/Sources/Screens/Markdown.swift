#if canImport(UIKit)
import UIKit
#endif
import SwiftMultiplatform

// MARK: - Model + parser

struct MarkdownBlock: Equatable {
    enum Kind: Equatable {
        case heading(Int)
        case paragraph
        case bullet
        case numbered(String)
        case quote
        case code([String])
        case table
        case rule
    }
    let id: Int
    let kind: Kind
    let text: String

    var contentType: String {
        switch kind {
        case .heading(let l): return "h\(min(l, 3))"
        case .paragraph: return "p"
        case .bullet, .numbered: return "li"
        case .quote: return "quote"
        case .code: return "code"
        case .table: return "table"
        case .rule: return "rule"
        }
    }
}

struct MarkdownDoc {
    let name: String
    let blocks: [MarkdownBlock]
    let bytes: Int
    let parseMs: Double
}

/// Line-based CommonMark subset: headings, paragraphs, lists, quotes, fenced code, tables, rules.
/// Inline markup is stripped (no AnnotatedString in SwiftMultiplatform yet).
enum MarkdownParser {
    static func parse(_ source: String, name: String) -> MarkdownDoc {
        let start = CACurrentMediaTime()
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var code: [String]?
        func add(_ k: MarkdownBlock.Kind, _ t: String) { blocks.append(MarkdownBlock(id: blocks.count, kind: k, text: t)) }
        func flush() {
            if !paragraph.isEmpty { add(.paragraph, inline(paragraph.joined(separator: " "))); paragraph.removeAll() }
        }

        source.enumerateLines { raw, _ in
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("```") {
                if let c = code { add(.code(c), ""); code = nil } else { flush(); code = [] }
                return
            }
            if code != nil { code!.append(raw.replacingOccurrences(of: "\t", with: "    ")); return }
            if line.isEmpty { flush(); return }
            if line.hasPrefix("#") {
                let level = line.prefix { $0 == "#" }.count
                if level <= 6, line.dropFirst(level).first == " " {
                    flush(); add(.heading(level), inline(String(line.dropFirst(level + 1)))); return
                }
            }
            if line == "---" || line == "***" || line == "___" { flush(); add(.rule, ""); return }
            if line.hasPrefix("|") {
                flush()
                if !line.allSatisfy({ "|-: ".contains($0) }) { add(.table, inline(line)) }
                return
            }
            if line.hasPrefix("> ") { flush(); add(.quote, inline(String(line.dropFirst(2)))); return }
            if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("+ ") {
                flush(); add(.bullet, inline(String(line.dropFirst(2)))); return
            }
            if let dot = line.firstIndex(of: "."), line[..<dot].allSatisfy(\.isNumber), !line[..<dot].isEmpty,
               line[line.index(after: dot)...].hasPrefix(" ") {
                flush(); add(.numbered(String(line[..<dot])), inline(String(line[line.index(dot, offsetBy: 2)...]))); return
            }
            paragraph.append(line)
        }
        flush()
        if let c = code { add(.code(c), "") }
        return MarkdownDoc(name: name, blocks: blocks, bytes: source.utf8.count,
                           parseMs: (CACurrentMediaTime() - start) * 1000)
    }

    /// Strips **bold**, *italic*, `code` markers and turns [text](url) into text.
    static func inline(_ s: String) -> String {
        guard s.contains(where: { "*_`[".contains($0) }) else { return s }
        var out = ""
        out.reserveCapacity(s.count)
        var i = s.startIndex
        while i < s.endIndex {
            let ch = s[i]
            if ch == "[", let close = s[i...].firstIndex(of: "]"), s.index(after: close) < s.endIndex,
               s[s.index(after: close)] == "(", let paren = s[close...].firstIndex(of: ")") {
                out += s[s.index(after: i)..<close]
                i = s.index(after: paren)
                continue
            }
            if ch == "*" || ch == "`" || (ch == "_" && (i == s.startIndex || s[s.index(before: i)] == " ")) {
                i = s.index(after: i); continue
            }
            out.append(ch)
            i = s.index(after: i)
        }
        return out
    }
}

/// Deterministic synthetic document: every block type, varied lengths.
enum MarkdownGenerator {
    static let words = """
    compose slot table group anchor recompose skip remember effect lazy column measure layout place draw \
    metal atlas glyph shader buffer frame clock spring fling snapshot state derived observer lifecycle \
    modifier padding weight background clickable node applier insert remove move keys reuse prefetch \
    the a of to and in is it that for on with as by this be are from or an at which not but
    """.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)

    static func make(sections: Int) -> String {
        var rng = SplitMix(seed: 42)
        func sentence() -> String {
            let n = 6 + Int(rng.next() % 14)
            var w = (0..<n).map { _ in words[Int(rng.next() % UInt64(words.count))] }
            w[0] = w[0].prefix(1).uppercased() + w[0].dropFirst()
            if rng.next() % 4 == 0 { w[Int(rng.next() % UInt64(n))] = "**\(w[0].lowercased())**" }
            if rng.next() % 5 == 0 { w[Int(rng.next() % UInt64(n))] = "`code()`" }
            return w.joined(separator: " ") + "."
        }
        func paragraph() -> String { (0..<(2 + Int(rng.next() % 6))).map { _ in sentence() }.joined(separator: " ") }

        var out = "# Huge synthetic document\n\n\(paragraph())\n\n"
        out.reserveCapacity(sections * 2600)
        for s in 1...max(1, sections) {
            out += "## \(s). \(sentence().dropLast())\n\n"
            for _ in 0..<(1 + Int(rng.next() % 3)) { out += paragraph() + "\n\n" }
            if rng.next() % 2 == 0 {
                out += "### Details\n\n"
                for i in 1...(3 + Int(rng.next() % 4)) { out += (s % 3 == 0 ? "\(i). " : "- ") + sentence() + "\n" }
                out += "\n"
            }
            if rng.next() % 3 == 0 {
                out += "```swift\n@Composable\nfunc Section\(s)(state: MutableState<Int>) {\n"
                out += "    let v = remember { mutableStateOf(\(s)) }\n    Text(\"value \\(v.value)\")\n}\n```\n\n"
            }
            if rng.next() % 4 == 0 { out += "> " + sentence() + " " + sentence() + "\n\n" }
            if rng.next() % 6 == 0 {
                out += "| metric | value | unit |\n|---|---|---|\n| frames | \(s * 7) | count |\n| time | \(s % 17).\(s % 10) | ms |\n\n"
            }
            if s % 10 == 0 { out += "---\n\n" }
        }
        return out
    }
}

struct SplitMix {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Bridge to the native file picker (set by HostViewController).
enum LabActions {
    static var openMarkdownFile: ((@escaping (String, String) -> Void) -> Void)?
    static var openScreen: ((LabScreen) -> Void)?
    /// Back to the list of screens, where a screen draws its own navigation bar; nil beside the list.
    private static let backState = mutableStateOf(Optional<() -> Void>.none, policy: neverEqualPolicy())
    static var back: (() -> Void)? {
        get { backState.value }
        set { if (newValue == nil) != (backState.value == nil) { backState.value = newValue } }
    }
}

// MARK: - Screen

@Composable
func MarkdownScreen() {
    Recompositions.track("MarkdownScreen")
    let doc: MutableState<MarkdownDoc?> = remember { mutableStateOf(nil) }
    let status = remember { mutableStateOf("Pick a size or open a .md file") }
    let listState = rememberLazyListState()
    ScrollStress(listState)

    func load(_ name: String, _ make: @escaping () -> String) {
        status.value = "Generating \(name)…"
        DispatchQueue.global(qos: .userInitiated).async {
            let source = make()
            let parsed = MarkdownParser.parse(source, name: name)
            DispatchQueue.main.async {
                doc.value = parsed
                status.value = String(format: "%@ · %.1f MB · %d blocks · parsed in %.0f ms",
                                      parsed.name, Double(parsed.bytes) / 1_048_576, parsed.blocks.count, parsed.parseMs)
                listState.scrollToItem(0)
            }
        }
    }

    LaunchedEffect("initial") { _ in
        if doc.value == nil { load("Large (≈2 MB)") { MarkdownGenerator.make(sections: 800) } }
    }

    Column(Modifier.fillMaxSize().padding(horizontal: pagePadding, vertical: min(20, pagePadding)), spacing: 10) {
        ScreenHeader(title: "Huge Markdown",
                     subtitle: "Word-wrapped text, thousands of lazy items. Inline styles are stripped (no AnnotatedString yet).")
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button("100 KB") { load("Small (≈100 KB)") { MarkdownGenerator.make(sections: 40) } }
            Button("2 MB") { load("Large (≈2 MB)") { MarkdownGenerator.make(sections: 800) } }
            Button("10 MB") { load("Huge (≈10 MB)") { MarkdownGenerator.make(sections: 4000) } }
            Button("Open .md…") {
                LabActions.openMarkdownFile? { name, text in load(name) { text } }
            }
        }
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button("Top") { listState.scrollToItem(0) }
            Button("Middle") { listState.scrollToItem((doc.value?.blocks.count ?? 0) / 2) }
            Button("End") { listState.scrollToItem(max(0, (doc.value?.blocks.count ?? 1) - 1)) }
            Text(status.value, modifier: Modifier.weight(1), size: 13, role: .mono, color: .secondaryText, maxLines: 2)
        }
        let blocks = doc.value?.blocks ?? []
        LazyColumn(Modifier.fillMaxWidth().weight(1).background(.both(Color(0.9, 0.9, 0.92), Color(0.07, 0.07, 0.08)), cornerRadius: 12),
                   state: listState, spacing: 10, contentPadding: EdgeInsets(horizontal: pagePadding > 16 ? 20 : 0, vertical: 16)) { scope in
            scope.items(blocks, key: { $0.id }, contentType: { $0.contentType }) { block in
                MarkdownBlockView(block: block)
            }
        }
    }
}

@Composable
func MarkdownBlockView(block: MarkdownBlock) {
    switch block.kind {
    case .heading(let level):
        let size: CGFloat = level == 1 ? 30 : level == 2 ? 24 : level == 3 ? 20 : 17
        Text(block.text, modifier: Modifier.padding(EdgeInsets(top: level <= 2 ? 10 : 4)), size: size, role: .semibold)
    case .paragraph:
        Text(block.text, size: 16, color: .both(Color(0.12, 0.12, 0.14), Color(0.88, 0.88, 0.9)))
    case .bullet:
        Row(Modifier.fillMaxWidth(), spacing: 8, verticalAlignment: .top) {
            Text("•", size: 16, color: .secondaryText)
            Text(block.text, modifier: Modifier.weight(1), size: 16, color: .both(Color(0.12, 0.12, 0.14), Color(0.88, 0.88, 0.9)))
        }
    case .numbered(let n):
        Row(Modifier.fillMaxWidth(), spacing: 8, verticalAlignment: .top) {
            Text("\(n).", size: 16, role: .medium, color: .secondaryText)
            Text(block.text, modifier: Modifier.weight(1), size: 16, color: .both(Color(0.12, 0.12, 0.14), Color(0.88, 0.88, 0.9)))
        }
    case .quote:
        Row(Modifier.fillMaxWidth(), spacing: 12) {
            Box(Modifier.width(3).height(22).background(.blue, cornerRadius: 1.5))
            Text(block.text, modifier: Modifier.weight(1), size: 16, color: .secondaryText)
        }
    case .code(let lines):
        Column(Modifier.fillMaxWidth().background(.both(Color(0.84, 0.84, 0.87), Color(0.12, 0.12, 0.14)), cornerRadius: 8).padding(12), spacing: 2) {
            for (i, l) in lines.enumerated() {
                key(i) { Text(l.isEmpty ? " " : l, size: 13, role: .mono, color: Color(0.6, 0.85, 0.65), maxLines: 1) }
            }
        }
    case .table:
        Text(block.text, size: 13, role: .mono, color: .both(Color(0.2, 0.2, 0.25), Color(0.8, 0.8, 0.85)), maxLines: 1)
    case .rule:
        Box(Modifier.fillMaxWidth().height(1).background(.both(Color(0.75, 0.75, 0.78), Color(0.25, 0.25, 0.28))))
    }
}
