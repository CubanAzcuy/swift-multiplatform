import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime
import XCTest
@testable import SharedApp

/// The app's pages used with fingers and keys, as someone would: what TestApp/drive/drive.py does on an Android device.
@MainActor
final class DriveTests: XCTestCase {
    private func open(_ screen: LabScreen) -> SkiaHost { host(screen, light: true, width: 420, height: 900) }
    private func shows(_ h: SkiaHost, _ part: String) -> Bool { h.texts().contains { $0.text.contains(part) } }
    private func type(_ h: SkiaHost, _ text: String) {
        for c in text.unicodeScalars {
            _ = h.view.key(0, meta: 0, unicode: c.value, down: true)
            _ = h.view.key(0, meta: 0, unicode: c.value, down: false)
            h.advance(32)
        }
        h.advance(300)
    }

    func testAFieldTakesTextAndSaysWhatIsWrong() {
        let h = open(.inputs)
        defer { h.close() }
        XCTAssertTrue(shows(h, "We never share it"))
        h.tap(text: "Email"); h.advance(400)
        type(h, "ada")
        XCTAssertTrue(shows(h, "ada"))
        XCTAssertTrue(shows(h, "An email address has an @"))
        type(h, "@b.c")
        XCTAssertTrue(shows(h, "ada@b.c"))
        XCTAssertTrue(shows(h, "We never share it"))
    }

    func testASliderFollowsTheFinger() throws {
        let h = open(.sliders)
        defer { h.close() }
        XCTAssertTrue(shows(h, "Range: 20% to 70%"))
        let label = try XCTUnwrap(h.texts().first { $0.text.hasPrefix("Range:") })
        // The slider is under its label, as wide as the page: its left thumb to the right.
        let y = label.frame.maxY + 12 + 22
        h.drag(fromX: 20 + 0.2 * 380, fromY: y, toX: 20 + 0.45 * 380, toY: y)
        let after = try XCTUnwrap(h.texts().first { $0.text.hasPrefix("Range:") }).text
        XCTAssertNotEqual(after, "Range: 20% to 70%")
        XCTAssertTrue(after.hasSuffix("to 70%"), after)
    }

    func testARailChangesItsLabels() {
        let h = open(.navigation)
        defer { h.close() }
        XCTAssertTrue(shows(h, "Labels: always"))
        h.tap(text: "Change"); h.advance(400)
        XCTAssertTrue(shows(h, "Labels: when selected"))
        h.tap(text: "Short bar"); h.advance(400)
        XCTAssertFalse(shows(h, "Labels:"))
    }

    func testBackClosesASheet() {
        let h = open(.back)
        defer { h.close() }
        h.tap(text: "Open sheet"); h.advance(1200)
        XCTAssertTrue(shows(h, "Swipe back: the sheet"))
        XCTAssertTrue(h.view.goBack())
        h.advance(1200)
        XCTAssertFalse(shows(h, "Swipe back: the sheet"))
        XCTAssertTrue(shows(h, "Open sheet"))
    }

    func testAPageScrollsAndComesBack() {
        let h = open(.lazy)
        defer { h.close() }
        let first = h.texts().map(\.text)
        h.drag(fromX: 200, fromY: 800, toX: 200, toY: 200)
        XCTAssertNotEqual(h.texts().map(\.text), first)
        for _ in 0..<3 { h.drag(fromX: 200, fromY: 200, toX: 200, toY: 800) }
        h.advance(1000)
        XCTAssertEqual(h.texts().map(\.text).first, first.first)
    }
}
