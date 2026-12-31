import XCTest
import SwiftMultiplatformNavigation
import SwiftMultiplatformNavigationUI
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

private struct Page: NavKey { let name: String }

/// The iOS bar of the pages in a NavDisplay, against NavigationStack's.
@MainActor
final class NavDisplayBarTests: XCTestCase {
    private let size = CGSize(width: 400, height: 700)
    private let stack = NavBackStack(initial: [AnyNavKey(Page(name: "Root"))])
    private let loud = mutableStateOf(false), extra = mutableStateOf(false), guarded = mutableStateOf(false)
    private var asked = 0, tapped = 0, bodies: [String: Int] = [:]

    /// "Plain" declares nothing; the others a title each, the root a large one.
    private func content(_ name: String) {
        bodies[name, default: 0] += 1
        if name != "Plain" {
            NavigationTitle(loud.value ? name.uppercased() : name, displayMode: name == "Root" ? .large : .inline)
            if extra.value { ToolbarItem(placement: .primaryAction) { ToolbarButton("Add", id: "add") { self.tapped += 1 } } }
        }
        BackHandler(enabled: guarded.value && name == "A") { self.asked += 1 }
        Box(Modifier.fillMaxSize().testTag("content \(name)")) { Text("body \(name)") }
    }
    private func run(_ body: @MainActor (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                NavDisplay(backStack: self.stack) { key in NavEntry(key: key) { self.content(key.as(Page.self)!.name) } }
            }
            try t.waitForIdle()
            try body(t)
        }
    }
    private func settle(_ t: ComposeUiTest) throws { t.mainClock.advanceTimeBy(1500); try t.waitForIdle() }
    private func push(_ t: ComposeUiTest, _ name: String) throws { stack.push(Page(name: name)); try settle(t) }
    private func frame(_ t: ComposeUiTest, _ text: String) throws -> CGRect { try t.onNodeWithText(text).getBoundsInRoot() }
    private func back(_ t: ComposeUiTest, _ title: String) -> SemanticsNodeInteraction { t.onNodeWithContentDescription(title) }

    /// Where it is drawn: a bar's items are held in place by a layer, which bounds in the root leave out.
    private func shownX(_ t: ComposeUiTest, _ title: String) throws -> CGFloat {
        try XCTUnwrap(back(t, title).fetchSemanticsNode().node.layoutNode).coordinates.boundsInRoot.minX
    }

    func testTitleAndButtonsFollowTheState() throws {
        try run { t in
            try t.onAllNodesWithText("Root").onFirst().assertExists()
            loud.value = true; extra.value = true
            try t.waitForIdle()
            try t.onAllNodesWithText("ROOT").onFirst().assertExists()
            XCTAssertEqual(try t.onAllNodesWithText("Root").fetchSemanticsNodes().count, 0)
            try t.onNodeWithText("Add").performClick()
            XCTAssertEqual(tapped, 1)
            extra.value = false
            try t.waitForIdle()
            try t.onNodeWithText("Add").assertDoesNotExist()
        }
    }

    /// At rest everything stands where NavigationStack puts it.
    func testStandsAsInNavigationStack() throws {
        extra.value = true
        func read(_ t: ComposeUiTest, _ name: String) throws -> [CGRect] {
            [try t.onNodeWithTag("content \(name)").getBoundsInRoot(), try frame(t, "Add")]
                + (try t.onAllNodesWithText(name).fetchSemanticsNodes()).map(\.boundsInRoot)
        }
        var expected: [[CGRect]] = [], shown: [[CGRect]] = []
        let nav = NavigationController()
        try runComposeUiTest(size: size) { t in
            try t.setContent { NavigationStack(controller: nav) { self.content("Root") } }
            try t.waitForIdle()
            expected.append(try read(t, "Root"))
            nav.push { self.content("A") }
            try self.settle(t)
            expected.append(try read(t, "A") + [try self.back(t, "Root").getBoundsInRoot()])
        }
        try run { t in
            shown.append(try read(t, "Root"))
            try push(t, "A")
            shown.append(try read(t, "A") + [try back(t, "Root").getBoundsInRoot()])
        }
        XCTAssertEqual(shown.map(\.count), expected.map(\.count))
        for (a, b) in zip(shown.joined(), expected.joined()) {
            for (x, y) in [(a.minX, b.minX), (a.minY, b.minY), (a.width, b.width), (a.height, b.height)] { XCTAssertEqual(x, y, accuracy: 0.001, "\(shown) is not \(expected)") }
        }
        XCTAssertGreaterThan(expected[0][0].minY, 90, "below the bar and the large title")
    }

    /// A page that declares nothing is drawn as before: no bar, no insets, no page around it for lists to ask.
    func testAPageWithoutADeclarationHasNoBar() throws {
        try run { t in
            try push(t, "Plain")
            XCTAssertEqual(try t.onNodeWithTag("content Plain").getBoundsInRoot(), CGRect(origin: .zero, size: size))
            try back(t, "Root").assertDoesNotExist()
            try push(t, "A")
            try back(t, "Back").assertExists()
        }
    }

    func testBackButtonAndBackHandler() throws {
        try run { t in
            try push(t, "A")
            guarded.value = true
            try t.waitForIdle()
            try back(t, "Root").performClick()
            try settle(t)
            XCTAssertEqual([asked, stack.count], [1, 2], "the page's handler takes it")
            try t.onRoot().performTouchInput { s in s.swipe(start: CGPoint(x: 20, y: 350), end: CGPoint(x: 340, y: 350), durationMillis: 300) }
            try settle(t)
            XCTAssertEqual([asked, stack.count], [2, 2], "and the swipe's too")
            XCTAssertEqual(try t.onNodeWithTag("content A").getBoundsInRoot().minX, 0, accuracy: 0.5)
            guarded.value = false
            try t.waitForIdle()
            try back(t, "Root").performClick()
            try settle(t)
            XCTAssertEqual([asked, stack.count], [2, 1])
            try t.onNodeWithText("body Root").assertExists()
            try t.onNodeWithText("body A").assertDoesNotExist()
        }
    }

    /// The button stands still while the pages slide, also under a finger, and letting go early leaves the old bar.
    func testItemsStandStillWhilePagesSlide() throws {
        try XCTSkipIf(CupertinoMotion.reduceMotion)
        try run { t in
            try push(t, "A")
            let rest = try shownX(t, "Root")
            t.mainClock.autoAdvance = false
            stack.push(Page(name: "B"))
            var moved = 0, off: CGFloat = 0
            for _ in 0..<40 {
                t.mainClock.advanceTimeByFrame()
                guard let page = try? t.onNodeWithTag("content B").getBoundsInRoot().minX, page > 1, page < size.width - 1 else { continue }
                moved += 1
                for title in ["Root", "A"] { off = max(off, abs(try shownX(t, title) - rest)) }
            }
            t.mainClock.autoAdvance = true
            try settle(t)
            XCTAssertGreaterThan(moved, 8)
            XCTAssertLessThan(off, 0.51, "both pages' back buttons stay in their place")

            try t.onRoot().performTouchInput { s in
                s.down(CGPoint(x: 20, y: 350))
                for i in 1...10 { s.moveTo(CGPoint(x: 20 + CGFloat(i) * 12, y: 350), delayMillis: 40) }
            }
            t.mainClock.advanceTimeBy(100)
            XCTAssertGreaterThan(try t.onNodeWithTag("content B").getBoundsInRoot().minX, 60)
            XCTAssertEqual(try shownX(t, "A"), rest, accuracy: 0.51)
            try t.onRoot().performTouchInput { s in s.advanceEventTime(300); s.moveTo(CGPoint(x: 140, y: 350)); s.up() }
            try settle(t)
            XCTAssertEqual(stack.count, 3)
            try back(t, "A").assertExists()
            try back(t, "Root").assertDoesNotExist()
        }
    }

    /// A bar that changes does not run the page again.
    func testABarChangeLeavesThePageAlone() throws {
        try run { t in
            let before = bodies["Root"]!
            let page = try t.onNodeWithTag("content Root").getBoundsInRoot()
            try push(t, "A"); stack.pop(); try settle(t)
            XCTAssertEqual(try t.onNodeWithTag("content Root").getBoundsInRoot(), page)
            XCTAssertLessThanOrEqual(bodies["Root"]! - before, 6, "three for the push, three for the pop (ticket T-85): \(bodies)")
        }
    }

    // MARK: Two panes

    /// The list and the detail stand beside each other, each with its bar; only the detail goes back.
    func testTwoPanesStandBesideEachOther() throws {
        let wide = CGSize(width: 1000, height: 700)
        func role(_ name: String) -> [String: Any] {
            name == "Root" ? [NavMetadata.paneRole: PaneRole.list] : name == "Full" ? [:] : [NavMetadata.paneRole: PaneRole.detail]
        }
        try runComposeUiTest(size: wide) { t in
            try t.setContent {
                var c = LocalConfiguration.current
                c.screenWidthDp = 1000
                CompositionLocalProvider(LocalConfiguration.provides(c)) {
                    NavDisplay(backStack: self.stack, sceneStrategies: [SplitViewSceneStrategy(), SinglePaneSceneStrategy()]) { key in
                        let name = key.as(Page.self)!.name
                        return NavEntry(key: key, metadata: role(name)) { self.content(name) }
                    }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("content Root").getBoundsInRoot().width, 1000, "alone it has the window")
            try push(t, "A")
            var list = try t.onNodeWithTag("content Root").getBoundsInRoot(), detail = try t.onNodeWithTag("content A").getBoundsInRoot()
            XCTAssertEqual([list.minX, list.maxX, detail.minX, detail.maxX], [0, 320, 320, 1000])
            try back(t, "Root").assertDoesNotExist()
            XCTAssertLessThan(try t.onAllNodesWithText("Root").onFirst().getBoundsInRoot().maxX, 321)
            XCTAssertEqual(try t.onAllNodesWithText("A").onFirst().getBoundsInRoot().midX, 660, accuracy: 1, "its title is in the middle of its pane")

            try push(t, "B")
            detail = try t.onNodeWithTag("content B").getBoundsInRoot(); list = try t.onNodeWithTag("content Root").getBoundsInRoot()
            XCTAssertEqual([list.maxX, detail.minX], [320, 320])
            XCTAssertEqual(try back(t, "A").getBoundsInRoot().minX, 336, accuracy: 8)
            try back(t, "A").performClick(); try settle(t)
            XCTAssertEqual(stack.count, 2)
            try t.onNodeWithText("body A").assertExists()

            try push(t, "Full")
            XCTAssertEqual(try t.onNodeWithTag("content Full").getBoundsInRoot().width, 1000, "a page for no pane takes the window")
            try t.onNodeWithTag("content A").assertDoesNotExist()
        }
    }

    /// Two displays beside each other: each goes back on its own, and asks only the handlers of its own pages.
    func testColumnsGoBackOnTheirOwn() throws {
        let left = NavBackStack(initial: [AnyNavKey(Page(name: "L1"))]), right = NavBackStack(initial: [AnyNavKey(Page(name: "R1"))])
        try runComposeUiTest(size: CGSize(width: 1000, height: 700)) { t in
            try t.setContent {
                Row(Modifier.fillMaxSize()) {
                    for (i, stack) in [left, right].enumerated() {
                        key(i) {
                            Box(Modifier.width(500).fillMaxHeight()) {
                                NavDisplay(backStack: stack) { key in NavEntry(key: key) { self.content(key.as(Page.self)!.name) } }
                            }
                        }
                    }
                }
            }
            try t.waitForIdle()             // a page that was never shown has no title for the back button yet
            left.push(Page(name: "L2")); right.push(Page(name: "A")); try settle(t)
            guarded.value = true            // "A", on the right, takes a back
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("content A").getBoundsInRoot().minX, 500)
            try back(t, "L1").performClick(); try settle(t)
            XCTAssertEqual([left.count, right.count, asked], [1, 2, 0], "the left one's button")
            left.push(Page(name: "L2")); try settle(t)
            try t.onRoot().performTouchInput { s in s.swipe(start: CGPoint(x: 20, y: 350), end: CGPoint(x: 440, y: 350), durationMillis: 300) }
            try settle(t)
            XCTAssertEqual([left.count, right.count, asked], [1, 2, 0], "the left one's swipe")
            try back(t, "R1").performClick(); try settle(t)
            XCTAssertEqual([left.count, right.count, asked], [1, 2, 1], "the right one's button asks its page")
            guarded.value = false; try t.waitForIdle()
            try back(t, "R1").performClick(); try settle(t)
            XCTAssertEqual([left.count, right.count, asked], [1, 1, 1])
        }
    }

    /// A scene of the app's own has bars through NavPane.
    func testPanesOfAnOwnScene() throws {
        struct Own: SceneStrategy {
            struct Both: Scene {
                let key = "Both", entries: [NavEntry], previousEntries: [NavEntry] = [], content: () -> Void
            }
            func calculateScene(entries: [NavEntry], context: SceneStrategyContext) -> (any Scene)? {
                Both(entries: entries) {
                    Row(Modifier.fillMaxSize()) {
                        for e in entries { key(e.contentKey) { Box(Modifier.width(200).fillMaxHeight()) { NavPane(e) } } }
                    }
                }
            }
        }
        stack.push(Page(name: "A"))
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                NavDisplay(backStack: self.stack, sceneStrategies: [Own()]) { key in NavEntry(key: key) { self.content(key.as(Page.self)!.name) } }
            }
            try t.waitForIdle()
            XCTAssertEqual(try t.onAllNodesWithText("A").onFirst().getBoundsInRoot().midX, 300, accuracy: 1)
            XCTAssertGreaterThan(try t.onNodeWithTag("content A").getBoundsInRoot().minY, 40)
            try back(t, "Root").assertDoesNotExist()
        }
    }

    // MARK: Events

    private var events: [String] = [], inside: [String] = []
    private func note(_ e: NavigationEvent) -> String {
        func n(_ k: AnyNavKey?) -> String { k?.as(Page.self)?.name ?? "-" }
        switch e {
        case let .shown(k, previous, cause): return "shown \(n(k)) after \(n(previous)): \(cause)"
        case let .backStarted(from, source): return "started \(n(from)): \(source)"
        case let .backCancelled(from, source): return "cancelled \(n(from)): \(source)"
        case let .backCompleted(from, to, count, source): return "back \(n(from)) to \(n(to)), \(count): \(source)"
        case let .action(id, key): return "action \(id) on \(n(key))"
        case let .backIntercepted(from, source): return "intercepted \(n(from)): \(source)"
        }
    }
    private func watched(_ stack: NavBackStack, onBack: (() -> Void)? = nil) {
        NavDisplay(backStack: stack, onBack: onBack, onEvent: { self.events.append(self.note($0)) }) { key in
            NavEntry(key: key) {
                if key.as(Page.self)!.name == "Root" { NavigationEventEffect { self.inside.append(self.note($0)) } }
                self.content(key.as(Page.self)!.name)
            }
        }
    }
    private func taken() -> [String] { defer { events = [] }; return events }
    private func swipe(_ t: ComposeUiTest, far: Bool) throws {
        try t.onRoot().performTouchInput { s in
            if far { return s.swipe(start: CGPoint(x: 20, y: 350), end: CGPoint(x: 340, y: 350), durationMillis: 300) }
            s.down(CGPoint(x: 20, y: 350))
            for i in 1...6 { s.moveTo(CGPoint(x: 20 + CGFloat(i) * 12, y: 350), delayMillis: 40) }
            s.advanceEventTime(300); s.moveTo(CGPoint(x: 92, y: 350)); s.up()
        }
        try settle(t)
    }

    /// Every event once and in order, whatever takes the page away.
    func testEachEventComesOnce() throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.watched(self.stack) }
            try t.waitForIdle()
            XCTAssertEqual(taken(), ["shown Root after -: first"])
            XCTAssertEqual(inside, ["shown Root after -: first"], "a listener in a page")
            try push(t, "A")
            XCTAssertEqual(taken(), ["shown A after Root: push"])
            loud.value = true; try settle(t); loud.value = false; try settle(t)
            XCTAssertEqual(taken(), [], "recomposing is no event")

            try swipe(t, far: false)
            XCTAssertEqual(taken(), ["started A: swipe", "cancelled A: swipe"])
            guarded.value = true; try t.waitForIdle()
            try swipe(t, far: true)
            XCTAssertEqual(taken(), ["started A: swipe", "intercepted A: swipe"])
            try back(t, "Root").performClick(); try settle(t)
            XCTAssertEqual(taken(), ["intercepted A: backButton"])
            XCTAssertEqual([asked, stack.count], [2, 2], "listening changes nothing")
            guarded.value = false; try t.waitForIdle()
            try swipe(t, far: true)
            XCTAssertEqual(taken(), ["started A: swipe", "back A to Root, 1: swipe", "shown Root after A: back"])

            extra.value = true; try t.waitForIdle()
            try t.onNodeWithText("Add").performClick(); try t.waitForIdle()
            XCTAssertEqual(taken(), ["action add on Root"])
            XCTAssertEqual(tapped, 1)
            extra.value = false; try t.waitForIdle()

            try push(t, "A"); try push(t, "B"); events = []
            try back(t, "A").performClick(); try settle(t)
            XCTAssertEqual(taken(), ["back B to A, 1: backButton", "shown A after B: back"])
            try push(t, "B"); events = []
            stack.setKeys([stack.keys[0]]); try settle(t)
            XCTAssertEqual(taken(), ["back B to Root, 2: code", "shown Root after B: back"])
            try push(t, "A"); events = []
            stack.replaceTop(Page(name: "C")); try settle(t)
            XCTAssertEqual(taken(), ["shown C after A: replace"])
        }
    }

    /// The same in a NavigationStack and in a NavDisplay: the page stands still, the handler gets the finger's way and how it ended.
    func testAPredictiveHandlerGetsTheSwipe() throws {
        for hosted in [true, false] {
            var steps: [Float] = [], ends: [String] = []
            let nav = NavigationController(), stack = NavBackStack(initial: [AnyNavKey(Page(name: "Root"))])
            let page = {
                PredictiveBackHandler { events in
                    steps = []
                    for await e in events { steps.append(e.progress) }
                    ends.append(Task.isCancelled ? "cancelled" : "done")
                }
                Box(Modifier.fillMaxSize().testTag("page")) { Text("A") }
            }
            try runComposeUiTest(size: size) { t in
                try t.setContent {
                    if hosted {
                        NavDisplay(backStack: stack) { key in
                            NavEntry(key: key) { if key.as(Page.self)!.name == "Root" { Text("Root") } else { page() } }
                        }
                    } else { NavigationStack(controller: nav) { Text("Root") } }
                }
                try t.waitForIdle()
                if hosted { stack.push(Page(name: "A")) } else { nav.push(page) }
                try self.settle(t)
                try self.swipe(t, far: false)
                XCTAssertEqual(ends, ["cancelled"], "hosted \(hosted)")
                XCTAssertGreaterThan(steps.max() ?? 0, 0.08)
                XCTAssertLessThan(steps.max() ?? 1, 0.25)
                try self.swipe(t, far: true)
                XCTAssertEqual(ends, ["cancelled", "done"], "hosted \(hosted)")
                XCTAssertGreaterThan(steps.max() ?? 0, 0.6)
                XCTAssertEqual(steps, steps.sorted())
                XCTAssertEqual(hosted ? stack.count : nav.depth + 1, 2, "the page stays")
                XCTAssertEqual(try t.onNodeWithTag("page").getBoundsInRoot().minX, 0)
            }
        }
    }

    /// The menu of earlier pages, which skips several, asks the page too.
    func testTheBackMenuAsksThePage() throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.watched(self.stack) }
            try t.waitForIdle()
            try push(t, "B"); try push(t, "A"); events = []
            guarded.value = true; try t.waitForIdle()
            @MainActor func choose() throws {
                try back(t, "B").performTouchInput { $0.longClick() }
                try settle(t)
                try t.onAllNodesWithText("Root").onFirst().performClick()
                try settle(t)
            }
            try choose()
            XCTAssertEqual(taken(), ["intercepted A: backMenu"])
            XCTAssertEqual([asked, stack.count], [1, 3])
            guarded.value = false; try t.waitForIdle()
            try choose()
            XCTAssertEqual(taken(), ["back A to Root, 2: backMenu", "shown Root after A: back"])
        }
    }

    /// The app may refuse a back; what it does later on its own is not that back.
    func testARefusedBackIsForgotten() throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.watched(self.stack, onBack: {}) }
            try t.waitForIdle()
            try push(t, "A"); events = []
            try back(t, "Root").performClick(); try settle(t)
            XCTAssertEqual(taken(), [])
            stack.pop(); try settle(t)
            XCTAssertEqual(taken(), ["back A to Root, 1: code", "shown Root after A: back"])
        }
    }

    /// Restored state is not a new visit.
    func testRestoredPagesSaySo() throws {
        var registry = SaveableStateRegistry(), saved: [String: Any] = [:]
        let content: () -> Void = {
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry)) { self.watched(rememberNavBackStack(Page(name: "Root"))) }
        }
        try runComposeUiTest(size: size) { t in
            try t.setContent(content); try t.waitForIdle()
            XCTAssertEqual(taken(), ["shown Root after -: first"])
            saved = registry.performSavePropertyList()
        }
        registry = SaveableStateRegistry(propertyList: saved)
        try runComposeUiTest(size: size) { t in
            try t.setContent(content); try t.waitForIdle()
            XCTAssertEqual(taken(), ["shown Root after -: restored"])
        }
    }
}
