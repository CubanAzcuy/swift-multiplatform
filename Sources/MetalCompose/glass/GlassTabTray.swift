#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import ComposeFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import MetalComposeRuntime

/// A glass bar of choices, one of which is selected: tabs, or an either-or.
public func GlassTabTray(_ labels: [String], selected: Int, onSelect: @escaping (Int) -> Void, hazeState: HazeState, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let colors = LocalGlassColors.current, dark = colors.isDark, bar = Shape.rounded(32), low = Color(0, 0, 0, 0.3)
    Row(modifier.shadow(3, shape: bar, clip: false, ambientColor: low, spotColor: low).clip(bar).controlGlass(hazeState, bar, colors, tint: colors.tint(dark ? 0.26 : 0.46), blur: 4, border: 0.15)
        .selectableGroup().focusGroup().horizontalScroll(rememberScrollState(file: file, line: line, column: column)).padding(horizontal: 6, vertical: 4), spacing: 4, verticalAlignment: .center, file: file, line: line, column: column) {
        for (i, label) in labels.enumerated() { key(i) { GlassTab(label: label, selected: i == selected, onClick: { onSelect(i) }) } }
    }
}

private func GlassTab(label: String, selected: Bool, onClick: @escaping () -> Void) {
    let source = remember { MutableInteractionSource() }, focused = source.collectIsFocusedAsState().value, colors = LocalGlassColors.current, shape = Shape.rounded(28)
    let lift = animateFloatState(focused ? 1.03 : 1), on = animateFloatState(selected ? 1 : focused ? 0.5 : 0, animationSpec: tween(durationMillis: 200))
    // The pill lies on glass that is blurred already, so it is only drawn, not blurred a second time.
    Box(Modifier.empty.graphicsLayer { $0.scaleX = CGFloat(lift.value); $0.scaleY = CGFloat(lift.value) }.clip(shape)
        .drawBehind { s in
            let a = on.value; guard a > 0 else { return }
            s.drawRoundRect(colors.tint(0.24 * a), cornerRadius: s.size.height / 2)
            s.drawRoundRect(Color(1, 1, 1, 0.5 * a), topLeft: CGPoint(x: 0.5, y: 0.5), size: CGSize(width: s.size.width - 1, height: s.size.height - 1), cornerRadius: s.size.height / 2, style: .stroke(width: 1))
        }
        .selectable(selected: selected, interactionSource: source, indication: glassIndication(), role: .tab, onClick: onClick).padding(horizontal: 22, vertical: 8), contentAlignment: .center) {
        Text(label, style: GlassText.style(14, selected ? .bold : .medium, selected || focused ? colors.onGlass : colors.onGlass.copy(alpha: 0.6)), maxLines: 1)
    }
}
#endif
