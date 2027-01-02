#!/usr/bin/env swift
// Compose Lint analogues for SwiftMultiplatform code (androidx.compose.*.lint and slackhq/compose-lints).
//
//   swift Tools/ComposeLint.swift [options] <dir or file>...        (default: MacTestApp/Sources)
//
//   --strict                  warnings are errors
//   --baseline FILE           don't report the findings listed in FILE
//   --write-baseline FILE     write the current findings to FILE and exit 0
//   --allow-locals A,B        CompositionLocals CompositionLocalAllowlist accepts
//
// Prints `file:line:col: warning: [Rule] message`, which Xcode shows inline when run as a build phase:
//   swift "$SRCROOT/../Tools/ComposeLint.swift" "$SRCROOT/Sources"
// Exit status 1 when any error-severity rule fires, 2 for a bad argument.
//
// Ignoring: `// composelint:ignore Rule` on the line or the line before (for a finding on a declaration, also
// above its attributes); `// composelint:ignore-file Rule` at the top of a file. Several rules: `Rule1, Rule2`.
// A baseline line is `file:Rule:message`, the file relative to the baseline's folder: no line numbers, so edits
// don't break it. A finding listed once is hidden once: a second one like it is reported.
//
// Errors (the code alone shows them):
//   UnrememberedMutableState     mutableStateOf/derivedStateOf/Animatable/... outside remember: state resets
//   CoroutineCreationDuringComposition  Task { } in a composable body: it starts again on every recomposition
//   SuspendInComposition         `await` directly in a composable body: composition can't suspend
//   ModifierWithoutDefault       `modifier: Modifier` without `= .empty`: callers must pass one
//   ModifierNaming               a Modifier parameter not named `modifier` or `xModifier`: callers look for those
//   ParameterOrder               required, then modifier, then optional, then trailing closures: calls stay short
//   ContentEmitterReturningValues  emits UI and returns a value: do one, so callers know where it draws
//   MutableParams                `inout`, NSMutable*, UnsafeMutable*: changes to them don't recompose
//   PreviewPublic                a public @Preview function: it is for tools, not for callers
//
// Warnings (the parser can't be sure: it sees names, not types):
//   LaunchedEffectConstantKey    LaunchedEffect(true/false/nil): key it on what it reads
//   ComposableNaming             Unit composables are PascalCase; value-returning ones camelCase
//   ModifierParameter            `modifier: Modifier` defaults to something other than `.empty`
//   FrequentlyChangedStateReadInComposition  scroll positions read in composition: recomposes every frame
//   MissingKeyInLoop             a `for` loop emitting composables without key(...): moves lose state. Not in drawing
//                                or event closures; with SwiftUI imported, only around a composable of the scanned files
//   ModifierMissing              a public composable that emits UI has no modifier: callers can't place it
//   ModifierNotUsedAtRoot        modifier passed to a child: size and position then don't apply to the whole
//   ModifierReused               modifier passed to several composables: one caller's padding applies to each
//   MultipleContentEmitters      several top-level elements: how they are laid out depends on the caller
//   CompositionLocalAllowlist    a new CompositionLocal: an implicit dependency (see --allow-locals)
//
// "Emits UI" means a call of a known element (Box, Text, ...), of a composable in the scanned files that takes a
// Modifier, or a call given a Modifier. Dialogs, sheets, popups and effects don't count.
//
// Test: sh Tools/ComposeLintTests/run.sh
import Foundation

/// `from` is the first line of the declaration a finding is on: an ignore comment above it counts too.
struct Finding { let file: String; let line: Int; let col: Int; let rule: String; let message: String; let error: Bool; var from: Int? = nil }

func fail(_ message: String) -> Never {
    FileHandle.standardError.write("ComposeLint: \(message)\n".data(using: .utf8)!); exit(2)
}

var strict = false
var baselinePath: String?, writeBaselinePath: String?
var allowedLocals: Set<String> = []
var roots: [String] = []
var pending: String?
for arg in CommandLine.arguments.dropFirst() {
    if let option = pending {
        if option == "--baseline" { baselinePath = arg }
        if option == "--write-baseline" { writeBaselinePath = arg }
        if option == "--allow-locals" { allowedLocals.formUnion(arg.split(separator: ",").map(String.init)) }
        pending = nil
    } else if arg == "--strict" {
        strict = true
    } else if ["--baseline", "--write-baseline", "--allow-locals"].contains(arg) {
        pending = arg
    } else if arg.hasPrefix("--") {
        fail("unknown option: \(arg)")
    } else {
        roots.append(arg)
    }
}
if let option = pending { fail("\(option) needs a value") }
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
                      "mutableLongStateOf(", "mutableStateListOf(", "mutableStateMapOf(", "Animatable(", "derivedStateOf(", "derivedStateOf {"]
let frequentReads = [".firstVisibleItemIndex", ".firstVisibleItemScrollOffset", "scrollState.value", ".layoutInfo"]
let deferredContexts = ["derivedStateOf", "graphicsLayer", "offset {", "drawBehind", "drawWithContent", "snapshotFlow",
                        "LaunchedEffect", "layout {", "onClick", "{ _ in", "Button("]
/// What opens a block whose statements run later, not as part of composition: effects, remember and callbacks.
let deferredBlock = #"derivedStateOf|snapshotFlow|graphicsLayer|offset \{|draw[A-Z]|layout \{|measure|Effect|produceState|remember|retain|launch|\bTask\b|\bon[A-Z]|[cC]lickable|pointerInput|[gG]esture|Button\(|\bfunc |=\s*\{|\{[^{}]*\bin\s*$"#
/// Closures a call runs while composing, though written like a modifier's: collection helpers and lazy items.
let composingMembers: Set<String> = ["map", "compactMap", "flatMap", "filter", "reduce", "forEach", "first", "contains",
                                     "sorted", "item", "items", "stickyHeader"]
/// A call that makes something on screen, qualified or not, with arguments or only a trailing closure.
let composableCall = #"([A-Za-z0-9_]+\.)?(?!Task\b)[A-Z][A-Za-z0-9_]*\s*[\(\{]"#

struct Parameter { let name: String; let type: String; let defaultValue: String? }

/// A @Composable function: its signature, its body's text, and the body's lines with the brace depth of each.
struct ComposableBody {
    let name: String; let returnsValue: Bool; let start: Int; let funcLine: Int
    let parameters: [Parameter]; let isPublic: Bool; let isPreview: Bool; let isOverride: Bool; let inScope: Bool
    let body: String; let bodyLine: Int
    let lines: [(Int, String, Int)]
}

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

let attributePattern = #"@[A-Za-z0-9_.]+(\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\))?"#
let declarationPattern = #"^\s*(?:(?:"# + attributePattern
    + #"|public|open|package|internal|fileprivate|private|static|class|final|override|mutating|nonisolated)\s+)*func\b"#

/// The index of the bracket that closes the one at `open`.
func closing(_ chars: [Character], _ open: Int) -> Int? {
    let left = chars[open]
    let right: Character = left == "(" ? ")" : left == "{" ? "}" : ">"
    var depth = 0; var i = open
    while i < chars.count {
        if chars[i] == left { depth += 1 }
        else if chars[i] == right && !(right == ">" && chars[i - 1] == "-") { depth -= 1; if depth == 0 { return i } }
        i += 1
    }
    return nil
}

/// `text` cut at the separator, where it is outside every bracket.
func split(_ text: String, at separator: Character) -> [String] {
    var parts: [String] = [""]; var depth = 0; var previous: Character = " "
    for c in text {
        if "([{<".contains(c) { depth += 1 } else if ")]}".contains(c) || c == ">" && previous != "-" { depth -= 1 }
        if c == separator && depth == 0 { parts.append("") } else { parts[parts.count - 1].append(c) }
        previous = c
    }
    return parts
}

func parameters(_ list: String) -> [Parameter] {
    var out: [Parameter] = []
    for part in split(list, at: ",") {
        let sides = split(part, at: "=")
        let declaration = sides[0]
        guard let colon = declaration.firstIndex(of: ":") else { continue }
        guard let name = declaration[..<colon].split(whereSeparator: { $0.isWhitespace }).last else { continue }
        let type = declaration[declaration.index(after: colon)...].trimmingCharacters(in: .whitespacesAndNewlines)
        let value = sides.count > 1 ? sides.dropFirst().joined(separator: "=").trimmingCharacters(in: .whitespacesAndNewlines) : nil
        out.append(Parameter(name: String(name), type: type, defaultValue: value))
    }
    return out
}

/// The `extension` line a declaration at `index` is in, if it is in one written at the left margin.
func enclosingExtension(_ lines: [String], _ index: Int) -> String? {
    var i = index - 1
    while i >= 0 {
        if lines[i].hasPrefix("}") { return nil }
        if lines[i].range(of: #"^((public|package|internal|private|fileprivate) )?extension "#, options: .regularExpression) != nil { return lines[i] }
        i -= 1
    }
    return nil
}

func composables(_ lines: [String]) -> [ComposableBody] {
    var out: [ComposableBody] = []
    let stripped = lines.map(strip)
    let chars = Array(stripped.joined(separator: "\n"))
    var offsets: [Int] = []; var offset = 0
    for s in stripped { offsets.append(offset); offset += s.count + 1 }
    var i = 0
    while i < lines.count {
        let t = stripped[i].trimmingCharacters(in: .whitespaces)
        guard t.hasPrefix("@") || t.range(of: #"^(public|open|package|internal|fileprivate|private|static|final|override|nonisolated)\b"#, options: .regularExpression) != nil else { i += 1; continue }
        let window = stripped[i..<min(i + 40, stripped.count)].joined(separator: "\n")
        guard let match = window.range(of: declarationPattern, options: .regularExpression),
              window[match].range(of: #"@Composable\b"#, options: .regularExpression) != nil else { i += 1; continue }
        let head = String(window[match])
        var p = offsets[i] + head.count
        while p < chars.count, chars[p].isWhitespace { p += 1 }
        var name = ""
        while p < chars.count, chars[p] != "(", chars[p] != "<", !chars[p].isWhitespace { name.append(chars[p]); p += 1 }
        while p < chars.count, chars[p].isWhitespace { p += 1 }
        if p < chars.count, chars[p] == "<", let end = closing(chars, p) { p = end + 1 }
        while p < chars.count, chars[p].isWhitespace { p += 1 }
        guard !name.isEmpty, p < chars.count, chars[p] == "(", let close = closing(chars, p) else { i += 1; continue }
        // The body's `{`; a protocol's requirement has none.
        var brace = close + 1; var tail = ""
        while brace < chars.count, chars[brace] != "{", chars[brace] != "}" { tail.append(chars[brace]); brace += 1 }
        guard brace < chars.count, chars[brace] == "{", tail.range(of: #"\b(func|var|let|init)\b"#, options: .regularExpression) == nil,
              let end = closing(chars, brace) else { i += 1; continue }
        var j = i
        while j + 1 < offsets.count, offsets[j + 1] <= brace { j += 1 }
        var funcLine = i
        while funcLine + 1 < offsets.count, offsets[funcLine + 1] < offsets[i] + head.count { funcLine += 1 }
        var depth = 0; var started = false; var body: [(Int, String, Int)] = []
        var k = j
        while k < lines.count {
            let s = k == j ? String(stripped[k].dropFirst(brace - offsets[j])) : stripped[k]
            let before = depth
            for c in s { if c == "{" { depth += 1; started = true } else if c == "}" { depth -= 1 } }
            if k > j { body.append((k + 1, lines[k], before)) }
            if started && depth <= 0 { break }
            k += 1
        }
        let container = enclosingExtension(stripped, i)
        let hasAccess = head.range(of: #"\b(internal|private|fileprivate|package)\s"#, options: .regularExpression) != nil
        let isPublic = head.range(of: #"\b(public|open)\s"#, options: .regularExpression) != nil
            || !hasAccess && container?.hasPrefix("public ") == true
        out.append(ComposableBody(
            name: name, returnsValue: tail.range(of: #"->(?!\s*(Void\b|\(\s*\)))"#, options: .regularExpression) != nil,
            start: i + 1, funcLine: funcLine + 1, parameters: parameters(String(chars[(p + 1)..<close])), isPublic: isPublic,
            isPreview: head.range(of: #"@Preview[A-Za-z]*\b"#, options: .regularExpression) != nil,
            isOverride: head.range(of: #"\boverride\s"#, options: .regularExpression) != nil,
            inScope: container?.range(of: #"Scope\b"#, options: .regularExpression) != nil,
            body: String(chars[(brace + 1)..<end]), bodyLine: j + 1, lines: body))
        i = max(k, i) + 1
    }
    return out
}

// The body as a tree of calls: which emit UI, inside what, on which branch, and which take the modifier.

struct Token { let text: String; let line: Int }

func tokens(_ body: String, line: Int) -> [Token] {
    var out: [Token] = []; var word = ""; var n = line
    for c in body {
        if c.isLetter || c.isNumber || c == "_" || c == "$" || c == "#" || c == "`" { word.append(c); continue }
        if !word.isEmpty { out.append(Token(text: word, line: n)); word = "" }
        if c == ">", out.last?.text == "-" { out[out.count - 1] = Token(text: "->", line: n) }
        else if c == "\n" { out.append(Token(text: "\n", line: n)); n += 1 }
        else if !c.isWhitespace { out.append(Token(text: String(c), line: n)) }
    }
    if !word.isEmpty { out.append(Token(text: word, line: n)) }
    return out
}

/// One `{ }` of an `if`, `switch`, `for`...: blocks of a chain with different branches never both run.
struct Branch { let chain: Int; let branch: Int; let block: Int }

struct Call {
    let name: String; let line: Int; let path: [Branch]
    let returned: Bool          // `return Name(...)`: a value, not an element
    let topLevel: Bool          // in no other call or closure
    let direct: Bool            // a statement of the body itself
    let parents: [Int]
    var hasModifier = false     // given a Modifier
    var usesModifier = false    // given the `modifier` parameter
}

struct Frame { let open: String; var call: Int?; let control: Bool; let chain: Int; var branch: Int; let block: Int; let isSwitch: Bool }

struct Tree { var calls: [Call] = []; var returning: Set<Int> = [] }

let controlWords: Set<String> = ["if", "else", "for", "while", "switch", "do", "guard", "catch", "key"]

/// Wrappers that provide values to their content and draw nothing of their own.
func isWrapper(_ name: String) -> Bool {
    name == "CompositionLocalProvider" || name.hasPrefix("Provide") || name.hasSuffix("Theme")
}

func isStatement(_ t: [Token], _ i: Int, head: String) -> Bool {
    if i == 0 { return true }
    let previous = t[i - 1].text
    if ["{", "}", ";", "return"].contains(previous) { return true }
    if previous == "in" { return head != "for" }
    if previous == ":" { return head == "case" || head == "default" }
    if previous != "\n" { return false }
    var j = i - 1
    while j >= 0, t[j].text == "\n" { j -= 1 }
    if j < 0 { return true }
    if t[j].text == ":" { return head == "case" || head == "default" }
    return !["=", ",", "(", "[", ".", "+", "-", "*", "/", "&", "|", "<"].contains(t[j].text)
}

/// The innermost call whose parentheses the current token is in.
func argumentOf(_ stack: [Frame]) -> Int? {
    for frame in stack.reversed() {
        if frame.open == "{" { return nil }
        if let call = frame.call { return call }
    }
    return nil
}

func isWord(_ s: String) -> Bool { s.first.map { $0.isLetter || $0 == "_" } ?? false }

func tree(_ body: String, line: Int) -> Tree {
    let t = tokens(body, line: line)
    var out = Tree()
    var stack: [Frame] = []
    var heads: [Int: String] = [:]          // the first word of the current statement, by nesting
    var chains: [Int: (Int, Int)] = [:]     // the last closed control block's chain and branch, by nesting
    var callAt: [Int: Int] = [:]            // the call a name or its `)` belongs to, by token
    var closedClosure: Int?
    var ids = 0
    for i in t.indices {
        let text = t[i].text
        let depth = stack.count
        var previous = i - 1
        while previous >= 0, t[previous].text == "\n" { previous -= 1 }
        // Where the dotted name this word ends begins.
        var first = i
        while first >= 2, t[first - 1].text == ".", isWord(t[first - 2].text) { first -= 2 }
        let implicitMember = first >= 1 && t[first - 1].text == "."
        let starts = stack.last?.open != "(" && stack.last?.open != "[" && !implicitMember && isStatement(t, first, head: heads[depth] ?? "")
        if isWord(text) {
            if starts && first == i || starts && heads[depth] == nil { heads[depth] = t[first].text }
            if starts && (text == "case" || text == "default"), stack.last?.isSwitch == true { stack[stack.count - 1].branch += 1 }
            if text == "return" {
                if let frame = stack.last, frame.control { out.returning.insert(frame.block) }
            }
            if text == "Modifier" || text == "modifier", let call = argumentOf(stack) { out.calls[call].hasModifier = true }
            if text == "modifier", i == 0 || t[i - 1].text != ".", i + 1 >= t.count || t[i + 1].text != ":",
               let call = argumentOf(stack) { out.calls[call].usesModifier = true }
            let next = i + 1 < t.count ? t[i + 1].text : ""
            if text.first?.isUppercase == true, !implicitMember, next == "(" || next == "{" && starts, starts {
                out.calls.append(Call(
                    name: text, line: t[i].line,
                    path: stack.filter { $0.control }.map { Branch(chain: $0.chain, branch: $0.branch, block: $0.block) },
                    returned: first >= 1 && t[first - 1].text == "return",
                    topLevel: stack.allSatisfy { $0.control }, direct: stack.isEmpty,
                    parents: stack.compactMap { $0.control ? nil : $0.call }))
                callAt[i] = out.calls.count - 1
            }
        } else if text == "(" || text == "[" {
            stack.append(Frame(open: text, call: text == "(" ? callAt[i - 1] : nil, control: false, chain: 0, branch: 0, block: 0, isSwitch: false))
        } else if text == "{" {
            var owner = previous >= 0 ? callAt[previous] : nil
            if owner == nil, previous >= 2, t[previous].text == ":", isWord(t[previous - 1].text) {
                var brace = previous - 2
                while brace >= 0, t[brace].text == "\n" { brace -= 1 }
                if brace >= 0, t[brace].text == "}" { owner = closedClosure }
            }
            let head = heads[depth] ?? ""
            let inArguments = stack.last?.open == "(" || stack.last?.open == "["
            var control = owner.map { isWrapper(out.calls[$0].name) } ?? (!inArguments && controlWords.contains(head))
            if previous >= 0, t[previous].text == "=" { control = false }
            var chain = 0, branch = 0
            if control {
                ids += 1
                chain = ids
                if head == "else", let last = chains[depth] { chain = last.0; branch = last.1 + 1 }
            }
            stack.append(Frame(open: "{", call: owner, control: control, chain: chain, branch: branch, block: ids, isSwitch: head == "switch"))
            heads[depth + 1] = nil
        } else if text == ")" || text == "]" || text == "}" {
            if let frame = stack.popLast() {
                if frame.open == "(", let call = frame.call { callAt[i] = call }
                if frame.control { chains[stack.count] = (frame.chain, frame.branch) }
                if frame.open == "{" { closedClosure = frame.call }
            }
        } else if text == ";" {
            heads[depth] = nil
        }
    }
    return out
}

/// Elements the lint knows draw something. A composable of the scanned files that takes a Modifier counts too.
let elements: Set<String> = [
    "Box", "BoxWithConstraints", "Row", "Column", "FlowRow", "FlowColumn", "Layout", "SubcomposeLayout", "Spacer", "Canvas",
    "LazyColumn", "LazyRow", "LazyVerticalGrid", "LazyHorizontalGrid", "HorizontalPager", "VerticalPager",
    "Text", "BasicText", "TextField", "BasicTextField", "OutlinedTextField", "Image", "AsyncImage", "Icon",
    "Button", "TextButton", "OutlinedButton", "FilledTonalButton", "ElevatedButton", "IconButton",
    "Surface", "Card", "ElevatedCard", "OutlinedCard", "Scaffold", "ListItem", "HorizontalDivider", "VerticalDivider",
    "Switch", "Checkbox", "RadioButton", "Slider", "CircularProgressIndicator", "LinearProgressIndicator",
    "ActivityIndicator", "NavigationStack", "NavigationSplitView", "TabView", "UIKitView", "AndroidView"]

/// Whether a call draws where it is written: effects, dialogs and popups don't.
func emits(_ call: Call, _ modifierTakers: Set<String>) -> Bool {
    if call.returned || isWrapper(call.name) { return false }
    if call.name.range(of: #"(Effect|Handler|Dialog|Sheet|Alert|Popup|Toast|Snackbar|Menu)$"#, options: .regularExpression) != nil { return false }
    return elements.contains(call.name) || call.hasModifier || modifierTakers.contains(call.name)
}

/// Whether `a`, written before `b`, never runs in the same pass as `b`.
func exclusive(_ a: Call, _ b: Call, _ returning: Set<Int>) -> Bool {
    for x in a.path {
        if b.path.contains(where: { $0.chain == x.chain && $0.branch != x.branch }) { return true }
        if returning.contains(x.block) && !b.path.contains(where: { $0.block == x.block }) { return true }
    }
    return false
}

/// The rules about a composable's signature and the shape of what it emits.
func shapeFindings(_ c: ComposableBody, file: String, modifierTakers: Set<String>) -> [Finding] {
    var out: [Finding] = []
    var found: [(line: Int, rule: String, message: String, error: Bool)] = []
    let modifiers = c.parameters.filter { $0.type == "Modifier" || $0.type == "Modifier?" }
    for p in modifiers {
        if p.name != "modifier" && !p.name.hasSuffix("Modifier") {
            found.append((c.funcLine, "ModifierNaming", "'\(c.name)': name the Modifier parameter '\(p.name)' modifier (or xModifier for a part)", true))
        }
        if p.name == "modifier" && p.type == "Modifier" && p.defaultValue == nil && !c.isOverride {
            found.append((c.funcLine, "ModifierWithoutDefault", "'\(c.name)': give modifier a default, = .empty", true))
        }
    }
    // ParameterOrder: `#fileID` and the like are the compiler's, and closures at the end are trailing ones.
    var ordered = c.parameters.filter { $0.defaultValue?.hasPrefix("#") != true }
    if let modifier = ordered.firstIndex(where: { $0.name == "modifier" && $0.defaultValue != nil }),
       ordered[..<modifier].contains(where: { $0.defaultValue != nil }) {
        found.append((c.funcLine, "ParameterOrder", "'\(c.name)': modifier should be the first optional parameter", true))
    }
    while let last = ordered.last, last.defaultValue == nil, last.type.contains("->") { ordered.removeLast() }
    if let optional = ordered.firstIndex(where: { $0.defaultValue != nil }) {
        for p in ordered[optional...] where p.defaultValue == nil && !c.isOverride {
            found.append((c.funcLine, "ParameterOrder", "'\(c.name)': required parameter '\(p.name)' comes after optional ones", true))
        }
    }
    for p in c.parameters where p.type.range(of: #"^inout\b|\b(NSMutable|UnsafeMutable)[A-Za-z]*"#, options: .regularExpression) != nil {
        found.append((c.funcLine, "MutableParams", "'\(c.name)': '\(p.name)' is mutable, and changing it doesn't recompose: pass a value or State", true))
    }
    if c.isPreview && c.isPublic {
        found.append((c.funcLine, "PreviewPublic", "Preview '\(c.name)' is public: make it private", true))
    }

    let body = tree(c.body, line: c.bodyLine)
    let emitters = body.calls.filter { $0.topLevel && emits($0, modifierTakers) }
    if c.returnsValue && !emitters.isEmpty {
        found.append((c.funcLine, "ContentEmitterReturningValues", "'\(c.name)' emits UI and returns a value: do one of the two", true))
    }
    if !c.returnsValue && !c.isPreview {
        if c.isPublic && !c.isOverride && !emitters.isEmpty && !isWrapper(c.name)
            && !c.parameters.contains(where: { $0.type.hasPrefix("Modifier") }) {
            found.append((c.funcLine, "ModifierMissing", "'\(c.name)' emits UI: take `modifier: Modifier = .empty`", false))
        }
        let scoped = c.inScope || c.parameters.contains { $0.type.hasSuffix("Scope") }
        if !scoped && emitters.filter({ $0.direct }).count > 1 {
            found.append((c.funcLine, "MultipleContentEmitters", "'\(c.name)' emits several elements: put them in one layout", false))
        }
    }
    if modifiers.contains(where: { $0.name == "modifier" }) {
        let users = body.calls.filter { $0.usesModifier }
        for call in users where call.parents.contains(where: { emits(body.calls[$0], modifierTakers) }) {
            found.append((call.line, "ModifierNotUsedAtRoot", "'\(c.name)': modifier goes to a child, \(call.name): give it to the outermost element", false))
        }
        var reused: Call?
        for (n, b) in users.enumerated() where reused == nil {
            if users[..<n].contains(where: { !exclusive($0, b, body.returning) }) { reused = b }
        }
        if let call = reused {
            found.append((call.line, "ModifierReused", "'\(c.name)': modifier is passed to more than one composable (again to \(call.name))", false))
        }
    }
    for f in found {
        out.append(Finding(file: file, line: f.line, col: 1, rule: f.rule, message: f.message, error: f.error, from: c.start))
    }
    return out
}

func compositionLocalFindings(_ lines: [String], file: String, allowed: Set<String>) -> [Finding] {
    let text = lines.map(strip).joined(separator: "\n")
    let pattern = #"\b(?:let|var)\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?::[^=\n]*)?=\s*(?:staticCompositionLocalOf|compositionLocalOf|compositionLocalWithComputedDefaultOf)\b"#
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
    let source = text as NSString
    return regex.matches(in: text, range: NSRange(location: 0, length: source.length)).compactMap { m -> Finding? in
        let name = source.substring(with: m.range(at: 1))
        if allowed.contains(name) { return nil }
        let line = source.substring(to: m.range(at: 1).location).components(separatedBy: "\n").count
        return Finding(file: file, line: line, col: 1, rule: "CompositionLocalAllowlist",
                       message: "CompositionLocal '\(name)' is not in the allowlist: pass a parameter, or add it to --allow-locals", error: false)
    }
}

/// The rules a `composelint:ignore` (or `ignore-file`) comment on the line names.
func ignoredRules(_ line: String, _ directive: String) -> [String] {
    guard let r = line.range(of: "// composelint:" + directive + " ") else { return [] }
    return line[r.upperBound...].split(whereSeparator: { $0 == " " || $0 == "," }).map(String.init)
}

func isIgnored(_ f: Finding, _ lines: [String]) -> Bool {
    if lines.contains(where: { ignoredRules($0, "ignore-file").contains(f.rule) }) { return true }
    let from = max((f.from ?? f.line) - 2, 0)
    return lines[from..<min(f.line, lines.count)].contains { ignoredRules($0, "ignore").contains(f.rule) }
}

/// A finding as a baseline writes it: the file relative to the baseline's folder.
func baselineKey(_ f: Finding, folder: String) -> String {
    var path = URL(fileURLWithPath: f.file).standardizedFileURL.path
    if path.hasPrefix(folder + "/") { path = String(path.dropFirst(folder.count + 1)) }
    return "\(path):\(f.rule):\(f.message)"
}

func folder(of file: String) -> String {
    URL(fileURLWithPath: file).standardizedFileURL.deletingLastPathComponent().path
}

var sources: [(file: String, original: [String], lines: [String], composables: [ComposableBody])] = []
for root in roots {
    if !FileManager.default.fileExists(atPath: root) { fail("no such file or folder: \(root)") }
    for file in swiftFiles(root) {
        guard let read = try? String(contentsOfFile: file, encoding: .utf8) else { continue }
        let text = read.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = blanked(text).components(separatedBy: "\n")
        sources.append((file, text.components(separatedBy: "\n"), lines, composables(lines)))
    }
}
let modifierTakers = Set(sources.flatMap { $0.composables }.filter { c in c.parameters.contains { $0.type.hasPrefix("Modifier") } }.map { $0.name })

/// Whether the `{` ending `head` opens a closure that runs later: an event's, a modifier's, a drawing's or an effect's.
func runsLater(_ head: String) -> Bool {
    var text = head.dropLast().trimmingCharacters(in: .whitespaces)
    if text.hasSuffix("=") { return true }
    let labelled = text.hasSuffix(":")
    if labelled { text.removeLast() }
    if text.hasSuffix(")") {
        var depth = 0
        while let c = text.popLast() {
            if c == ")" { depth += 1 } else if c == "(" { depth -= 1; if depth == 0 { break } }
        }
        text = text.trimmingCharacters(in: .whitespaces)
    }
    let name = String(text.reversed().prefix { $0.isLetter || $0.isNumber || $0 == "_" }.reversed())
    let event = name.range(of: #"^on[A-Z]"#, options: .regularExpression) != nil
    if labelled { return event }
    if event || name == "Canvas" || name == "Button" || name == "Task" || name.hasPrefix("draw") || name.hasSuffix("Effect") { return true }
    return text.dropLast(name.count).hasSuffix(".") && name.first?.isLowercase == true && !composingMembers.contains(name)
}

/// The blocks open after `code`: `open` were open before it, and `statement` is what of a call came on earlier lines.
func openBlocks(_ open: [String], _ statement: String, _ code: Substring) -> [String] {
    var out = open, seen = statement + " "
    for c in code {
        seen.append(c)
        if c == "{" { out.append(seen) } else if c == "}" { _ = out.popLast() }
    }
    return out
}

/// Whether `code`, a line of a loop, calls a composable. Where SwiftUI's views are about, only a composable of the
/// scanned files is known to be one.
func callsComposable(_ code: String, swiftUI: Bool, _ composableNames: Set<String>) -> Bool {
    guard let r = code.range(of: "^" + composableCall, options: .regularExpression) else { return false }
    if !swiftUI { return true }
    let name = code[r].dropLast().trimmingCharacters(in: .whitespaces).split(separator: ".").last.map(String.init) ?? ""
    return composableNames.contains(name)
}

let composableNames = Set(sources.flatMap { $0.composables }.map { $0.name })

var findings: [Finding] = []
for source in sources {
    let file = source.file, lines = source.lines
    let importsSwiftUI = lines.contains { $0.range(of: #"^\s*(@[A-Za-z_]+\s+)?import SwiftUI\b"#, options: .regularExpression) != nil }
    findings += compositionLocalFindings(lines, file: file, allowed: allowedLocals)
    for c in source.composables {
        findings += shapeFindings(c, file: file, modifierTakers: modifierTakers)
        // ComposableNaming
        let first = c.name.first!
        let named = !c.isOverride && !["body", "invoke", "callAsFunction"].contains(c.name)
        if named, !c.returnsValue, first.isLowercase, !c.name.hasPrefix("remember") {
            findings.append(.init(file: file, line: c.funcLine, col: 1, rule: "ComposableNaming",
                message: "Composable '\(c.name)' emits UI: name it in PascalCase", error: false, from: c.start))
        }
        if named, c.returnsValue, first.isUppercase {
            findings.append(.init(file: file, line: c.funcLine, col: 1, rule: "ComposableNaming",
                message: "Composable '\(c.name)' returns a value: name it in camelCase", error: false, from: c.start))
        }
        var loopStack: [(depth: Int, line: Int, keyed: Bool, emits: Bool)] = []
        // The statement that opened each block around the line, with the earlier lines of a call spread over several.
        var openers: [String] = []; var statement = ""; var parens = 0
        var blocks: [String] = []           // each open block's code up to its `{`
        for (n, raw, depth) in c.lines {
            let s = strip(raw)
            let t = s.trimmingCharacters(in: .whitespaces)
            let inComposition = !openers.contains { $0.range(of: deferredBlock, options: .regularExpression) != nil }
            // UnrememberedMutableState
            for f in stateFactories where s.contains(f) {
                if inComposition && !s.contains("remember") && !s.contains("retain") {
                    findings.append(.init(file: file, line: n, col: (s.range(of: f).map { s.distance(from: s.startIndex, to: $0.lowerBound) } ?? 0) + 1,
                        rule: "UnrememberedMutableState",
                        message: "\(f.dropLast().trimmingCharacters(in: .whitespaces)) in composition without remember: state resets on every recomposition", error: true))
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
                    let column = raw.range(of: r).map { raw.distance(from: raw.startIndex, to: $0.lowerBound) } ?? 0
                    if openBlocks(blocks, statement, s.prefix(column)).contains(where: runsLater) { continue }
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
            // A loop in a drawing or an event emits nothing.
            let drawsLater = blocks.contains(where: runsLater)
            let swiftUI = importsSwiftUI || openers.contains { $0.range(of: #"SwiftUI\.(TabView|ForEach)\b"#, options: .regularExpression) != nil }
            if t.hasPrefix("for "), t.hasSuffix("{"), !drawsLater {
                loopStack.append((depth, n, false, false))
                // Single-line body: `for i in 0..<3 { Text("x") }` handled by the next check.
            } else if !drawsLater, t.range(of: #"^for .*\{.*\}$"#, options: .regularExpression) != nil {
                let inside = t.drop { $0 != "{" }.dropFirst().trimmingCharacters(in: .whitespaces)
                if callsComposable(inside, swiftUI: swiftUI, composableNames) && !t.contains("key(") {
                    findings.append(.init(file: file, line: n, col: 1, rule: "MissingKeyInLoop",
                        message: "Loop emits composables without key(...): items that move or are removed hand their state to their neighbours", error: false))
                }
            }
            if var top = loopStack.last, depth == top.depth + 1 {
                if t.hasPrefix("key(") { top.keyed = true }
                if callsComposable(t, swiftUI: swiftUI, composableNames) { top.emits = true }
                loopStack[loopStack.count - 1] = top
            }
            blocks = openBlocks(blocks, statement, Substring(s))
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
        if let r = s.range(of: #"modifier:\s*Modifier\s*=\s*(Modifier\(\)(?=\s*([,)]|$))|[^,)]+)"#, options: .regularExpression) {
            let def = s[r].split(separator: "=").last.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
            if def != ".empty", def != "Modifier.empty", def != "Modifier()" {
                findings.append(.init(file: file, line: i + 1, col: 1, rule: "ModifierParameter",
                    message: "modifier should default to .empty (got '\(def)'): callers' modifiers then apply as given", error: false))
            }
        }
    }
    findings = findings.filter { $0.file != file || !isIgnored($0, source.original) }
}
findings.sort { ($0.file, $0.line, $0.rule, $0.message) < ($1.file, $1.line, $1.rule, $1.message) }

if let path = writeBaselinePath {
    let base = folder(of: path)
    let text = findings.map { baselineKey($0, folder: base) }.sorted().map { $0 + "\n" }.joined()
    do { try text.write(toFile: path, atomically: true, encoding: .utf8) } catch { fail("can't write \(path): \(error)") }
    FileHandle.standardError.write("ComposeLint: wrote \(findings.count) finding(s) to \(path)\n".data(using: .utf8)!)
    exit(0)
}
if let path = baselinePath {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { fail("can't read the baseline: \(path)") }
    var known: [String: Int] = [:]
    for line in text.split(whereSeparator: { $0.isNewline }) { known[String(line), default: 0] += 1 }
    let base = folder(of: path)
    var unlisted: [Finding] = []
    for f in findings {
        let key = baselineKey(f, folder: base)
        if let left = known[key], left > 0 { known[key] = left - 1 } else { unlisted.append(f) }
    }
    findings = unlisted
}

for f in findings {
    let sev = (f.error || strict) ? "error" : "warning"
    print("\(f.file):\(f.line):\(f.col): \(sev): [\(f.rule)] \(f.message)")
}
let errors = findings.filter { $0.error || strict }.count
FileHandle.standardError.write("ComposeLint: \(findings.count) finding(s), \(errors) error(s)\n".data(using: .utf8)!)
exit(errors > 0 ? 1 : 0)
