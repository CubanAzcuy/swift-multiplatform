import XCTest
import ComposeNavigation
import ComposeNavigationUI
@testable import MetalCompose
import MetalComposeRuntime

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
            if extra.value { ToolbarItem(placement: .primaryAction) { ToolbarButton("Add") { self.tapped += 1 } } }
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
        XCTAssertEqual(shown, expected)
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
            XCTAssertLessThanOrEqual(bodies["Root"]! - before, 8, "\(bodies)")
        }
    }
}
