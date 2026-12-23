#if canImport(UIKit)
import UIKit

// Lists scroll under the navigation bar, as UIKit's do with `contentInsetAdjustmentBehavior`: the viewport reaches up
// behind the bar and the content starts below it. Other content is laid out in the free area under the bar.

/// Heights the scroll indicator's track leaves free at the start and end of a scroll container.
let LocalScrollIndicatorInsets = compositionLocalOf { EdgeInsets() }

/// The live position of an element, read outside composition.
final class NodeAnchor {
    final class Node: ModifierNode {}
    fileprivate weak var node: Node?
    /// Its bounds in the root.
    var frame: CGRect? { node?.coordinates?.boundsInRoot }
    var layoutNode: LayoutNode? { node?.owner }
    struct Element: ModifierNodeElement {
        let anchor: NodeAnchor
        static func == (a: Self, b: Self) -> Bool { a.anchor === b.anchor }
        func create() -> Node { let n = Node(); anchor.node = n; return n }
        func update(_ node: Node) { anchor.node = node }
    }
}

private final class ListPositionNode: ModifierNode, GlobalPositionAwareModifierNode {
    struct Element: ModifierNodeElement {
        let page: NavigationPage, atTop: MutableState<Bool>
        static func == (a: Self, b: Self) -> Bool { a.page === b.page && a.atTop === b.atTop }
        func create() -> ListPositionNode { ListPositionNode(self) }
        func update(_ node: ListPositionNode) { node.element = self }
    }
    var element: Element
    init(_ e: Element) { element = e }
    func onGloballyPositioned(_ c: LayoutCoordinates) {
        // The page's frame includes the padding under the bar.
        guard let page = element.page.contentAnchor.frame else { return }
        let on = abs(page.minY + element.page.barHeight.value - c.positionInRoot.y) < 1 && abs(page.minX - c.positionInRoot.x) < 1
        if on != element.atTop.value { element.atTop.value = on }
    }
}

/// Whether an ancestor already keeps its content clear of the status bar (a page, a sheet).
let LocalStatusBarCleared = staticCompositionLocalOf { false }
/// The background of the page shown in a tab, for the fade behind the tab bar.
let LocalTabPageBackground = staticCompositionLocalOf { Optional<MutableState<Color?>>.none }

extension DrawScope {
    /// SwiftUI's `.hard` edge (iOS 26.5): 90 % of the background over blurred content, ending sharply.
    func drawHardScrollEdge(_ background: Color, rect: CGRect, dark: Bool, alpha: CGFloat) {
        guard rect.height > 0, alpha > 0.001 else { return }
        if LiquidGlass.reduced.value { return drawRect(background.copy(alpha: background.alpha * Float(alpha)), topLeft: rect.origin, size: rect.size) }
        drawGlass(GlassSpec(rect: .zero, radii: SIMD4(repeating: 0), cornerStyle: 0, blur: 8, refraction: 0, bezel: 1,
                            tint: background.copy(alpha: 0.9), saturation: 1, highlight: 0, dispersion: 0, dark: dark, alpha: Float(alpha)),
                  topLeft: rect.origin, size: rect.size)
    }

    /// iOS 26's soft scroll edge: content fades into the page's background and blurs a little toward the edge. The fade
    /// runs from `solid` (still at full strength) to the far end of `rect` (SwiftUI, iOS 26.5: 85 %, a smoothstep).
    func drawScrollEdge(_ background: Color, rect: CGRect, solid: CGFloat, top: Bool, dark: Bool, alpha: CGFloat) {
        guard rect.height > 0, alpha > 0.001 else { return }
        if LiquidGlass.reduced.value {                         // Reduce Transparency: no fade, the content ends at the bar
            let h = max(0, rect.height - (top ? 24 : 35))      // the fade beyond the bar
            return drawRect(background.copy(alpha: background.alpha * Float(alpha)), topLeft: CGPoint(x: rect.minX, y: top ? rect.minY : rect.maxY - h),
                            size: CGSize(width: rect.width, height: h))
        }
        let start = Float(min(0.99, max(0, solid / rect.height)))
        drawGlass(GlassSpec(rect: .zero, radii: SIMD4(repeating: 0), cornerStyle: 0, blur: top ? 3 : 0, refraction: 0, bezel: 1,
                            tint: background.copy(alpha: 0.85), saturation: 1, highlight: 0, dispersion: 0, dark: dark,
                            alpha: Float(alpha), edgeFade: top ? 10 + start : -(10 + start)),
                  topLeft: rect.origin, size: rect.size)
    }
}

/// The frame of a list: `content(modifier, insets)` gets the modifier for the scroll container and the padding for its
/// content. At the top of a page the container covers the bar's area and moves up with the collapsing large title.
func ScrollUnderBar(_ modifier: Modifier, position: @escaping () -> CGFloat, file: StaticString, line: UInt, column: UInt,
                    _ content: (Modifier, EdgeInsets) -> Void) {
    let page = LocalNavigationPage.current
    let bottom = 34 + LocalBottomBarInset.current + (page.map { $0.searchDocked ? 56 : $0.bottomToolbarHeight.value + $0.safeBottomHeight.value } ?? 0)
    guard let page else { return content(modifier.fillMaxSize(), EdgeInsets(bottom: bottom)) }
    let atTop = remember(file: file, line: line, column: column) { mutableStateOf(true) }
    let on = atTop.value
    let top = on ? page.barHeight.value : 0, collapse = page.titleCollapse
    let title = on && page.titleCollapse.enabled ? LargeTitleConnection.height : 0
    // The bar's title and edge follow this list.
    let latest = rememberUpdatedState(position, file: file, line: line, column: column)
    if on {
        DisposableEffect(ObjectIdentifier(collapse), file: file, line: line, column: column) {
            let mine: () -> CGFloat = { latest.value() }
            collapse.position = mine
            return { collapse.position = nil }
        }
    }
    Box(modifier.fillMaxSize().then(ListPositionNode.Element(page: page, atTop: atTop)), file: file, line: line, column: column &+ 1) {
        CompositionLocalProvider(LocalScrollIndicatorInsets.provides(EdgeInsets(top: top, bottom: bottom - 34))) {
            content(Modifier.layout(file: file, line: line, column: column) { m, c in
                let p = m.measure(.fixed(width: c.maxW, height: c.maxH + top + title))
                return layout(c.maxW, c.maxH) { _ in p.place(x: 0, y: -top - (title > 0 ? collapse.value : 0)) }
            }, EdgeInsets(top: top, bottom: bottom))
        }
    }
}
#endif
