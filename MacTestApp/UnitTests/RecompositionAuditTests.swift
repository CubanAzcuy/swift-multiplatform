import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
@testable import SwiftMultiplatformRuntime
@testable import SwiftMultiplatformLab

/// Which composable bodies run on a screen that is just sitting there, and which run while it scrolls.
/// Compose's rule: an idle screen runs none; scrolling runs only scopes that read the scroll position
/// (lazy items entering are compositions, not recompositions of the screen).
@MainActor
final class RecompositionAuditTests: XCTestCase {
    static let animated = ScreenSettleTests.animated

    /// The Markdown screen's 2 MB document is parsed on another thread: idle starts when it has arrived.
    private func waitForDocument(_ t: ComposeUiTest) {
        let loading = RecompositionCounter(), end = Date(timeIntervalSinceNow: 20), before = Composer.tracer
        Composer.tracer = loading
        defer { Composer.tracer = before }
        while loading.recomposed.isEmpty, Date() < end {
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.02))
            t.mainClock.advanceTimeByFrame()
        }
        XCTAssertFalse(loading.recomposed.isEmpty, "the document never arrived")
        t.mainClock.advanceTimeBy(3000)
    }

    private func unanswered(_ t: ComposeUiTest) throws -> [String] {
        try t.onAllNodesWithText("unknown", substring: true, useUnmergedTree: true).fetchSemanticsNodes().map { "\($0.config)" }
    }
    /// The phone's services answer by the real clock, the one for notifications from another process.
    private func waitForThePhone(_ t: ComposeUiTest) throws {
        let began = Date(), end = began.addingTimeInterval(20)
        let first = try unanswered(t)
        while try !unanswered(t).isEmpty, Date() < end {
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.02))
            t.mainClock.advanceTimeByFrame()
        }
        print("RECOMP-AUDIT phone: \(first.count) without an answer after 3 s of the test's clock, all there \(Int(Date().timeIntervalSince(began) * 1000)) ms later: \(first)")
        XCTAssertEqual(try unanswered(t), [], "the phone never answered")
        t.mainClock.advanceTimeBy(3000)
    }

    private func audit(_ name: String, _ content: @escaping () -> Void) throws -> (idle: [String: Int], scroll: [String: Int]) {
        let counter = RecompositionCounter()
        var idle: [String: Int] = [:], scroll: [String: Int] = [:]
        try runComposeUiTest(size: CGSize(width: 820, height: 1180)) { t in
            t.mainClock.autoAdvance = false
            try t.setContent(content)
            t.mainClock.advanceTimeBy(3000)
            if name == LabScreen.markdown.rawValue { waitForDocument(t) }
            if name == "phone" { try waitForThePhone(t) }
            if name == LabScreen.cupertino.rawValue {
                // It prepares its other three tabs once, by the real clock: after 1 s, then 0.3 s apart.
                for _ in 0..<25 { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1)); t.mainClock.advanceTimeByFrame() }
                t.mainClock.advanceTimeBy(3000)
            }
            Composer.tracer = counter
            defer { Composer.tracer = nil }
            for _ in 0..<600 { t.mainClock.advanceTimeByFrame() }   // 5 s idle
            idle = counter.recomposed
            counter.reset()
            _ = try? t.onRoot().performTouchInput { $0.swipeUp(startY: 900, endY: 600, durationMillis: 200) }
            t.mainClock.advanceTimeBy(2000)
            scroll = counter.recomposed
        }
        return (idle, scroll)
    }

    func testAuditLabScreens() throws {
        var report: [String] = []
        var idleOffenders: [String] = []
        for screen in LabScreen.allCases where !Self.animated.contains(screen) {
            let r = try audit(screen.rawValue, screen.content)
            if !r.idle.isEmpty { idleOffenders.append(screen.rawValue) }
            let top = { (d: [String: Int]) in d.sorted { $0.value > $1.value }.prefix(8).map { "\($0.key)×\($0.value)" }.joined(separator: ", ") }
            report.append("\(screen.rawValue): idle[\(r.idle.values.reduce(0,+))] \(top(r.idle))  |  scroll[\(r.scroll.values.reduce(0,+))] \(top(r.scroll))")
        }
        for tab in 0..<4 {
            let r = try audit("tab\(tab)") {
                let sel = remember { mutableStateOf(tab) }
                TabView(selection: sel) {
                    Tab("Settings", systemImage: "gearshape") { SettingsTab() }
                    Tab("Controls", systemImage: "slider.horizontal.3") { ControlsTab() }
                    Tab("Present", systemImage: "rectangle.stack") { PresentTab() }
                    Tab("More", systemImage: "square.grid.2x2") { MoreTab() }
                }
            }
            if !r.idle.isEmpty { idleOffenders.append("cupertino tab \(tab)") }
            let top = { (d: [String: Int]) in d.sorted { $0.value > $1.value }.prefix(12).map { "\($0.key)×\($0.value)" }.joined(separator: ", ") }
            report.append("cupertino tab \(tab): idle[\(r.idle.values.reduce(0,+))] \(top(r.idle))  |  scroll[\(r.scroll.values.reduce(0,+))] \(top(r.scroll))")
        }
        print("RECOMP-AUDIT\n" + report.joined(separator: "\n") + "\nEND-AUDIT")
        XCTAssertEqual(idleOffenders, [], "screens recomposing while idle")
    }

    /// Going back to a tab that was open before shows the page that is still there: it must not run again.
    func testReturningToATabRunsAlmostNothing() throws {
        let counter = RecompositionCounter()
        var report: [String] = [], most = 0
        try runComposeUiTest(size: CGSize(width: 820, height: 1180)) { t in
            t.mainClock.autoAdvance = false
            try t.setContent { CupertinoScreen() }
            t.mainClock.advanceTimeBy(1500)
            let tabs = ["Controls", "Present", "More", "Settings"]
            func open(_ name: String) throws {
                let all = t.onAllNodesWithText(name)          // the bar comes last; a page can have a title of the same name
                try all[all.fetchSemanticsNodes().count - 1].performClick()
                t.mainClock.advanceTimeBy(1500)
            }
            for n in tabs { try open(n) }
            Composer.tracer = counter
            defer { Composer.tracer = nil }
            for n in tabs {
                counter.reset(); try open(n)
                let runs = counter.recomposed.values.reduce(0, +); most = max(most, runs)
                report.append("\(n): \(runs)  " + counter.recomposed.sorted { $0.value > $1.value }.prefix(14).map { "\($0.key)×\($0.value)" }.joined(separator: ", "))
            }
        }
        print("TAB-AUDIT\n" + report.joined(separator: "\n") + "\nEND-TAB")
        XCTAssertGreaterThan(most, 0, "no tab was opened")
        XCTAssertLessThan(most, 40, report.joined(separator: "\n"))
    }

    /// 5 seconds of idle frames must produce 0 Metal draws on every static screen and tab — this is what
    /// catches rogue timers (e.g. a spinner invalidating via its own CADisplayLink, or `invalidateDraw`
    /// on hidden/offscreen views).
    func testIdleDrawAudit() throws {
        let size = CGSize(width: 820, height: 1180)
        for screen in LabScreen.allCases where !Self.animated.contains(screen) {
            try auditIdleDraws(size, name: screen.rawValue, screen.content)
        }
        for tab in 0..<4 {
            try auditIdleDraws(size, name: "cupertino tab \(tab)") {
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

    private func auditIdleDraws(_ size: CGSize, name: String, _ content: @escaping () -> Void) throws {
        try runComposeUiTest(size: size) { t in
            t.mainClock.autoAdvance = false
            try t.setContent(content)
            // Let async initial loads (e.g. MarkdownScreen's 2MB background parse) finish before measuring idle.
            if name == LabScreen.markdown.rawValue { waitForDocument(t) }
            // It gets its other tabs ready (`preloadsTabs`) one after another, 1 to 1.6 s of real time after it opened.
            if name == LabScreen.cupertino.rawValue {
                for _ in 0..<5 {
                    let until = Date(timeIntervalSinceNow: 0.5)
                    while Date() < until { RunLoop.main.run(mode: .default, before: until) }
                    t.mainClock.advanceTimeBy(100)
                }
            }
            for _ in 0..<60 { RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.02)) }
            t.mainClock.advanceTimeBy(3000)
            for _ in 0..<180 { t.view?.runTestFrame(nanos: t.mainClock.nanos, sendClock: true, draw: true) }
            let beforeDraws = t.view!.renderedFrameCount
            // 5 s of virtual frames. Draw is requested each tick, but `layoutAndDraw` only renders when
            // `needsDraw` was set — so `renderedFrameCount` only moves if something invalidates while idle.
            for _ in 0..<300 {
                let v = t.view!
                if v.recomposer.frameClock.hasAwaiters || v.recomposer.hasPendingWork {
                    t.mainClock.nanos += 16_666_667
                    v.runTestFrame(nanos: t.mainClock.nanos, sendClock: true, draw: true)
                } else {
                    v.runTestFrame(nanos: t.mainClock.nanos, sendClock: false, draw: true)
                }
            }
            // 0.5 s of real run-loop turns: a rogue CADisplayLink (one the hidden window should never
            // have) would fire here and set `needsDraw`, which the final frame below exposes.
            let idleDraws = t.view!.renderedFrameCount
            for _ in 0..<30 { RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.016)) }
            t.view?.runTestFrame(nanos: t.mainClock.nanos, sendClock: false, draw: true)
            XCTAssertEqual(t.view!.renderedFrameCount, idleDraws, "\(name): draws during real-time idle turns")
            XCTAssertEqual(idleDraws - beforeDraws, 0, "\(name): Metal draws during 5 s idle")
        }
    }

    /// Settings → More (a pushed DetailPage): idle must run nothing; one toggle flip should re-run only
    /// the scopes that read it (the toggle), not the page, the stack or the tab view.
    func testAuditPushedDetailPage() throws {
        let counter = RecompositionCounter()
        var idle: [String: Int] = [:], afterPush: [String: Int] = [:], toggle: [String: Int] = [:]
        try runComposeUiTest(size: CGSize(width: 820, height: 1180)) { t in
            Recompositions.reset()
            try t.setContent { NavigationStack { DetailPage(title: "General") } }
            print("DETAIL-RUNS after setContent: \(Recompositions.summary)")
            Composer.tracer = counter
            defer { Composer.tracer = nil }
            try t.onNodeWithText("More").performClick()
            t.mainClock.autoAdvance = false
            t.mainClock.advanceTimeBy(3000)                 // push animation
            afterPush = counter.recomposed; counter.reset()
            print("DETAIL-RUNS after push: \(Recompositions.summary)")
            for _ in 0..<600 { t.mainClock.advanceTimeByFrame() }
            idle = counter.recomposed; counter.reset()
            t.mainClock.autoAdvance = true
            try t.onAllNodesWithText("Enabled")[0].assertIsOn()
            // The switch, at the row's trailing edge (tapping a Form toggle's label does nothing on iOS).
            try t.onAllNodesWithText("Enabled")[0].performTouchInput { $0.click(CGPoint(x: $0.right - 30, y: $0.centerY)) }
            try t.waitForIdle()
            try t.onAllNodesWithText("Enabled")[0].assertIsOff()
            toggle = counter.recomposed
        }
        let fmt = { (d: [String: Int]) in d.sorted { $0.value > $1.value }.map { "\($0.key)×\($0.value)" }.joined(separator: "\n    ") }
        print("DETAIL-AUDIT\npush[\(afterPush.values.reduce(0,+))]:\n    \(fmt(afterPush))\nidle[\(idle.values.reduce(0,+))]:\n    \(fmt(idle))\ntoggle[\(toggle.values.reduce(0,+))]:\n    \(fmt(toggle))\nEND-DETAIL")
        XCTAssertEqual(idle.values.reduce(0, +), 0, "pushed page recomposes while idle")
        XCTAssertGreaterThan(toggle.values.reduce(0, +), 0, "the flip was counted")
    }
}
