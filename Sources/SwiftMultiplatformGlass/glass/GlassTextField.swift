#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform
#if os(Android) || os(Linux)
import SwiftMultiplatformMaterial3
#else
import SwiftMultiplatformCupertino
#endif

public enum GlassTextFieldDefaults {
    public static let shape = Shape.rounded(12), height: CGFloat = 48, errorColor = Color(0xFFFF6B6B)
}

/// A text field for use on glass: a lighter inset that doesn't blur again, with its label above and help or an error below.
public func GlassTextField(value: String, onValueChange: @escaping (String) -> Void, modifier: Modifier = .empty, label: String? = nil, placeholder: String? = nil, supportingText: String? = nil, errorText: String? = nil,
                           enabled: Bool = true, leadingIcon: (() -> Void)? = nil, trailingIcon: (() -> Void)? = nil, visualTransformation: VisualTransformation? = nil, keyboardOptions: KeyboardOptions = .Default,
                           onImeAction: (() -> Void)? = nil, height: CGFloat = GlassTextFieldDefaults.height, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let ink = LocalGlassColors.current.onGlass, isError = errorText != nil, error = GlassTextFieldDefaults.errorColor, shape = GlassTextFieldDefaults.shape
    let source = remember(file: file, line: line, column: column) { MutableInteractionSource() }, focused = source.collectIsFocusedAsState().value
    let fill = animateColorAsState(ink.copy(alpha: focused ? 0.16 : 0.06), animationSpec: tween(durationMillis: 150), file: file, line: line, column: column)
    let edge = animateColorAsState(isError ? error : ink.copy(alpha: focused ? 0.9 : 0.18), animationSpec: tween(durationMillis: 150), file: file, line: line, column: column &+ 1)
    let width = animateFloatAsState(focused || isError ? 2 : 1, animationSpec: tween(durationMillis: 150), file: file, line: line, column: column)
    let style = GlassText.style(16, .normal, ink)
    Column(modifier.graphicsLayer(file: file, line: line, column: column) { $0.alpha = enabled ? 1 : 0.5 }, spacing: 6, file: file, line: line, column: column) {
        if let label { Text(label, modifier: Modifier.empty.padding(start: 4), style: GlassText.style(12, .medium, isError ? error : ink.copy(alpha: 0.75))) }
        BasicTextField(value: value, onValueChange: onValueChange, modifier: Modifier.empty.fillMaxWidth().focusSource(source).semantics { $0.error = errorText }, enabled: enabled, textStyle: style, keyboardOptions: keyboardOptions,
                       keyboardActions: glassKeyboardActions(onImeAction), singleLine: true, visualTransformation: visualTransformation, cursorBrush: .solid(ink), decorationBox: { field in
            Row(Modifier.empty.fillMaxWidth().height(height).background(fill, shape: shape).border(CGFloat(width), edge, shape: shape).padding(horizontal: 14), spacing: 10, verticalAlignment: .center) {
                leadingIcon?()
                Box(Modifier.empty.weight(1), contentAlignment: .centerStart) {
                    if value.isEmpty, let placeholder { Text(placeholder, style: style.copy(color: ink.copy(alpha: 0.4)), overflow: .ellipsis, maxLines: 1) }
                    field()
                }
                trailingIcon?()
            }
        })
        if let below = errorText ?? supportingText { Text(below, modifier: Modifier.empty.padding(start: 4), style: GlassText.style(12, .normal, isError ? error : ink.copy(alpha: 0.6))) }
    }
}

func glassKeyboardActions(_ action: (() -> Void)?) -> KeyboardActions {
    guard let action else { return .Default }
    return KeyboardActions(onDone: action, onGo: action, onNext: action, onSearch: action, onSend: action)
}
extension Modifier {
    /// Tells `source` when the field gains or loses the focus.
    __consuming func focusSource(_ source: MutableInteractionSource) -> Modifier {
        onFocusChanged { s in
            if s.isFocused {
                guard source.fieldFocus == nil else { return }
                let focus = FocusInteraction.Focus()
                source.fieldFocus = focus
                source.tryEmit(focus)
            } else if let focus = source.fieldFocus {
                source.fieldFocus = nil
                source.tryEmit(FocusInteraction.Unfocus(focus: focus))      // that one: another would leave the field lit
            }
        }
    }
}

/// A round search button that widens into a text field, and closes again when the focus leaves it empty.
public func GlassSearchField(query: String, onQueryChange: @escaping (String) -> Void, hazeState: HazeState, modifier: Modifier = .empty, onSubmit: @escaping (String) -> Void = { _ in }, placeholder: String = "Search",
                             startExpanded: Bool = false, onClose: @escaping () -> Void = {}, expandedWidth: CGFloat? = nil, height: CGFloat = 40, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, icon: @escaping () -> Void) {
    let colors = LocalGlassColors.current, expanded = remember(file: file, line: line, column: column) { mutableStateOf(startExpanded) }, hadFocus = remember(file: file, line: line, column: column &+ 1) { GlassRef(false) }
    let requester = remember(file: file, line: line, column: column) { FocusRequester() }, focus = LocalFocusManager.current
    let open = animateFloatState(expanded.value ? 1 : 0, animationSpec: tween(durationMillis: 260), file: file, line: line, column: column), style = GlassText.style(16, .normal, colors.onGlass), shape = Shape.rounded(height / 2)
    let isOpen = expanded.value
    let asked = remember(file: file, line: line, column: column &+ 2) { GlassRef(false) }      // opened by a tap, not by startExpanded
    LaunchedEffect(isOpen, file: file, line: line, column: column) { _ in if isOpen, !startExpanded || asked.value { requester.requestFocus() } }
    // The width is worked out while measuring, so opening doesn't recompose.
    Row(modifier.layout(file: file, line: line, column: column) { child, k in
        let full = expandedWidth ?? (k.maxW.isFinite ? k.maxW : 480), w = min(max(PixelGrid.round(height + (full - height) * CGFloat(open.value)), k.minW), k.maxW)
        let p = child.measure(Constraints(minW: w, maxW: w, minH: height, maxH: height))
        return SwiftMultiplatform.layout(w, height) { _ in p.place(x: 0, y: 0) }
    }.clip(shape).controlGlass(hazeState, shape, colors, tint: colors.tint(colors.isDark ? 0.2 : 0.3), blur: 6, border: 0.3)
        .clickable(enabled: !isOpen, onClickLabel: placeholder, role: .button, file: file, line: line, column: column) { asked.value = true; expanded.value = true }.padding(horizontal: glassSearchInset(height)), spacing: 8, verticalAlignment: .center, file: file, line: line, column: column) {
#if os(Android) || os(Linux)
        // In a square of its own, so that the icon is in the middle of the closed button whatever its size.
        Box(Modifier.empty.size(24), contentAlignment: .center) { icon() }
#else
        icon()
#endif
        if isOpen {
            BasicTextField(value: query, onValueChange: onQueryChange, modifier: Modifier.empty.weight(1).focusRequester(requester).onFocusChanged { s in
                if s.isFocused { hadFocus.value = true } else if hadFocus.value, query.isEmpty { hadFocus.value = false; expanded.value = false; onClose() }
            }, textStyle: style, keyboardOptions: KeyboardOptions(imeAction: .search), keyboardActions: glassKeyboardActions { onSubmit(query); focus.clearFocus() }, singleLine: true, cursorBrush: .solid(colors.onGlass), decorationBox: { field in
                Box(contentAlignment: .centerStart) {
                    if query.isEmpty { Text(placeholder, style: style.copy(color: colors.onGlass.copy(alpha: 0.5)), maxLines: 1) }
                    field()
                }
            })
        }
    }
}
/// The room on each side of the search field's content: closed, the icon's square fills the rest of the circle.
private func glassSearchInset(_ height: CGFloat) -> CGFloat {
#if os(Android) || os(Linux)
    max(0, (height - 24) / 2)
#else
    10
#endif
}
private final class GlassRef<T> { var value: T; init(_ v: T) { value = v } }
#endif
