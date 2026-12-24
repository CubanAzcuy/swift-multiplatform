import Foundation

/// One compiler message with a place.
public struct Diagnostic: Equatable {
    public enum Severity: String { case error, warning, note }
    public var file: String
    public var line, column: Int
    public var severity: Severity
    public var message: String

    public init(file: String, line: Int, column: Int, severity: Severity, message: String) {
        self.file = file; self.line = line; self.column = column; self.severity = severity; self.message = message
    }

    public var description: String { "\(file):\(line):\(column): \(severity.rawValue): \(message)" }
}

public enum Diagnostics {
    /// The `file:line:column: severity: message` lines of the compiler's output. Source excerpts around them are left out.
    public static func parse(_ output: String) -> [Diagnostic] {
        let pattern = try! NSRegularExpression(pattern: "^(.+?):([0-9]+):([0-9]+): (error|warning|note): (.*)$")
        var seen = Set<String>()
        return output.split(separator: "\n").compactMap { raw -> Diagnostic? in
            let line = String(raw)
            guard let m = pattern.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) else { return nil }
            func group(_ i: Int) -> String { String(line[Range(m.range(at: i), in: line)!]) }
            guard seen.insert(line).inserted, let l = Int(group(2)), let c = Int(group(3)),
                  let s = Diagnostic.Severity(rawValue: group(4)) else { return nil }
            return Diagnostic(file: group(1), line: l, column: c, severity: s, message: group(5))
        }
    }

    /// An error inside a `@Composable` body is reported in the text the macro wrote, followed by a note that names the function in the source.
    /// Moves it to the source: to the line with the same text, at or after that function. `read` gives the macro's text.
    /// What can't be found stays as the compiler said it.
    public static func moveOutOfExpansions(_ groups: [[Diagnostic]], file: String, source: String,
                                           read: (String) -> String?) -> [[Diagnostic]] {
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        func isExpansion(_ d: Diagnostic) -> Bool { d.file.contains("@__swiftmacro_") }
        func isOurs(_ path: String) -> Bool { path == file || URL(fileURLWithPath: path).standardizedFileURL == URL(fileURLWithPath: file).standardizedFileURL }
        let direct = Set(groups.compactMap(\.first).filter { !isExpansion($0) }.map(\.message))
        return groups.compactMap { group -> [Diagnostic]? in
            var error = group[0]
            guard isExpansion(error) else { return group }
            // A syntax error is reported in the source as well.
            if direct.contains(error.message) { return nil }
            guard let note = group.dropFirst().first(where: { $0.message.hasPrefix("in expansion of macro") && isOurs($0.file) }),
                  let text = read(error.file) else { return group }
            let expanded = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            guard error.line >= 1, error.line <= expanded.count else { return group }
            let wanted = expanded[error.line - 1].trimmingCharacters(in: .whitespaces)
            guard !wanted.isEmpty, note.line >= 1, note.line <= lines.count else { return group }
            // The same text may stand in the function more than once: take the one with as many before it as in the macro's text.
            var earlier = expanded[..<(error.line - 1)].filter { $0.trimmingCharacters(in: .whitespaces) == wanted }.count
            for i in (note.line - 1)..<lines.count {
                guard let range = lines[i].range(of: wanted) else { continue }
                if earlier > 0 { earlier -= 1; continue }
                let indent = expanded[error.line - 1].utf8.prefix { $0 == 32 || $0 == 9 }.count
                error.column = max(1, lines[i].utf8.distance(from: lines[i].startIndex, to: range.lowerBound) + error.column - indent)
                error.line = i + 1
                error.file = file
                // The other notes are about the macro's text.
                return [error] + group.dropFirst().filter { !isExpansion($0) && $0 != note }
            }
            return group
        }
    }

    /// What to print when compiling `file` failed: the errors, those in the file first, and the notes on them; the whole output when
    /// there is no error with a place (a missing SDK, a crash of the compiler). Adds a hint when a name is not found.
    public static func report(_ output: String, file: String, source: String = "",
                              read: (String) -> String? = { try? String(contentsOfFile: $0, encoding: .utf8) }) -> String {
        let all = parse(output).filter { $0.severity != .warning }
        var groups: [[Diagnostic]] = []
        for d in all {
            if d.severity == .error { groups.append([d]) } else if !groups.isEmpty { groups[groups.count - 1].append(d) }
        }
        guard !groups.isEmpty else { return output.trimmingCharacters(in: .whitespacesAndNewlines) }
        // A preview attribute that failed leaves its `__preview_` function missing: the error on the attribute says why.
        func isMissingPreview(_ group: [Diagnostic]) -> Bool { group[0].message.hasPrefix("cannot find '__preview_") }
        if groups.contains(where: { !isMissingPreview($0) }) { groups.removeAll(where: isMissingPreview) }
        groups = moveOutOfExpansions(groups, file: file, source: source, read: read)
        let ours = groups.filter { $0.contains { $0.file == file } }
        let rest = groups.filter { !$0.contains { $0.file == file } }
        var lines = (ours + rest).flatMap { $0.map(\.description) }
        if groups.contains(where: { $0[0].message.hasPrefix("cannot find ") || $0[0].message.hasPrefix("no such module ") }) {
            lines.append("hint: only this file is compiled. For what other files declare, see --module-path, --import and --link.")
        }
        return lines.joined(separator: "\n")
    }
}
