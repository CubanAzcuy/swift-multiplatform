#if os(Android)
import Android
#elseif os(Linux)
import Glibc
#endif
import SwiftMultiplatformFoundation
import Dispatch
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

// What the screens of the Mac app (Screens/, links to its files) expect from their app.

/// Material's Text (it has the same parameters), with small sizes a little larger: the shared screens are sized for a
/// Mac's screen, where 12 is normal; a phone's normal is 14 to 16.
func Text(_ string: String, modifier: Modifier = .empty, style: TextStyle? = nil, size: CGFloat? = nil,
          role: FontRole? = nil, fontWeight: FontWeight? = nil, italic: Bool? = nil, fontDesign: FontDesign? = nil,
          color: Color? = nil, fontSize: TextUnit = .unspecified, fontFamily: FontFamily? = nil,
          letterSpacing: TextUnit = .unspecified, textDecoration: TextDecoration? = nil,
          textAlign: TextAlign = .unspecified, lineHeight: TextUnit = .unspecified,
          overflow: TextOverflow = .clip, softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1,
          onTextLayout: ((TextLayoutResult) -> Void)? = nil, autoSize: TextAutoSize? = nil,
          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    SwiftMultiplatformMaterial3.Text(string, modifier: modifier, style: style, size: size.map { $0 < 16 ? min(16, $0 + 2) : $0 }, role: role, fontWeight: fontWeight,
                      italic: italic, fontDesign: fontDesign, color: color, fontSize: fontSize, fontFamily: fontFamily, letterSpacing: letterSpacing,
                      textDecoration: textDecoration, textAlign: textAlign, lineHeight: lineHeight, overflow: overflow, softWrap: softWrap,
                      maxLines: maxLines, minLines: minLines, onTextLayout: onTextLayout, autoSize: autoSize, file: file, line: line, column: column)
}

/// Material's button with the label the shared screens give it.
func Button(_ label: String, modifier: Modifier = .empty, enabled: Bool = true,
            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, onClick: @escaping () -> Void) {
    Button(onClick: onClick, modifier: modifier, enabled: enabled, file: file, line: line, column: column) { SwiftMultiplatformMaterial3.Text(label, maxLines: 1) }
}

/// How often each composable ran; the bar at the bottom shows it.
enum Recompositions {
    private(set) static var counts: [String: Int] = [:]
    private(set) static var order: [String] = []
    static func track(_ name: String) {
        if counts[name] == nil { order.append(name) }
        counts[name, default: 0] += 1
    }
    static func reset() { counts.removeAll(); order.removeAll() }
}

/// The Mac app's test hooks are environment variables; there are none here.
enum ProcessInfo {
    struct Info { let environment: [String: String] = [:] }
    static let processInfo = Info()
}
func ScrollStress(_ state: LazyListState) {}

// SF Symbol effects are Apple's own; the page says so here instead of leaving the part out.
@Composable
func SymbolEffectsDemo() {
    Text("AnimatedImageVector · SF Symbol effects: Apple only", size: 14, color: MaterialThemeValues.colorScheme.onSurfaceVariant)
}

// The little of Foundation that the shared screens use. The real one brings 34 MB of language data into the app.
extension String {
    /// `%@`, and C's formats for numbers.
    init(format: String, _ args: Any...) {
        var out = "", rest = args[...], spec: String?
        for c in format {
            guard let s = spec else { if c == "%" { spec = "%" } else { out.append(c) }; continue }
            if c.isNumber || c == "." || c == "l" || c == "-" || c == "+" { spec = s + String(c); continue }
            spec = nil
            if c == "%" { out += "%"; continue }
            guard let value = rest.popFirst() else { continue }
            var number: CVarArg?, end = String(c)
            switch value {
            case let v as Double: number = v
            case let v as Float: number = Double(v)
            case let v as any FixedWidthInteger: number = Int64(truncatingIfNeeded: v); end = "ll" + end
            default: break
            }
            guard c != "@", let number else { out += "\(value)"; continue }
            var text = [CChar](repeating: 0, count: 64)
            _ = withVaList([number]) { vsnprintf(&text, text.count, s.filter { $0 != "l" } + end, $0) }
            out += String(cString: text)
        }
        self = out
    }
    func enumerateLines(_ body: (String, inout Bool) -> Void) {
        var stop = false, lines = split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        if lines.last?.isEmpty == true { lines.removeLast() }
        for l in lines { body(String(l), &stop); if stop { return } }
    }
    enum Trimmed { case whitespaces, whitespacesAndNewlines }
    func trimmingCharacters(in set: Trimmed) -> String {
        func out(_ c: Character) -> Bool { c.isWhitespace && (set == .whitespacesAndNewlines || !c.isNewline) }
        guard let a = firstIndex(where: { !out($0) }), let b = lastIndex(where: { !out($0) }) else { return "" }
        return String(self[a...b])
    }
    func replacingOccurrences(of a: String, with b: String) -> String { split(separator: a, omittingEmptySubsequences: false).joined(separator: b) }
}
