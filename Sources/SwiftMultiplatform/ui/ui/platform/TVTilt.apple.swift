#if canImport(UIKit)
import UIKit

extension TV {
    /// Where the finger rests on the remote, -1…1 from the middle: what has the focus leans after it.
    package static let tilt = mutableStateOf(CGPoint.zero)
}

#if os(tvOS)
/// Where the finger is on the remote, beside the swipes that move the focus.
package final class TVTilt: NSObject, UIGestureRecognizerDelegate {
    static func add(to view: UIView) -> TVTilt {
        let t = TVTilt(), g = UIPanGestureRecognizer(target: t, action: #selector(moved(_:)))
        g.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirect.rawValue)]
        g.cancelsTouchesInView = false; g.delegate = t
        view.addGestureRecognizer(g)
        return t
    }
    @objc private func moved(_ g: UIPanGestureRecognizer) {
        guard !UIAccessibility.isReduceMotionEnabled, let v = g.view, g.state == .began || g.state == .changed else { return settle() }
        way?.cancel()
        let d = g.translation(in: v)
        TV.tilt.value = Self.lean(d, in: v.bounds.size)
    }
    /// A half of the screen's way is the whole lean.
    package static func lean(_ d: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: max(-1, min(1, 2 * d.x / max(1, size.width))), y: max(-1, min(1, 2 * d.y / max(1, size.height))))
    }
    private var way: Task<Void, Never>?
    private func settle() {
        way?.cancel()
        way = Task { @MainActor in
            while !Task.isCancelled, abs(TV.tilt.value.x) + abs(TV.tilt.value.y) > 0.01 {
                TV.tilt.value = CGPoint(x: TV.tilt.value.x * 0.8, y: TV.tilt.value.y * 0.8)
                try? await Task.sleep(nanoseconds: 16_000_000)
            }
            if !Task.isCancelled { TV.tilt.value = .zero }
        }
    }
    package func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}
#endif
#endif
