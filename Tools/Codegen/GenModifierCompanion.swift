// Usage: swift Tools/Codegen/GenModifierCompanion.swift [--check]   (from the package root; --check writes nothing and
// exits 1 when the file is out of date)
// Writes the ModifierCompanion.swift files under Sources: static `Modifier.xxx()` starters for every
// public non-generic `func xxx(...) -> Modifier` in a `public extension Modifier { }` block. Generic ones have none.
// Cupertino, Material 3 and Haze (with Glass) get theirs in their own modules; all others are in the core's ui/ui.
// Each starter is guarded for the platforms whose `#if` lines let the original through.
import Foundation

let pkg = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
let fm = FileManager.default
let rootURL = fm.fileExists(atPath: pkg.appendingPathComponent("Sources/SwiftMultiplatform").path)
    ? pkg : URL(fileURLWithPath: fm.currentDirectoryPath)
let root = rootURL.appendingPathComponent("Sources")
/// The folders read, by the output their starters go to: the shared ones ("") and each module's own.
let folders = ["SwiftMultiplatform": "", "SwiftMultiplatformCupertino": "cupertino", "SwiftMultiplatformMaterial3": "material3", "SwiftMultiplatformGlass": "haze"]
let outputs = ["": "SwiftMultiplatform/ui/ui", "cupertino": "SwiftMultiplatformCupertino", "material3": "SwiftMultiplatformMaterial3", "haze": "SwiftMultiplatformGlass/haze"]
/// A module's files can't share a name.
let names = ["": "ModifierCompanion.swift", "cupertino": "ModifierCompanion+Cupertino.swift", "material3": "ModifierCompanion+Material3.swift", "haze": "ModifierCompanion+Haze.swift"]
let outURLs = Dictionary(uniqueKeysWithValues: outputs.map { ($0.key, root.appendingPathComponent("\($0.value)/\(names[$0.key]!)")) })
/// The output of the folder a source file is in.
func module(_ f: URL) -> String {
    folders[String(f.standardizedFileURL.path.dropFirst(root.standardizedFileURL.path.count + 1).prefix { $0 != "/" })]!
}

/// Splits on top-level commas. `->` is not a closing bracket.
func splitTop(_ s: String) -> [String] {
    var parts: [String] = [], depth = 0, cur = ""
    var prev: Character = " "
    for ch in s {
        if "([<{".contains(ch) { depth += 1 }
        else if ")]}".contains(ch) || (ch == ">" && prev != "-") { depth -= 1 }
        if ch == ",", depth == 0 { parts.append(cur); cur = "" } else { cur.append(ch) }
        prev = ch
    }
    if !cur.trimmingCharacters(in: .whitespaces).isEmpty { parts.append(cur) }
    return parts.map { $0.trimmingCharacters(in: .whitespaces) }
}

/// Bodies of `public extension Modifier {` blocks.
func blocks(_ text: String) -> [Substring] {
    var out: [Substring] = []
    var search = text.startIndex
    while let r = text.range(of: #"public extension Modifier\s*\{"#, options: .regularExpression, range: search..<text.endIndex) {
        var i = r.upperBound, depth = 1
        while depth > 0, i < text.endIndex {
            if text[i] == "{" { depth += 1 } else if text[i] == "}" { depth -= 1 }
            i = text.index(after: i)
        }
        out.append(text[r.upperBound..<text.index(before: i)])
        search = i
    }
    return out
}

/// The systems the UI builds for, with the condition that names each.
let platforms = [("canImport(UIKit)", "UIKit"), ("os(Android)", "Android"), ("os(Linux)", "Linux")]

/// Whether an `#if` condition holds on `platform`. Conditions that don't name a system count as true.
func holds(_ condition: String, on platform: String) -> Bool {
    var s = condition.components(separatedBy: "//")[0].filter { !$0.isWhitespace }[...]
    func atom() -> Bool {
        if s.first == "!" { s = s.dropFirst(); return !atom() }
        if s.first == "(" { s = s.dropFirst(); let v = or(); s = s.dropFirst(); return v }
        let word = s.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
        s = s.dropFirst(word.count)
        guard s.first == "(" else { return true }
        let arg = s.dropFirst().prefix { $0 != ")" }
        s = s.dropFirst(arg.count + 2)
        if word == "canImport" { return arg == "UIKit" ? platform == "UIKit" : true }
        return word == "os" ? (arg == "Android" || arg == "Linux" ? arg == platform : platform == "UIKit") : true
    }
    func and() -> Bool { var v = atom(); while s.hasPrefix("&&") { s = s.dropFirst(2); let r = atom(); v = v && r }; return v }
    func or() -> Bool { var v = and(); while s.hasPrefix("||") { s = s.dropFirst(2); let r = and(); v = v || r }; return v }
    return or()
}

/// The systems that compile the line at `location`.
func systems(_ text: NSString, at location: Int) -> Set<String> {
    var all: [(now: Set<String>, before: Set<String>)] = []
    // The conditions still open that the three systems here can't say: one more of Apple's systems.
    var open: [Bool] = []
    func odd(_ l: String) -> Bool { l.range(of: #"\bos\((?!Android\)|Linux\))"#, options: .regularExpression) != nil }
    let every = Set(platforms.map(\.1))
    text.substring(to: location).enumerateLines { line, _ in
        let l = line.trimmingCharacters(in: .whitespaces)
        func on(_ c: Substring) -> Set<String> { every.filter { holds(String(c), on: $0) } }
        if l.hasPrefix("#if ") { let v = on(l.dropFirst(4)); all.append((v, v)); open.append(odd(l)) }
        else if l.hasPrefix("#elseif "), let last = all.popLast() { let v = on(l.dropFirst(8)); all.append((v.subtracting(last.before), v.union(last.before))) }
        else if l.hasPrefix("#else"), let last = all.popLast() { all.append((every.subtracting(last.before), every)) }
        else if l.hasPrefix("#endif") { _ = all.popLast(); _ = open.popLast() }
        if l.hasPrefix("#elseif "), odd(l), !open.isEmpty { open[open.count - 1] = true }
    }
    if open.contains(true) { fatalError("GenModifierCompanion: a Modifier function under an Apple-only condition; guard the starter by hand") }
    return all.reduce(every) { $0.intersection($1.now) }
}

let funcRegex = try! NSRegularExpression(pattern: #"(?m)^    (private |fileprivate |internal )?(?:__consuming )?func (\w+)(<[^>]*>)?\("#)
let returnsModifier = try! NSRegularExpression(pattern: #"^\s*->\s*Modifier\b"#)
let defaultRegex = try! NSRegularExpression(pattern: #"\s*=\s*[^,]*"#)

var sigs: [(line: String, systems: Set<String>, module: String)] = []
var seen: [String: Int] = [:]
let files = folders.keys.flatMap { fm.enumerator(at: root.appendingPathComponent($0), includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? [] }
    .filter { $0.pathExtension == "swift" && !$0.lastPathComponent.hasPrefix("ModifierCompanion") }
    .sorted { $0.path < $1.path }

for f in files {
    guard let text = try? String(contentsOf: f, encoding: .utf8) else { continue }
    for blockSub in blocks(text) {
        let block = String(blockSub), start = text.utf16.distance(from: text.startIndex, to: blockSub.startIndex)
        let ns = block as NSString
        for m in funcRegex.matches(in: block, range: NSRange(location: 0, length: ns.length)) {
            if m.range(at: 1).location != NSNotFound || m.range(at: 3).location != NSNotFound { continue }
            let name = ns.substring(with: m.range(at: 2))
            if name == "then" || name == "adding" { continue }
            let chars = Array(block.utf16)
            var i = m.range.location + m.range.length, depth = 1
            while depth > 0, i < chars.count {
                if chars[i] == 40 { depth += 1 } else if chars[i] == 41 { depth -= 1 }
                i += 1
            }
            let paramsStart = m.range.location + m.range.length
            let params = ns.substring(with: NSRange(location: paramsStart, length: i - 1 - paramsStart))
            let rest = ns.substring(with: NSRange(location: i, length: min(40, ns.length - i)))
            guard returnsModifier.firstMatch(in: rest, range: NSRange(location: 0, length: (rest as NSString).length)) != nil else { continue }
            let norm = params.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            let normNS = norm as NSString
            let key = name + "|" + defaultRegex.stringByReplacingMatches(in: norm, range: NSRange(location: 0, length: normNS.length), withTemplate: "")
            let on = systems(text as NSString, at: start + m.range.location)
            if let known = seen[key] {
                sigs[known].systems.formUnion(on)
                // Declared per platform in the shared code and in a module: the shared starter serves both.
                if sigs[known].module != module(f) {
                    if !sigs[known].module.isEmpty && !module(f).isEmpty { fatalError("GenModifierCompanion: \(name) is in two modules") }
                    sigs[known].module = ""
                }
                continue
            }
            seen[key] = sigs.count
            let args = splitTop(norm).map { p -> String in
                let head = p.split(separator: ":", maxSplits: 1)[0].split(separator: " ").map(String.init).filter { !$0.hasPrefix("@") }
                let (label, pname) = head.count == 2 ? (head[0], head[1]) : (head[0], head[0])
                return label == "_" ? pname : "\(label): \(pname)"
            }
            sigs.append(("    static func \(name)(\(norm)) -> Modifier { empty.\(name)(\(args.joined(separator: ", "))) }", on, module(f)))
        }
    }
}

/// Systems the runtime of the UI exists for at all: those some shared starter reaches.
let used = platforms.filter { p in sigs.contains { $0.systems.contains(p.1) && $0.systems.count > 1 } }
func guardLine(_ s: Set<String>) -> String { "#if " + used.filter { s.contains($0.1) }.map(\.0).joined(separator: " || ") }
let others = used.dropFirst().map(\.0).joined(separator: " || ")

/// The file of one module.
func render(_ module: String) -> String {
    let mine = sigs.filter { $0.module == module }
    let whole = mine.reduce(into: Set<String>()) { $0.formUnion($1.systems) }.intersection(used.map(\.1))
    var body: [String] = [], open: Set<String>? = nil
    for s in mine {
        let on = s.systems.intersection(used.map(\.1)), want = on == whole ? nil : on
        if want != open { if open != nil { body.append("#endif") }; if let want { body.append(guardLine(want)) }; open = want }
        body.append(s.line)
    }
    if open != nil { body.append("#endif") }
    let core = module.isEmpty ? [] : ["import SwiftMultiplatform"]
    let out = ["#if canImport(UIKit)", "import UIKit", "#elseif \(others)", "import SwiftMultiplatformFoundation", "#endif", guardLine(whole)] + core + ["",
               "// GENERATED by Tools/Codegen/GenModifierCompanion.swift: do not edit. Compose-style starters so a chain can begin",
               "// `Modifier.fillMaxWidth()` (or `.fillMaxWidth()` where a Modifier is expected).", "",
               "public extension Modifier {"] + body + ["}", "#endif", ""]
    return out.joined(separator: "\n")
}

let check = CommandLine.arguments.contains("--check")
var stale = false
for (module, url) in outURLs.sorted(by: { $0.key < $1.key }) {
    let result = render(module)
    if !check { try! result.write(to: url, atomically: true, encoding: .utf8) }
    else if (try? String(contentsOf: url, encoding: .utf8)) != result { print("\(outputs[module]!)/\(names[module]!) is out of date"); stale = true }
}
if check { exit(stale ? 1 : 0) }
print(sigs.count, "statics")
