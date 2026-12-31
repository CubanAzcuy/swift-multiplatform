#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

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
    let panel = width ?? (three ? PadSplitLook.sidebarOfThree : PadSplitLook.sidebar), taken = panel + Pad.gap, top = WindowInsets.systemBars.top - LocalTabsSafeArea.current
    let over = three && LocalConfiguration.current.screenWidthDp < PadSplitLook.threeBeside
    let safe = remember(file: file, line: line, column: column) { (content: NodeAnchor(), detail: NodeAnchor()) }
    let left = remember(file: file, line: line, column: column) { MacSplit(isSidebar: true, visibility: b, isThree: three) }
    let right = remember(file: file, line: line, column: column) { MacSplit(isSidebar: false, visibility: b, isThree: three, lies: left.lies) }
    left.isOver = over; right.isOver = over
    let shown = !left.isHidden, middle = three && b.wrappedValue != .detailOnly
    let p = animateValueAsState(Float(shown ? 1 : 0), converter: .float, animationSpec: CupertinoMotion.reduceMotion ? snap() : shown ? Pad.spring : Pad.hideSpring, file: file, line: line, column: column)
    let q = animateValueAsState(Float(middle ? 1 : 0), converter: .float, animationSpec: CupertinoMotion.reduceMotion ? snap() : Pad.spring, file: file, line: line, column: column &+ 1)
    let open = remember(file: file, line: line, column: column) { derivedStateOf { p.value > 0.001 } }
    let rtl = LocalLayoutDirection.current == .rtl
    func start() -> CGFloat { over ? 0 : taken * CGFloat(p.value) }
    Box(modifier.fillMaxSize().background(colors.background)) {
        Box(Modifier.fillMaxSize().layout { m, c in
            let x = start() + (three ? PadSplitLook.content * CGFloat(q.value) : 0), w = max(0, c.maxW - x)
            let d = m.measure(Constraints(minW: w, maxW: w, minH: c.maxH, maxH: c.maxH))
            return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in d.placeRelative(x: x, y: 0) }
        }) {
            // Without a middle column, its page's bar has the button that brings the sidebar back.
            CompositionLocalProvider(LocalMacSplit.provides(middle ? nil : right), LocalPadRole.provides(nil), LocalSafeContainer.provides(safe.detail)) {
                Box(Modifier.fillMaxSize().then(NodeAnchor.Element(anchor: safe.detail))) { ColumnStack(root: detail) }
            }
        }
        if let content, middle || q.value > 0 {
            Box(Modifier.fillMaxSize().layout { m, c in
                let d = m.measure(Constraints(minW: PadSplitLook.content, maxW: PadSplitLook.content, minH: c.maxH, maxH: c.maxH))
                return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in d.placeRelative(x: start() - PadSplitLook.content * CGFloat(1 - q.value), y: 0) }
            }.drawWithContent { s in
                s.drawContent()
                s.drawRect(PadSplitLook.line(dark), topLeft: CGPoint(x: rtl ? -0.5 : s.size.width, y: 0), size: CGSize(width: 0.5, height: s.size.height))
            }) {
                CompositionLocalProvider(LocalMacSplit.provides(right), LocalPadRole.provides(.content), LocalSafeContainer.provides(safe.content)) {
                    Box(Modifier.fillMaxSize().then(NodeAnchor.Element(anchor: safe.content))) { ColumnStack(root: content) }
                }
            }
        }
        if over, open.value {
            Box(Modifier.fillMaxSize().drawBehind { s in s.drawRect(Color(0, 0, 0, Pad.dim(dark) * max(0, min(1, p.value)))) }
                    .then(shown ? Modifier.empty.onTap { _ in left.toggle() } : .empty)
                    .semantics { $0.contentDescription = "Dismiss Sidebar"; if !shown { $0.hideFromAccessibility() } }) {}
        }
        Box(Modifier.fillMaxHeight().padding(start: Pad.gap, top: top, bottom: Pad.gap).width(panel)
                .graphicsLayer { $0.translationX = (rtl ? taken : -taken) * CGFloat(1 - p.value); $0.alpha = p.value <= 0.001 ? 0 : 1 }
                .drawBehind { s in s.drawGlass(Pad.panel(s.size, radius: Pad.panelRadius, dark: dark)) }
                .clip(.continuous(Pad.panelRadius)).onTap { _ in }
                .semantics { $0.paneTitle = "Sidebar"; if !shown { $0.hideFromAccessibility() } }) {
            CompositionLocalProvider(LocalMacSplit.provides(left), LocalPadRole.provides(.sidebar), LocalStatusBarCleared.provides(true), LocalSheetBarInset.provides(0)) {
                ColumnStack(root: sidebar)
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
    static let appear = AnimationSpec.spring(dampingRatio: 0.75, stiffness: 400, visibilityThreshold: 0.001)   // filmed beside SwiftUI: 3 % past, then back

    /// Above what it belongs to, or below where there is no room; the arrow's tip touches it.
    static func place(_ card: CGSize, at r: CGRect, window: CGSize, top: CGFloat) -> (x: CGFloat, y: CGFloat, below: Bool) {
        let above = r.minY - card.height, under = r.maxY
        let below = above < top && under + card.height <= window.height - edge
        let x = max(edge, min(r.midX - card.width / 2, window.width - edge - card.width))
        return (x, below ? under : max(top, above), below)
    }

    /// A card beside its anchor stands at least 20 from the window's side (measured).
    static let side: CGFloat = 20

    /// Which side of the card has the arrow, where the card with its arrow stands, and where along that side the tip is. Without an
    /// `edge` it is above or below as long as it can stand centred there; else to the right of the anchor, else to the left.
    static func placement(_ body: CGSize, at r: CGRect, window: CGSize, top: CGFloat, edge wanted: Edge?) -> (arrow: Edge, origin: CGPoint, tip: CGFloat) {
        let tall = CGSize(width: body.width, height: body.height + arrow), wide = CGSize(width: body.width + arrow, height: body.height)
        func beside(_ e: Edge) -> (arrow: Edge, origin: CGPoint, tip: CGFloat) {
            let y = max(top, min(r.midY - body.height / 2, window.height - edge - body.height))
            return (e, CGPoint(x: e == .leading ? r.maxX : r.minX - wide.width, y: y), r.midY - y)
        }
        func over(_ below: Bool) -> (arrow: Edge, origin: CGPoint, tip: CGFloat) {
            let at = place(tall, at: r, window: window, top: top)
            return (below ? .top : .bottom, CGPoint(x: at.x, y: below ? r.maxY : max(top, r.minY - tall.height)), r.midX - at.x)
        }
        switch wanted {
        case .leading: return beside(.leading)
        case .trailing: return beside(.trailing)
        case .top: return over(true)
        case .bottom: return over(false)
        case nil:
            let centred = r.midX - body.width / 2 >= edge && r.midX + body.width / 2 <= window.width - edge
            let fits = r.minY - tall.height >= top || r.maxY + tall.height <= window.height - edge
            if !(centred && fits), r.midY - body.height / 2 >= top, r.midY + body.height / 2 <= window.height - edge {
                if r.maxX + wide.width <= window.width - side { return beside(.leading) }
                if r.minX - wide.width >= side { return beside(.trailing) }
            }
            return over(place(tall, at: r, window: window, top: top).below)
        }
    }
}

/// SwiftUI's `Edge`.
public enum Edge: Equatable { case top, leading, bottom, trailing }

/// A glass card with an arrow that grows out of the arrow's tip.
func PadPopover(isPresented b: Binding<Bool>, maxWidth: CGFloat, arrowEdge: Edge?, background: Color?, modifier: Modifier, file: StaticString, line: UInt, column: UInt,
                anchor: @escaping () -> Void, content: @escaping () -> Void) {
    let presence = rememberPresence(b.wrappedValue, enter: PadPopoverLook.appear, exit: Pad.spring, file: file, line: line, column: column)
    let node = remember(file: file, line: line, column: column) { NodeAnchor() }
    let rtl = LocalLayoutDirection.current == .rtl
    let place = remember(file: file, line: line, column: column) { Ref((tip: CGFloat(0), arrow: Edge.bottom, size: CGSize.zero, origin: CGPoint.zero)) }
    let dark = LocalColorScheme.current.isDark, h = PadPopoverLook.arrow, top = WindowInsets.systemBars.top
    Box(modifier, propagateMinConstraints: true) {
        // The anchor is what `anchor` draws: padding and the like on the popover's own modifier are not part of it.
        Box(Modifier.empty.then(NodeAnchor.Element(anchor: node)), propagateMinConstraints: true) { anchor() }
        guard presence.isComposed else { return }
        FullWindowOverlay(onDismissRequest: { b.wrappedValue = false }, file: file, line: line, column: column) {
            Box(Modifier.fillMaxSize().then(b.wrappedValue ? Modifier.empty.onTap { _ in b.wrappedValue = false } : .empty).layout { measurable, constraints in
                let p = measurable.measure(Constraints(minW: 0, maxW: constraints.maxW, minH: 0, maxH: constraints.maxH))
                return SwiftMultiplatform.layout(constraints.maxW, constraints.maxH) { _ in p.place(x: place.value.origin.x, y: place.value.origin.y) }
            }) {
                Box(Modifier.graphicsLayer {
                    $0.alpha = min(1, presence.value); $0.compositingStrategy = .modulateAlpha   // a layer of its own would cut the shadow to a rectangle
                    let v = place.value
                    guard !CupertinoMotion.reduceMotion, v.size.width > 0, v.size.height > 0 else { return }
                    let x = v.tip / v.size.width, y = v.tip / v.size.height
                    $0.transformOrigin = switch v.arrow {
                    case .top: TransformOrigin(x, 0)
                    case .bottom: TransformOrigin(x, 1)
                    case .leading: TransformOrigin(0, y)
                    case .trailing: TransformOrigin(1, y)
                    }
                    $0.scaleX = CGFloat(presence.value); $0.scaleY = CGFloat(presence.value)
                }.drawBehind { s in
                    let arrow = place.value.arrow
                    let body = CGRect(x: arrow == .leading ? h : 0, y: arrow == .top ? h : 0, width: s.size.width - (arrow == .leading || arrow == .trailing ? h : 0),
                                      height: s.size.height - (arrow == .top || arrow == .bottom ? h : 0))
                    var g = Pad.panel(body.size, radius: PadPopoverLook.radius, dark: dark)
                    g.tint = background?.copy(alpha: 0) ?? (dark ? Color(0.098, 0.102, 0.098, 0.86) : Color(0.955, 0.955, 0.952, 0.86))
                    g.shadow = 0.17; g.shadowRadius = 45; g.shadowOffset = 6
                    s.drawGlass(g, topLeft: body.origin, size: body.size)
                    if let background { s.drawContinuousRect(background, topLeft: body.origin, size: body.size, radii: g.radii) }
                    s.drawPath(popoverArrow(tip: place.value.tip, size: s.size, edge: arrow, height: h, radius: PadPopoverLook.radius),
                               color: background ?? (dark ? Color(25 / 255, 26 / 255, 25 / 255) : Color(244 / 255, 244 / 255, 243 / 255)))
                }
                // Room for the arrow on the side the anchor is on.
                .layout { measurable, constraints in
                    let r = node.frame ?? .zero, window = CGSize(width: constraints.maxW, height: constraints.maxH), edge = PadPopoverLook.edge
                    var room = window.width - 2 * edge
                    // Leading and trailing are of the reading direction; the card is placed by screen sides.
                    let arrowEdge: Edge? = !rtl ? arrowEdge : arrowEdge == .leading ? .trailing : arrowEdge == .trailing ? .leading : arrowEdge
                    if arrowEdge == .leading { room = window.width - PadPopoverLook.side - r.maxX - h }
                    if arrowEdge == .trailing { room = r.minX - PadPopoverLook.side - h }
                    let p = measurable.measure(Constraints(minW: 0, maxW: min(maxWidth, max(0, room)), minH: 0, maxH: max(0, window.height - top - edge - h)))
                    let at = PadPopoverLook.placement(CGSize(width: p.width, height: p.height), at: r, window: window, top: top, edge: arrowEdge)
                    let across = at.arrow == .leading || at.arrow == .trailing
                    let size = CGSize(width: p.width + (across ? h : 0), height: p.height + (across ? 0 : h))
                    place.value = (at.tip, at.arrow, size, at.origin)
                    return SwiftMultiplatform.layout(size.width, size.height) { _ in p.place(x: at.arrow == .leading ? h : 0, y: at.arrow == .top ? h : 0) }
                }
                .onTap { _ in }.semantics { $0.paneTitle = "Popover" }) {
                    ElevatedSurface {
                        CompositionLocalProvider(LocalDismiss.provides(rememberDismissAction { b.wrappedValue = false }), content: content)
                    }
                }
            }
        }
    }
}

private func popoverArrow(tip: CGFloat, size: CGSize, edge: Edge, height h: CGFloat, radius r: CGFloat) -> Path {
    let across = edge == .leading || edge == .trailing, far = edge == .bottom || edge == .trailing
    let length = across ? size.height : size.width, depth = across ? size.width : size.height
    // Drawn pointing away from the card along `b`, then turned to its side. On a short side the corners leave less than the radius.
    let half: CGFloat = 16, inset = min(r, length / 2 - half), x = max(inset + half, min(tip, length - inset - half))
    let base = far ? depth - h : h, end = far ? depth : 0
    let p = Path(), up: CGFloat = far ? 1 : -1
    func pt(_ a: CGFloat, _ b: CGFloat) -> (CGFloat, CGFloat) { across ? (b, a) : (a, b) }
    func move(_ a: CGFloat, _ b: CGFloat) { let q = pt(a, b); p.moveTo(q.0, q.1) }
    func line(_ a: CGFloat, _ b: CGFloat) { let q = pt(a, b); p.lineTo(q.0, q.1) }
    func cubic(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat), _ c: (CGFloat, CGFloat)) {
        let u = pt(a.0, a.1), v = pt(b.0, b.1), w = pt(c.0, c.1)
        p.cubicTo(u.0, u.1, v.0, v.1, w.0, w.1)
    }
    move(x - half, base - 0.5 * up)
    cubic((x - half + 4, base), (x - half + 5, base + up), (x - 9.5, base + 3 * up))
    line(x - 2.5, end - 1.5 * up)
    cubic((x - 1, end), (x + 1, end), (x + 2.5, end - 1.5 * up))
    line(x + 9.5, base + 3 * up)
    cubic((x + half - 5, base + up), (x + half - 4, base), (x + half, base - 0.5 * up))
    p.close()
    return p
}
#endif
