import XCTest
import UIKit

/// Samples native motion frame by frame (presentation layers) where UIKit drives it outside Core Animation
/// (iOS 26: UIViewPropertyAnimator / update-cycle springs), and fits a spring (ζ, k with m = 1) to the step
/// response. Prints `NATIVE_FIT <name> zeta=… k=… response=… rms=… samples=…` and the raw series.
@MainActor
final class NativeMotionSampleTests: XCTestCase {
    private var window: UIWindow!
    override func setUp() {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        window.rootViewController = UIViewController()
        window.rootViewController!.view.backgroundColor = .systemBackground
        window.makeKeyAndVisible()
    }
    override func tearDown() { window.isHidden = true; window = nil }

    /// Samples `value` every display frame for `duration` after `start()`.
    func sample(_ duration: TimeInterval, start: () -> Void, value: @escaping () -> CGFloat) -> [(Double, Double)] {
        var out: [(Double, Double)] = []
        let t0 = CACurrentMediaTime()
        let v0 = value()
        start()
        out.append((0, Double(v0)))
        while CACurrentMediaTime() - t0 < duration {
            RunLoop.main.run(until: Date().addingTimeInterval(1.0 / 240))
            out.append((CACurrentMediaTime() - t0, Double(value())))
        }
        return out
    }

    /// Spring step response 0→1, x(0)=0, v(0)=0.
    static func spring(_ t: Double, zeta: Double, k: Double) -> Double {
        let w = sqrt(k)
        if zeta < 1 {
            let wd = w * sqrt(1 - zeta * zeta)
            return 1 - exp(-zeta * w * t) * (cos(wd * t) + zeta * w / wd * sin(wd * t))
        } else if zeta == 1 {
            return 1 - exp(-w * t) * (1 + w * t)
        } else {
            let s = sqrt(zeta * zeta - 1), r1 = -w * (zeta - s), r2 = -w * (zeta + s)
            let c2 = r1 / (r2 - r1), c1 = -1 - c2
            return 1 + c1 * exp(r1 * t) + c2 * exp(r2 * t)
        }
    }

    /// Normalizes the series to 0→1, finds the motion start, and grid-searches (ζ, k) (with a start offset).
    func fit(_ name: String, _ s: [(Double, Double)]) {
        XCTAssertTrue(s.count > 1 && s.allSatisfy { $0.1.isFinite }, "\(name): nothing sampled")
        guard let first = s.first?.1, let last = s.last?.1, abs(last - first) > 0.5 else {
            print("NATIVE_FIT \(name) no-motion first=\(s.first?.1 ?? 0) last=\(s.last?.1 ?? 0)"); return
        }
        let n = s.map { ($0.0, ($0.1 - first) / (last - first)) }
        guard let startIdx = n.firstIndex(where: { abs($0.1) > 0.002 }) else { return }
        let tStart = startIdx > 0 ? n[startIdx - 1].0 : 0
        let pts = n.filter { $0.0 >= tStart }.map { ($0.0 - tStart, $0.1) }
        var best = (zeta: 0.0, k: 0.0, off: 0.0, rms: Double.infinity)
        for zi in 0...140 {
            let zeta = zi <= 90 ? 0.4 + Double(zi) * 0.01 : 1.3 + Double(zi - 90) * 0.1
            var k = 40.0
            while k < 2500 {
                for oi in 0...4 {
                    let off = Double(oi) * 0.004
                    var e = 0.0
                    for (t, v) in pts { let d = Self.spring(max(0, t + off), zeta: zeta, k: k) - v; e += d * d }
                    let rms = sqrt(e / Double(pts.count))
                    if rms < best.rms { best = (zeta, k, off, rms) }
                }
                k *= 1.02
            }
        }
        let response = 2 * Double.pi / sqrt(best.k)
        let overshoot = (pts.map(\.1).max() ?? 1) - 1
        let settle = pts.last(where: { abs($0.1 - 1) > 0.01 })?.0 ?? 0
        print(String(format: "NATIVE_FIT %@ zeta=%.3f k=%.1f response=%.3f off=%.3f rms=%.4f overshoot=%.3f settle=%.3f samples=%d delta=%.1f",
                     name, best.zeta, best.k, response, best.off, best.rms, overshoot, settle, pts.count, last - first))
        // Candidates read from Core Animation elsewhere.
        for (cn, z, k) in [("curve7(m3,k1000,c500)", 4.5644, 333.333), ("critical341", 1.0, 341.02), ("alert522", 1.0, 522.35), ("detent333", 1.0, 333.33)] {
            var e = 0.0
            for (t, v) in pts { let d = Self.spring(t, zeta: z, k: k) - v; e += d * d }
            print(String(format: "NATIVE_CAND %@ %@ rms=%.4f", name, cn, sqrt(e / Double(pts.count))))
        }
        print("NATIVE_SERIES \(name) " + pts.prefix(80).map { String(format: "%.3f:%.3f", $0.0, $0.1) }.joined(separator: " "))
    }

    func tree(_ v: UIView, _ depth: Int = 0) {
        print("NATIVE_TREE " + String(repeating: "  ", count: depth) + "\(type(of: v)) \(v.frame) r=\(v.layer.cornerRadius) bg=\(v.backgroundColor.map { "\($0)" } ?? "-")")
        for s in v.subviews { tree(s, depth + 1) }
    }

    func testSwitchThumb() throws {
        let s = UISwitch(); s.frame.origin = CGPoint(x: 50, y: 200)
        window.rootViewController!.view.addSubview(s)
        window.layoutIfNeeded()
        tree(s)
        func all(_ v: UIView) -> [UIView] { [v] + v.subviews.flatMap(all) }
        guard let lens = all(s).first(where: { String(describing: type(of: $0)).contains("LiquidLens") }) else { throw XCTSkip("no private lens view on this system") }
        func midX() -> CGFloat { let l = lens.layer.presentation() ?? lens.layer; return l.convert(l.bounds, to: s.layer).midX }
        func width() -> CGFloat { (lens.layer.presentation() ?? lens.layer).bounds.width }
        print("NATIVE_INFO switch lens off midX=\(midX()) w=\(width())")
        var widths: [CGFloat] = []
        let on = sample(0.8, start: { s.setOn(true, animated: true) }) { widths.append(width()); return midX() }
        fit("switch.lens.on", on)
        print("NATIVE_INFO switch lens on midX=\(midX()) maxW=\(widths.max() ?? 0) minW=\(widths.min() ?? 0)")
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        fit("switch.lens.off", sample(0.8, start: { s.setOn(false, animated: true) }) { midX() })
        // Track colour on: the tinted layer.
        s.setOn(true, animated: false); s.layoutIfNeeded()
        tree(s)
    }

    func testNavigationPush() {
        let nav = UINavigationController(rootViewController: UIViewController())
        nav.viewControllers[0].view.backgroundColor = .systemBackground
        window.rootViewController = nav
        window.layoutIfNeeded()
        let next = UIViewController(); next.view.backgroundColor = .systemGray5
        let root = nav.viewControllers[0]
        var series: [(Double, Double)] = []
        series = sample(0.9, start: { nav.pushViewController(next, animated: true) }) {
            guard next.isViewLoaded, next.view.window != nil else { return 402 }
            return (next.view.layer.presentation() ?? next.view.layer).convert(next.view.bounds, to: self.window.layer).minX
        }
        fit("nav.push.incoming", series.map { ($0.0, $0.1) })
        _ = root
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        let pop = sample(0.9, start: { nav.popViewController(animated: true) }) {
            guard let p = next.view.layer.presentation() else { return 0 }
            return p.convert(p.bounds, to: self.window.layer).minX
        }
        fit("nav.pop.outgoing", pop)
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        // Parallax of the root view during push.
        let next2 = UIViewController(); next2.view.backgroundColor = .systemGray5
        var wrappers: [CALayer] = []
        var l: CALayer? = root.view.layer
        while let x = l, x !== window.layer { wrappers.append(x); l = x.superlayer }
        var traces = [[CGFloat]](repeating: [], count: wrappers.count)
        let par = sample(0.9, start: { nav.pushViewController(next2, animated: true) }) {
            for (i, w) in wrappers.enumerated() { let p = w.presentation() ?? w; traces[i].append(p.convert(p.bounds, to: self.window.layer).minX) }
            let p = root.view.layer.presentation() ?? root.view.layer
            return p.convert(p.bounds, to: self.window.layer).minX
        }
        for (i, t) in traces.enumerated() { print("NATIVE_INFO nav.push.outgoing layer\(i) min=\(t.min() ?? 0) max=\(t.max() ?? 0) last=\(t.last ?? 0)") }
        fit("nav.push.outgoing", par)
        print("NATIVE_INFO nav.push.outgoing final minX=\(par.last?.1 ?? 0)")
    }

    func testSegmentedSelection() throws {
        let s = UISegmentedControl(items: ["One", "Two", "Three"]); s.selectedSegmentIndex = 0
        s.frame = CGRect(x: 20, y: 200, width: 300, height: 32)
        window.rootViewController!.view.addSubview(s)
        window.layoutIfNeeded()
        func all(_ v: UIView) -> [UIView] { [v] + v.subviews.flatMap(all) }
        guard let lens = all(s).first(where: { String(describing: type(of: $0)).contains("LiquidLens") }) else { throw XCTSkip("no private lens view on this system") }
        let series = sample(0.8, start: { s.selectedSegmentIndex = 2 }) {
            let l = lens.layer.presentation() ?? lens.layer; return l.convert(l.bounds, to: s.layer).midX
        }
        fit("segmented.lens", series)
    }

    func testSheetPresentAndAlertScale() {
        let sheet = UIViewController(); sheet.view.backgroundColor = .white
        sheet.sheetPresentationController?.detents = [.medium(), .large()]
        let series = sample(0.9, start: { self.window.rootViewController!.present(sheet, animated: true) }) {
            guard let p = sheet.view.layer.presentation(), sheet.view.window != nil else { return 874 }
            return p.convert(p.bounds, to: self.window.layer).minY
        }
        fit("sheet.present", series)
        print("NATIVE_INFO sheet medium minY=\(series.last?.1 ?? 0)")
        sheet.dismiss(animated: false)
    }
}
