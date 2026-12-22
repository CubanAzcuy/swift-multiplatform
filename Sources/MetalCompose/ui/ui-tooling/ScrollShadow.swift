#if canImport(UIKit) && !os(tvOS)
import UIKit

/// Debug tool (`MC_SHADOW=1`): an invisible UIScrollView gets the same finger as our scrolling and moves along with it.
/// Each swipe is written to Documents/scroll-shadow.txt: every pan sample, both release speeds, and per frame how far
/// each has gone, so a difference between our throw and Apple's shows with a real finger.
@MainActor
final class ScrollShadow: NSObject, UIScrollViewDelegate {
    private let scroll = UIScrollView()
    private weak var host: UIView?
    private var link: CADisplayLink?
    private var began: CFTimeInterval = 0, ours0: CGFloat = 0, theirs0: CGFloat = 0, still = 0
    private var last: (ours: CGFloat, theirs: CGFloat) = (0, 0)
    private var lines: [String] = []
    private let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("scroll-shadow.txt")
    private(set) static var current: ScrollShadow?
    /// `MC_SHADOW=1`/`0`, else the app's `MC_SHADOW` user default (so it also records when opened from the home screen).
    static let isOn = ProcessInfo.processInfo.environment["MC_SHADOW"].map { $0 == "1" } ?? UserDefaults.standard.bool(forKey: "MC_SHADOW")

    init(host: UIView) {
        super.init()
        self.host = host
        scroll.frame = host.bounds
        scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scroll.contentSize = CGSize(width: 1, height: 2_000_000)
        scroll.contentOffset.y = 1_000_000
        scroll.alpha = 0
        scroll.isAccessibilityElement = false
        scroll.scrollsToTop = false
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.delegate = self
        host.insertSubview(scroll, at: 0)
        scroll.panGestureRecognizer.cancelsTouchesInView = false
        host.addGestureRecognizer(scroll.panGestureRecognizer)
        scroll.panGestureRecognizer.addTarget(self, action: #selector(panned(_:)))
        Self.current = self
        // Every page opens one: keep what is there until it gets long.
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? nil
        if (size ?? .max) > 2_000_000 { try? "".write(to: url, atomically: true, encoding: .utf8) }
    }
    func owns(_ g: UIGestureRecognizer) -> Bool { g === scroll.panGestureRecognizer }

    @objc private func panned(_ g: UIPanGestureRecognizer) {
        let now = CACurrentMediaTime()
        if g.state == .began {
            if link == nil {
                let l = CADisplayLink(target: self, selector: #selector(frame(_:)))
                l.add(to: .main, forMode: .common)
                link = l
            }
            began = now; still = 0
            ours0 = ScrollChain.traveled; theirs0 = scroll.contentOffset.y; last = (0, 0)
            lines.append(String(format: "SWIPE %.4f down %.4f", now, down))
        }
        lines.append(String(format: "P %.1f %d %.1f %.0f", (now - began) * 1000, g.state.rawValue, -g.translation(in: host).y, -g.velocity(in: host).y))
    }
    /// When the finger came down, and Apple's speed over the frame before.
    var down: CFTimeInterval = 0
    func released(_ v: CGFloat) { lines.append(String(format: "OURS %.1f %.0f", (CACurrentMediaTime() - began) * 1000, v)) }
    func note(_ s: String) { lines.append(String(format: "N %.1f ", (CACurrentMediaTime() - began) * 1000) + s) }
    func scrollViewWillEndDragging(_ s: UIScrollView, withVelocity v: CGPoint, targetContentOffset t: UnsafeMutablePointer<CGPoint>) {
        lines.append(String(format: "APPLE %.1f %.0f to %.1f", (CACurrentMediaTime() - began) * 1000, v.y * 1000, t.pointee.y - theirs0))
    }
    @objc private func frame(_ l: CADisplayLink) {
        let a = ScrollChain.traveled - ours0, b = scroll.contentOffset.y - theirs0
        lines.append(String(format: "F %.1f %.1f %.1f", (l.timestamp - began) * 1000, a, b))
        still = abs(a - last.ours) < 0.01 && abs(b - last.theirs) < 0.01 ? still + 1 : 0
        last = (a, b)
        guard still > 20, !scroll.isTracking else { return }
        link?.invalidate(); link = nil
        // Written while nothing moves, so it never costs a frame.
        lines.append("END")
        if let f = try? FileHandle(forWritingTo: url) { f.seekToEndOfFile(); f.write(Data((lines.joined(separator: "\n") + "\n").utf8)); try? f.close() }
        lines.removeAll()
        if abs(scroll.contentOffset.y - 1_000_000) > 500_000 { scroll.contentOffset.y = 1_000_000 }
    }
}
#endif
