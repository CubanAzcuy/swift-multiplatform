import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

// What the shared screens (Screens/, links to the Mac app's files) expect from their app. Text and Button stand in
// until Material 3's are ported.

func Text(_ string: String, modifier: Modifier = .empty, style: TextStyle? = nil, size: CGFloat? = nil, role: FontRole? = nil,
          fontWeight: FontWeight? = nil, color: Color? = nil, overflow: TextOverflow = .clip, softWrap: Bool = true,
          maxLines: Int = .max, minLines: Int = 1,
          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    var s = style ?? TextStyle(size: 16)
    if let size { s.size = size }
    if let role { s.role = role }
    if let fontWeight { s = s.copy(fontWeight: fontWeight) }
    let resolved = color ?? s.color ?? LocalContentColor.current
    BasicText(string, modifier: modifier, style: s, overflow: overflow, softWrap: softWrap, maxLines: maxLines, minLines: minLines,
              color: { resolved }, file: file, line: line, column: column)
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
func PullToRefreshBox(isRefreshing: Bool, onRefresh: @escaping () -> Void, _ modifier: Modifier,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
    Box(modifier, file: file, line: line, column: column, content: content)
}
