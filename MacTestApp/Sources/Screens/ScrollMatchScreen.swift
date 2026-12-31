import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// Native-motion calibration: the same 100 × 60 pt list as a Compose verticalScroll, or (MC_NATIVE=1) as a
/// real UIScrollView. Both trace the visual offset per frame (overscroll included, UIKit's sign: negative =
/// pulled down past the top) so XCUITest can drive identical gestures and compare the curves.
enum ScrollTrace {
    static var source: (() -> CGFloat)?
    static var samples: [(CFTimeInterval, CGFloat)] = []
    private static var link: CADisplayLink?
    private final class Tick: NSObject { @objc func fire(_ l: CADisplayLink) { ScrollTrace.sample(l.timestamp) } }
    private static let tick = Tick()

    static func start() {
        guard link == nil, let secs = ProcessInfo.processInfo.environment["MC_TRACE_SECS"].flatMap(Double.init) else { return }
        let l = CADisplayLink(target: tick, selector: #selector(Tick.fire(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
        DispatchQueue.main.asyncAfter(deadline: .now() + secs) { dump() }
    }
    static func sample(_ t: CFTimeInterval) {
        guard let s = source else { return }
        samples.append((t, s()))
    }
    static func dump() {
        link?.invalidate(); link = nil
        let mode = ProcessInfo.processInfo.environment["MC_NATIVE"] != nil ? "native" : "compose"
        // Chunked: NSLog truncates long lines.
        var chunk: [String] = []
        for (t, y) in samples {
            chunk.append(String(format: "%.4f:%.2f", t, y))
            if chunk.count == 60 { NSLog("TRACE %@ %@", mode, chunk.joined(separator: " ")); chunk.removeAll() }
        }
        if !chunk.isEmpty { NSLog("TRACE %@ %@", mode, chunk.joined(separator: " ")) }
        NSLog("TRACE %@ END", mode)
    }
    /// `MC_LENGTH`: content height, points.
    static var rows: Int { ProcessInfo.processInfo.environment["MC_LENGTH"].flatMap(Int.init).map { $0 / 60 } ?? 100 }
    static var startOffset: CGFloat { ProcessInfo.processInfo.environment["MC_START"].flatMap(Double.init).map { CGFloat($0) } ?? 0 }
}

@Composable
func ScrollMatchScreen() {
    let scroll = rememberScrollState()
    SideEffect {
        ScrollTrace.source = { [weak scroll] in
            guard let scroll else { return 0 }
            return scroll.value - scroll.overscrollDisplacement
        }
        ScrollTrace.start()
    }
    LaunchedEffect("start") { _ in
        let s = ScrollTrace.startOffset
        if s > 0 { scroll.scrollTo(s) }
    }
    Column(Modifier.fillMaxSize().verticalScroll(scroll)) {
        for i in 0..<ScrollTrace.rows {
            Text("Row \(i)", modifier: Modifier.fillMaxWidth().height(60).padding(horizontal: 20, vertical: 18), size: 17)
        }
    }
}

/// The same list in UIKit.
final class NativeScrollMatchView: UIScrollView, UIScrollViewDelegate {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        alwaysBounceVertical = true
        contentInsetAdjustmentBehavior = .never      // the Compose column has no bottom inset either
        for i in 0..<ScrollTrace.rows {
            let l = UILabel(frame: CGRect(x: 20, y: CGFloat(i) * 60 + 18, width: 300, height: 24))
            l.text = "Row \(i)"; l.textColor = .white; l.font = .systemFont(ofSize: 17)
            l.accessibilityLabel = "Row \(i)"
            addSubview(l)
        }
        contentSize = CGSize(width: 1, height: CGFloat(ScrollTrace.rows) * 60)
        delegate = self
        panGestureRecognizer.addTarget(self, action: #selector(panned(_:)))
        ScrollTrace.source = { [weak self] in self?.contentOffset.y ?? 0 }
        ScrollTrace.start()
        let s = ScrollTrace.startOffset
        if s > 0 { DispatchQueue.main.async { self.contentOffset.y = s } }
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Calibration log: the pan's samples and UIKit's own release velocity / landing point.
    /// Gated by `MC_GESTURE_DEBUG=1` (ComposeView.gestureDebug) so normal runs stay quiet.
    @objc private func panned(_ g: UIPanGestureRecognizer) {
        guard ComposeView.gestureDebug else { return }
        NSLog("MCPAN native state=%d t=%.1f v=%.0f time=%.4f", g.state.rawValue, g.translation(in: self).y, g.velocity(in: self).y, CACurrentMediaTime())
    }
    func scrollViewWillEndDragging(_ s: UIScrollView, withVelocity v: CGPoint, targetContentOffset t: UnsafeMutablePointer<CGPoint>) {
        guard ComposeView.gestureDebug else { return }
        NSLog("MCPAN native release v=%.0f offset=%.1f target=%.1f time=%.4f", v.y * 1000, s.contentOffset.y, t.pointee.y, CACurrentMediaTime())
    }
}
