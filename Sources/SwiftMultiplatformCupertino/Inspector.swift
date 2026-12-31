#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

/// SwiftUI's `.inspector(isPresented:content:)`: `content` with a panel at its trailing edge that takes room away from it. In a narrow
/// window the panel is a sheet. Put it into the page of a `NavigationStack`: the page's bar stays above both.
/// On a Mac its edge can be dragged, between `minWidth` and `maxWidth`.
public func Inspector(isPresented: some BindingConvertible<Bool>, width ideal: CGFloat = 280, minWidth: CGFloat = 200, maxWidth: CGFloat = 500, modifier: Modifier = .empty,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                      content: @escaping () -> Void, inspector: @escaping () -> Void) {
    let b = isPresented.binding, mac = Mac.isOn
    // Movable, so the page keeps its state when the window crosses between wide and narrow.
    let movable = remember(file: file, line: line, column: column) { movableContentOf { (page: () -> Void) in page() } }
    guard mac || Pad.isWide else {
        Box(modifier.fillMaxSize()) { movable(content) }
        return Sheet(isPresented: b, file: file, line: line, column: column, content: inspector)
    }
    let dark = LocalColorScheme.current.isDark, shown = b.wrappedValue, top = LocalNavigationPage.current?.barHeight.value ?? 0
    let p = animateValueAsState(Float(shown ? 1 : 0), converter: .float, animationSpec: CupertinoMotion.reduceMotion ? snap() : Pad.spring, file: file, line: line, column: column)
    let open = remember(file: file, line: line, column: column) { derivedStateOf { p.value > 0.001 } }
    if let page = LocalNavigationPage.current { DisposableEffect(page.id) { page.inspector.value = { CGFloat(p.value) }; return { page.inspector.value = nil } } }
    let own = remember(file: file, line: line, column: column) { mutableStateOf(Optional<CGFloat>.none) }, width = own.value ?? ideal
    let drag = rememberDraggableState(file: file, line: line, column: column) { d in own.value = min(maxWidth, max(minWidth, (own.value ?? ideal) - d)) }
    let safe = remember(file: file, line: line, column: column) { NodeAnchor() }
    let rtl = LocalLayoutDirection.current == .rtl      // the panel is then on the left: its edge, the line and the drag turn with it
    Box(modifier.fillMaxSize()) {
        Box(Modifier.fillMaxSize().layout { m, c in
            let w = max(0, c.maxW - width * CGFloat(p.value)), q = m.measure(Constraints(minW: w, maxW: w, minH: c.maxH, maxH: c.maxH))
            return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in q.placeRelative(x: 0, y: 0) }
        }) {
            // What `backgroundExtensionEffect` inside reaches out from, under the panel.
            CompositionLocalProvider(LocalSafeContainer.provides(safe)) { Box(Modifier.fillMaxSize().then(NodeAnchor.Element(anchor: safe))) { movable(content) } }
        }
        if shown || open.value {
            // Behind the bar too, up to the window's edge.
            Box(Modifier.fillMaxSize().layout { m, c in
                let q = m.measure(.fixed(width: width, height: c.maxH + top))
                return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in q.placeRelative(x: c.maxW - width * CGFloat(p.value), y: -top) }
            }.drawBehind { s in
                if mac {
                    s.drawRect(Mac.ground(dark))
                    s.drawRect(Mac.ink(dark, 0.1), topLeft: CGPoint(x: rtl ? s.size.width - 1 : 0, y: 0), size: CGSize(width: 1, height: s.size.height))
                } else {
                    var g = Pad.panel(s.size, radius: 0, dark: dark)
                    g.shadow = 0
                    s.drawGlass(g)
                    s.drawRect(dark ? Color(1, 1, 1, 0.16) : Color(0, 0, 0, 0.085), topLeft: CGPoint(x: rtl ? s.size.width : -1, y: 0), size: CGSize(width: 1, height: s.size.height))
                }
            }.padding(top: top).semantics { $0.paneTitle = "Inspector"; if !shown { $0.hideFromAccessibility() } }) {
                // Its list is not the page's: it neither moves the title nor colors the page.
                CompositionLocalProvider(LocalPadRole.provides(mac ? nil : .inspector), LocalNavigationPage.provides(nil), LocalHostedPage.provides(nil), content: inspector)
                if mac { Box(Modifier.width(8).fillMaxHeight().draggable(drag, orientation: .horizontal, startDragImmediately: true, reverseDirection: rtl)) {} }
            }
        }
    }
}
#endif
