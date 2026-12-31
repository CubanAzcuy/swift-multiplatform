#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformLab

/// Switching tabs in the real screens: what is on screen after every switch, and halfway through it, is what a drawing from
/// scratch shows. `MC_SHOTS=<folder>` keeps the pictures.
final class TabSwitchTests: XCTestCase {
    func testCupertinoPhone() throws { try drive(.cupertino, CGSize(width: 402, height: 874), ["Settings", "Controls", "Present", "More"], [1, 2, 3, 0, 2, 1, 3, 0]) }
    func testCupertinoPad() throws { try drive(.cupertino, CGSize(width: 820, height: 1180), ["Settings", "Controls", "Present", "More"], [1, 2, 3, 0, 2, 1, 3, 0]) }
    func testBarsPhone() throws { try drive(.bars, CGSize(width: 402, height: 874), ["Home", "Library", "Radio", "Search"], [1, 2, 0, 3, 0, 2, 1]) }
    func testBarsPad() throws { try drive(.bars, CGSize(width: 820, height: 1180), ["Home", "Library", "Radio", "Search"], [1, 2, 0, 3, 0, 2, 1]) }

    /// A recomposition that only changes what a modifier's closure captured lays out and draws again.
    func testClosuresWithNewCapturesAreUsed() throws {
        for kind in ["behind", "content", "cache", "layer", "offset", "layout"] {
            let state = mutableStateOf(0)
            try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
                try t.setContent {
                    let v = state.value, c = v == 0 ? Color(1, 0, 0) : Color(0, 0, 1), x: CGFloat = v == 0 ? 0 : 200
                    Box(Modifier.fillMaxSize().background(Color(0, 0, 1))) {
                        let m: Modifier = switch kind {
                        case "behind": Modifier.fillMaxSize().drawBehind { $0.drawRect(c, size: $0.size) }
                        case "content": Modifier.fillMaxSize().drawWithContent { $0.drawRect(c, size: $0.size); $0.drawContent() }
                        case "cache": Modifier.fillMaxSize().drawWithCache { s in s.onDrawBehind { $0.drawRect(c, size: $0.size) } }
                        case "layer": Modifier.graphicsLayer { $0.alpha = v == 0 ? 1 : 0 }.fillMaxSize().background(Color(1, 0, 0))
                        case "offset": Modifier.offset { CGPoint(x: x, y: 0) }.fillMaxSize().background(Color(1, 0, 0))
                        default: Modifier.layout { m, c in let p = m.measure(c); return layout(c.maxW, c.maxH) { _ in p.place(x: x, y: 0) } }.fillMaxSize().background(Color(1, 0, 0))
                        }
                        Box(m) {}
                    }
                }
                for v in [0, 1, 0, 1] {
                    state.value = v
                    try t.waitForIdle()
                    let px = try XCTUnwrap(small(try XCTUnwrap(t.view?.captureImage(redrawAll: false)))), at = middle(px)
                    XCTAssertGreaterThan(px[at + (v == 0 ? 0 : 2)], 200, "\(kind) after \(v)")
                }
            }
        }
    }
    private func middle(_ px: [UInt8]) -> Int { let side = Int(Double(px.count / 4).squareRoot()); return (side / 2 * side + side / 2) * 4 }

    /// Content that a `layout { }` or a `Layout` doesn't place isn't drawn and takes no touches (Compose).
    func testUnplacedContentIsHidden() throws {
        for child in [false, true] {
            let shown = mutableStateOf(1)
            var taps = [0, 0]
            try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
                func page(_ i: Int, _ m: Modifier) { Box(m.fillMaxSize().background(i == 0 ? Color(1, 0, 0) : Color(0, 0, 1)).clickable { taps[i] += 1 }) {} }
                try t.setContent {
                    if child {
                        Layout(content: { page(0, .empty); page(1, .empty) }) { _, ms, c in
                            let ps = ms.map { $0.measure(c) }
                            return layout(c.maxW, c.maxH) { _ in ps[shown.value].place(x: 0, y: 0) }
                        }
                    } else {
                        for i in 0..<2 {
                            let on = shown.value == i
                            page(i, Modifier.layout { m, c in
                                let p = m.measure(c)
                                return layout(c.maxW, c.maxH) { _ in if on { p.place(x: 0, y: 0) } }
                            })
                        }
                    }
                }
                for i in [1, 0, 1, 0] {
                    shown.value = i
                    try t.waitForIdle()
                    let px = try XCTUnwrap(small(try XCTUnwrap(t.view?.captureImage(redrawAll: false))))
                    let at = middle(px)
                    XCTAssertGreaterThan(px[at + (i == 0 ? 0 : 2)], 200, "child \(child): page \(i) is on screen")
                    let before = taps
                    try t.onRoot().performTouchInput { $0.click(CGPoint(x: 50, y: 50)) }
                    try t.waitForIdle()
                    XCTAssertEqual(taps[i], before[i] + 1); XCTAssertEqual(taps[1 - i], before[1 - i], "the hidden page got the tap")
                }
            }
        }
    }

    private func drive(_ screen: LabScreen, _ size: CGSize, _ tabs: [String], _ order: [Int]) throws {
        try runComposeUiTest(size: size) { t in
            let content = screen.content
            try t.setContent { content() }
            try t.waitForIdle()
            var bad: [String] = [], pages: [Int: [UInt8]] = [:]
            for (step, i) in order.enumerated() {
                // Scroll the page first: tabs are mostly switched from a page that moved.
                try t.onRoot().performTouchInput { $0.swipe(start: CGPoint(x: size.width / 2, y: size.height * 0.6), end: CGPoint(x: size.width / 2, y: size.height * 0.35), durationMillis: 150) }
                try t.waitForIdle()
                let label = hasContentDescription(tabs[i]).and(hasClickAction())
                if try !t.onAllNodes(hasText("Inline")).fetchSemanticsNodes().isEmpty {      // the bar is small: its round button brings it back
                    try t.onRoot().performTouchInput { $0.click(CGPoint(x: 52, y: size.height - 8 - 31)) }
                    try t.waitForIdle()
                }
                t.mainClock.autoAdvance = false
                try t.onAllNodes(label).onFirst().performClick()
                for frame in 0..<2 {
                    t.mainClock.advanceTimeBy(frame == 0 ? 16 : 112)
                    try check(t, "\(screen)-\(Int(size.width))-\(step)-\(tabs[i])-f\(frame)", &bad)
                }
                t.mainClock.autoAdvance = true
                try t.waitForIdle()
                XCTAssertTrue(try t.onAllNodes(label.and(isSelected())).fetchSemanticsNodes().count > 0 || tabs[i] == "Search", "step \(step): \(tabs[i]) is selected")
                try check(t, "\(screen)-\(Int(size.width))-\(step)-\(tabs[i])-end", &bad)
                let now = small(t.view!.captureImage(redrawAll: false)!)!, content = Array(now[..<(now.count * 3 / 4)])
                for (j, other) in pages where j != i {
                    let differ = zip(content, other).filter { abs(Int($0) - Int($1)) > 24 }.count
                    if differ < content.count / 500 { bad.append("step \(step): \(tabs[i]) is selected but \(tabs[j]) is shown") }
                }
                pages[i] = content
            }
            XCTAssertEqual(bad, [])
        }
    }

    private func check(_ t: ComposeUiTest, _ name: String, _ bad: inout [String]) throws {
        guard let v = t.view, let live = v.captureImage(redrawAll: false), let a = small(live) else { return XCTFail("no pixels") }
        guard let fresh = v.captureImage(redrawAll: true), let b = small(fresh) else { return XCTFail("no pixels") }
        // Without the scroll indicator at the right edge: it fades in real time, between the two pictures.
        let side: Int = live.width / 4
        var off = 0
        for i in 0..<min(a.count, b.count) where i / 4 % side < side - 6 {
            if abs(Int(a[i]) - Int(b[i])) > 24 { off += 1 }
        }
        if let dir = ProcessInfo.processInfo.environment["MC_SHOTS"] {
            try? UIImage(cgImage: live).pngData()?.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
            try? UIImage(cgImage: fresh).pngData()?.write(to: URL(fileURLWithPath: "\(dir)/\(name)-fresh.png"))
        }
        if off > a.count / 500 {
            let w = live.width / 4, at = zip(a, b).enumerated().filter { abs(Int($0.element.0) - Int($0.element.1)) > 24 }.map { $0.offset / 4 }
            let xs = at.map { $0 % w }, ys = at.map { $0 / w }, k = 4 / v.contentScaleFactor
            bad.append("\(name): \(off * 1000 / a.count)/1000 differ in x \(CGFloat(xs.min()!) * k)...\(CGFloat(xs.max()!) * k), y \(CGFloat(ys.min()!) * k)...\(CGFloat(ys.max()!) * k)")
        }
    }

    private func small(_ img: CGImage) -> [UInt8]? {
        let w = img.width / 4, h = img.height / 4
        var px = [UInt8](repeating: 0, count: w * h * 4)
        guard let c = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.interpolationQuality = .low
        c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        return px
    }
}
#endif
