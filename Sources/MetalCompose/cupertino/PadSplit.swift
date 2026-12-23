#if canImport(UIKit)
import UIKit

// `NavigationSplitView` and `Popover` in a wide window of an iPad (measured on SwiftUI's, iPadOS 26.5).

/// The part of a split view something stands in.
enum PadRole { case sidebar, content, inspector }
let LocalPadRole = staticCompositionLocalOf { Optional<PadRole>.none }

enum PadSplitLook {
    /// The sidebar's panel in a view of two and of three columns, and the middle column.
    static let sidebar: CGFloat = 320, sidebarOfThree: CGFloat = 280, content: CGFloat = 320
    /// Three columns stand side by side from this width on; in a narrower window the sidebar comes over the other two.
    static let threeBeside: CGFloat = 1000
    /// UIKit's `opaqueSeparator`.
    static func line(_ dark: Bool) -> Color { dark ? Color(56 / 255, 56 / 255, 58 / 255) : Color(198 / 255, 198 / 255, 200 / 255) }
    /// The sidebar's ground, where rows slide under its bar.
    static func ground(_ dark: Bool) -> Color { dark ? Color(15 / 255, 15 / 255, 15 / 255) : Color(247 / 255, 247 / 255, 250 / 255) }
}

/// The sidebar is a glass panel, 10 pt in from the window's edges. Shown and hidden, it moves together with the columns beside it.
func PadSplitView(visibility b: Binding<NavigationSplitViewVisibility>, width: CGFloat?, modifier: Modifier, file: StaticString, line: UInt, column: UInt,
                  sidebar: @escaping () -> Void, content: (() -> Void)?, detail: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, colors = LocalColorScheme.current, three = content != nil
    let panel = width ?? (three ? PadSplitLook.sidebarOfThree : PadSplitLook.sidebar), taken = panel + Pad.gap, top = WindowInsets.systemBars.top
    let over = three && LocalConfiguration.current.screenWidthDp < PadSplitLook.threeBeside
    let left = remember(file: file, line: line, column: column) { MacSplit(isSidebar: true, visibility: b, isThree: three) }
    let right = remember(file: file, line: line, column: column) { MacSplit(isSidebar: false, visibility: b, isThree: three, lies: left.lies) }
    left.isOver = over; right.isOver = over
    let shown = !left.isHidden, middle = three && b.wrappedValue != .detailOnly
    let p = animateValueAsState(Float(shown ? 1 : 0), converter: .float, animationSpec: CupertinoMotion.reduceMotion ? snap() : Pad.spring, file: file, line: line, column: column)
    let q = animateValueAsState(Float(middle ? 1 : 0), converter: .float, animationSpec: CupertinoMotion.reduceMotion ? snap() : Pad.spring, file: file, line: line, column: column &+ 1)
    let open = remember(file: file, line: line, column: column) { derivedStateOf { p.value > 0.001 } }
    func start() -> CGFloat { over ? 0 : taken * CGFloat(p.value) }
    Box(modifier.fillMaxSize().background(colors.background)) {
        Box(Modifier.fillMaxSize().layout { m, c in
            let x = start() + (three ? PadSplitLook.content * CGFloat(q.value) : 0), w = max(0, c.maxW - x)
            let d = m.measure(Constraints(minW: w, maxW: w, minH: c.maxH, maxH: c.maxH))
            return MetalCompose.layout(c.maxW, c.maxH) { _ in d.placeRelative(x: x, y: 0) }
        }) {
            // Without a middle column, its page's bar has the button that brings the sidebar back.
            CompositionLocalProvider(LocalMacSplit.provides(middle ? nil : right), LocalPadRole.provides(nil)) { NavigationStack(root: detail) }
        }
        if let content, middle || q.value > 0 {
            Box(Modifier.fillMaxSize().layout { m, c in
                let d = m.measure(Constraints(minW: PadSplitLook.content, maxW: PadSplitLook.content, minH: c.maxH, maxH: c.maxH))
                return MetalCompose.layout(c.maxW, c.maxH) { _ in d.placeRelative(x: start() - PadSplitLook.content * CGFloat(1 - q.value), y: 0) }
            }.drawWithContent { s in
                s.drawContent()
                s.drawRect(PadSplitLook.line(dark), topLeft: CGPoint(x: s.size.width, y: 0), size: CGSize(width: 0.5, height: s.size.height))
            }) {
                CompositionLocalProvider(LocalMacSplit.provides(right), LocalPadRole.provides(.content)) { NavigationStack(root: content) }
            }
        }
        if over, open.value {
            Box(Modifier.fillMaxSize().drawBehind { s in s.drawRect(Color(0, 0, 0, Pad.dim(dark) * max(0, min(1, p.value)))) }
                    .then(shown ? Modifier.empty.onTap { _ in left.toggle() } : .empty)
                    .semantics { $0.contentDescription = "Dismiss Sidebar"; if !shown { $0.hideFromAccessibility() } }) {}
        }
        Box(Modifier.fillMaxHeight().padding(start: Pad.gap, top: top, bottom: Pad.gap).width(panel)
                .graphicsLayer { $0.translationX = -taken * CGFloat(1 - p.value); $0.alpha = p.value <= 0.001 ? 0 : 1 }
                .drawBehind { s in s.drawGlass(Pad.panel(s.size, radius: Pad.panelRadius, dark: dark)) }
                .clip(.continuous(Pad.panelRadius)).onTap { _ in }
                .semantics { $0.paneTitle = "Sidebar"; if !shown { $0.hideFromAccessibility() } }) {
            CompositionLocalProvider(LocalMacSplit.provides(left), LocalPadRole.provides(.sidebar), LocalStatusBarCleared.provides(true), LocalSheetBarInset.provides(0)) {
                NavigationStack(root: sidebar)
            }
        }
    }
}

/// The button that hides the sidebar (in its own bar) or brings it back (a glass circle in the bar beside it).
func PadSidebarButton(_ split: MacSplit) {
    let glass = !split.isSidebar, press = rememberCallback { split.toggle() }
    Box((glass ? Modifier.size(44).glassEffect(.circle, interactive: true, tone: nil, bar: true) : Modifier.size(54.5, 36))
            .clickable(press, role: .button).semantics { $0.contentDescription = glass ? "Show Sidebar" : "Hide Sidebar" }, contentAlignment: .center) {
        Icon(systemName: "sidebar.leading", contentDescription: nil, modifier: Modifier.empty.graphicsLayer { $0.alpha = !glass && press.isPressed ? 0.3 : 1 }, pointSize: 17,
             weight: .medium, scale: .large, tint: GlassInk.label(LocalColorScheme.current.isDark, symbol: true))
    }
}

/// SwiftUI's `PresentationAdaptation`: what a popover becomes in a narrow window. `.automatic` is a sheet.
public enum PresentationAdaptation: Equatable { case automatic, sheet, popover }

enum PadPopoverLook {
    static let arrow: CGFloat = 13, radius: CGFloat = 33, edge: CGFloat = 10
    static let appear = AnimationSpec.spring(dampingRatio: 0.9, stiffness: 420, visibilityThreshold: 0.001)

    /// Above what it belongs to, or below where there is no room; the arrow's tip touches it.
    static func place(_ card: CGSize, at r: CGRect, window: CGSize, top: CGFloat) -> (x: CGFloat, y: CGFloat, below: Bool) {
        let above = r.minY - card.height, under = r.maxY
        let below = above < top && under + card.height <= window.height - edge
        let x = max(edge, min(r.midX - card.width / 2, window.width - edge - card.width))
        return (x, below ? under : max(top, above), below)
    }
}

/// A glass card with an arrow that grows out of the arrow's tip.
func PadPopover(isPresented b: Binding<Bool>, maxWidth: CGFloat, modifier: Modifier, file: StaticString, line: UInt, column: UInt,
                anchor: @escaping () -> Void, content: @escaping () -> Void) {
    let presence = rememberPresence(b.wrappedValue, enter: PadPopoverLook.appear, exit: Pad.spring, file: file, line: line, column: column)
    let node = remember(file: file, line: line, column: column) { NodeAnchor() }
    let place = remember(file: file, line: line, column: column) { Ref((tip: CGFloat(0), below: false, size: CGSize.zero)) }
    let dark = LocalColorScheme.current.isDark, h = PadPopoverLook.arrow, top = WindowInsets.systemBars.top
    Box(modifier.then(NodeAnchor.Element(anchor: node))) {
        anchor()
        guard presence.isComposed else { return }
        FullWindowOverlay(onDismissRequest: { b.wrappedValue = false }, file: file, line: line, column: column) {
            Box(Modifier.fillMaxSize().then(b.wrappedValue ? Modifier.empty.onTap { _ in b.wrappedValue = false } : .empty).layout { measurable, constraints in
                let p = measurable.measure(Constraints(minW: 0, maxW: min(maxWidth, constraints.maxW - 2 * PadPopoverLook.edge), minH: 0, maxH: constraints.maxH - top - PadPopoverLook.edge))
                let r = node.frame ?? .zero, size = CGSize(width: p.width, height: p.height)
                let at = PadPopoverLook.place(size, at: r, window: CGSize(width: constraints.maxW, height: constraints.maxH), top: top)
                place.value = (r.midX - at.x, at.below, size)
                return MetalCompose.layout(constraints.maxW, constraints.maxH) { _ in p.place(x: at.x, y: at.y) }
            }) {
                Box(Modifier.graphicsLayer {
                    $0.alpha = min(1, presence.value)
                    guard !CupertinoMotion.reduceMotion, place.value.size.width > 0 else { return }
                    $0.transformOrigin = TransformOrigin(place.value.tip / place.value.size.width, place.value.below ? 0 : 1)
                    $0.scaleX = CGFloat(presence.value); $0.scaleY = CGFloat(presence.value)
                }.drawBehind { s in
                    let below = place.value.below, body = CGRect(x: 0, y: below ? h : 0, width: s.size.width, height: s.size.height - h)
                    var g = Pad.panel(body.size, radius: PadPopoverLook.radius, dark: dark)
                    g.tint = dark ? Color(0.098, 0.102, 0.098, 0.86) : Color(0.955, 0.955, 0.952, 0.86)
                    g.shadow = 0.17; g.shadowRadius = 45; g.shadowOffset = 6
                    s.drawGlass(g, topLeft: body.origin, size: body.size)
                    s.drawPath(popoverArrow(tip: place.value.tip, size: s.size, below: below, height: h, radius: PadPopoverLook.radius),
                               color: dark ? Color(25 / 255, 26 / 255, 25 / 255) : Color(244 / 255, 244 / 255, 243 / 255))
                }.padding(top: place.value.below ? h : 0, bottom: place.value.below ? 0 : h).onTap { _ in }.semantics { $0.paneTitle = "Popover" }) {
                    ElevatedSurface {
                        CompositionLocalProvider(LocalDismiss.provides(rememberDismissAction { b.wrappedValue = false }), content: content)
                    }
                }
            }
        }
    }
}

private func popoverArrow(tip: CGFloat, size: CGSize, below: Bool, height h: CGFloat, radius r: CGFloat) -> Path {
    let half: CGFloat = 16, x = max(r + half, min(tip, size.width - r - half)), base = below ? h : size.height - h, end = below ? 0 : size.height
    let p = Path(), up: CGFloat = below ? -1 : 1
    p.moveTo(x - half, base - 0.5 * up)
    p.cubicTo(x - half + 4, base, x - half + 5, base + 1 * up, x - 9.5, base + 3 * up)
    p.lineTo(x - 2.5, end - 1.5 * up)
    p.cubicTo(x - 1, end, x + 1, end, x + 2.5, end - 1.5 * up)
    p.lineTo(x + 9.5, base + 3 * up)
    p.cubicTo(x + half - 5, base + 1 * up, x + half - 4, base, x + half, base - 0.5 * up)
    p.close()
    return p
}
#endif
