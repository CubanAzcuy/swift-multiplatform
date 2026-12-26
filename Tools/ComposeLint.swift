#!/usr/bin/env swift
// Compose Lint analogues for SwiftMultiplatform code (androidx.compose.runtime.lint / ui.lint / foundation.lint).
//
//   swift Tools/ComposeLint.swift <dir or file>...        (default: MacTestApp/Sources)
//
// Prints `file:line:col: warning: [Rule] message`, which Xcode shows inline when run as a build phase:
//   swift "$SRCROOT/../Tools/ComposeLint.swift" "$SRCROOT/Sources"
// Exit status 1 when any error-severity rule fires (`--strict` turns warnings into errors).
//
// Rules (Compose lint ID in brackets):
//   UnrememberedMutableState     mutableStateOf/Animatable/... created in a composable outside remember
//   CoroutineCreationDuringComposition  Task { } directly in a composable body (use LaunchedEffect / rememberCoroutineScope)
//   LaunchedEffectConstantKey    LaunchedEffect(true/false/nil): use a meaningful key (or a named constant)
//   ComposableNaming             Unit composables are PascalCase; value-returning ones camelCase
//   ModifierParameter            `modifier: Modifier` defaults to `.empty` and is the first optional parameter
//   FrequentlyChangedStateReadInComposition  firstVisibleItemIndex / scroll offsets read in composition
//   MissingKeyInLoop             a `for` loop emitting composables without key(...) (moves lose state)
//   SuspendInComposition         `await` directly in a composable body
import Foundation

struct Finding { let file: String; let line: Int; let col: Int; let rule: String; let message: String; let error: Bool }

let args = CommandLine.arguments.dropFirst()
let strict = args.contains("--strict")
var roots = args.filter { !$0.hasPrefix("--") }
if roots.isEmpty { roots = ["MacTestApp/Sources"] }

func swiftFiles(_ path: String) -> [String] {
    var isDir: ObjCBool = false
    guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir) else { return [] }
    if !isDir.boolValue { return path.hasSuffix(".swift") ? [path] : [] }
    let e = FileManager.default.enumerator(atPath: path)
    var out: [String] = []
    while let f = e?.nextObject() as? String {
        if f.hasSuffix(".swift") { out.append((path as NSString).appendingPathComponent(f)) }
    }
    return out.sorted()
}

let stateFactories = ["mutableStateOf(", "mutableIntStateOf(", "mutableFloatStateOf(", "mutableDoubleStateOf(",
                      "mutableLongStateOf(", "mutableStateListOf(", "mutableStateMapOf(", "Animatable(", "derivedStateOf("]
let frequentReads = [".firstVisibleItemIndex", ".firstVisibleItemScrollOffset", "scrollState.value", ".layoutInfo"]
let deferredContexts = ["derivedStateOf", "graphicsLayer", "offset {", "drawBehind", "drawWithContent", "snapshotFlow",
                        "LaunchedEffect", "layout {", "onClick", "{ _ in", "Button("]
/// What opens a block whose statements run later, not as part of composition: effects, remember and callbacks.
let deferredBlock = #"derivedStateOf|snapshotFlow|graphicsLayer|offset \{|draw[A-Z]|layout \{|measure|Effect|produceState|remember|retain|launch|\bTask\b|\bon[A-Z]|[cC]lickable|pointerInput|[gG]esture|Button\(|\bfunc |=\s*\{|\{[^{}]*\bin\s*$"#
/// A call that makes something on screen, qualified or not, with arguments or only a trailing closure.
let composableCall = #"([A-Za-z0-9_]+\.)?(?!Task\b)[A-Z][A-Za-z0-9_]*\s*[\(\{]"#

/// A @Composable function body: its lines and the brace depth of each line relative to the body.
struct ComposableBody { let name: String; let returnsValue: Bool; let start: Int; let lines: [(Int, String, Int)] }

func strip(_ line: String) -> String {
    // Drop // comments and string contents (rough: enough for brace counting and pattern checks).
    var out = ""; var inString = false; var escaped = false
    let chars = Array(line); var i = 0
    while i < chars.count {
        let c = chars[i]
        if !inString, c == "/", i + 1 < chars.count, chars[i + 1] == "/" { break }
        if c == "\"", !escaped { inString.toggle(); out.append("\""); i += 1; continue }
        escaped = inString && c == "\\" && !escaped
        out.append(inString ? "_" : c)
        i += 1
    }
    return out
}

/// Block comments and multi-line strings as blanks, the lines kept: neither is code.
func blanked(_ text: String) -> String {
    var out = "", depth = 0, multiline = false, inString = false, escaped = false
    let chars = Array(text); var i = 0
    func at(_ s: String) -> Bool { i + s.count <= chars.count && String(chars[i..<(i + s.count)]) == s }
    while i < chars.count {
        let c = chars[i]
        if depth == 0 && !inString && at("\"\"\"") { multiline.toggle(); out += "   "; i += 3; continue }
        if !multiline && !inString && at("/*") { depth += 1; out += "  "; i += 2; continue }
        if depth > 0 && at("*/") { depth -= 1; out += "  "; i += 2; continue }
        if depth > 0 || multiline { out.append(c == "\n" ? c : " "); i += 1; continue }
        if !inString && at("//") { while i < chars.count, chars[i] != "\n" { out.append(chars[i]); i += 1 }; continue }
        if c == "\"" && !escaped { inString.toggle() } else if c == "\n" { inString = false }
        escaped = inString && c == "\\" && !escaped
        out.append(c); i += 1
    }
    return out
}

func composables(_ lines: [String]) -> [ComposableBody] {
    var out: [ComposableBody] = []
    var i = 0
    while i < lines.count {
        let t = lines[i].trimmingCharacters(in: .whitespaces)
        guard t.hasPrefix("@Composable") else { i += 1; continue }
        // Find the func line (same or next lines).
        var j = i
        var header = ""
        // To the `{` after the parameter list, however many lines that takes; `{}` as a parameter's default isn't it.
        var parens = 0, listed = false, bodyAt: Int?
        while j < lines.count, bodyAt == nil {
            let s = strip(lines[j])
            var column = 0
            for c in s {
                if c == "(" { parens += 1; if header.contains("func ") || s.contains("func ") { listed = true } }
                else if c == ")" { parens -= 1 }
                else if c == "{", listed, parens == 0 { bodyAt = column; break }
                column += 1
            }
            header += " " + s
            if bodyAt == nil { j += 1 }
        }
        guard let bodyAt else { i += 1; continue }
        guard let r = header.range(of: #"func\s+([A-Za-z_][A-Za-z0-9_]*)"#, options: .regularExpression) else { i += 1; continue }
        let name = String(header[r].split(separator: " ").last ?? "")
        let sig = header[r.upperBound...]
        // Return type: after the parameter list's matching `)`, before the body's `{`.
        var returnsValue = false
        if let open = sig.firstIndex(of: "(") {
            var d = 0; var idx = open
            while idx < sig.endIndex {
                if sig[idx] == "(" { d += 1 } else if sig[idx] == ")" { d -= 1; if d == 0 { break } }
                idx = sig.index(after: idx)
            }
            if idx < sig.endIndex {
                let tail = sig[sig.index(after: idx)...].prefix { $0 != "{" }
                returnsValue = tail.range(of: #"->\s*(?!Void\b)"#, options: .regularExpression) != nil
            }
        }
        // Body: from the `{` of the func line, counting braces.
        var depth = 0; var started = false; var body: [(Int, String, Int)] = []
        var k = j
        while k < lines.count {
            let s = k == j ? String(strip(lines[k]).dropFirst(bodyAt)) : strip(lines[k])
            let before = depth
            for c in s { if c == "{" { depth += 1; started = true } else if c == "}" { depth -= 1 } }
            if k > j { body.append((k + 1, lines[k], before)) }
            if started && depth <= 0 { break }
            k += 1
        }
        out.append(ComposableBody(name: name, returnsValue: returnsValue, start: i + 1, lines: body))
        i = k + 1
    }
    return out
}

var findings: [Finding] = []
for root in roots {
    if !FileManager.default.fileExists(atPath: root) {
        FileHandle.standardError.write("ComposeLint: no such file or folder: \(root)\n".data(using: .utf8)!); exit(2)
    }
    for file in swiftFiles(root) {
        guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { continue }
        let lines = blanked(text).components(separatedBy: "\n")
        for c in composables(lines) {
            // ComposableNaming
            let first = c.name.first!
            if !c.returnsValue, first.isLowercase, !c.name.hasPrefix("remember") {
                findings.append(.init(file: file, line: c.start, col: 1, rule: "ComposableNaming",
                    message: "Composable '\(c.name)' emits UI: name it in PascalCase", error: false))
            }
            if c.returnsValue, first.isUppercase {
                findings.append(.init(file: file, line: c.start, col: 1, rule: "ComposableNaming",
                    message: "Composable '\(c.name)' returns a value: name it in camelCase", error: false))
            }
            var loopStack: [(depth: Int, line: Int, keyed: Bool, emits: Bool)] = []
            // The statement that opened each block around the line, with the earlier lines of a call spread over several.
            var openers: [String] = []; var statement = ""; var parens = 0
            for (n, raw, depth) in c.lines {
                let s = strip(raw)
                let t = s.trimmingCharacters(in: .whitespaces)
                let inComposition = !openers.contains { $0.range(of: deferredBlock, options: .regularExpression) != nil }
                // UnrememberedMutableState
                for f in stateFactories where s.contains(f) {
                    if inComposition && !s.contains("remember") && !s.contains("retain") {
                        findings.append(.init(file: file, line: n, col: (s.range(of: f).map { s.distance(from: s.startIndex, to: $0.lowerBound) } ?? 0) + 1,
                            rule: "UnrememberedMutableState",
                            message: "\(f.dropLast()) in composition without remember: state resets on every recomposition", error: true))
                    }
                }
                // CoroutineCreationDuringComposition / FrequentlyChangedStateReadInComposition (content lambdas are composition too)
                if inComposition {
                    if t.range(of: #"(^|=\s*)Task(\.detached)?\s*[\(\{]"#, options: .regularExpression) != nil {
                        findings.append(.init(file: file, line: n, col: 1, rule: "CoroutineCreationDuringComposition",
                            message: "Task created during composition runs on every recomposition: use LaunchedEffect or rememberCoroutineScope().launch in a callback", error: true))
                    }
                    // `strip` blanks strings, and an interpolation in one is read all the same.
                    for r in frequentReads where (s.contains(r) || raw.contains("\\(") && raw.contains(r)) && !deferredContexts.contains(where: { s.contains($0) }) {
                        findings.append(.init(file: file, line: n, col: 1, rule: "FrequentlyChangedStateReadInComposition",
                            message: "'\(r.dropFirst())' changes every scroll frame: read it inside derivedStateOf { } or a layout/draw lambda", error: false))
                    }
                }
                // SuspendInComposition (direct statements only)
                if depth == 1 {
                    // What a callback on this line awaits is not composition's.
                    var level = 0
                    let outside = String(t.filter { ch in
                        if ch == "{" { level += 1 } else if ch == "}" { level -= 1; return false }
                        return level == 0
                    })
                    if outside.contains("await ") {
                        findings.append(.init(file: file, line: n, col: 1, rule: "SuspendInComposition",
                            message: "Composition can't suspend: move the await into LaunchedEffect", error: true))
                    }
                }
                // LaunchedEffectConstantKey
                if s.range(of: #"LaunchedEffect\(\s*(true|false|nil)\s*\)"#, options: .regularExpression) != nil {
                    findings.append(.init(file: file, line: n, col: 1, rule: "LaunchedEffectConstantKey",
                        message: "LaunchedEffect keyed on a literal: key it on the inputs it reads (or a named constant to run once)", error: false))
                }
                // MissingKeyInLoop
                while let top = loopStack.last, depth <= top.depth {
                    if top.emits && !top.keyed {
                        findings.append(.init(file: file, line: top.line, col: 1, rule: "MissingKeyInLoop",
                            message: "Loop emits composables without key(...): items that move or are removed hand their state to their neighbours", error: false))
                    }
                    loopStack.removeLast()
                }
                if t.hasPrefix("for "), t.hasSuffix("{") {
                    loopStack.append((depth, n, false, false))
                    // Single-line body: `for i in 0..<3 { Text("x") }` handled by the next check.
                } else if t.range(of: #"^for .*\{.*\}$"#, options: .regularExpression) != nil {
                    if t.range(of: #"\{\s*"# + composableCall, options: .regularExpression) != nil && !t.contains("key(") {
                        findings.append(.init(file: file, line: n, col: 1, rule: "MissingKeyInLoop",
                            message: "Loop emits composables without key(...): items that move or are removed hand their state to their neighbours", error: false))
                    }
                }
                if var top = loopStack.last, depth == top.depth + 1 {
                    if t.hasPrefix("key(") { top.keyed = true }
                    if t.range(of: "^" + composableCall, options: .regularExpression) != nil { top.emits = true }
                    loopStack[loopStack.count - 1] = top
                }
                for ch in s {
                    if ch == "{" { openers.append(statement + " " + s) } else if ch == "}" { _ = openers.popLast() }
                    else if ch == "(" { parens += 1 } else if ch == ")" { parens -= 1 }
                }
                statement = parens > 0 ? statement + " " + s : ""
            }
        }
        // ModifierParameter (any function with a modifier parameter)
        for (i, l) in lines.enumerated() {
            let s = strip(l)
            if let r = s.range(of: #"modifier:\s*Modifier\s*=\s*([^,)]+)"#, options: .regularExpression) {
                let def = s[r].split(separator: "=").last.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
                if def != ".empty", def != "Modifier.empty", def != "Modifier()" {
                    findings.append(.init(file: file, line: i + 1, col: 1, rule: "ModifierParameter",
                        message: "modifier should default to .empty (got '\(def)'): callers' modifiers then apply as given", error: false))
                }
            }
        }
    }
}

for f in findings {
    let sev = (f.error || strict) ? "error" : "warning"
    print("\(f.file):\(f.line):\(f.col): \(sev): [\(f.rule)] \(f.message)")
}
let errors = findings.filter { $0.error || strict }.count
FileHandle.standardError.write("ComposeLint: \(findings.count) finding(s), \(errors) error(s)\n".data(using: .utf8)!)
exit(errors > 0 ? 1 : 0)
