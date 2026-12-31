import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Files of Compose 1.13.1's foundation that were missing.
@MainActor
final class CompareFoundationPartsTests: XCTestCase {
    private struct Run: LazyLayoutInterval { let name: String; var key: ((Int) -> AnyHashable)?; var type: (Int) -> AnyHashable? { { _ in name } } }
    private final class Content: LazyLayoutIntervalContent<Run> {
        let list = MutableIntervalList<Run>()
        override var intervals: IntervalList<Run> { list }
    }

    func testIntervals() {
        let l = MutableIntervalList<String>()
        l.addInterval(size: 2, value: "a"); l.addInterval(size: 0, value: "none"); l.addInterval(size: 5, value: "b"); l.addInterval(size: 1, value: "c")
        XCTAssertEqual(l.size, 8)
        XCTAssertEqual((0..<8).map { l[$0].value }, ["a", "a", "b", "b", "b", "b", "b", "c"]); XCTAssertEqual(l[4].startIndex, 2)
        var seen: [String] = []; l.forEach(fromIndex: 1, toIndex: 6) { seen.append($0.value) }; XCTAssertEqual(seen, ["a", "b"])
        seen = []; l.forEach { seen.append($0.value) }; XCTAssertEqual(seen, ["a", "b", "c"])
    }

    func testKeysOfTheNearestItemsOnly() {
        let c = Content()
        c.list.addInterval(size: 3, value: Run(name: "head", key: nil)); c.list.addInterval(size: 1000, value: Run(name: "row", key: { "k\($0)" }))
        XCTAssertEqual(c.itemCount, 1003); XCTAssertEqual(c.getKey(5), "k2"); XCTAssertEqual(c.getContentType(5), "row"); XCTAssertEqual(c.getKey(1), getDefaultLazyLayoutKey(1))
        XCTAssertEqual(calculateNearestItemsRange(10), 0..<130); XCTAssertEqual(calculateNearestItemsRange(500), 380..<610)
        let m = lazyLayoutKeyIndexMap(380..<610, c)
        XCTAssertEqual(m.getIndex("k400"), 403); XCTAssertEqual(m.getIndex("k5"), -1); XCTAssertEqual(m.getKey(403), "k400"); XCTAssertNil(m.getKey(2)); XCTAssertNil(m.getKey(610))
        XCTAssertEqual(lazyLayoutKeyIndexMap(1000..<1230, c).getKey(1002), "k999")
        XCTAssertEqual(lazyLayoutKeyIndexMap(2000..<2230, c).getIndex("k1"), -1)
    }

    /// Compose looks for the first item's key around its old place only.
    func testAListLetsGoOfAnItemThatMovesFarAway() throws {
        let data = mutableStateOf(Array(0..<1000)), state = LazyListState()
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent { LazyColumn(Modifier.empty.fillMaxSize(), state: state) { s in s.items(data.value, key: { AnyHashable($0) }) { i in Box(Modifier.empty.fillMaxWidth().height(20)) {} } } }
            data.value = [-1, -2] + Array(0..<1000); try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 2)
            data.value = Array(500..<1000) + Array(0..<500); try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 2)
        }
    }

    func testAnAreaFollowsItsNode() throws {
        let x = mutableStateOf(CGFloat(10)), shown = mutableStateOf(true)
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize()) {
                if shown.value { Box(Modifier.empty.offset(x: x.value, y: 20).size(30, 40).systemGestureExclusion { _ in CGRect(x: 0, y: 0, width: 15, height: 15) }.preferKeepClear()) {} }
            } }
            var found: [RectListNode] = []; try XCTUnwrap(t.view).rootNode.allNodes(RectListNode.self, into: &found)
            let k = PixelGrid.scale, node = try XCTUnwrap(found.first)
            func px(_ v: CGFloat...) -> [Int] { v.map { Int($0 * k) } }
            XCTAssertEqual(node.androidRect, px(10, 20, 25, 35))
            x.value = 50; try t.waitForIdle(); XCTAssertEqual(node.androidRect, px(50, 20, 65, 35))
            shown.value = false; try t.waitForIdle(); XCTAssertNil(node.androidRect)
        }
    }

    func testTooltipsShowOneAtATime() throws {
        final class Below: PopupPositionProvider { func calculatePosition(anchorBounds a: CGRect, windowSize: CGSize, layoutDirection: LayoutDirection, popupContentSize: CGSize) -> CGPoint { CGPoint(x: a.minX, y: a.maxY) } }
        let mutex = MutatorMutex(), a = DefaultBasicTooltipState(mutatorMutex: mutex), b = DefaultBasicTooltipState(isPersistent: false, mutatorMutex: mutex), at = Below()
        func wait(_ s: TimeInterval, until done: () -> Bool = { false }) { let end = Date() + s; while Date() < end, !done() { RunLoop.main.run(until: Date() + 0.01) } }
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent { BasicTooltipBox(positionProvider: at, tooltip: { Text("tip") }, state: a) { Box(Modifier.empty.size(40, 40)) {} } }
            try t.onNodeWithText("tip").assertDoesNotExist()
            Task { @MainActor in await a.show(.default) }
            wait(1) { a.isVisible }; try t.waitForIdle()
            try t.onNodeWithText("tip").assertExists()
            Task { @MainActor in await b.show(.default) }
            wait(1) { b.isVisible && !a.isVisible }
            XCTAssertTrue(b.isVisible); XCTAssertFalse(a.isVisible)
            // Compose's TooltipDuration is 1500 ms: still there after 1 s, gone before 2.5 s.
            wait(1) { !b.isVisible }
            XCTAssertTrue(b.isVisible, "still there after a second")
            wait(1.5) { !b.isVisible }
            XCTAssertFalse(b.isVisible, "gone by itself")
        }
    }
}
