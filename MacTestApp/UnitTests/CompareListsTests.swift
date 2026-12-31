import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// The second pass over lazy lists and gestures against Compose 1.13.1.
@MainActor
final class CompareListsTests: XCTestCase {
    private func wait(_ block: @escaping @MainActor () async -> Void) {
        let done = expectation(description: "done")
        Task { @MainActor in await block(); done.fulfill() }
        self.wait(for: [done], timeout: 10)
    }

    // UpdatableAnimationState: to zero, and a value set in afterFrame is gone to as well.
    func testAnUpdatableAnimationFollowsItsValue() {
        wait {
            let a = UpdatableAnimationState(.spring())
            a.value = 100
            var t: Int64 = 0, moved: Float = 0, frames = 0
            await a.animateToZero({ t += 16_000_000; return t }, beforeFrame: { moved += $0 }, afterFrame: {
                frames += 1
                if frames == 5 { a.value += 50 }
            })
            XCTAssertEqual(moved, 150, accuracy: 0.5)
            XCTAssertEqual(a.value, 0)
        }
    }

    // BringIntoViewRequestPriorityQueue: the smallest last; one apart from the newest gives it up.
    func testBringIntoViewRequestsAreOrderedByContainment() {
        let q = BringIntoViewRequestPriorityQueue()
        var given: [String] = [], done: [String] = []
        func add(_ name: String, _ r: CGRect) {
            _ = q.enqueue(.init({ r }) { if $0 { done.append(name) } else { given.append(name) } })
        }
        add("mid", CGRect(x: 0, y: 0, width: 10, height: 50))
        add("small", CGRect(x: 0, y: 10, width: 10, height: 10))
        add("big", CGRect(x: 0, y: 0, width: 10, height: 100))
        var order: [CGFloat] = []
        q.forEachFromSmallest { order.append($0!.height); return true }
        XCTAssertEqual(order, [10, 50, 100])
        add("apart", CGRect(x: 0, y: 500, width: 10, height: 10))
        XCTAssertEqual(given, ["small", "mid", "big"])
        q.resumeAndRemoveAll()
        XCTAssertEqual(done, ["apart"])
    }

    // ContentInViewNode: a target that moves while it is scrolled to is followed.
    func testContentInViewFollowsAMovingTarget() {
        wait {
            let node = ContentInViewNode(vertical: true, spec: DefaultBringIntoViewSpec()) { CGSize(width: 100, height: 200) }
            var scrolled: CGFloat = 0, top: CGFloat = 300, t: Int64 = 0, frames = 0
            var animation: Task<Void, Never>?
            let shown = await node.bringChildIntoView({ CGRect(x: 0, y: top - scrolled, width: 100, height: 50) }) {
                animation = Task { @MainActor in
                    await node.animate({ t += 16_000_000; frames += 1; if frames == 4 { top = 400 }; return t },
                                       scroll: { scrolled += $0; return $0 })
                }
            }
            await animation?.value
            XCTAssertTrue(shown)
            XCTAssertEqual(scrolled, 250, accuracy: 1)      // 400 + 50 - 200
        }
    }
}

private final class TypedProvider: LazyLayoutItemProvider {
    var made: [Int] = []
    var itemCount: Int { 100 }
    func getContentType(_ index: Int) -> AnyHashable? { index % 2 }
    func Item(_ index: Int, key: AnyHashable) {
        _ = remember { made.append(index) }
        Box(Modifier.size(100, 10).testTag("i\(index)")) {}
    }
}
extension CompareListsTests {
    // LazyLayoutItemReusePolicy: slots are kept per content type, and go to items of that type.
    func testACustomLazyLayoutReusesSlotsByContentType() throws {
        let provider = TypedProvider(), first = mutableStateOf(0)
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let at = first.value
                LazyLayout(itemProvider: { provider }, Modifier.fillMaxSize()) { scope, c in
                    let placeables = (at..<at + 20).flatMap { scope.measure($0, Constraints()) }
                    return scope.layout(c.maxW, c.maxH) { p in for (i, x) in placeables.enumerated() { x.place(x: 0, y: CGFloat(i) * 10) } }
                }
            }
            // The layout node of each item seen, kept so none is mistaken for a new one at its address.
            var held: [LayoutNode] = [], type: [ObjectIdentifier: Int] = [:], reused = [0, 0]
            func note(_ at: Int) throws {
                for i in at..<at + 20 {
                    let node = try XCTUnwrap(try t.onNodeWithTag("i\(i)").fetchSemanticsNode().node.layoutNode)
                    if let was = type[ObjectIdentifier(node)] { XCTAssertEqual(was, i % 2, "item \(i) has a slot of the other type"); reused[i % 2] += 1 }
                    held.append(node); type[ObjectIdentifier(node)] = i % 2
                }
            }
            try note(0)
            for next in [20, 40, 61] {
                first.value = next; try t.waitForIdle()
                try note(next)
            }
            XCTAssertGreaterThan(reused[0], 0); XCTAssertGreaterThan(reused[1], 0)
        }
    }
}

extension CompareListsTests {
    private func row(_ i: Int, _ height: CGFloat = 50) { Box(Modifier.animateItem().size(100, height).testTag("i\(i)")) {} }

    // LazyLayoutItemAnimator: what data moves out of the viewport, or into it, slides; what it removes fades where it was.
    func testItemsMovedByDataAreThereAtTheEnd() throws {
        let order = mutableStateOf(Array(0..<30)), height = mutableStateOf(CGFloat(50))
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let items = order.value, h = height.value
                LazyColumn(Modifier.fillMaxSize()) { l in l.items(items, key: { $0 }) { i in self.row(i, i == 20 ? h : 50) } }
            }
            // 20 comes in from the end, 1 leaves past it. (Were the first one moved, the list would follow it, as Compose's does.)
            order.value = [0, 20] + Array(2..<20) + [1] + Array(21..<30)
            try t.waitForIdle()
            try t.onNodeWithTag("i20").assertExists()
            try t.onNodeWithTag("i1").assertDoesNotExist()
            height.value = 100
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("i2").fetchSemanticsNode().unclippedBoundsInRoot.minY, 150)
        }
    }
}

extension CompareListsTests {
    // AwaitFirstLayoutModifier: a scroll asked for before the first layout waits for it.
    func testAnAnimatedScrollWaitsForTheFirstLayout() throws {
        let state = LazyListState()
        var done = false
        Task { @MainActor in await state.animateScrollToItem(20); done = true }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        XCTAssertFalse(done)
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { LazyColumn(Modifier.fillMaxSize(), state: state) { l in l.items(count: 100) { i in Box(Modifier.size(100, 50)) {} } } }
            for _ in 0..<600 where !done { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.001)); t.mainClock.advanceTimeByFrame(); t.pump() }
            XCTAssertTrue(done)
            try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 20)
        }
    }

    // LazyStaggeredGridScrollPosition: one item is saved for each lane, and they come back in their lanes.
    func testAStaggeredGridRestoresItsLanes() throws {
        func grid(_ state: LazyStaggeredGridState, _ check: (ComposeUiTest) throws -> Void) throws {
            try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
                try t.setContent {
                    LazyVerticalStaggeredGrid(columns: .fixed(2), Modifier.fillMaxSize(), state: state) { l in
                        l.items(count: 200) { i in Box(Modifier.size(10, CGFloat(30 + (i * 37) % 90)).testTag("i\(i)")) {} }
                    }
                }
                try check(t)
            }
        }
        let state = LazyStaggeredGridState()
        var saved: Any = 0, x: CGFloat = 0, first = 0
        try grid(state) { t in
            for _ in 0..<10 { state.scrollBy(170); try t.waitForIdle() }
            first = state.firstVisibleItemIndex
            x = try t.onNodeWithTag("i\(first)").fetchSemanticsNode().unclippedBoundsInRoot.minX
            saved = state.savedValue
        }
        let restored = LazyStaggeredGridState()
        restored.restore(from: saved)
        try grid(restored) { t in
            XCTAssertEqual(restored.firstVisibleItemIndex, first)
            XCTAssertEqual(try t.onNodeWithTag("i\(first)").fetchSemanticsNode().unclippedBoundsInRoot.minX, x)
        }
    }
}

extension CompareListsTests {
    // LazyGridSpanLayoutProvider: an item that didn't fit keeps the span it answered.
    func testAGridAsksForASpanOnce() throws {
        var asked: [Int] = []
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                LazyVerticalGrid(columns: .fixed(3), Modifier.fillMaxSize()) { l in
                    l.items(count: 3, span: { s, i in
                        if i == 1 { asked.append(s.maxCurrentLineSpan) }
                        return GridItemSpan(i == 1 ? 3 : 2)
                    }) { i in Box(Modifier.fillMaxWidth().height(20).testTag("i\(i)")) {} }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(Set(asked), [1])
            XCTAssertEqual(try t.onNodeWithTag("i1").fetchSemanticsNode().unclippedBoundsInRoot.minY, 20)
        }
    }
}

extension CompareListsTests {
    // ScrollableState.lastScrolledForward / Backward; ScrollableDefaults.reverseDirection.
    func testTheLastScrollDirectionIsKept() {
        let state = DefaultScrollableState { $0 }
        XCTAssertFalse(state.lastScrolledForward)
        _ = state.dispatchRawDelta(10)
        XCTAssertTrue(state.lastScrolledForward); XCTAssertFalse(state.lastScrolledBackward)
        _ = state.dispatchRawDelta(-10)
        XCTAssertFalse(state.lastScrolledForward); XCTAssertTrue(state.lastScrolledBackward)
        XCTAssertTrue(ScrollableDefaults.reverseDirection(layoutDirection: .ltr, orientation: .horizontal, reverseScrolling: false))
        XCTAssertFalse(ScrollableDefaults.reverseDirection(layoutDirection: .rtl, orientation: .horizontal, reverseScrolling: false))
        XCTAssertTrue(ScrollableDefaults.reverseDirection(layoutDirection: .rtl, orientation: .vertical, reverseScrolling: false))
    }
}

#if canImport(UIKit)
private final class Model: ObservableObject { @Published var rows = 2 }
#endif
extension CompareListsTests {
    // LazyListIntervalContent is derived state: the block runs again for what it read or captured, not on every composition.
#if canImport(UIKit)
    func testAListBlockRunsOnlyWhenWhatItReadChanges() throws {
        let other = mutableStateOf(0), count = mutableStateOf(2), model = Model()
        var runs = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                _ = other.value
                observedObject(model)
                LazyColumn(Modifier.fillMaxSize()) { list in
                    runs += 1
                    list.items(count: count.value + model.rows) { i in Box(Modifier.size(100, 10).testTag("r\(i)")) {} }
                }
            }
            XCTAssertEqual(runs, 1)
            other.value = 1; try t.waitForIdle()
            XCTAssertEqual(runs, 1)
            count.value = 3; try t.waitForIdle()
            XCTAssertEqual(runs, 2)
            try t.onNodeWithTag("r4").assertExists()
            model.rows = 4; try t.waitForIdle()
            try t.onNodeWithTag("r6").assertExists()
        }
    }
#endif
}

extension CompareListsTests {
    // LazyListState.interactionSource: a finger's drag is told there.
    func testAListTellsItsDrags() throws {
        let state = LazyListState()
        var dragged = false
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                dragged = dragged || state.interactionSource.collectIsDraggedAsState().value
                LazyColumn(Modifier.fillMaxSize().testTag("list"), state: state) { list in
                    list.items(count: 100) { _ in Box(Modifier.size(100, 40)) {} }
                }
            }
            try t.onNodeWithTag("list").performTouchInput { $0.swipeUp() }
            try t.waitForIdle()
            XCTAssertTrue(dragged)
        }
    }
}

extension CompareListsTests {
    // animateItem is parent data of the item's roots: one that wraps them hides it, more layouts inside don't count.
    func testAnimateItemIsReadFromARootOfTheItem() throws {
        let state = LazyListState()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                LazyColumn(Modifier.fillMaxSize(), state: state) { list in
                    list.item { Box(Modifier.animateItem().size(100, 40).testTag("root")) {} }
                    list.item { Box { Box(Modifier.animateItem().size(100, 40).testTag("inner")) {} } }
                }
            }
            XCTAssertNotNil(try t.onNodeWithTag("root").fetchSemanticsNode().node.layoutNode?.parentDataValue as? LazyItemAnimationNode)
            XCTAssertNil(try t.onNodeWithTag("inner").fetchSemanticsNode().node.layoutNode?.parent?.parentDataValue as? LazyItemAnimationNode)
        }
    }
}

extension CompareListsTests {
    // AwaitFirstLayoutModifier: `scroll { }` on a list that isn't laid out yet waits for it.
    func testAScrollWaitsForTheFirstLayout() throws {
        let state = LazyListState()
        var ran = false
        wait {
            let scroll = Task { @MainActor in await state.scroll { _ in ran = true } }
            await Task.yield()
            XCTAssertFalse(ran)
            state.laidOut()
            await scroll.value
            XCTAssertTrue(ran)
        }
    }
}

extension CompareListsTests {
    // PagerScrollPosition: the current page is followed by its key, also while it isn't the first one composed.
    func testAPagerFollowsItsCurrentPageThroughDataChanges() throws {
        let pages = mutableStateOf([0, 1, 2, 3]), state = PagerState(currentPage: 2, currentPageOffsetFraction: -0.25) { pages.value.count }
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let list = pages.value
                HorizontalPager(state: state, Modifier.fillMaxSize(), key: { list[$0] }) { i in Box(Modifier.fillMaxSize().testTag("p\(list[i])")) {} }
            }
            XCTAssertEqual(state.currentPage, 2)
            pages.value = [9, 0, 1, 2, 3]; try t.waitForIdle()
            XCTAssertEqual(state.currentPage, 3)
            XCTAssertEqual(state.currentPageOffsetFraction, -0.25, accuracy: 0.01)
        }
    }
}

extension CompareListsTests {
    // SubcomposeLayoutState.createPausedPrecomposition: nothing is there before apply, and a layout finds it ready.
    func testASlotIsComposedAheadInSlices() throws {
        let state = SubcomposeLayoutState(slotReusePolicy: SubcomposeSlotReusePolicy(maxSlotsToRetainForReuse: 1)), shown = mutableStateOf(false)
        var made = 0
        let content = { _ = remember { made += 1 }; Box(Modifier.size(10, 10).testTag("ahead")) {} }
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                let on = shown.value
                SubcomposeLayout(Modifier.fillMaxSize(), state: state) { scope, c in
                    let placeables = on ? scope.subcompose("a", content).map { $0.measure(Constraints()) } : []
                    return scope.layout(c.maxW, c.maxH) { p in placeables.forEach { $0.place(x: 0, y: 0) } }
                }
            }
            let paused = try XCTUnwrap(state.createPausedPrecomposition("a", content: content))
            while !paused.resume({ true }) {}
            XCTAssertEqual(made, 1, "composed, but not in the tree yet")
            let handle = paused.apply()
            XCTAssertEqual(made, 1)
            XCTAssertEqual(handle.placeablesCount, 1)
            shown.value = true; try t.waitForIdle()
            try t.onNodeWithTag("ahead").assertExists()
            XCTAssertEqual(made, 1)
        }
    }
}

extension CompareListsTests {
    // ContentInViewNode.onRemeasured: only a focused child that was in view and is clipped now starts a scroll.
    func testAShrunkViewportFollowsTheFocusedChild() {
        var size = CGSize(width: 100, height: 200), starts = 0
        let node = ContentInViewNode(vertical: true, spec: DefaultBringIntoViewSpec()) { size }
        func shrink(to height: CGFloat, childAt y: CGFloat) {
            let previous = size
            size.height = height
            node.onRemeasured(previous, size, reverse: false, focused: { CGRect(x: 0, y: y, width: 100, height: 20) }, launch: { starts += 1 })
            node.giveUp()
        }
        shrink(to: 150, childAt: 10)
        XCTAssertEqual(starts, 0)
        shrink(to: 100, childAt: 120)
        XCTAssertEqual(starts, 1)
    }
}

extension CompareListsTests {
    private func pump(_ t: ComposeUiTest, until done: () -> Bool) {
        for _ in 0..<600 where !done() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.001)); t.mainClock.advanceTimeByFrame(); t.pump() }
    }

    // PagerBringIntoViewSpec: what asks to be seen on the next page brings the whole page.
    func testBringingIntoViewMovesAPagerByPages() throws {
        let requester = BringIntoViewRequester()
        var pager: PagerState?
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let state = rememberPagerState(pageCount: { 3 })
                pager = state
                HorizontalPager(state: state, Modifier.fillMaxSize(), beyondViewportPageCount: 1) { page in
                    Box(Modifier.fillMaxSize()) {
                        if page == 1 { Box(Modifier.offset(x: 100, y: 0).bringIntoViewRequester(requester).size(50, 50)) {} }
                    }
                }
            }
            try t.waitForIdle()
            var done = false
            Task { @MainActor in await requester.bringIntoView(); done = true }
            pump(t) { done }
            XCTAssertTrue(done)
            try t.waitForIdle()
            XCTAssertEqual(pager?.currentPage, 1)
            XCTAssertEqual(pager?.currentPageOffsetFraction ?? 1, 0, accuracy: 0.01)
        }
    }

    // overscrollEffect: nil is no effect, one of your own is used, and the default is the local factory's.
    func testAListTakesItsOverscrollEffect() throws {
        let none = LazyListState(), own = LazyListState(), plain = LazyListState(), effect = IOSOverscrollEffect()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                Column {
                    LazyColumn(Modifier.size(100, 100), state: none, overscrollEffect: nil) { l in l.items(count: 20) { _ in Box(Modifier.size(10, 20)) {} } }
                    LazyColumn(Modifier.size(100, 100), state: own, overscrollEffect: effect) { l in l.items(count: 20) { _ in Box(Modifier.size(10, 20)) {} } }
                    LazyColumn(Modifier.size(100, 100), state: plain) { l in l.items(count: 20) { _ in Box(Modifier.size(10, 20)) {} } }
                }
            }
            try t.waitForIdle()
            XCTAssertNil(none.activeOverscroll)
            XCTAssertTrue(own.activeOverscroll === effect)
            #if os(Android)
            // AndroidOverscroll.android.kt, rememberPlatformOverscrollFactory: the default is Android's edge effect.
            XCTAssertTrue(plain.activeOverscroll is AndroidEdgeEffectOverscrollEffect)
            #elseif os(Linux)
            XCTAssertNil(plain.activeOverscroll, "the ends just stop, as in Compose for desktop")
            #else
            XCTAssertTrue(plain.activeOverscroll === plain.ends.bounce)
            #endif
        }
    }

    // LookaheadScope: the lookahead pass moves the list, the approach pass follows it.
    func testALazyListInALookaheadScopeScrolls() throws {
        let state = LazyListState(), count = mutableStateOf(40)
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let n = count.value
                LookaheadScope { scope in
                    LazyColumn(Modifier.fillMaxSize(), state: state) { l in
                        l.items(count: n) { i in Box(Modifier.animateBounds(scope).size(100, 50).testTag("i\(i)")) {} }
                    }
                }
            }
            try t.waitForIdle()
            state.scrollBy(120)
            try t.waitForIdle()
            XCTAssertTrue(state.hasLookaheadOccurred)
            XCTAssertEqual(state.firstVisibleItemIndex, 2)
            XCTAssertEqual(state.firstVisibleItemScrollOffset, 20, accuracy: 0.5)
            state.scrollBy(10_000)
            try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 32)
            // Items go away at the end: the lookahead pass scrolls back at once, the approach pass gradually.
            count.value = 30
            try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 22)
            XCTAssertFalse(state.deltaBetweenPasses.isActive)
            XCTAssertEqual(try t.onNodeWithTag("i29").fetchSemanticsNode().unclippedBoundsInRoot.minY, 350, accuracy: 1)
        }
    }

    // LazyGrid: a grid needs a bounded cross axis; its cells are checked as Compose checks them.
    func testGridCellsDivideTheCrossAxis() {
        XCTAssertEqual(GridCells.fixed(2).laneSizes(100, 0), [50, 50])
        XCTAssertEqual(GridCells.adaptive(minSize: 40).laneSizes(100, 0), [50, 50])
    }
}

extension CompareListsTests {
    // copyWithScrollDeltaWithoutRemeasure: a grid, and a pager with pages beyond the viewport, move without measuring.
    func testGridsAndPagersScrollWithoutRemeasuring() throws {
        let grid = LazyGridState()
        var pager: PagerState?
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let state = rememberPagerState(pageCount: { 5 })
                pager = state
                Column {
                    LazyVerticalGrid(columns: .fixed(2), Modifier.size(300, 200), state: grid) { l in
                        l.items(count: 100) { i in Box(Modifier.size(100, i % 2 == 0 ? 30 : 50).testTag("g\(i)")) {} }
                    }
                    HorizontalPager(state: state, Modifier.size(300, 100), beyondViewportPageCount: 1) { _ in Box(Modifier.fillMaxSize()) {} }
                }
            }
            grid.scrollBy(110); try t.waitForIdle()      // two lines of 50 and a bit
            pager?.listState.scrollBy(20); try t.waitForIdle()
            let before = LazyListHost.skippedMeasures
            grid.scrollBy(5); try t.waitForIdle()
            pager?.listState.scrollBy(5); try t.waitForIdle()
            XCTAssertEqual(LazyListHost.skippedMeasures - before, 2)
            XCTAssertEqual(grid.firstVisibleItemIndex, 4)
            XCTAssertEqual(grid.firstVisibleItemScrollOffset, 15, accuracy: 0.5)
            XCTAssertEqual(try t.onNodeWithTag("g4").fetchSemanticsNode().unclippedBoundsInRoot.minY, -15, accuracy: 0.5)
        }
    }

    // A staggered grid places only as far as it looks, and lands where the sizes say.
    func testALongStaggeredGridJumpsAndScrolls() throws {
        let state = LazyStaggeredGridState()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                LazyVerticalStaggeredGrid(columns: .fixed(2), Modifier.fillMaxSize(), state: state) { l in
                    l.items(count: 10_000) { i in Box(Modifier.size(10, 50).testTag("i\(i)")) {} }
                }
            }
            state.scrollToItem(5000); try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 5000)
            XCTAssertEqual(try t.onNodeWithTag("i5000").fetchSemanticsNode().unclippedBoundsInRoot.minY, 0, accuracy: 0.5)
            state.scrollBy(75); try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 5002)
            state.scrollToItem(9999); try t.waitForIdle()
            XCTAssertFalse(state.canScrollForward)
            XCTAssertEqual(try t.onNodeWithTag("i9999").fetchSemanticsNode().unclippedBoundsInRoot.maxY, 400, accuracy: 0.5)
        }
    }
}

extension CompareListsTests {
    // LazyGridItemInfo.span, row and column.
    func testAGridItemSaysItsRowColumnAndSpan() throws {
        let state = LazyGridState()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                LazyVerticalGrid(columns: .fixed(3), Modifier.fillMaxSize(), state: state) { l in
                    l.items(count: 3, span: { _, i in GridItemSpan(i == 0 ? 2 : 1) }) { _ in Box(Modifier.fillMaxWidth().height(20)) {} }
                }
            }
            try t.waitForIdle()
            let items = state.layoutInfo.visibleItemsInfo
            XCTAssertEqual(items.map(\.span), [2, 1, 1])
            XCTAssertEqual(items.map(\.row), [0, 0, 1])
            XCTAssertEqual(items.map(\.column), [0, 2, 0])
        }
    }
}

extension CompareListsTests {
    // LazyStaggeredGridScrollPosition and LaneInfo: each lane keeps its first item, so data changes before them don't move
    // anything to another lane, and a scroll back past a full line finds the lanes and gaps it left.
    func testAStaggeredGridKeepsItsLanesAfterInsertsAndRemovalsBefore() throws {
        let ids = mutableStateOf(Array(0..<80)), state = LazyStaggeredGridState()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let list = ids.value
                LazyVerticalStaggeredGrid(columns: .fixed(2), Modifier.fillMaxSize(), state: state) { l in
                    l.items(list, key: { $0 }) { i in Box(Modifier.size(10, CGFloat(30 + abs(i * 37) % 90)).testTag("i\(i)")) {} }
                }
            }
            for _ in 0..<6 { state.scrollBy(130); try t.waitForIdle() }
            let first = state.firstVisibleItemIndex, key = ids.value[first]
            func corner(_ i: Int) throws -> CGPoint {
                let r = try t.onNodeWithTag("i\(i)").fetchSemanticsNode().unclippedBoundsInRoot
                return CGPoint(x: r.minX, y: r.minY)
            }
            // Items that show: one between two of them may be above the viewport in the other lane.
            let shown = state.layoutInfo.visibleItemsInfo.prefix(5).map { ids.value[$0.index] }
            XCTAssertEqual(shown.first, key)
            let before = try shown.map(corner)
            ids.value = [-1, -2, -3] + ids.value
            try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, first + 3)
            XCTAssertEqual(try shown.map(corner), before)
            ids.value.removeFirst(5)
            try t.waitForIdle()
            // Google's lane info is by index, so after items left before it the first one may be taken to the other lane
            // (LazyStaggeredGridState.fillNearestIndices, `laneInfo.getLane(itemIndex)`): here it is, and lane 0 starts with the
            // item before it.
            XCTAssertEqual(try shown.map(corner), [CGPoint(x: 150, y: -20), CGPoint(x: 0, y: 33), CGPoint(x: 150, y: 83),
                                                   CGPoint(x: 150, y: 117), CGPoint(x: 0, y: 120)])
        }
    }

    func testAStaggeredGridComesBackTheSameWayAcrossAFullLine() throws {
        let state = LazyStaggeredGridState()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                LazyVerticalStaggeredGrid(columns: .fixed(2), Modifier.fillMaxSize(), state: state) { l in
                    l.items(count: 100, span: { $0 == 9 ? .fullLine : .singleLane }) { i in
                        Box(Modifier.size(10, CGFloat(30 + (i * 37) % 90)).testTag("i\(i)")) {}
                    }
                }
            }
            func corner(_ i: Int) throws -> CGPoint {
                let r = try t.onNodeWithTag("i\(i)").fetchSemanticsNode().unclippedBoundsInRoot
                return CGPoint(x: r.minX, y: r.minY)
            }
            state.scrollBy(150); try t.waitForIdle()
            let seven = try corner(7), nine = try corner(9)
            for _ in 0..<12 { state.scrollBy(150); try t.waitForIdle() }
            for _ in 0..<12 { state.scrollBy(-150); try t.waitForIdle() }
            XCTAssertEqual(try corner(7), seven)
            XCTAssertEqual(try corner(9), nine)
            state.scrollBy(-500); try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 0)
            XCTAssertEqual(state.firstVisibleItemScrollOffset, 0)
            XCTAssertEqual(try corner(0).y, 0)
            XCTAssertEqual(try corner(1).y, 0)
        }
    }

    // fillNearestIndices: a jump far ahead composes only what is around the item.
    func testAStaggeredGridJumpsWithoutComposingWhatItSkips() throws {
        let state = LazyStaggeredGridState()
        var composed = Set<Int>()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                LazyVerticalStaggeredGrid(columns: .fixed(2), Modifier.fillMaxSize(), state: state) { l in
                    l.items(count: 10_000) { i in
                        composed.insert(i)
                        Box(Modifier.size(10, CGFloat(30 + (i * 37) % 90)))
                    }
                }
            }
            state.scrollToItem(5000); try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 5000)
            XCTAssertLessThan(composed.count, 80)
            XCTAssertTrue(state.canScrollForward)
            XCTAssertTrue(state.canScrollBackward)
        }
    }
}

extension CompareListsTests {
    // LazyLayoutItemAnimator: each root of an item has its own animation; one without animateItem just jumps.
    func testEachRootOfAnItemAnimatesByItself() throws {
        let order = mutableStateOf([0, 1])
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let list = order.value
                LazyColumn(Modifier.fillMaxSize()) { l in
                    l.items(list, key: { $0 }) { i in
                        Box(Modifier.animateItem().size(100, 50).testTag("moving\(i)")) {}
                        Box(Modifier.size(100, 50).testTag("still\(i)")) {}
                    }
                }
            }
            t.mainClock.autoAdvance = false
            order.value = [1, 0]
            for _ in 0..<3 { t.mainClock.advanceTimeByFrame(); t.pump() }
            // The roots of one item are stacked: an item is 100 high.
            XCTAssertEqual(try t.onNodeWithTag("still0").fetchSemanticsNode().unclippedBoundsInRoot.minY, 150)
            let moving = try t.onNodeWithTag("moving0").fetchSemanticsNode().unclippedBoundsInRoot.minY
            XCTAssertGreaterThan(moving, 0)
            XCTAssertLessThan(moving, 100)
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("moving0").fetchSemanticsNode().unclippedBoundsInRoot.minY, 100)
        }
    }
}

extension CompareListsTests {
    // consumedScroll: with new data only real scrolling moves items without an animation. The first item of a list that is
    // shorter than its viewport slides too, and a scroll in the same frame is not animated.
    func testTheFirstItemOfAShortListSlidesWhenItMoves() throws {
        let order = mutableStateOf([0, 1, 2])
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let list = order.value
                LazyColumn(Modifier.fillMaxSize()) { l in
                    l.items(list, key: { $0 }) { i in Box(Modifier.animateItem().size(100, 50).testTag("i\(i)")) {} }
                }
            }
            func top(_ i: Int) throws -> CGFloat { try t.onNodeWithTag("i\(i)").fetchSemanticsNode().unclippedBoundsInRoot.minY }
            t.mainClock.autoAdvance = false
            order.value = [1, 2, 0]
            for _ in 0..<3 { t.mainClock.advanceTimeByFrame(); t.pump() }
            XCTAssertGreaterThan(try top(0), 0)
            XCTAssertLessThan(try top(0), 100)
            XCTAssertGreaterThan(try top(1), 0)
            XCTAssertLessThan(try top(1), 50)
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try [0, 1, 2].map(top), [100, 0, 50])
        }
    }

    func testAScrollInTheFrameOfADataChangeIsNotAnimated() throws {
        let order = mutableStateOf(Array(0..<40)), state = LazyListState()
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let list = order.value
                LazyColumn(Modifier.fillMaxSize(), state: state) { l in
                    l.items(list, key: { $0 }) { i in Box(Modifier.animateItem().size(100, 50).testTag("i\(i)")) {} }
                }
            }
            state.scrollBy(500); try t.waitForIdle()
            func top(_ i: Int) throws -> CGFloat { try t.onNodeWithTag("i\(i)").fetchSemanticsNode().unclippedBoundsInRoot.minY }
            XCTAssertEqual(try top(10), 0)
            t.mainClock.autoAdvance = false
            order.value = Array(0..<14) + Array(15..<40)
            state.scrollBy(30)
            for _ in 0..<2 { t.mainClock.advanceTimeByFrame(); t.pump() }
            XCTAssertEqual(try top(11), 20)
            XCTAssertGreaterThan(try top(16), 220)
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try top(16), 220)
        }
    }
}
