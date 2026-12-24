#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime

/// A glass button with a label and an optional icon before it. With a keyboard or remote, focus lifts it and brightens its edge.
public func GlassButton(_ label: String, hazeState: HazeState, onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, contentAlignment: Alignment = .center, iconSpacing: CGFloat = 10,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, icon: (() -> Void)? = nil) {
    let source = remember(file: file, line: line, column: column) { MutableInteractionSource() }, focused = source.collectIsFocusedAsState().value
    let colors = LocalGlassColors.current, dark = colors.isDark, shape = Shape.rounded(14)
    let lift = animateFloatState(focused ? 1.03 : 1, file: file, line: line, column: column)
    let tint = focused ? (dark ? Color(0xFFB8C0E8) : Color(0xFF3A4670)).copy(alpha: 0.2) : dark ? Color(0xFFE6E6E6).copy(alpha: 0.22) : Color(0xFF202020).copy(alpha: 0.36)
    let raised = Color(0xFF0A1030).copy(alpha: 0.35)
    Box(modifier.graphicsLayer(file: file, line: line, column: column) { $0.scaleX = CGFloat(lift.value); $0.scaleY = CGFloat(lift.value); $0.alpha = enabled ? 1 : 0.5 }
        .shadow(focused ? 6 : 0, shape: shape, clip: false, ambientColor: raised, spotColor: raised).clip(shape)
        .controlGlass(hazeState, shape, colors, tint: tint, blur: focused ? 16 : 6, border: focused ? 0.5 : 0.35)
        .clickable(interactionSource: source, indication: glassIndication(), enabled: enabled, role: .button, file: file, line: line, column: column, onClick: onClick)
        .padding(horizontal: 28, vertical: 12), contentAlignment: contentAlignment, file: file, line: line, column: column) {
        Row(spacing: iconSpacing, verticalAlignment: .center) {
            icon?()
            Text(label, style: GlassText.style(14, .medium, colors.onGlass), maxLines: 1)
        }
    }
}

/// A round glass button around an icon. Focus opens it to show the label beside the icon; touch keeps it round. `label` is what a screen reader says.
public func CircleGlassButton(label: String, hazeState: HazeState, onClick: @escaping () -> Void, modifier: Modifier = .empty, size: CGFloat = 40, labelBeforeIcon: Bool = false,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, icon: @escaping () -> Void) {
    let source = remember(file: file, line: line, column: column) { MutableInteractionSource() }, focused = source.collectIsFocusedAsState().value
    let colors = LocalGlassColors.current, shape = Shape.rounded(size / 2)
    func opened() {
        AnimatedVisibility(focused && !label.isEmpty, enter: expandHorizontally(animationSpec: tween(durationMillis: 200)) + fadeIn(animationSpec: tween(durationMillis: 200)), exit: shrinkHorizontally(animationSpec: tween(durationMillis: 160)) + fadeOut(animationSpec: tween(durationMillis: 120)), file: file, line: line, column: column) { _ in
            Text(label, modifier: Modifier.empty.padding(start: labelBeforeIcon ? 0 : 8, end: labelBeforeIcon ? 8 : 0), style: GlassText.style(14, .medium, colors.onGlass), maxLines: 1)
        }
    }
    Row(modifier.height(size).defaultMinSize(minWidth: size).clip(shape).controlGlass(hazeState, shape, colors, tint: colors.tint(colors.isDark ? 0.2 : 0.45), blur: 6, border: focused ? 0.5 : 0.3)
        .clickable(interactionSource: source, indication: glassIndication(), role: .button, file: file, line: line, column: column, onClick: onClick)
        .semantics(file: file, line: line, column: column) { $0.contentDescription = label }.padding(horizontal: 10), horizontalArrangement: .center, verticalAlignment: .center, file: file, line: line, column: column) {
        if labelBeforeIcon { opened() }
        icon()
        if !labelBeforeIcon { opened() }
    }
}
#endif
