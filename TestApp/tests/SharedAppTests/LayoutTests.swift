import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime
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

    /// A desktop window (these tests are Linux's): the list stays beside the page from the medium width, at any height.
    func testTheListStaysBesideThePageFromTheMediumWidth() {
        for (width, height, beside) in [(400.0, 800.0, false), (599, 600, false), (600, 600, true), (800, 600, true), (1100, 760, true), (1600, 900, true), (900, 420, true)] {
            let h = app(width: width, height: height)
            XCTAssertEqual(menuIsBeside(h), beside, "\(width) x \(height): \(h.texts().map(\.text).prefix(12))")
            XCTAssertEqual(h.texts().contains { $0.text == "Screen basics" && $0.frame.minX > 200 }, beside, "the title is right of the list at \(width)")
            h.close()
        }
    }

    /// Changing the window's size keeps the page, where it is scrolled to, and what the menu shows.
    func testResizingKeepsThePageAndItsScroll() {
        let h = app(width: 1200)
        defer { h.close() }
        // A drag up in the page, right of the drawer.
        let top = pageTexts(h, from: 280)
        h.drag(fromX: 700, fromY: 600, toX: 700, toY: 300)
        let before = pageTexts(h, from: 280)
        XCTAssertFalse(before.isEmpty)
        XCTAssertNotEqual(before.prefix(6), top.prefix(6), "the page scrolled")
        h.resize(width: 500, height: 800); h.advance(800)
        XCTAssertFalse(menuIsBeside(h))
        XCTAssertEqual(pageTexts(h, from: 0).prefix(6), before.prefix(6), "the same rows, in the narrow window")
        h.resize(width: 1200, height: 800); h.advance(800)
        XCTAssertTrue(menuIsBeside(h))
        XCTAssertEqual(pageTexts(h, from: 280).prefix(6), before.prefix(6), "and back")
    }
    private func pageTexts(_ h: SkiaHost, from x: SwiftMultiplatformFoundation.CGFloat) -> [String] {
        h.texts().filter { $0.frame.minX >= x && $0.frame.minY > 70 && $0.frame.maxY < 600 }.map(\.text)
    }

    func testChoosingAPageInTheListThatStays() {
        let h = app(width: 1200)
        defer { h.close() }
        h.tap(text: "Huge Markdown")
        h.advance(600)
        XCTAssertEqual(h.texts().filter { $0.text == "Huge Markdown" }.count, 2, "in the list and in the bar")
        XCTAssertTrue(menuIsBeside(h))
    }

    /// The scaffold skips while nothing it shows has changed; choosing something must still reach the panes.
    func testThePanesFollowWhatIsChosen() {
        let h = host(.adaptive, light: false, width: 1200, height: 800)
        defer { h.close() }
        h.advance(800)
        func shown(_ text: String) -> Int { h.texts().filter { $0.text == text }.count }
        for message in [3, 5, 3] {
            h.tap(text: "Message \(message)")
            h.advance(800)
            XCTAssertEqual(shown("Message \(message)"), 2, "in the list and in the detail")
        }
        h.resize(width: 1100, height: 800); h.advance(100)
        h.tap(text: "About it")
        h.advance(800)
        XCTAssertEqual(shown("The third pane"), 1)
    }

    /// A window dragged by its edge: the first frame at a new size is already the layout for it, nothing springs after the edge.
    func testAResizeIsShownInOneFrame() {
        // Each pair stays in one class (large from 1200, expanded from 840): across classes the panes animate, as in Compose.
        for (from, to) in [(1280.0, 1200.0), (1190, 860), (860, 1190), (800, 620)] {
            let h = host(.adaptive, light: false, width: from, height: 800)
            defer { h.close() }
            h.advance(800)
            let old = h.rgba().width
            h.resize(width: to, height: 800)
            h.frame()
            XCTAssertNotEqual(h.rgba().width, old, "\(from) to \(to): the new size arrived")
            let first = h.rgba().bytes
            h.advance(1000)
            let settled = h.rgba().bytes
            let different = stride(from: 0, to: min(first.count, settled.count), by: 4).filter { first[$0] != settled[$0] || first[$0 + 1] != settled[$0 + 1] }.count
            XCTAssertLessThan(different, first.count / 4 / 200, "\(from) to \(to): pixels that were still to change")
        }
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
