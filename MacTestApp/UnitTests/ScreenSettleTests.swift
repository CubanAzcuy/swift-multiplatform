import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
@testable import SwiftMultiplatformLab

/// Every lab screen must go quiet: once its enter animations finish, no scope may stay invalid frame
/// after frame. A screen that writes state from a SideEffect into something its own scope reads (the
/// toolbar-slot bug) recomposes forever: slow, janky, and eventually a frozen app.
@MainActor
final class ScreenSettleTests: XCTestCase {
    /// Screens with intentional perpetual animations driven through composition.
    static let animated: Set<LabScreen> = [.animation, .demo, .complex, .video, .systemplayer, .graphics]

    private func assertSettles(_ name: String, _ content: @escaping () -> Void, file: StaticString = #filePath, line: UInt = #line) throws {
        try runComposeUiTest(size: CGSize(width: 820, height: 1180)) { t in
            t.mainClock.autoAdvance = false
            try t.setContent(content)
            t.mainClock.advanceTimeBy(3000)          // enter animations, effects
            var busy = 0
            for _ in 0..<30 {
                if t.view?.recomposer.hasPendingWork == true { busy += 1 }
                t.mainClock.advanceTimeByFrame()
            }
            XCTAssertLessThan(busy, 3, "\(name) keeps recomposing (\(busy)/30 frames)", file: file, line: line)
        }
    }

    func testCupertinoTabsSettle() throws {
        for tab in 0..<4 {
            try assertSettles("Cupertino tab \(tab)") {
                let sel = remember { mutableStateOf(tab) }
                TabView(selection: sel) {
                    Tab("Settings", systemImage: "gearshape") { SettingsTab() }
                    Tab("Controls", systemImage: "slider.horizontal.3") { ControlsTab() }
                    Tab("Present", systemImage: "rectangle.stack") { PresentTab() }
                    Tab("More", systemImage: "square.grid.2x2") { MoreTab() }
                }
            }
        }
    }

    func testLabScreensSettle() throws {
        for screen in LabScreen.allCases where !Self.animated.contains(screen) && screen != .cupertino {
            try assertSettles(screen.rawValue, screen.content)
        }
    }

    /// Negative control: the old toolbar pattern (a SideEffect writing a fresh closure into state its own
    /// scope reads) must be detected.
    func testDetectorCatchesASideEffectLoop() throws {
        let slot = mutableStateOf(Optional<() -> Void>.none, policy: neverEqualPolicy())
        var failed = false
        do {
            try runComposeUiTest { t in
                t.mainClock.autoAdvance = false
                // setContent's waitForIdle throws for a composition that never settles; that is the detection.
                do { try t.setContent {
                    _ = slot.value
                    SideEffect { slot.value = {} }
                    Text("x")
                } } catch { failed = true; return }
                t.mainClock.advanceTimeBy(500)
                var busy = 0
                for _ in 0..<30 {
                    if t.view?.recomposer.hasPendingWork == true { busy += 1 }
                    t.mainClock.advanceTimeByFrame()
                }
                failed = failed || busy >= 3
            }
        }
        XCTAssertTrue(failed, "the settle check must see a self-invalidating scope")
    }
}
