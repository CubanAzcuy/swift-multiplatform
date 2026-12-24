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

    /// What to print when compiling `file` failed: the errors, those in the file first, and the notes on them; the whole output when
    /// there is no error with a place (a missing SDK, a crash of the compiler). Adds a hint when a name is not found.
    public static func report(_ output: String, file: String) -> String {
        let all = parse(output).filter { $0.severity != .warning }
        var groups: [[Diagnostic]] = []
        for d in all {
            if d.severity == .error { groups.append([d]) } else if !groups.isEmpty { groups[groups.count - 1].append(d) }
        }
        guard !groups.isEmpty else { return output.trimmingCharacters(in: .whitespacesAndNewlines) }
        let ours = groups.filter { $0.contains { $0.file == file } }
        let rest = groups.filter { !$0.contains { $0.file == file } }
        var lines = (ours + rest).flatMap { $0.map(\.description) }
        if all.contains(where: { $0.message.hasPrefix("cannot find ") || $0.message.hasPrefix("no such module ") }) {
            lines.append("""
            hint: only this file is compiled. What it takes from other files has to be in a module that is already built: give its .swiftmodule's \
            folder with --module-path, its name with --import, and its object file or library with --link. Declarations used from there must be \
            public (@testable and internal access are not supported).
            """)
        }
        return lines.joined(separator: "\n")
    }
}
