#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// SwiftUI's zoom: a page that grows out of the cell that was tapped, and goes back into it. Measured on films of iOS 26.5.

/// SwiftUI's `NavigationTransition`. On a Mac and an Apple TV `.zoom` is the ordinary push.
public enum NavigationTransition: Hashable {
    case automatic
    /// Out of the element with `.matchedTransitionSource(id:in:)`.
    case zoom(sourceID: AnyHashable, in: AnyHashable)
    var key: GlassKey? { if case .zoom(let id, let n) = self { GlassKey(id: id, namespace: n) } else { nil } }
}

public extension Modifier {
    /// SwiftUI's `.matchedTransitionSource(id:in:)`: what a page with `transition: .zoom(sourceID:in:)` grows out of. `cornerRadius` is that
    /// of the element (SwiftUI's `configuration`'s `clipShape`).
    __consuming func matchedTransitionSource(id: AnyHashable, in namespace: AnyHashable, cornerRadius: CGFloat = 16,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        guard let nav = LocalNavigationController.current else { return self }
        let source = remember(file: file, line: line, column: column) { ZoomSource() }, key = GlassKey(id: id, namespace: namespace)
        source.radius = cornerRadius
        DisposableEffect(key, file: file, line: line, column: column) { [weak nav] in
            nav?.zoomSources[key] = source
            // Its page is on its way back: the cell has just been composed again.
            MainActor.assumeIsolated { if nav?.moving?.zoom == key { nav?.liftZoomSource() } }
            return { if nav?.zoomSources[key] === source { nav?.zoomSources[key] = nil }; if nav?.lifted === source { nav?.lifted = nil } }
        }
        return then(NodeAnchor.Element(anchor: source.anchor))
    }
}

final class ZoomSource {
    let anchor = NodeAnchor()
    var radius: CGFloat = 16
}

enum ZoomMotion {
    static let spec = AnimationSpec.spring(dampingRatio: 1, stiffness: 380, visibilityThreshold: 0.0005)
    /// The page underneath gets smaller and darker.
    static let shrink: CGFloat = 0.07, dim: CGFloat = 0.2
    /// Pulled further than this it goes back when let go.
    static let threshold: CGFloat = 150

    /// The page under the finger: it gets smaller by 0.66 of the way across the screen, around the point that is held.
    static func held(_ size: CGSize, pull: CGFloat, vertical: Bool, at finger: CGPoint) -> CGRect {
        let k = 1 - 0.66 * min(1, max(0, pull) / max(1, vertical ? size.height : size.width))
        return CGRect(x: finger.x * (1 - k) + (vertical ? 0 : pull), y: finger.y * (1 - k) + (vertical ? pull : 0), width: size.width * k, height: size.height * k)
    }
    /// The same between two fingers. `pull` is the way down that makes the page as small.
    static func pinched(_ size: CGSize, pull: CGFloat, at finger: CGPoint) -> CGRect {
        held(size, pull: pull, vertical: true, at: finger).offsetBy(dx: 0, dy: -pull)
    }
    static func pull(scale: CGFloat, height: CGFloat) -> CGFloat { (1 - max(0.34, min(1, scale))) / 0.66 * height }
    /// Its frame at `p`, 1 = there: the height keeps a little behind the width.
    static func frame(from cell: CGRect, to page: CGRect, _ p: CGFloat) -> CGRect {
        let f = max(0, p), g = pow(f, 1.4)
        return CGRect(x: cell.minX + (page.minX - cell.minX) * f, y: cell.minY + (page.minY - cell.minY) * g,
                      width: max(1, cell.width + (page.width - cell.width) * f), height: max(1, cell.height + (page.height - cell.height) * g))
    }
    static func pageAlpha(_ p: CGFloat) -> CGFloat { max(0, min(1, p / 0.45)) }
    static func cellAlpha(_ p: CGFloat) -> CGFloat { max(0, min(1, 1 - (p - 0.35) / 0.5)) }
}

extension NavigationController {
    private var full: CGRect { CGRect(x: 0, y: 0, width: width, height: height) }
    private var heldPage: CGRect {
        let pull = CGFloat(zoomPull.asState.value)
        guard zoomPinches else { return ZoomMotion.held(full.size, pull: pull, vertical: zoomVertical, at: zoomFinger) }
        // The point between the fingers stays between them; let go, it goes back with the size.
        let s = zoomShift.value, k = zoomReleased > 0 ? min(1, pull / zoomReleased) : 1
        return ZoomMotion.pinched(full.size, pull: pull, at: zoomFinger).offsetBy(dx: s.x * k, dy: s.y * k)
    }
    /// Where the moving page stands, in the stack. Read while drawing.
    var zoomFrame: CGRect {
        let p = CGFloat(progress.asState.value)
        guard p < 1 else { return heldPage }
        return ZoomMotion.frame(from: zoomCell, to: heldPage, p)
    }
    /// Without the cell (scrolled away, or gone) a small page in the middle.
    private var zoomCell: CGRect {
        if cellFrame == nil { cellFrame = measuredCell() }
        return cellFrame ?? CGRect(x: width * 0.35, y: height * 0.4, width: width * 0.3, height: height * 0.2)
    }
    var zoomRadius: CGFloat {
        let p = max(0, min(1, CGFloat(progress.asState.value)))
        return (lifted?.radius ?? 16) * (1 - p) + max(screenRadius, 10) * p
    }
    var zoomMoves: Bool { progress.asState.value < 1 || zoomPull.asState.value > 0 }

    /// The cell of the moving page is drawn over that page from now on.
    @MainActor func liftZoomSource() {
        dropZoomSource()
        guard let key = moving?.zoom, let source = zoomSources[key], let node = source.anchor.layoutNode else { cellFrame = nil; return }
        lifted = source
        node.isolate()
        node.sharedRender = .overlay(1)
        node.isolationLayer?.propsBlock = LambdaBox { [weak self, weak node] g in
            guard let self, let node, node.frame.width > 0 else { return }
            let to = self.zoomFrame, p = CGFloat(self.progress.asState.value), own = node.frame
            let k = to.width / own.width
            g.transformOrigin = TransformOrigin(0, 0)
            g.scaleX = k; g.scaleY = k
            g.translationX = to.minX + self.origin.x - own.minX; g.translationY = to.minY + self.origin.y - own.minY
            g.alpha = ZoomMotion.cellAlpha(p)
        }
        node.containingLayer?.markDirty()
    }
    /// The cell in the stack, as it stands when the page underneath has its own size again.
    private func measuredCell() -> CGRect? {
        guard let node = lifted?.anchor.layoutNode, node.frame.width > 0 else { return nil }
        var r = node.parent?.shownRect(node.frame) ?? node.frame
        if let page = (under ?? root)?.contentAnchor.layoutNode, page.frame.width > 0 {
            let shown = page.shownRect(page.frame), k = shown.width / page.frame.width
            r = CGRect(x: (r.minX - shown.minX) / k + page.frame.minX, y: (r.minY - shown.minY) / k + page.frame.minY, width: r.width / k, height: r.height / k)
        }
        return r.offsetBy(dx: -origin.x, dy: -origin.y)
    }

    @MainActor func dropZoomSource() {
        cellFrame = nil
        guard let node = lifted?.anchor.layoutNode else { lifted = nil; return }
        lifted = nil
        node.sharedRender = .normal
        node.isolationLayer?.propsBlock = nil
        node.isolationLayer?.props = GraphicsLayerScope()
        node.containingLayer?.markDirty()
    }

    /// The bars of the two pages are drawn over them, where they always are.
    @MainActor func liftBars() {
        let top = moving, below = under ?? root
        let nodes = [below, top].compactMap { $0?.barAnchor.layoutNode }
        guard nodes.count != liftedBars.count || !zip(nodes, liftedBars).allSatisfy({ $0 === $1 }) else { return }
        dropBars()
        liftedBars = nodes
        for node in nodes {
            let isTop = node === top?.barAnchor.layoutNode
            node.isolate()
            node.sharedRender = .overlay(1)
            node.isolationLayer?.propsBlock = LambdaBox { [weak self] g in
                guard let self else { return }
                let p = max(0, min(1, CGFloat(self.progress.asState.value)))
                g.alpha = isTop ? min(1, p / 0.45) : 1 - p
            }
            node.containingLayer?.markDirty()
        }
    }
    @MainActor func dropBars() {
        for node in liftedBars {
            node.sharedRender = .normal
            node.isolationLayer?.propsBlock = nil
            node.isolationLayer?.props = GraphicsLayerScope()
            node.containingLayer?.markDirty()
        }
        liftedBars = []
    }

    @MainActor func beginPinch(at p: CGPoint) -> Bool {
        guard beginDrag(.cover) else { return false }
        zoomPinches = true; zoomReleased = 0; zoomFinger = p; zoomShift.value = .zero
        return true
    }
    @MainActor func pinch(scale: CGFloat, at p: CGPoint) {
        guard dragging.value, zoomPinches else { return }
        zoomShift.value = CGPoint(x: p.x - zoomFinger.x, y: p.y - zoomFinger.y)
        zoomPull.snapTo(Float(ZoomMotion.pull(scale: scale, height: height)))
    }

    @MainActor func releaseZoom(velocity v: CGFloat?) {
        dragging.value = false
        zoomReleased = CGFloat(zoomPull.value)
        if let v, v > 300 || (CGFloat(zoomPull.value) > ZoomMotion.threshold && v > -300) { goBack() }
        else { _ = scope?.launch { [self] in await zoomPull.animateTo(0, animationSpec: ZoomMotion.spec) } }
    }
}
#endif
