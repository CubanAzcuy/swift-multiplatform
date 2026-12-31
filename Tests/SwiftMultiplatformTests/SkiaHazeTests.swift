// SPDX-License-Identifier: Apache-2.0
// Blur and glass as the Skia player draws them: what lies behind is mixed where they are, and nowhere else.
#if os(Linux) && canImport(SwiftMultiplatformSkia)
import XCTest
import SwiftMultiplatformSkia
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformMaterial3
@testable import SwiftMultiplatformGlass

final class SkiaHazeTests: XCTestCase {
    /// Red on the left, blue on the right, and `effect` over the middle. Returns the pixels beside the seam.
    private func seam(_ effect: @escaping (HazeState) -> Modifier) -> (inside: UInt32, outside: UInt32) {
        MainActor.assumeIsolated {
            let host = SkiaHost(width: 200, height: 200, density: 1) {
                let state = rememberHazeState()
                Box(Modifier.empty.size(200, 200)) {
                    Row(Modifier.empty.fillMaxSize().hazeSource(state)) {
                        Box(Modifier.empty.size(100, 200).background(Color(0xFFFF0000))) {}
                        Box(Modifier.empty.size(100, 200).background(Color(0xFF0000FF))) {}
                    }
                    Box(Modifier.empty.align(.center).size(100, 100).then(effect(state))) {}
                }
            }
            defer { host.close() }
            host.advance(500)
            return (host.pixel(96, 100), host.pixel(96, 10))
        }
    }
    private func blue(_ argb: UInt32) -> Int { Int(argb & 255) }

    /// The same page in a window that grows, shrinks back, changes its density, and is laid out anew around the page (as
    /// when the list of pages moves beside it): the effect is there every time.
    private func afterResizes(_ effect: @escaping (HazeState) -> Modifier) {
        MainActor.assumeIsolated {
            let beside = mutableStateOf(false)
            let host = SkiaHost(width: 200, height: 200, density: 1) {
                let page = { () -> Void in
                    let state = rememberHazeState()
                    Box(Modifier.empty.fillMaxSize()) {
                        Row(Modifier.empty.fillMaxSize().hazeSource(state)) {
                            Box(Modifier.empty.weight(1).fillMaxHeight().background(Color(0xFFFF0000))) {}
                            Box(Modifier.empty.weight(1).fillMaxHeight().background(Color(0xFF0000FF))) {}
                        }
                        Box(Modifier.empty.align(.center).size(100, 100).then(effect(state))) {}
                    }
                }
                // As the test app's shell: the page moves from one layout to the other with all it remembers.
                let moved = remember { movableContentOf { page() } }
                if beside.value { Row(Modifier.empty.fillMaxSize()) { Box(Modifier.empty.size(40, 40)) {}; Box(Modifier.empty.weight(1)) { moved() } } } else { moved() }
            }
            defer { host.close() }
            /// Just left of the seam and above the middle, of a page that begins `left` dp in.
            @MainActor func inside(_ width: Double, _ height: Double, _ density: Double, left: Double = 0) -> UInt32 {
                host.pixel(Int((left + (width - left) / 2 - 4) * density), Int((height / 2 - 10) * density))
            }
            host.advance(500)
            let first = inside(200, 200, 1)
            XCTAssertNotEqual(first, 0xFFFF0000, "at first")
            for (width, height, density) in [(600.0, 400.0, 1.0), (200, 200, 1), (200, 200, 2), (400, 300, 2), (200, 200, 1)] {
                host.resize(width: width, height: height, density: density)
                host.advance(500)
                let now = inside(width, height, density)
                XCTAssertNotEqual(now, 0xFFFF0000, "nothing there at \(width) x \(height) @ \(density)")
                XCTAssertNotEqual(now, 0xFFFFFFFF, "empty at \(width) x \(height) @ \(density)")
            }
            XCTAssertEqual(inside(200, 200, 1), first, "back as it was")
            for value in [true, false] {
                beside.value = value
                Snapshot.sendApplyNotifications()
                host.advance(500)
                let now = inside(200, 200, 1, left: value ? 40 : 0)
                XCTAssertGreaterThan(self.blue(now), 40, "moved, beside: \(value), \(String(now, radix: 16))")
                XCTAssertLessThan(self.blue(now), 215, "moved, beside: \(value), \(String(now, radix: 16))")
            }
        }
    }
    func testBlurOutlivesResizes() {
        afterResizes { Modifier.empty.hazeBlur($0, style: HazeBlurStyle { $0.blurRadius(20); $0.noiseFactor(0) }) }
    }
    func testGlassOutlivesResizes() { afterResizes { Modifier.empty.hazeGlass($0) } }
    func testBlurMixesWhatLiesBehind() {
        let p = seam { Modifier.empty.hazeBlur($0, style: HazeBlurStyle { $0.blurRadius(20); $0.noiseFactor(0) }) }
        XCTAssertEqual(p.outside, 0xFFFF0000, "sharp outside")
        XCTAssertGreaterThan(blue(p.inside), 40, "blue has run over the seam")
        XCTAssertLessThan(blue(p.inside), 215)
    }
    func testGlassShowsWhatLiesBehind() {
        let p = seam { Modifier.empty.hazeGlass($0) }
        XCTAssertEqual(p.outside, 0xFFFF0000)
        XCTAssertNotEqual(p.inside, 0xFFFF0000, "not as if there were nothing")
        XCTAssertNotEqual(p.inside, 0xFFFFFFFF, "and not empty")
        // Left and right of the seam it shows what is behind each half: a plain panel would be the same everywhere.
        let (left, right) = halves(under: { Modifier.empty.hazeGlass($0) }, colors: { (Color(0xFFFF0000), Color(0xFF0000FF)) })
        XCTAssertGreaterThan(red(left), red(right) + 40, "\(String(left, radix: 16)) \(String(right, radix: 16))")
        XCTAssertGreaterThan(blue(right), blue(left) + 40, "\(String(left, radix: 16)) \(String(right, radix: 16))")
    }
    private func red(_ argb: UInt32) -> Int { Int(argb >> 16 & 255) }
    /// The pixels in the middle of each half of a 100 dp square with `effect`, over two colours; `change` runs before they are read.
    private func halves(under effect: @escaping (HazeState) -> Modifier, colors: @escaping () -> (Color, Color), change: (() -> Void)? = nil) -> (UInt32, UInt32) {
        MainActor.assumeIsolated {
            let host = SkiaHost(width: 200, height: 200, density: 1) {
                let state = rememberHazeState(), c = colors()
                Box(Modifier.empty.size(200, 200)) {
                    Row(Modifier.empty.fillMaxSize().hazeSource(state)) {
                        Box(Modifier.empty.size(100, 200).background(c.0)) {}
                        Box(Modifier.empty.size(100, 200).background(c.1)) {}
                    }
                    Box(Modifier.empty.align(.center).size(100, 100).then(effect(state))) {}
                }
            }
            defer { host.close() }
            host.advance(500)
            if let change { change(); Snapshot.sendApplyNotifications(); host.advance(500) }
            return (host.pixel(70, 100), host.pixel(130, 100))
        }
    }
    /// A blur made from a smaller picture costs less than one made from every pixel, and looks nearly the same.
    func testASmallerInputIsLessWork() {
        MainActor.assumeIsolated {
            // No blur, every pixel, a quarter of them.
            let modes: [HazePerformanceMode?] = [nil, .Quality, .Performance]
            let hosts = modes.map { mode in
                SkiaHost(width: 1000, height: 800, density: 1) {
                    let state = rememberHazeState()
                    Box(Modifier.empty.size(1000, 800)) {
                        Row(Modifier.empty.fillMaxSize().hazeSource(state)) {
                            Box(Modifier.empty.size(500, 800).background(Color(0xFFFF0000))) {}
                            Box(Modifier.empty.size(500, 800).background(Color(0xFF0000FF))) {}
                        }
                        if let mode {
                            Box(Modifier.empty.fillMaxSize().hazeBlur(state, style: HazeBlurStyle { $0.blurRadius(20); $0.noiseFactor(0) }, performanceMode: mode)) {}
                        }
                    }
                }
            }
            defer { hosts.forEach { $0.close() } }
            // The work is counted, not timed: the processor draws here, enlarging the result costs it about as much as the blur,
            // and on a busy machine the times of the two came too close to tell apart. Counted over the first picture, which is
            // surely drawn: a second one with nothing changed may be kept from the first.
            // The size of the latest filtering once the first picture is drawn: before the layout is known the first passes
            // may filter every pixel, whatever the mode.
            let filtered = hosts.map { host -> (times: Int64, last: Int64) in
                let times = sc_haze_filters()
                host.advance(100)
                _ = host.rgba()
                return (sc_haze_filters() - times, sc_haze_filters() > times ? sc_haze_last_filtered() : 0)
            }
            XCTAssertEqual(filtered[0].times, 0, "\(filtered)")
            XCTAssertGreaterThanOrEqual(filtered[1].last, 1000 * 800, "\(filtered)")
            XCTAssertGreaterThan(filtered[2].last, 0, "\(filtered)")
            XCTAssertLessThan(Double(filtered[2].last), Double(filtered[1].last) * 0.3, "\(filtered)")
            let seams = hosts.dropFirst().map { host in [470, 490, 510, 530].map { blue(host.pixel($0, 400)) } }
            for (a, b) in zip(seams[0], seams[1]) { XCTAssertLessThan(abs(a - b), 12, "\(seams)") }
        }
    }
    /// What lies behind changes its colour: blur and glass show the new one.
    func testTheEffectFollowsWhatLiesBehind() {
        let effects: [(String, (HazeState) -> Modifier)] = [("blur", { Modifier.empty.hazeBlur($0, style: HazeBlurStyle { $0.blurRadius(5); $0.noiseFactor(0) }) }),
                                                            ("glass", { Modifier.empty.hazeGlass($0) })]
        for (name, effect) in effects {
            let swapped = mutableStateOf(false)
            let (left, right) = halves(under: effect, colors: { swapped.value ? (Color(0xFF0000FF), Color(0xFFFF0000)) : (Color(0xFFFF0000), Color(0xFF0000FF)) }, change: { swapped.value = true })
            XCTAssertGreaterThan(blue(left), red(left) + 40, "\(name), \(String(left, radix: 16))")
            XCTAssertGreaterThan(red(right), blue(right) + 40, "\(name), \(String(right, radix: 16))")
        }
    }
}
#endif
