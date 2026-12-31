import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// What the file by file comparison with Compose 1.13.1 found in lazy lists, grids, pagers and scrolling: each of these failed before.
@MainActor
final class CompareLazyTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { content() }
            try check(t)
        }
    }
    private func frame(_ t: ComposeUiTest, _ tag: String) throws -> CGRect { try t.onNodeWithTag(tag).fetchSemanticsNode().unclippedBoundsInRoot }
    private func box(_ tag: String, _ w: CGFloat = 100, _ h: CGFloat = 50) { Box(Modifier.size(w, h).testTag(tag)) {} }
    private func during(_ t: ComposeUiTest, _ block: @escaping @MainActor () async -> Void) throws {
        var done = false
        Task { @MainActor in await block(); done = true }
        for _ in 0..<600 where !done { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.001)); t.mainClock.advanceTimeByFrame(); t.pump() }
        XCTAssertTrue(done); try t.waitForIdle()
    }

    // measureLazyList: constrainHeight(currentMainAxisOffset).
    func testAListIsAsLongAsItsContent() throws {
        try run({
            Column(Modifier.fillMaxSize()) {
                LazyColumn(Modifier.testTag("list"), contentPadding: EdgeInsets(left: 0, top: 10, right: 0, bottom: 5)) { s in s.items(count: 3) { self.box("i\($0)") } }
                LazyVerticalGrid(columns: .fixed(2), Modifier.testTag("grid")) { s in s.items(count: 3) { self.box("g\($0)") } }
                self.box("after")
            }
        }) { t in
            XCTAssertEqual(try self.frame(t, "list").height, 165)
            XCTAssertEqual(try self.frame(t, "grid").height, 100)
            XCTAssertEqual(try self.frame(t, "after").minY, 265)
        }
    }

    // calculateItemsOffsets with hasSpareSpace.
    func testTheArrangementPlacesFewItems() throws {
        for (how, first, last) in [(Arrangement.center, 125.0, 225.0), (.bottom, 250, 350), (.spaceBetween, 0, 350), (.spacedBy(10), 0, 120)] as [(Arrangement, CGFloat, CGFloat)] {
            try run({ LazyColumn(Modifier.fillMaxSize(), verticalArrangement: how) { s in s.items(count: 3) { self.box("i\($0)") } } }) { t in
                XCTAssertEqual(try self.frame(t, "i0").minY, first); XCTAssertEqual(try self.frame(t, "i2").minY, last)
            }
        }
        // Upside down: at the bottom by itself, at the top when told.
        for (how, first) in [(nil, 350), (.top, 100)] as [(Arrangement?, CGFloat)] {
            try run({ LazyColumn(Modifier.fillMaxSize(), reverseLayout: true, verticalArrangement: how) { s in s.items(count: 3) { self.box("i\($0)") } } }) { t in
                XCTAssertEqual(try self.frame(t, "i0").minY, first)
            }
        }
    }

    // LazyListMeasuredItem: the roots of an item follow each other.
    func testAnItemWithSeveralRootsStacksThem() throws {
        for reverse in [false, true] {
            try run({
                LazyColumn(Modifier.fillMaxSize(), reverseLayout: reverse, horizontalAlignment: .end) { s in
                    s.item { self.box("a", 100, 20); self.box("b", 60, 30) }
                    s.item { self.box("c") }
                }
            }) { t in
                let a = try self.frame(t, "a"), b = try self.frame(t, "b"), c = try self.frame(t, "c")
                XCTAssertEqual([a.minY, b.minY, c.minY], reverse ? [380, 350, 300] : [0, 20, 50])
                XCTAssertEqual([a.maxX, b.maxX, c.maxX], [300, 300, 300])
            }
        }
    }

    // Items scrolled into the padding before the content stay until they are off the list.
    func testItemsShowInTheStartPadding() throws {
        let s = LazyListState()
        try run({ LazyColumn(Modifier.fillMaxSize(), state: s, contentPadding: EdgeInsets(left: 0, top: 100, right: 0, bottom: 0)) { l in l.items(count: 30) { self.box("i\($0)") } } }) { t in
            XCTAssertEqual(s.layoutInfo.viewportStartOffset, -100); XCTAssertEqual(s.layoutInfo.viewportEndOffset, 300)
            XCTAssertEqual(s.layoutInfo.visibleItemsInfo.first?.offset, 0)
            for (by, first, shown) in [(60, 1, 0), (60, 2, 0), (40, 3, 1), (-70, 1, 0)] as [(CGFloat, Int, Int)] {
                s.scrollBy(by); try t.waitForIdle()
                XCTAssertEqual(s.firstVisibleItemIndex, first); XCTAssertEqual(s.layoutInfo.visibleItemsInfo.first?.index, shown)
            }
            XCTAssertEqual(try self.frame(t, "i0").minY, 10)
        }
    }

    // reverseLayout: forward is toward higher indices for code, down for a finger; the padding stays where it is.
    func testAListThatStartsAtTheBottom() throws {
        let s = LazyListState()
        try run({ LazyColumn(Modifier.fillMaxSize().testTag("list"), state: s, contentPadding: EdgeInsets(left: 0, top: 0, right: 0, bottom: 20), reverseLayout: true) { l in l.items(count: 100) { self.box("i\($0)") } } }) { t in
            XCTAssertEqual(try self.frame(t, "i0").maxY, 380)
            XCTAssertTrue(s.canScrollForward); XCTAssertFalse(s.canScrollBackward)
            s.scrollBy(120); try t.waitForIdle()
            XCTAssertEqual(s.firstVisibleItemIndex, 2); XCTAssertEqual(s.firstVisibleItemScrollOffset, 20)
            try self.during(t) { await s.animateScrollToItem(5) }
            XCTAssertEqual(s.firstVisibleItemIndex, 5); XCTAssertEqual(s.firstVisibleItemScrollOffset, 0)
            try self.during(t) { await s.animateScrollToItem(90) }
            XCTAssertEqual(try self.frame(t, "i90").maxY, 380, accuracy: 0.5)
            s.scrollToItem(0); try t.waitForIdle()
            try t.onNodeWithTag("list").performTouchInput { $0.swipe(start: CGPoint(x: 50, y: 50), end: CGPoint(x: 50, y: 350), durationMillis: 1000) }
            try t.waitForIdle()
            XCTAssertGreaterThan(s.firstVisibleItemIndex, 3, "the finger pulls the next ones down")
        }
    }

    // ScrollableDefaults.reverseDirection: right to left.
    func testRightToLeftFollowsTheFinger() throws {
        let s = LazyListState(), row = ScrollState()
        try run({
            CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                Column {
                    LazyRow(Modifier.fillMaxWidth().height(50).testTag("list"), state: s) { l in l.items(count: 30) { self.box("i\($0)") } }
                    Row(Modifier.fillMaxWidth().horizontalScroll(row).testTag("row")) { for i in 0..<10 { key(i) { self.box("r\(i)") } } }
                }
            }
        }) { t in
            XCTAssertEqual(try self.frame(t, "i0").maxX, 300); XCTAssertEqual(try self.frame(t, "r0").maxX, 300)
            for tag in ["list", "row"] {
                try t.onNodeWithTag(tag).performTouchInput { $0.swipe(start: CGPoint(x: 50, y: 25), end: CGPoint(x: 250, y: 25), durationMillis: 1000) }
            }
            try t.waitForIdle()
            XCTAssertGreaterThan(s.firstVisibleItemIndex, 0); XCTAssertGreaterThan(row.value, 100)
        }
    }

    // LazyGridDsl.stickyHeader and StickToTopPlacement.
    func testHeadersPinAtTheEdgeAlsoInGrids() throws {
        let s = LazyListState(), g = LazyListState()
        try run({
            Column {
                LazyColumn(Modifier.fillMaxWidth().height(200), state: s, contentPadding: EdgeInsets(left: 0, top: 50, right: 0, bottom: 0)) { l in
                    l.stickyHeader { self.box("h", 100, 20) }; l.items(count: 30) { self.box("i\($0)") }
                }
                LazyVerticalGrid(columns: .fixed(3), Modifier.fillMaxWidth().height(200).testTag("grid"), state: g) { l in
                    l.stickyHeader { Box(Modifier.fillMaxWidth().height(20).testTag("gh")) {} }; l.items(count: 90) { self.box("g\($0)") }
                }
            }
        }) { t in
            XCTAssertEqual(try self.frame(t, "h").minY, 50); XCTAssertEqual(try self.frame(t, "gh").width, 300); XCTAssertEqual(try self.frame(t, "g0").minY, 220)
            s.scrollBy(300); g.scrollBy(300); try t.waitForIdle()
            XCTAssertEqual(try self.frame(t, "h").minY, 0); XCTAssertEqual(try self.frame(t, "gh").minY, 200)
        }
    }

    // LazyGridSlots: the arrangement places the lanes too.
    func testLanesFollowTheArrangement() throws {
        try run({ LazyVerticalGrid(columns: .fixedSize(80), Modifier.fillMaxWidth(), horizontalArrangement: .center) { s in s.items(count: 3) { i in Box(Modifier.height(20).testTag("g\(i)")) {} } } }) { t in
            XCTAssertEqual(try self.frame(t, "g0").minX, 30); XCTAssertEqual(try self.frame(t, "g2").minX, 190)
            XCTAssertEqual(try self.frame(t, "g0").width, 80, "a cell is as wide as its column")
        }
    }

    func testATallStaggeredItemStays() throws {
        let s = LazyListState()
        try run({ LazyVerticalStaggeredGrid(columns: .fixed(2), Modifier.fillMaxSize(), state: s) { l in l.items(count: 60) { i in self.box("s\(i)", 100, i == 0 ? 1500 : 100) } } }) { t in
            s.scrollBy(900); try t.waitForIdle()
            XCTAssertEqual(try self.frame(t, "s0").minY, -900)
        }
    }

    func testAnItemFillsPartOfTheList() throws {
        try run({ LazyColumn(Modifier.fillMaxSize(), contentPadding: EdgeInsets(left: 10, top: 40, right: 10, bottom: 0)) { s in
            s.item { Box(Modifier.fillParentMaxHeight(0.5).fillParentMaxWidth().testTag("half")) {} }
        } }) { t in
            XCTAssertEqual(try self.frame(t, "half"), CGRect(x: 10, y: 40, width: 280, height: 180))
        }
    }

    // MutatorMutex: a finger ends an animation, and no animation starts under a finger.
    func testAFingerEndsAnAnimatedScroll() throws {
        let s = LazyListState()
        try run({ LazyColumn(Modifier.fillMaxSize().testTag("list"), state: s) { l in l.items(count: 1000) { self.box("i\($0)") } } }) { t in
            var ended = false
            t.mainClock.autoAdvance = false
            Task { @MainActor in await s.animateScrollToItem(900); ended = true }
            for _ in 0..<2 { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.002)); t.mainClock.advanceTimeByFrame(); t.pump() }
            XCTAssertFalse(ended)
            try t.onNodeWithTag("list").performTouchInput { p in
                p.down(CGPoint(x: 50, y: 100)); p.moveTo(CGPoint(x: 50, y: 130)); p.moveTo(CGPoint(x: 50, y: 140))
                p.advanceEventTime(16)
                let at = s.firstVisibleItemIndex
                s.scrollToItem(5)
                for _ in 0..<10 { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.002)); p.advanceEventTime(16) }
                XCTAssertEqual(s.firstVisibleItemIndex, at, "nothing else moves it")
                p.up()
            }
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertTrue(ended); XCTAssertLessThan(s.firstVisibleItemIndex, 890)
        }
    }

    func testMutatorMutex() throws {
        try run({}) { t in
            let m = MutatorMutex(); var log: [String] = []
            Task { @MainActor in
                let r: Int? = await m.mutate { while !Task.isCancelled { await Task.yield() }; log.append("ended"); return 1 }
                XCTAssertNil(r)
            }
            for _ in 0..<5 { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.002)) }
            XCTAssertFalse(m.tryMutate {})
            let turn = m.take(.userInput)
            XCTAssertNotNil(turn); XCTAssertNil(m.take(.default))
            for _ in 0..<5 { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.002)) }
            XCTAssertEqual(log, ["ended"])
            m.end(turn); XCTAssertTrue(m.tryMutate {})
        }
    }

    // PagerSnapLayoutInfoProvider: the limit counts from the page the flick starts on.
    func testAFlickAfterALongDragGoesOn() throws {
        let state = PagerState(listState: LazyListState(), pageCount: { 10 })
        try run({ HorizontalPager(state: state, Modifier.fillMaxSize().testTag("pager"), pageSize: .fixed(100)) { i in self.box("p\(i)", 100, 50) } }) { t in
            try t.onNodeWithTag("pager").performTouchInput { p in
                // A little over two pages: with no throw it would come to rest on page 2.
                p.swipeWithVelocity(start: CGPoint(x: 290, y: 200), end: CGPoint(x: 60, y: 200), endVelocity: 900, durationMillis: 600)
            }
            try t.waitForIdle()
            XCTAssertEqual(state.currentPage, 3)
        }
    }

    // Scrollable.kt: the state hears the finger's own direction; the content's with reverseDirection.
    func testScrollableHearsTheFinger() throws {
        for (reverse, sign) in [(false, 1), (true, -1)] as [(Bool, CGFloat)] {
            var sum: CGFloat = 0
            try run({
                let s = rememberScrollableState { d in sum += d; return d }
                Box(Modifier.fillMaxSize().scrollable(s, orientation: .vertical, reverseDirection: reverse).testTag("box")) {}
            }) { t in
                try t.onNodeWithTag("box").performTouchInput { $0.swipe(start: CGPoint(x: 50, y: 50), end: CGPoint(x: 50, y: 250), durationMillis: 1000) }
                try t.waitForIdle()
                XCTAssertGreaterThan(sum * sign, 100)
            }
        }
    }

    /// Both axes at once; what is around it scrolls first, and the throw goes on the way the finger went.
    func testScrollable2D() throws {
        final class Parent: NestedScrollConnection {
            var seen = CGPoint.zero
            func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
                guard source == .userInput else { return .zero }
                seen.x += available.x; seen.y += available.y; return CGPoint(x: available.x / 2, y: 0)
            }
        }
        var sum = CGPoint.zero
        let state = DefaultScrollable2DState { sum.x += $0.x; sum.y += $0.y; return $0 }, parent = Parent()
        try run({ Box(Modifier.fillMaxSize().nestedScroll(parent).scrollable2D(state).testTag("box")) {} }) { t in
            try t.onNodeWithTag("box").performTouchInput {
                $0.down(CGPoint(x: 20, y: 20)); for i in 1...10 { $0.moveTo(CGPoint(x: 20 + 4 * i, y: 20 + 8 * i)) }
            }
            try t.waitForIdle()
            XCTAssertTrue(state.isScrollInProgress)
            XCTAssertGreaterThan(parent.seen.y, 50)
            XCTAssertEqual(sum.x, parent.seen.x / 2, accuracy: 0.5); XCTAssertEqual(sum.y, parent.seen.y, accuracy: 0.5)
            let before = sum
            try t.onNodeWithTag("box").performTouchInput { $0.up() }
            try t.waitForIdle()
            XCTAssertFalse(state.isScrollInProgress)
            XCTAssertGreaterThan(sum.y, before.y); XCTAssertGreaterThan(sum.x, before.x)
        }
    }
    /// The content follows the finger whichever way the container is written.
    func testScrollableAreaGoesWithTheFinger() throws {
        for (orientation, rtl, sign) in [(Orientation.vertical, false, 1.0), (.vertical, true, 1.0), (.horizontal, false, 1.0), (.horizontal, true, -1.0)] {
            var sum: CGFloat = 0
            let state = DefaultScrollableState { sum += $0; return $0 }
            try run({
                CompositionLocalProvider(LocalLayoutDirection.provides(rtl ? .rtl : .ltr)) {
                    Box(Modifier.fillMaxSize().testTag("box").scrollableArea(state, orientation: orientation)) {}
                }
            }) { t in
                let end = orientation == .vertical ? CGPoint(x: 50, y: 10) : CGPoint(x: 10, y: 50)
                try t.onNodeWithTag("box").performTouchInput { $0.swipe(start: CGPoint(x: 50, y: 50), end: end, durationMillis: 800) }
                try t.waitForIdle()
                XCTAssertGreaterThan(sum * sign, 10, "\(orientation) \(rtl)")
            }
        }
    }

    private final class Recorder: ScrollScope {
        nonisolated(unsafe) var at: CGFloat = 0
        func scrollBy(_ pixels: CGFloat) -> CGFloat { at += pixels; return pixels }
    }
    private struct Grid50: SnapLayoutInfoProvider {
        let scope: Recorder
        func calculateSnapOffset(velocity: CGFloat) -> CGFloat {
            let x = scope.at / 50
            return ((abs(velocity) < 400 ? x.rounded() : velocity > 0 ? x.rounded(.up) : x.rounded(.down)) - x) * 50
        }
    }
    /// A throw coasts, then lands exactly on a snap place; the distance it tells ends at 0.
    @MainActor func testSnapFlingOfALayoutOfYourOwn() async {
        for v: CGFloat in [0, 100, 900, -2500] {
            let scope = Recorder(), clock = FrameClock()
            scope.at = 20
            var left: CGFloat = -1, done = false
            let fling = snapFlingBehavior(snapLayoutInfoProvider: Grid50(scope: scope), decayAnimationSpec: exponentialDecay(frictionMultiplier: 0.5),
                                          snapAnimationSpec: .spring(stiffness: Spring.StiffnessMediumLow))
            let run = Task { @MainActor in _ = await fling.performFling(scope, initialVelocity: v, clock: clock) { left = $0 }; done = true }
            var t: Int64 = 0
            for _ in 0..<2000 where !done { await Task.yield(); t += 16_666_667; clock.sendFrame(t) }
            await run.value
            XCTAssertEqual(left, 0); XCTAssertEqual((scope.at / 50).rounded() * 50, scope.at, accuracy: 0.05, "velocity \(v)")
            if v == -2500 { XCTAssertLessThan(scope.at, -200) }
        }
    }
    func testSnapPositions() {
        func p(_ s: SnapPosition) -> CGFloat { s.position(layoutSize: 300, itemSize: 60, beforeContentPadding: 20, afterContentPadding: 40, itemIndex: 0, itemCount: 9) }
        XCTAssertEqual(p(.start), 0); XCTAssertEqual(p(.center), 90); XCTAssertEqual(p(.end), 180)
    }
    @MainActor func testScrollable2DStateTakesTurns() async {
        var at = CGPoint.zero
        let state = DefaultScrollable2DState { at.x += $0.x; at.y += $0.y; return $0 }
        await state.scroll(.userInput) { s in _ = s.scrollBy(CGPoint(x: 3, y: 4)); XCTAssertTrue(state.isScrollInProgress) }
        XCTAssertEqual(at, CGPoint(x: 3, y: 4)); XCTAssertFalse(state.isScrollInProgress)
    }

    // LazyLayoutBeyondBoundsProviderModifierNode: one item more each time, until the block has what it looks for.
    func testALayoutBeyondBoundsComposesItemByItem() throws {
        let s = LazyListState(); var composed = Set<Int>()
        try run({ LazyColumn(Modifier.fillMaxSize(), state: s) { l in l.items(count: 100) { i in composed.insert(i); self.box("i\(i)") } } }) { t in
            let host = try XCTUnwrap(s.node?.lazyHost)
            var steps = 0
            let found: Bool? = host.layout(.after) { _ in steps += 1; return composed.contains(10) ? true : nil }
            XCTAssertEqual(found, true); XCTAssertEqual(steps, 3); XCTAssertFalse(composed.contains(11))
            // Not across the list, and two viewports at most.
            steps = 0
            XCTAssertNil(host.layout(.left) { _ -> Bool? in steps += 1; return nil }); XCTAssertEqual(steps, 0)
            XCTAssertNil(host.layout(.after) { _ -> Bool? in steps += 1; return nil }); XCTAssertEqual(steps, 16)
            try t.waitForIdle()
            XCTAssertEqual(s.firstVisibleItemIndex, 0); XCTAssertEqual(s.layoutInfo.visibleItemsInfo.last?.index, 7)
        }
    }
    /// A key pressed while the list still glides: the scroll that waits mustn't keep the next item out.
    func testALayoutBeyondBoundsWhileTheListScrolls() throws {
        let s = LazyListState(); var composed = Set<Int>()
        try run({ LazyColumn(Modifier.fillMaxSize(), state: s) { l in l.items(count: 100) { i in composed.insert(i); self.box("i\(i)") } } }) { t in
            let host = try XCTUnwrap(s.node?.lazyHost), last = try XCTUnwrap(s.layoutInfo.visibleItemsInfo.last?.index)
            _ = s.dispatchRawDelta(3); try t.waitForIdle()
            let edge = max(last, s.layoutInfo.visibleItemsInfo.last?.index ?? 0)
            _ = s.dispatchRawDelta(3)
            var steps = 0
            let found: Bool? = host.layout(.after) { _ in steps += 1; return host.focusOrder.count > edge + 1 ? true : nil }
            XCTAssertEqual(found, true); XCTAssertEqual(steps, 1)
        }
    }
}
extension CompareLazyTests {
    // lazyLayoutSemantics: indexForKey, which performScrollToKey asks.
    func testScrollingToAKey() throws {
        let s = LazyListState()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { LazyColumn(Modifier.fillMaxSize().testTag("list"), state: s) { l in l.items(Array(0..<100), key: { "k\($0)" }) { i in Box(Modifier.size(100, 50)) {} } } }
            try t.onNodeWithTag("list").performScrollToKey("k40")
            try t.waitForIdle()
            XCTAssertEqual(s.firstVisibleItemIndex, 40)
            XCTAssertThrowsError(try t.onNodeWithTag("list").performScrollToKey("none"))
        }
    }
}
extension CompareLazyTests {
    // PagerState: the current page is the one nearest the snap position, and the initial fraction is kept.
    func testPagerSnapPositionAndInitialFraction() throws {
        var state: PagerState?
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let s = rememberPagerState(pageCount: { 10 })
                let _ = { state = s }()
                HorizontalPager(state: s, Modifier.fillMaxSize(), pageSize: .fixed(100), snapPosition: .center) { _ in }
            }
            let s = try XCTUnwrap(state)
            XCTAssertEqual(s.currentPage, 1); XCTAssertEqual(s.currentPageOffsetFraction, 0)
            XCTAssertEqual(s.getOffsetDistanceInPages(3), 2)
            s.scrollToPage(4); try t.waitForIdle()
            XCTAssertEqual(s.currentPage, 4); XCTAssertEqual(s.listState.firstVisibleItemIndex, 3)
        }
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let s = rememberPagerState(initialPage: 2, initialPageOffsetFraction: 0.25, pageCount: { 10 })
                let _ = { state = s }()
                HorizontalPager(state: s, Modifier.fillMaxSize()) { _ in }
            }
            let s = try XCTUnwrap(state)
            XCTAssertEqual(s.currentPage, 2); XCTAssertEqual(s.currentPageOffsetFraction, 0.25)
        }
    }

    func testPagerSnapDistanceAtMost() {
        let d = PagerSnapDistance.atMost(2)
        XCTAssertEqual(d.calculateTargetPage(5, 12, 1000, 100, 0), 7)
        XCTAssertEqual(d.calculateTargetPage(5, 0, -1000, 100, 0), 3)
        XCTAssertEqual(d.calculateTargetPage(5, 6, 1000, 100, 0), 6)
    }
}
private final class SavingProvider: LazyLayoutItemProvider {
    var values: [Int: MutableState<Int>] = [:]
    var itemCount: Int { 30 }
    func Item(_ index: Int, key: AnyHashable) {
        let v = rememberSaveable { mutableStateOf(0) }
        values[index] = v
        Box(Modifier.size(100, 50)) {}
    }
}
extension CompareLazyTests {
    // LazySaveableStateHolder: an item of a custom lazy layout has its saved state again when it comes back.
    func testACustomLazyLayoutKeepsSaveableState() throws {
        let provider = SavingProvider(), first = mutableStateOf(0)
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let at = first.value
                LazyLayout(itemProvider: { provider }, Modifier.fillMaxSize(), maxSlotsToRetainForReuse: 2) { scope, c in
                    let placeables = (at..<at + 3).flatMap { scope.measure($0, Constraints()) }
                    return scope.layout(c.maxW, c.maxH) { p in for (i, x) in placeables.enumerated() { x.place(x: 0, y: CGFloat(i) * 50) } }
                }
            }
            provider.values[0]?.value = 7
            first.value = 10; try t.waitForIdle()
            provider.values[0] = nil
            first.value = 0; try t.waitForIdle()
            XCTAssertEqual(provider.values[0]?.value, 7)
            XCTAssertEqual(provider.values[1]?.value, 0)
        }
    }

    /// Items without a key of their own are saved with the screen, as Compose's DefaultLazyKey can be.
    func testItemsWithoutKeysAreSavedWithTheScreen() throws {
        let provider = SavingProvider()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            let tester = StateRestorationTester(t)
            try tester.setContent {
                LazyLayout(itemProvider: { provider }, Modifier.fillMaxSize()) { scope, c in
                    let placeables = (0..<3).flatMap { scope.measure($0, Constraints()) }
                    return scope.layout(c.maxW, c.maxH) { p in for (i, x) in placeables.enumerated() { x.place(x: 0, y: CGFloat(i) * 50) } }
                }
            }
            provider.values[1]?.value = 7
            provider.values[1] = nil
            try tester.emulateSaveAndRestore()
            XCTAssertEqual(provider.values[1]?.value, 7)
            XCTAssertEqual(provider.values[2]?.value, 0)
        }
    }

    // LazyGridScope.items(count:span:) and stickyHeader's index.
    func testGridSpansByCountAndStickyHeaderIndex() throws {
        var header = -1
        try run({
            LazyVerticalGrid(columns: .fixed(3), Modifier.fillMaxSize()) { l in
                l.items(count: 2, span: { s, _ in GridItemSpan(s.maxLineSpan) }) { self.box("i\($0)", 10, 20) }
                l.stickyHeader { index in header = index; self.box("h", 10, 20) }
            }
        }) { t in
            XCTAssertEqual(try self.frame(t, "i1").minY, 20)
            XCTAssertEqual(header, 2)
        }
    }
}
extension CompareLazyTests {
    // LazyStaggeredGridLaneInfo: items added at the end don't move what is on screen to other lanes.
    func testAStaggeredGridKeepsItsLanesWhenItemsAreAdded() throws {
        let count = mutableStateOf(40), state = LazyStaggeredGridState()
        try run({
            let n = count.value
            LazyVerticalStaggeredGrid(columns: .fixed(2), Modifier.fillMaxSize(), state: state) { l in
                l.items(count: n) { self.box("i\($0)", 10, CGFloat(30 + ($0 * 37) % 90)) }
            }
        }) { t in
            state.scrollBy(400); try t.waitForIdle()
            let before = state.layoutInfo.visibleItemsInfo.map { [CGFloat($0.index), $0.offset, $0.crossOffset] }
            count.value = 80; try t.waitForIdle()
            let after = state.layoutInfo.visibleItemsInfo.map { [CGFloat($0.index), $0.offset, $0.crossOffset] }
            XCTAssertEqual(Array(after.prefix(before.count)), before)
        }
    }

    // LazyGridLayoutInfo.maxSpan.
    func testGridLayoutInfoHasItsMaxSpan() throws {
        let state = LazyGridState()
        try run({ LazyVerticalGrid(columns: .fixed(3), Modifier.fillMaxSize(), state: state) { l in l.items(count: 9) { self.box("i\($0)", 10, 20) } } }) { _ in
            XCTAssertEqual(state.layoutInfo.maxSpan, 3)
        }
    }

    func testAPositionSurvivesAFirstLayoutOfZeroHeight() throws {
        let height = mutableStateOf(CGFloat(0)), state = LazyListState(firstVisibleItemIndex: 20)
        try run({ LazyColumn(Modifier.width(100).height(height.value), state: state) { s in s.items(count: 100) { self.box("i\($0)") } } }) { t in
            height.value = 200
            try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 20)
        }
    }
}
