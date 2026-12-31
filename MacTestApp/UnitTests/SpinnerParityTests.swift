import XCTest
import UIKit
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformLab

/// The drawn spinner (`SpinnerNode`, used for pull progress and stepped hosts) against the real
/// UIActivityIndicatorView: size, spoke opacities, pixels and timing.
@MainActor
final class SpinnerParityTests: XCTestCase {
    /// Points square that both are captured in; the indicator's view sits at (4, 4).
    private let canvas: CGFloat = 45, inset: CGFloat = 4
    private var window: UIWindow!
    /// Pixels per point: 3 on an iPhone, 2 on an iPad.
    private let scale = UIScreen.main.scale
    private var px: Int { Int(scale) }

    override func setUpWithError() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("compares pixels with UIKit's: run it on an iPhone or iPad simulator")
        #else
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        #endif
    }
    override func tearDown() { window?.isHidden = true; window = nil }

    // MARK: - Pixels

    private struct Bitmap {
        var data: [UInt8]; let w: Int, h: Int
        init(_ cg: CGImage, over gray: CGFloat? = nil) {
            w = cg.width; h = cg.height
            data = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
            let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            if let gray { ctx.setFillColor(red: gray, green: gray, blue: gray, alpha: 1); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h)) }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        func rgb(_ x: Int, _ y: Int) -> [Int] { (0..<3).map { Int(data[(y * w + x) * 4 + $0]) } }
    }

    /// The box of pixels that differ from the background, in points. The canvas's last point is left out: the
    /// stepped host draws one stray pixel in its corner on black, with or without a spinner.
    private func inkBox(_ b: Bitmap) -> CGRect {
        let bg = b.rgb(0, 0)
        var x0 = b.w, x1 = 0, y0 = b.h, y1 = 0
        for y in 0..<b.h - px { for x in 0..<b.w - px where abs(b.rgb(x, y)[1] - bg[1]) > 8 {
            x0 = min(x0, x); x1 = max(x1, x + 1); y0 = min(y0, y); y1 = max(y1, y + 1)
        } }
        return CGRect(x: CGFloat(x0) / scale, y: CGFloat(y0) / scale, width: CGFloat(x1 - x0) / scale, height: CGFloat(y1 - y0) / scale)
    }

    /// Contrast of each spoke (clockwise from 12 o'clock) relative to the strongest, sampled mid-spoke.
    private func spokes(_ b: Bitmap, large: Bool) -> [CGFloat] {
        let c = (inset + (large ? 17.5 : 10)) * scale, r: CGFloat = (large ? 11.5 : 20.0 / 3) * scale
        let bg = b.rgb(0, 0)[1]
        let v = (0..<8).map { i -> CGFloat in
            let a = CGFloat(i) * .pi / 4 - .pi / 2
            return CGFloat(abs(b.rgb(Int(c + cos(a) * r), Int(c + sin(a) * r))[1] - bg))
        }
        return v.map { $0 / max(1, v.max()!) }
    }

    private func fromBrightest(_ v: [CGFloat]) -> [CGFloat] {
        let i = v.indices.max { v[$0] < v[$1] }!
        return Array(v[i...] + v[..<i])
    }

    // MARK: - Native and ours

    private func indicator(_ large: Bool, dark: Bool) -> UIActivityIndicatorView {
        let v = UIActivityIndicatorView(style: large ? .large : .medium)
        v.overrideUserInterfaceStyle = dark ? .dark : .light
        v.hidesWhenStopped = false
        v.frame.origin = CGPoint(x: inset, y: inset)
        return v
    }

    /// The stopped native view (its first frame), as on screen.
    private func native(_ large: Bool, dark: Bool) -> Bitmap {
        let host = UIView(frame: CGRect(x: 40, y: 100, width: canvas, height: canvas))
        host.backgroundColor = dark ? .black : .white
        host.addSubview(indicator(large, dark: dark))
        window.rootViewController!.view.addSubview(host)
        defer { host.removeFromSuperview() }
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        let f = UIGraphicsImageRendererFormat(); f.scale = scale; f.preferredRange = .standard
        return Bitmap(UIGraphicsImageRenderer(bounds: host.bounds, format: f).image { _ in
            host.drawHierarchy(in: host.bounds, afterScreenUpdates: true)
        }.cgImage!)
    }

    /// The running native view's animation: its frames and the time of one turn.
    private func nativeAnimation(_ large: Bool, dark: Bool) throws -> (frames: [CGImage], duration: Double, discrete: Bool) {
        let v = indicator(large, dark: dark)
        window.rootViewController!.view.addSubview(v)
        defer { v.removeFromSuperview() }
        v.startAnimating()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        let a = try XCTUnwrap(v.layer.sublayers?.compactMap { $0.animation(forKey: "contents") as? CAKeyframeAnimation }.first)
        return (try XCTUnwrap(a.values).map { $0 as! CGImage }, a.duration / Double(a.speed), a.calculationMode == .discrete)
    }

    /// Runs `body` with the drawn spinner; `capture` returns it as it is at the virtual clock's time.
    private func ours(_ large: Bool, dark: Bool, _ body: (ComposeUiTest, _ capture: () throws -> Bitmap) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: canvas, height: canvas)) { t in
            t.mainClock.autoAdvance = false
            // Added after setContent: the host is only marked as stepped once its first composition has run.
            let shown = mutableStateOf(false)
            try t.setContent {
                var cfg = LocalConfiguration.current
                cfg.isNightMode = dark
                CompositionLocalProvider(LocalConfiguration.provides(cfg)) {
                    Box(Modifier.testTag("host").fillMaxSize().background(dark ? Color(0, 0, 0) : Color(1, 1, 1))) {
                        if shown.value { ActivityIndicator(Modifier.offset(x: self.inset, y: self.inset), style: large ? .large : .medium) }
                    }
                }
            }
            shown.value = true
            try t.waitForIdle()
            // This spinner is drawn for tests only and asks for no frames of its own: drawn again for each picture.
            try body(t) { Bitmap(try XCTUnwrap(t.view?.captureImage(redrawAll: true))) }
        }
    }

    // MARK: - Tests

    func testStillSpinnerMatchesNative() throws {
        for large in [false, true] {
            for dark in [true, false] {
                let id = "\(large ? "large" : "medium") \(dark ? "dark" : "light")"
                let n = native(large, dark: dark)
                try ours(large, dark: dark) { _, capture in
                    let o = try capture()
                    XCTAssertEqual(o.w, n.w)
                    let a = inkBox(o), b = inkBox(n)
                    for (side, d) in [("left", a.minX - b.minX), ("top", a.minY - b.minY), ("right", a.maxX - b.maxX), ("bottom", a.maxY - b.maxY)] {
                        XCTAssertLessThanOrEqual(abs(d), 1 / scale + 0.01, "\(id) ink \(side): ours \(a), native \(b)")
                    }
                    let so = spokes(o, large: large), sn = spokes(n, large: large)
                    var worst: CGFloat = 0
                    for (x, y) in zip(fromBrightest(so), fromBrightest(sn)) { worst = max(worst, abs(x - y)) }
                    XCTAssertLessThanOrEqual(worst, 0.06, "\(id) spokes: ours \(so), native \(sn)")
                    XCTAssertEqual(so.firstIndex(of: 1), sn.firstIndex(of: 1), "\(id) brightest spoke when still")
                    var sum = 0, count = 0
                    let from = Int(inset) * px, to = from + (large ? 37 : 20) * px
                    for y in from..<to { for x in from..<to { for (p, q) in zip(o.rgb(x, y), n.rgb(x, y)) { sum += abs(p - q); count += 1 } } }
                    let mean = Double(sum) / Double(count)
                    XCTAssertLessThan(mean, 4, "\(id) mean difference")
                    let bright = (o.data.indices.filter { $0 % 4 == 1 }.map { Int(o.data[$0]) }, n.data.indices.filter { $0 % 4 == 1 }.map { Int(n.data[$0]) })
                    print("SPINNER \(id) ink ours \(a) native \(b) spoke error \(worst) mean diff \(mean) extreme ours \(dark ? bright.0.max()! : bright.0.min()!) native \(dark ? bright.1.max()! : bright.1.min()!)")
                }
            }
        }
    }

    /// Every one of the native animation's frames, at its own time on our clock.
    func testEveryFrameMatchesNative() throws {
        for large in [false, true] {
            let anim = try nativeAnimation(large, dark: true)
            XCTAssertTrue(anim.discrete, "native steps without blending")
            XCTAssertEqual(anim.frames.count, 16)
            let frame = anim.duration / Double(anim.frames.count)
            try ours(large, dark: true) { t, capture in
                var worst: CGFloat = 0
                for k in anim.frames.indices {
                    // The middle of frame k, a few turns in.
                    let at = Int64(((3 * anim.duration + (Double(k) + 0.5) * frame) * 1000).rounded())
                    t.mainClock.advanceTimeBy(at - 1000 - t.mainClock.currentTime, ignoreFrameDuration: true)      // `at`: on the frame clock, which starts a second in
                    let image = anim.frames[k]
                    // The keyframe is the view's content alone: put it where the view is, on black.
                    let side = Int(canvas) * px
                    let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                    ctx.draw(image, in: CGRect(x: Int(inset) * px, y: side - Int(inset) * px - image.height, width: image.width, height: image.height))
                    let so = spokes(try capture(), large: large), sn = spokes(Bitmap(ctx.makeImage()!, over: 0), large: large)
                    for (x, y) in zip(so, sn) { worst = max(worst, abs(x - y)) }
                }
                XCTAssertLessThanOrEqual(worst, 0.06, "\(large ? "large" : "medium") frame spoke opacities")
                print("SPINNER \(large ? "large" : "medium") worst spoke error over 16 frames \(worst)")
            }
        }
    }

    func testTimePerTurnMatchesNative() throws {
        let native = try nativeAnimation(false, dark: true).duration
        try ours(false, dark: true) { t, capture in
            var last = try capture().data, changes: [Int64] = []
            while changes.count < 17 && t.mainClock.currentTime < 5_000 {
                t.mainClock.advanceTimeBy(2, ignoreFrameDuration: true)
                let now = try capture().data
                if now != last { changes.append(t.mainClock.currentTime); last = now }
            }
            guard changes.count == 17 else { return XCTFail("the drawn spinner changed \(changes.count) times in \(t.mainClock.currentTime) ms") }
            let turn = Double(changes.last! - changes.first!) / 1000      // 16 frame changes
            XCTAssertEqual(turn, native, accuracy: native * 0.02)
            print("SPINNER turn ours \(turn) s native \(native) s")
        }
    }
}
