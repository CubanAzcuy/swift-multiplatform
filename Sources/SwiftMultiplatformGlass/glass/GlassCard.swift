#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A glass card with its content in a column. With `onClick` the whole card is a button, which on a TV lifts with the focus; leave it out
/// for a card with controls in it. For text over a bright picture use a darker `tint`: `LocalGlassColors.current.shade(0.55)`.
/// Fields inside should be the kind that doesn't blur again, like `GlassTextField`.
public func GlassCard(hazeState: HazeState, modifier: Modifier = .empty, horizontalAlignment: HAlign = .start, spacing: CGFloat = 20, contentPadding: CGFloat = 28, tint: Color? = nil, blurRadius: CGFloat = 12,
                      borderAlpha: Float = 0.2, shape: Shape = .rounded(28), style: GlassControlStyle = .platform, onClick: (() -> Void)? = nil,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let colors = LocalGlassColors.current, tv = style == .tv && onClick != nil
    let source = remember(file: file, line: line, column: column) { MutableInteractionSource() }
    let focused = tv && source.collectIsFocusedAsState().value, pressed = tv && source.collectIsPressedAsState().value
    let f = rememberGlassFocus(focused, pressed, file: file, line: line, column: column)
    var m = tv ? modifier.glassTVLift(f, shape: shape, file: file, line: line, column: column) : modifier
    m = m.clip(shape).controlGlass(hazeState, shape, colors, tint: tint ?? colors.tint(colors.isDark ? 0.16 : 0.3), blur: blurRadius, border: borderAlpha)
    if tv { m = m.glassTVShine(f, radius: 28, file: file, line: line, column: column) }
    if let onClick { m = m.clickable(interactionSource: source, indication: tv ? nil : glassIndication(), role: .button, file: file, line: line, column: column, onClick: onClick) }
    Column(m.padding(contentPadding), spacing: spacing, horizontalAlignment: horizontalAlignment, file: file, line: line, column: column, content: content)
}

public enum PanelSide { case start, end, bottom }
public enum PanelSize: CGFloat { case small = 240, medium = 320, large = 420, extraLarge = 560 }

private struct PanelShape {
    let side: PanelSide
    /// The alignment mirrors by itself, a slide's offset doesn't.
    var rtl = false
    var shape: Shape {
        switch side {
        case .start: return .rounded(topEnd: 28, bottomEnd: 28)
        case .end: return .rounded(topStart: 28, bottomStart: 28)
        case .bottom: return .rounded(topStart: 28, topEnd: 28)
        }
    }
    func size(_ width: CGFloat) -> Modifier { side == .bottom ? Modifier.empty.fillMaxWidth() : Modifier.empty.padding(vertical: 8).fillMaxHeight().width(width) }
    var alignment: Alignment { side == .start ? .centerStart : side == .end ? .centerEnd : .bottomCenter }
    private var fromLeft: Bool { (side == .start) != rtl }
    var enter: EnterTransition { side == .bottom ? slideInVertically { $0 } + fadeIn() : slideInHorizontally { [fromLeft] in fromLeft ? -$0 : $0 } + fadeIn() }
    var exit: ExitTransition { side == .bottom ? slideOutVertically { $0 } + fadeOut() : slideOutHorizontally { [fromLeft] in fromLeft ? -$0 : $0 } + fadeOut() }
}

/// A glass panel that slides in from a side of the box it is in, and out again. It doesn't block what is beside it.
public func SidePanel(visible: Bool, side: PanelSide, hazeState: HazeState, modifier: Modifier = .empty, size: PanelSize = .medium, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let colors = LocalGlassColors.current, p = PanelShape(side: side, rtl: LocalLayoutDirection.current == .rtl)
    AnimatedVisibility(visible, modifier: modifier, enter: p.enter, exit: p.exit, file: file, line: line, column: column) { _ in
        Column(p.size(size.rawValue).clip(p.shape).controlGlass(hazeState, p.shape, colors, tint: colors.shade(0.45), blur: 12, border: 0.2, mode: .Performance).padding(24), content: content)
    }
}

/// A glass sheet in its own window, for choices or details. Show it with `if open { … }`. Back or a tap outside calls `onDismiss`.
public func GlassSheet(onDismiss: @escaping () -> Void, hazeState: HazeState, side: PanelSide = .end, size: PanelSize = .large, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let colors = LocalGlassColors.current, shade = colors.shade(0.6), p = PanelShape(side: side, rtl: LocalLayoutDirection.current == .rtl)
    // Back or a tap outside slides it out first; `onDismiss` comes when it has gone.
    let shown = remember(file: file, line: line, column: column) { MutableTransitionState(false) }
    let closing = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let close = { closing.value = true }
    #if canImport(UIKit)
    let properties = DialogProperties(usePlatformDefaultWidth: false, decorFitsSystemWindows: false)      // a panel reaches the screen's edge
    #else
    let properties = DialogProperties(usePlatformDefaultWidth: false)
    #endif
    Dialog(onDismissRequest: close, properties: properties, file: file, line: line, column: column) {
        shown.targetState = !closing.value
        if closing.value && shown.isIdle && !shown.currentState {
            LaunchedEffect(true) { _ in
                onDismiss()
                // Still here: the caller keeps it open, so it comes back.
                try? await Task.sleep(nanoseconds: 100_000_000)
                if !Task.isCancelled { closing.value = false }
            }
        }
        let outside = remember { MutableInteractionSource() }, inside = remember { MutableInteractionSource() }
        Box(Modifier.empty.fillMaxSize().clickable(interactionSource: outside, indication: nil, onClick: close).semantics { $0.hideFromAccessibility() }, contentAlignment: p.alignment) {}
        Box(Modifier.empty.fillMaxSize(), contentAlignment: p.alignment) {
            AnimatedVisibility(visibleState: shown, enter: p.enter, exit: p.exit) { _ in
                Column(p.size(size.rawValue).clip(p.shape).controlGlass(hazeState, p.shape, colors, tint: shade, blur: 20, border: 0.2, mode: .Performance).clickable(interactionSource: inside, indication: nil, onClick: {}).padding(24), content: content)
            }
        }
    }
}
#endif
