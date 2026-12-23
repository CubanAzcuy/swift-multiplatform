import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

// What the shared screens (Screens/, links to the Mac app's files) expect from their app. Button stands in until
// Material 3's is ported.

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
    MetalCompose.Text(string, modifier: modifier, style: style, size: size.map { $0 < 16 ? min(16, $0 + 2) : $0 }, role: role, fontWeight: fontWeight,
                      italic: italic, fontDesign: fontDesign, color: color, fontSize: fontSize, fontFamily: fontFamily, letterSpacing: letterSpacing,
                      textDecoration: textDecoration, textAlign: textAlign, lineHeight: lineHeight, overflow: overflow, softWrap: softWrap,
                      maxLines: maxLines, minLines: minLines, onTextLayout: onTextLayout, autoSize: autoSize, file: file, line: line, column: column)
}

func Button(_ label: String, modifier: Modifier = .empty, enabled: Bool = true,
            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, onClick: @escaping () -> Void) {
    let c = MaterialThemeValues.colorScheme
    Box(modifier.heightIn(min: 40).clip(.rounded(20)).background(enabled ? c.primary : c.onSurface.copy(alpha: 0.12))
            .clickable(enabled: enabled, role: .button, file: file, line: line, column: column, onClick)
            .padding(horizontal: 20, vertical: 8),
        contentAlignment: .center, file: file, line: line, column: column) {
        Text(label, size: 14, role: .medium, color: enabled ? c.onPrimary : c.onSurface.copy(alpha: 0.38), maxLines: 1)
    }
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

// Not on Android yet, so the shared screens leave them out.
func SymbolEffectsDemo() {}
