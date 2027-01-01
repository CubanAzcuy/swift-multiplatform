import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// NavigationStack under interruption: any push, pop, swipe or path change may arrive during another's animation.
@MainActor
final class NavigationTests: XCTestCase {
    private let size = CGSize(width: 400, height: 700)
    private func page(_ name: String) -> () -> Void { { NavigationTitle(name); Text("\(name) body") } }

    private func run(_ body: @MainActor (ComposeUiTest, NavigationController) throws -> Void) throws {
        let nav = NavigationController()
        try runComposeUiTest(size: size) { t in
            try t.setContent { NavigationStack(controller: nav, root: self.page("Root")) }
            try body(t, nav)
        }
    }
    private func settle(_ t: ComposeUiTest) throws { t.mainClock.advanceTimeBy(1500); try t.waitForIdle() }

    /// The old controller removed the last page when a pop finished: the page pushed meanwhile.
    func testPushDuringPopKeepsTheNewPage() throws {
        try run { t, nav in
            nav.push(page("A")); try settle(t)
            t.mainClock.autoAdvance = false
            nav.pop(); t.mainClock.advanceTimeBy(80)
            XCTAssertNotNil(nav.outgoing.value)
            nav.push(page("B")); t.mainClock.autoAdvance = true
            try settle(t)
            XCTAssertEqual(nav.depth, 1)
            try t.onNodeWithText("B body").assertExists()
            try t.onNodeWithText("A body").assertDoesNotExist()
        }
    }

    func testTwoQuickPopsLeaveTwoPages() throws {
        try run { t, nav in
            nav.push(page("A")); try settle(t)
            nav.push(page("B")); try settle(t)
            t.mainClock.autoAdvance = false
            nav.pop(); t.mainClock.advanceTimeBy(60); nav.pop()
            t.mainClock.autoAdvance = true
            try settle(t)
            XCTAssertEqual(nav.depth, 0)
            try t.onNodeWithText("Root body").assertExists()
            try t.onNodeWithText("A body").assertDoesNotExist()
        }
    }

    func testPopDuringPushTurnsRoundWhereItIs() throws {
        try run { t, nav in
            t.mainClock.autoAdvance = false
            nav.push(page("A")); t.mainClock.advanceTimeBy(120)
            let p = nav.progress.value
            XCTAssertGreaterThan(p, 0.05); XCTAssertLessThan(p, 0.99)
            nav.pop()
            XCTAssertEqual(nav.progress.value, p, accuracy: 0.001, "no jump")
            t.mainClock.autoAdvance = true
            try settle(t)
            XCTAssertEqual(nav.depth, 0)
            XCTAssertNil(nav.outgoing.value)
        }
    }

    func testPopToRootFromDeep() throws {
        try run { t, nav in
            for n in ["A", "B", "C"] { nav.push(page(n)); try settle(t) }
            nav.popToRoot(); try settle(t)
            XCTAssertEqual(nav.depth, 0)
            try t.onNodeWithText("Root body").assertExists()
        }
    }

    /// The path is the truth, however fast it changes.
    func testPathChangesDuringATransition() throws {
        let path = mutableStateOf([String]())
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                NavigationStack(path: path, root: self.page("Root")) { (v: String) in self.page(v)() }
            }
            for next in [["A"], ["A", "B"], ["A"], ["C"], [], ["D", "E"], ["D"]] {
                t.mainClock.autoAdvance = false
                path.value = next
                t.mainClock.advanceTimeBy(50)
            }
            t.mainClock.autoAdvance = true
            try settle(t)
            XCTAssertEqual(path.value, ["D"])
            try t.onNodeWithText("D body").assertExists()
            for gone in ["A", "B", "C", "E", "Root"] { try t.onNodeWithText("\(gone) body").assertDoesNotExist() }
            try t.onNodeWithContentDescription("Root").performClick()                  // the back button
            try settle(t)
            XCTAssertEqual(path.value, [])
            try t.onNodeWithText("Root body").assertExists()
        }
    }

    // MARK: Back action

    func testBackSwipeIsMirroredRightToLeft() throws {
        let nav = NavigationController()
        try runComposeUiTest(size: size) { t in
            try t.setContent { CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) { NavigationStack(controller: nav, root: self.page("Root")) } }
            nav.push(self.page("A")); try self.settle(t)
            try self.swipe(t, CGPoint(x: 390, y: 400), CGPoint(x: 80, y: 400))
            XCTAssertEqual(nav.depth, 0)
        }
    }

    private func swipe(_ t: ComposeUiTest, _ a: CGPoint, _ b: CGPoint) throws {
        try t.onRoot().performTouchInput { s in s.swipe(start: a, end: b, durationMillis: 150) }
        try settle(t)
    }

    func testCoverGoesBackOnSwipeDownOnly() throws {
        try run { t, nav in
            nav.push(presentation: .cover, page("Cover")); try settle(t)
            try swipe(t, CGPoint(x: 80, y: 400), CGPoint(x: 380, y: 400))
            XCTAssertEqual(nav.depth, 1, "a sideways swipe leaves a cover alone")
            try swipe(t, CGPoint(x: 200, y: 200), CGPoint(x: 200, y: 600))
            XCTAssertEqual(nav.depth, 0)
        }
    }

    /// Content at its top pulls the cover down; content that can still scroll back scrolls.
    func testPullingScrolledContentScrollsBeforeTheCoverMoves() throws {
        let scroll = ScrollState(initial: 200)
        try run { t, nav in
            nav.push(presentation: .cover) {
                NavigationTitle("Cover", displayMode: .inline)
                Column(Modifier.fillMaxSize().verticalScroll(scroll)) { for i in 0..<60 { Text("Row \(i)") } }
            }
            try settle(t)
            try t.onRoot().performTouchInput { s in s.swipe(start: CGPoint(x: 200, y: 300), end: CGPoint(x: 200, y: 400), durationMillis: 600) }
            try settle(t)
            XCTAssertEqual(nav.depth, 1)
            XCTAssertLessThan(scroll.value, 200)
            _ = scroll.dispatchRawDelta(-1000)
            try swipe(t, CGPoint(x: 200, y: 200), CGPoint(x: 200, y: 640))
            XCTAssertEqual(nav.depth, 0, "at the top, the pull takes the cover back")
        }
    }

    /// The same over a list of tappable rows, slowly, from a row (2026-12-23: the row kept the finger).
    func testCoverGoesBackWhenPulledByAListRow() throws {
        try run { t, nav in
            nav.push(page("Detail")); try settle(t)
            nav.push(presentation: .cover) {
                NavigationTitle("Cover", displayMode: .inline)
                SwiftMultiplatformCupertino.List { Section("Options") { for i in 0..<5 { NavigationLink("Row \(i)") { Text("Next") } } } }
            }
            try settle(t)
            try t.onRoot().performTouchInput { s in s.swipe(start: CGPoint(x: 200, y: 300), end: CGPoint(x: 200, y: 780), durationMillis: 900) }
            try settle(t)
            XCTAssertEqual(nav.depth, 1)
        }
    }

    func testFullScreenCoverSwipesAway() throws {
        for allowed in [true, false] {
            let shown = mutableStateOf(true)
            try runComposeUiTest(size: size) { t in
                try t.setContent {
                    Text("home")
                    FullScreenCover(isPresented: shown, swipeToDismiss: allowed) { Text("cover body") }
                }
                try settle(t)
                try swipe(t, CGPoint(x: 200, y: 200), CGPoint(x: 200, y: 600))
                XCTAssertEqual(shown.value, !allowed)
                shown.value = true; try settle(t)
                try t.onNodeWithText("cover body").assertIsDisplayed()          // comes back in place after a swipe
            }
        }
    }

    /// Row 0's and the large title's distance from where they rest.
    private func withTitledList(_ body: @MainActor (ComposeUiTest, ComposeView, _ row: () throws -> CGFloat, _ title: () throws -> CGFloat) throws -> Void) throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                NavigationStack {
                    NavigationTitle("Big title")
                    List { Section { for i in 0..<40 { key(i) { ListRow { Text("Row \(i)") } } } } }
                }
            }
            t.mainClock.autoAdvance = false
            let row = { try t.onNodeWithText("Row 0").getBoundsInRoot().minY }
            // The large one is the lower of the two.
            let title = { try t.onAllNodesWithText("Big title").fetchSemanticsNodes().map(\.boundsInRoot.maxY).max() ?? 0 }
            let row0 = try row(), title0 = try title()
            try body(t, t.view!, { try row() - row0 }, { try title() - title0 })
        }
    }

    /// The title used to stay while the list was pulled down, kept the way back to itself, and sprang back on its own.
    func testLargeTitleMovesWithTheRubberBand() throws {
        try withTitledList { t, v, row, title in
            let p = CGPoint(x: 200, y: 400)
            v.performScrollDrag(at: p, delta: 200); t.mainClock.advanceTimeByFrame()
            let pulled = try row()
            XCTAssertGreaterThan(pulled, 60)
            XCTAssertEqual(try title(), pulled, accuracy: 1, "pulled together")
            v.performScrollDrag(at: p, delta: -100); t.mainClock.advanceTimeByFrame()
            XCTAssertLessThan(try row(), pulled - 25, "pushing back moves the list at once")
            XCTAssertEqual(try title(), try row(), accuracy: 1, "pushed back together")
            v.performScrollDrag(at: p, delta: 0, steps: 1, releaseVelocity: 0)
            for _ in 0..<20 {
                t.mainClock.advanceTimeByFrame()
                XCTAssertEqual(try title(), try row(), accuracy: 1, "one spring")
            }
            t.mainClock.advanceTimeBy(1500)
            XCTAssertEqual(try row(), 0, accuracy: 0.5)
        }
    }

    /// As measured on SwiftUI (iOS 26.5).
    func testHalfOpenTitleSnapsLikeNative() throws {
        for (distance, speed, shuts) in [(22.0, 60.0, false), (32, 60, true), (20, 220, false)] {
            try withTitledList { t, v, row, _ in
                v.performScrollDrag(at: CGPoint(x: 200, y: 400), delta: -CGFloat(distance), releaseVelocity: -CGFloat(speed))
                t.mainClock.advanceTimeByFrame()
                var last = try row(), turns = 0
                for _ in 0..<90 {
                    t.mainClock.advanceTimeByFrame()
                    let y = try row()
                    if (y - last) * (shuts ? 1 : -1) > 0.5 { turns += 1 }
                    last = y
                }
                XCTAssertEqual(last, shuts ? -CupertinoMetrics.largeTitleHeight : 0, accuracy: 1, "\(distance) pt at \(speed)")
                XCTAssertEqual(turns, 0, "one movement: \(distance) pt at \(speed)")
            }
        }
    }

    func testAutomaticTitleTakesThePreviousPagesMode() throws {
        try run { t, nav in
            nav.push(page("A")); try settle(t)
            XCTAssertTrue(nav.isLargeTitle(nav.pages.value[0]))
            nav.push { NavigationTitle("B", displayMode: .inline) }; try settle(t)
            nav.push(page("C")); try settle(t)
            XCTAssertFalse(nav.isLargeTitle(nav.pages.value[2]), "after an inline page")
            nav.push(presentation: .cover, page("D")); try settle(t)
            XCTAssertTrue(nav.isLargeTitle(nav.pages.value[3]), "a cover starts over")
        }
    }

    func testBackHandlerTakesOverButtonSwipeAndDismiss() throws {
        let guarded = mutableStateOf(true)
        var asked = 0
        var dismiss = DismissAction.none
        try run { t, nav in
            nav.push {
                NavigationTitle("Edit"); Text("Edit body")
                dismiss = LocalDismiss.current
                BackHandler(enabled: guarded.value) { asked += 1 }
            }
            try settle(t)
            try t.onNodeWithContentDescription("Root").performClick(); try settle(t)
            XCTAssertEqual(asked, 1)
            try swipe(t, CGPoint(x: 100, y: 400), CGPoint(x: 390, y: 400))
            XCTAssertEqual(asked, 2)
            XCTAssertEqual(nav.progress.value, 1, accuracy: 0.001, "the page returns")
            dismiss(); try settle(t)
            XCTAssertEqual(asked, 3)
            XCTAssertEqual(nav.depth, 1)
            guarded.value = false; try settle(t)
            dismiss(); try settle(t)
            XCTAssertEqual(nav.depth, 0)
        }
    }

    /// `NavigationScaffold` in the app's own navigation: button and swipe both report `onBack`.
    func testScaffoldReportsBack() throws {
        for swipes in [false, true] {
            let shown = mutableStateOf(true)
            try runComposeUiTest(size: size) { t in
                try t.setContent {
                    Box(Modifier.fillMaxSize()) {
                        Text("home")
                        if shown.value { NavigationScaffold("Detail", onBack: { shown.value = false }) { Text("detail body") } }
                    }
                }
                try t.onNodeWithText("detail body").assertExists()
                if swipes { try swipe(t, CGPoint(x: 100, y: 400), CGPoint(x: 390, y: 400)) }
                else { try t.onNodeWithContentDescription("Back").performClick(); try settle(t) }
                XCTAssertFalse(shown.value)
                try t.onNodeWithText("detail body").assertDoesNotExist()
            }
        }
    }

    func testHostSeesWhetherComposeCanGoBack() throws {
        try run { t, nav in
            let d = try XCTUnwrap(t.view).backDispatcher
            XCTAssertFalse(d.canGoBack); XCTAssertFalse(d.goBack())
            nav.push(page("A")); try settle(t)
            XCTAssertTrue(d.canGoBack); XCTAssertTrue(d.goBack()); try settle(t)
            XCTAssertEqual(nav.depth, 0)
        }
    }
}
