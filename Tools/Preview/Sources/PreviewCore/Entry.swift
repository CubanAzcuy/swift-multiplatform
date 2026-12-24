import Foundation

/// The source that is compiled into the small library: the file as it is, and after it a C function that hands its previews to the host.
/// Being in the same file, that function sees `private` preview functions.
public enum PreviewEntry {
    /// - Parameters:
    ///   - path: the original file's path. Errors and `PreviewDefinition.file` name it, with its own line numbers.
    ///   - symbol: the exported function's name. It returns an `UnsafeMutablePointer<[PreviewDefinition]>` that the caller takes and frees.
    public static func source(for source: String, path: String, functions: [PreviewFunction], symbol: String, imports: [String] = []) -> String {
        var out = "#sourceLocation(file: \(literal(path)), line: 1)\n" + source
        if !out.hasSuffix("\n") { out += "\n" }
        out += "#sourceLocation()\n"
        // Imports of the caller's choice. Swift allows them after other declarations.
        out += imports.map { "import \($0)\n" }.joined()
        out += "import SwiftMultiplatformRuntime\n"
        var calls: [String] = []
        for (i, f) in functions.enumerated() {
            let collect = "__sm_collect_\(i)"
            var body = "list.append(__preview_\(f.name)())"
            for a in f.availability where a.split(separator: ",").last?.trimmingSpaces == "*" { body = "if #available(\(a)) { \(body) }" }
            let declaration = "@MainActor \(f.types.isEmpty ? "private" : "fileprivate static") func \(collect)(_ list: inout [SwiftMultiplatformRuntime.PreviewDefinition]) { \(body) }"
            // Inside an extension a private static preview function of the type can be called.
            let wrapped = f.types.isEmpty ? declaration : "extension \(f.types.joined(separator: ".")) {\n\(declaration)\n}"
            out += guarded(wrapped, f.conditions)
            let type = f.types.isEmpty ? "" : f.types.joined(separator: ".") + "."
            calls.append(guarded("\(type)\(collect)(&list)", f.conditions))
        }
        out += """
        @_cdecl("\(symbol)")
        public func \(symbol)() -> UnsafeMutableRawPointer {
            let result = UnsafeMutablePointer<[SwiftMultiplatformRuntime.PreviewDefinition]>.allocate(capacity: 1)
            result.initialize(to: [])
            MainActor.assumeIsolated {
                var list: [SwiftMultiplatformRuntime.PreviewDefinition] = []

        """
        out += calls.joined()
        out += """
                result.pointee = list
            }
            return UnsafeMutableRawPointer(result)
        }

        """
        return out
    }

    static func guarded(_ code: String, _ conditions: [String]) -> String {
        var out = code + "\n"
        for c in conditions.reversed() { out = "#if \(c)\n\(out)#endif\n" }
        return out
    }

    /// A Swift string literal.
    static func literal(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}

extension Substring {
    var trimmingSpaces: String { String(drop { $0 == " " }.reversed().drop { $0 == " " }.reversed()) }
}
