import ComposeFoundation
import MetalCompose
import MetalComposeRuntime
import XCTest
@testable import SharedApp

/// The app's shell in windows of different widths.
@MainActor
final class LayoutTests: XCTestCase {
    private func app(width: Double, height: Double = 800) -> SkiaHost {
        let h = SkiaHost(width: width, height: height, density: 1) { App() }
        h.isNight = true
        h.advance(800)
        return h
    }
    private func menuIsBeside(_ h: SkiaHost) -> Bool { h.texts().contains { $0.text == "Compose Lab" && $0.frame.minX >= 0 } }
    private func top(_ h: SkiaHost, _ text: String) -> CGFloat? { h.texts().first { $0.text == text }?.frame.minY }

    func testTheListIsAlwaysThereFromTheExpandedWidth() {
        for (width, height, beside) in [(400.0, 800.0, false), (700, 800, false), (839, 800, false), (840, 800, true), (1600, 900, true), (900, 420, false)] {
            let h = app(width: width, height: height)
            XCTAssertEqual(menuIsBeside(h), beside, "\(width) x \(height): \(h.texts().map(\.text).prefix(12))")
            h.close()
        }
    }

    /// Changing the window's size keeps the page, where it is scrolled to, and what the menu shows.
    func testResizingKeepsThePageAndItsScroll() {
        let h = app(width: 1200)
        defer { h.close() }
        h.tap(text: "List items")
        h.advance(600)
        // A drag up in the page, right of the drawer.
        func finger(_ y: Float) -> [AndroidFinger] { [AndroidFinger(id: 1, x: 700, y: y, pressure: 1, type: .touch)] }
        var time: Int64 = 100_000
        h.view.touch(.down, changed: 1, finger(600), uptimeMs: time)
        for i in 1...10 { time += 16; h.view.touch(.move, changed: 1, finger(600 - Float(i) * 30), uptimeMs: time); h.frame() }
        for _ in 0..<10 { time += 16; h.view.touch(.move, changed: 1, finger(300), uptimeMs: time); h.frame() }
        h.view.touch(.up, changed: 1, finger(300), uptimeMs: time)
        h.advance(1500)
        let before = pageTexts(h, from: 280)
        XCTAssertFalse(before.isEmpty)
        h.resize(width: 600, height: 800); h.advance(800)
        XCTAssertFalse(menuIsBeside(h))
        XCTAssertEqual(pageTexts(h, from: 0).prefix(6), before.prefix(6), "the same rows, in the narrow window")
        h.resize(width: 1200, height: 800); h.advance(800)
        XCTAssertTrue(menuIsBeside(h))
        XCTAssertEqual(pageTexts(h, from: 280).prefix(6), before.prefix(6), "and back")
    }
    private func pageTexts(_ h: SkiaHost, from x: CGFloat) -> [String] {
        h.texts().filter { $0.frame.minX >= x && $0.frame.minY > 70 && $0.frame.maxY < 600 }.map(\.text)
    }

    func testTheSystemsThemeIsFollowed() {
        let h = app(width: 1200)
        defer { h.close() }
        func corner() -> Int { let p = h.rgba(); return Int(p.bytes[(100 * p.width + p.width - 3) * 4]) }
        XCTAssertLessThan(corner(), 80)
        h.isNight = false; h.advance(800)
        XCTAssertGreaterThan(corner(), 180)
    }
}
