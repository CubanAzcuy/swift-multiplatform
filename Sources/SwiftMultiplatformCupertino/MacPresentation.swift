#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// Alerts, sheets and popovers on the Mac, measured on screen (Tools/MacNative/LiveMenu.swift and Live.swift, macOS 26.5). `Alert`,
// `ConfirmationDialog`, `Sheet` and `Popover` draw these where `LocalControlLook` is `.mac`. The motion
// of alerts and popovers is from films of SwiftUI's; that of the sheet from the window server's own numbers (Tools/MacNative/SheetMotion.swift).

enum MacCard {
    /// A sheet comes down 32 pt in a quarter of a second and goes back up in the same time; it is opaque after half of the way in, and fades all the way out.
    static let sheet = tween(durationMillis: 250, easing: LinearEasing), drop: CGFloat = 32
    static func sheetOffset(_ t: CGFloat) -> CGFloat { -drop * (1 - CGFloat(EaseInOut.transform(Float(max(0, min(1, t)))))) }
    static func sheetAlpha(_ t: CGFloat, leaving: Bool) -> CGFloat { max(0, min(1, leaving ? t : t / 0.53)) }
    /// An alert comes in a quarter of a second and goes at once. Over that time, in a straight line: the window darkens;
    /// the card is there after half of it, grown from 89 % to a little too large and back.
    static let alert = tween(durationMillis: 250, easing: LinearEasing), gone = tween(durationMillis: 0)
    private static let sizes: [CGFloat] = [0.89, 0.894, 0.899, 0.910, 0.917, 0.925, 0.943, 0.965, 0.982, 1.009, 1.0175, 1.013, 1.009, 1.004, 1, 1]   // 60 a second
    static func alertScale(_ t: CGFloat) -> CGFloat {
        let x = max(0, min(1, t)) * CGFloat(sizes.count - 1), i = min(sizes.count - 2, Int(x))
        return sizes[i] + (sizes[i + 1] - sizes[i]) * (x - CGFloat(i))
    }
    /// A popover is there at once and goes by shrinking into its arrow.
    static let shrink = tween(durationMillis: 170, easing: EaseOut)
    static func rim(_ dark: Bool) -> Color { dark ? Color(1, 1, 1, 0.42) : Color(0, 0, 0, 0.32) }
}

/// A card in the middle of the dimmed window.
private func MacModal(_ presence: PresenceState, radius: CGFloat, fill: Color, title: String, onEscape: @escaping () -> Void, modifier: Modifier = .empty, alert: Bool = false, leaving: Bool = false,
                      file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, shape = Shape.continuous(radius)
    FullWindowOverlay(onDismissRequest: onEscape, file: file, line: line, column: column) {
        Box(Modifier.fillMaxSize().drawBehind { s in s.drawRect(Color(0, 0, 0, Float((dark ? 0.25 : 0.227) * presence.value))) }.onTap { _ in },
            contentAlignment: .center) {
            Box(modifier.graphicsLayer {
                        let p = CGFloat(presence.value)
                        $0.alpha = alert ? min(1, p / 0.53) : MacCard.sheetAlpha(p, leaving: leaving)
                        if CupertinoMotion.reduceMotion { return }
                        if alert { $0.scaleX = MacCard.alertScale(p); $0.scaleY = $0.scaleX } else { $0.translationY = MacCard.sheetOffset(p) }
                    }
                    .shadow(36, shape: shape, color: Color(0, 0, 0, 0.5))
                    .background(fill, shape: shape).clip(shape).border(0.5, MacCard.rim(dark), shape: shape)
                    .onTap { _ in }.semantics { $0.paneTitle = title }) { content() }
        }
    }
}

/// 260 wide, text on the left (since macOS 27 in the middle), 28 pt capsules. Two buttons stand side by side with Cancel first, more below each other with Cancel last.
func MacAlert(_ title: String, isPresented b: Binding<Bool>, message: String?, actions: [AlertAction], fields: [AlertTextField] = [], file: StaticString, line: UInt, column: UInt) {
    let first = remember(file: file, line: line, column: column) { FocusRequester() }
    let presence = rememberPresence(b.wrappedValue, enter: MacCard.alert, exit: MacCard.gone, file: file, line: line, column: column)
    guard presence.isComposed else { return }
    let dark = LocalColorScheme.current.isDark, centred = Mac.is27
    let cancel = actions.first { $0.role == .cancel }, others = actions.filter { $0.role != .cancel }, row = actions.count == 2
    let ordered = row ? [cancel].compactMap { $0 } + others : others + [cancel].compactMap { $0 }
    // Return presses the first button, unless that one destroys something. A lone button is the default whatever its role.
    let standard = others.isEmpty ? 0 : others[0].role == .destructive ? -1 : ordered.count - others.count - (row || cancel == nil ? 0 : 1)
    func choose(_ a: AlertAction) { b.wrappedValue = false; a.action() }
    MacModal(presence, radius: 26, fill: dark ? Color(31 / 255, 31 / 255, 30 / 255) : Color(238 / 255, 238 / 255, 238 / 255), title: title,
             onEscape: { if let a = cancel ?? (actions.count == 1 ? actions[0] : nil) { choose(a) } }, modifier: .width(260), alert: true, file: file, line: line, column: column) {
        Column(Modifier.fillMaxWidth().padding(16)) {
            Column(Modifier.fillMaxWidth().padding(start: 6, top: 4, end: 6, bottom: 16), spacing: 10, horizontalAlignment: centred ? .center : .start) {
                if !title.isEmpty { Text(title, modifier: Modifier.semantics { $0.heading() }, style: Mac.text(), fontWeight: .bold, color: Mac.label(dark), textAlign: centred ? .center : .start) }
                if let message { Text(message, style: Mac.text(), color: Mac.label(dark), textAlign: centred ? .center : .start) }
            }
            if !fields.isEmpty {
                LaunchedEffect(0, file: file, line: line, column: column) { _ in _ = await withFrameNanos(); first.requestFocus() }
                Column(Modifier.fillMaxWidth().padding(bottom: 16), spacing: 8) {
                    for (i, f) in fields.enumerated() {
                        key(i) {
                            FieldImpl(f.placeholder, text: f.text, secure: f.isSecure, style: .roundedBorder, modifier: i == 0 ? .focusRequester(first) : .empty, enabled: true,
                                      keyboardOptions: f.options(isLast: i == fields.count - 1), keyboardActions: .Default, singleLine: true, file: file, line: line, column: column)
                        }
                    }
                }
            }
            let buttons = {
                for (i, a) in ordered.enumerated() {
                    key(i) { MacAlertButton(a, isDefault: i == standard, modifier: row ? .weight(1) : .fillMaxWidth(), file: file, line: line, column: column) { choose(a) } }
                }
            }
            if row { Row(Modifier.fillMaxWidth(), spacing: 8, content: buttons) } else { Column(Modifier.fillMaxWidth(), spacing: 6, content: buttons) }
        }
    }
}

private func MacAlertButton(_ a: AlertAction, isDefault: Bool, modifier: Modifier, file: StaticString, line: UInt, column: UInt, onClick: @escaping () -> Void) {
    let colors = LocalColorScheme.current, dark = colors.isDark, tint = currentTint
    let press = rememberCallback(file: file, line: line, column: column, onClick), destroys = a.role == .destructive
    let fill = isDefault ? Mac.accent(tint, dark: dark, enabled: true, active: true) : destroys ? colors.red.copy(alpha: 0.22) : Mac.ink(dark, 0.075)
    let m = isDefault ? modifier.keyboardShortcut("\r", modifiers: []) { press() } : modifier
    Box(m.height(28).background(fill, shape: .rounded(percent: 50))
            .drawBehind { s in if press.isPressed { s.drawRoundRect(Mac.pressed(dark), topLeft: .zero, size: s.size, cornerRadius: s.size.height / 2) } }
            .clickable(press, role: .button), contentAlignment: .center) {
        Text(a.title, style: Mac.text(), fontWeight: .medium, color: isDefault ? Color(1, 1, 1) : destroys ? colors.red : Mac.label(dark), maxLines: 1)
    }
}

func MacSheet(isPresented b: Binding<Bool>, dismissDisabled: Bool, onDismiss: (() -> Void)?, file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let presence = rememberPresence(b.wrappedValue, enter: MacCard.sheet, exit: MacCard.sheet, file: file, line: line, column: column)
    let latest = rememberUpdatedState(onDismiss, file: file, line: line, column: column)
    let shown = remember(file: file, line: line, column: column) { Ref(false) }
    let isUp = presence.isComposed
    SideEffect {
        if shown.value, !isUp { latest.value?() }
        shown.value = isUp
    }
    guard isUp else { return }
    let dark = LocalColorScheme.current.isDark
    MacModal(presence, radius: 26, fill: dark ? Color(39 / 255, 39 / 255, 37 / 255) : Color(1, 1, 1), title: "Sheet",
             onEscape: { if !dismissDisabled { b.wrappedValue = false } }, leaving: !b.wrappedValue, file: file, line: line, column: column) {
        CompositionLocalProvider(LocalDismiss.provides(rememberDismissAction { b.wrappedValue = false }), LocalStatusBarCleared.provides(true),
                                 LocalTextStyle.provides(Mac.text()), LocalContentColor.provides(Mac.label(dark)), content: content)
    }
}

/// The card of a popover with the arrow that points at `tip`; `size` has room for an arrow above and below the card.
private func popoverPath(_ size: CGSize, tip: CGFloat, below: Bool) -> Path {
    let p = Path(), h = MacPopoverLook.arrow, top = h, b = size.height - h, w = size.width, r = min(18, (b - top) / 2), half: CGFloat = 14, k = r * 0.45
    let x = max(r + half, min(tip, w - r - half))
    p.moveTo(r, top)
    if below { p.lineTo(x - half, top); p.cubicTo(x - 6, top, x - 4, 0.5, x, 0.5); p.cubicTo(x + 4, 0.5, x + 6, top, x + half, top) }
    p.lineTo(w - r, top); p.cubicTo(w - k, top, w, top + k, w, top + r)
    p.lineTo(w, b - r); p.cubicTo(w, b - k, w - k, b, w - r, b)
    if !below { p.lineTo(x + half, b); p.cubicTo(x + 6, b, x + 4, b + h - 0.5, x, b + h - 0.5); p.cubicTo(x - 4, b + h - 0.5, x - 6, b, x - half, b) }
    p.lineTo(r, b); p.cubicTo(k, b, 0, b - k, 0, b - r)
    p.lineTo(0, top + r); p.cubicTo(0, top + k, k, top, r, top)
    p.close()
    return p
}
enum MacPopoverLook { static let arrow: CGFloat = 11 }

/// Above what it belongs to, or below where there is no room; the arrow points at its middle.
func MacPopover(isPresented b: Binding<Bool>, maxWidth: CGFloat, modifier: Modifier, file: StaticString, line: UInt, column: UInt,
                anchor: @escaping () -> Void, content: @escaping () -> Void) {
    let presence = rememberPresence(b.wrappedValue, enter: MacCard.gone, exit: MacCard.shrink, file: file, line: line, column: column)
    let node = remember(file: file, line: line, column: column) { NodeAnchor() }
    let place = remember(file: file, line: line, column: column) { Ref((tip: CGFloat(0), below: false, width: CGFloat(0))) }
    let dark = LocalColorScheme.current.isDark
    Box(modifier.then(NodeAnchor.Element(anchor: node))) {
        anchor()
        guard presence.isComposed else { return }
        FullWindowOverlay(onDismissRequest: { b.wrappedValue = false }, file: file, line: line, column: column) {
            Box(Modifier.fillMaxSize().onTap { _ in b.wrappedValue = false }.layout { measurable, constraints in
                // The card has room for the arrow above and below it.
                let r = node.frame ?? .zero, h = MacPopoverLook.arrow
                // As tall as the larger side holds, so that it never leaves the window.
                let above = max(0, r.minY + h - 5), under = max(0, constraints.maxH - r.maxY + h - 5)
                let p = measurable.measure(Constraints(minW: 0, maxW: max(0, min(maxWidth, constraints.maxW - 10)), minH: 0, maxH: max(above, under)))
                let below = p.height > above && under >= p.height
                let x = max(5, min(r.midX - p.width / 2, constraints.maxW - 5 - p.width))
                place.value = (r.midX - x, below, p.width)
                return SwiftMultiplatform.layout(constraints.maxW, constraints.maxH) { _ in p.place(x: x, y: below ? r.maxY : r.minY - p.height) }
            }) {
                Box(Modifier.graphicsLayer {
                    $0.alpha = presence.value
                    if !CupertinoMotion.reduceMotion, place.value.width > 0 {
                        $0.transformOrigin = TransformOrigin(place.value.tip / place.value.width, place.value.below ? 0 : 1)
                        $0.scaleX = CGFloat(presence.value); $0.scaleY = CGFloat(presence.value)
                    }
                }) {
                    Box(Modifier.matchParentSize().padding(vertical: MacPopoverLook.arrow).shadow(18, shape: .continuous(18), color: Color(0, 0, 0, 0.3))) {}
                    Box(Modifier.drawBehind { s in
                        let path = popoverPath(s.size, tip: place.value.tip, below: place.value.below)
                        s.drawPath(path, color: dark ? Color(33 / 255, 33 / 255, 32 / 255) : Color(252 / 255, 252 / 255, 252 / 255))
                        s.drawPath(path, color: MacCard.rim(dark), style: .stroke(width: 0.5))
                    }.padding(vertical: MacPopoverLook.arrow).onTap { _ in }.semantics { $0.paneTitle = "Popover" }) {
                        CompositionLocalProvider(LocalDismiss.provides(rememberDismissAction { b.wrappedValue = false }), LocalTextStyle.provides(Mac.text()),
                                                 LocalContentColor.provides(Mac.label(dark)), content: content)
                    }
                }
            }
        }
    }
}
#endif
