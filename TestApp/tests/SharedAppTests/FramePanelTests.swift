import SwiftMultiplatformFoundation
@testable import SwiftMultiplatform
import SwiftMultiplatformRuntime
import XCTest
@testable import SharedApp

/// The line at the bottom of every page, fed as the Linux window feeds it.
@MainActor
final class FramePanelTests: XCTestCase {
    func testTheFramesShownAreCounted() {
        let h = SkiaHost(width: 1100, height: 760, density: 1) { App() }
        defer { h.close() }
        h.advance(800)
        for _ in 0..<30 {
            h.frame()
            let start = h.now * 1_000_000
            h.view.windowFrameShown(start: start, end: start + 5_000_000, waited: 0, gpu: 1_000_000, refresh: 60)
        }
        usleep(500_000)     // the panel writes its numbers 300 ms later, by the real clock
        h.advance(200)
        XCTAssertTrue(h.texts().contains { $0.text.hasSuffix(" fps") && $0.text != "0 fps" }, "\(h.texts().map(\.text).filter { $0.contains("fps") || $0.hasPrefix("Swift") })")
    }
}
