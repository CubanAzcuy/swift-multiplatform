import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Cache windows and prefetching, as LazyListCacheWindowTest, LazyGridCacheWindowTest and LazyLayoutPrefetchStateTest have them.
@MainActor
final class CompareCacheWindowTests: XCTestCase {
    /// Items that are composed now, and how often each was.
    private final class Log {
        var alive = Set<Int>(), composed: [Int: Int] = [:]
        func item(_ i: Int) {
            let _ = { composed[i, default: 0] += 1 }()
            DisposableEffect(i) { self.alive.insert(i); return { self.alive.remove(i) } }
        }
    }

    private func settle(_ t: ComposeUiTest) throws {
        for _ in 0..<8 { RunLoop.main.run(until: Date().addingTimeInterval(0.01)); try t.waitForIdle() }
    }

    /// Items of 100 in a viewport of 300.
    private func list(_ window: LazyLayoutCacheWindow?, count: Int = 100, _ check: (ComposeUiTest, LazyListState, Log) throws -> Void) throws {
        let log = Log(), state = LazyListState()
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                LazyColumn(Modifier.fillMaxSize(), state: state, cacheWindow: window) { scope in
                    scope.items(Array(0..<count), key: { $0 }) { i in
                        log.item(i)
                        Box(Modifier.fillMaxWidth().height(100))
                    }
                }
            }
            try settle(t)
            try check(t, state, log)
        }
    }

    func testAheadIsPreparedBeforeAnyScroll() throws {
        try list(.window(ahead: 200)) { _, _, log in
            XCTAssertEqual(log.alive, [0, 1, 2, 3, 4], "three show, and two more are 200 points")
        }
    }

    func testNothingIsPreparedBeforeAScrollWhenOff() throws {
        try list(.window(ahead: 200, isNonScrollCachingEnabled: false)) { t, state, log in
            XCTAssertEqual(log.alive, [0, 1, 2])
            state.scrollBy(10)
            try settle(t)
            XCTAssertTrue(log.alive.isSuperset(of: [0, 1, 2, 3, 4]))
        }
    }

    func testBehindIsKept() throws {
        try list(.window(behind: 200)) { t, state, log in
            for _ in 0..<5 { state.scrollBy(100); try settle(t) }
            XCTAssertEqual(state.firstVisibleItemIndex, 5)
            XCTAssertTrue(log.alive.isSuperset(of: [3, 4, 5, 6, 7]), "\(log.alive)")
            XCTAssertFalse(log.alive.contains(1), "what left the window goes in the next layout")
            let before = log.composed
            state.scrollBy(-200)
            try settle(t)
            XCTAssertEqual(log.composed[3], before[3], "it comes back as it was")
            XCTAssertEqual(log.composed[4], before[4])
        }
    }

    func testFractionsOfTheViewport() throws {
        try list(.window(aheadFraction: 1)) { _, _, log in XCTAssertEqual(log.alive, [0, 1, 2, 3, 4, 5]) }
    }

    func testTheOtherWay() throws {
        try list(.window(ahead: 200)) { t, state, log in
            state.scrollToItem(50)
            try settle(t)
            state.scrollBy(-50)
            try settle(t)
            XCTAssertTrue(log.alive.isSuperset(of: [47, 48, 49, 50, 51, 52]), "\(log.alive)")
            XCTAssertFalse(log.alive.contains(0))
        }
    }

    func testTheEndOfTheList() throws {
        try list(.window(ahead: 500), count: 5) { t, state, log in
            XCTAssertEqual(log.alive, [0, 1, 2, 3, 4])
            state.scrollBy(1000)
            try settle(t)
            XCTAssertEqual(state.firstVisibleItemIndex, 2)
        }
    }

    func testAWindowOfTheState() throws {
        let log = Log(), state = LazyListState(cacheWindow: .window(ahead: 100))
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                LazyColumn(Modifier.fillMaxSize(), state: state) { scope in
                    scope.items(Array(0..<20), key: { $0 }) { i in log.item(i); Box(Modifier.fillMaxWidth().height(100)) }
                }
            }
            try settle(t)
            XCTAssertEqual(log.alive, [0, 1, 2, 3])
        }
    }

    func testAGridCountsInLines() throws {
        let log = Log(), state = LazyGridState()
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                LazyVerticalGrid(columns: .fixed(3), Modifier.fillMaxSize(), state: state, cacheWindow: .window(ahead: 100, behind: 100)) { scope in
                    scope.items(Array(0..<60), key: { $0 }) { i in log.item(i); Box(Modifier.fillMaxWidth().height(i % 3 == 1 ? 100 : 50)) }
                }
            }
            try settle(t)
            XCTAssertEqual(log.alive, Set(0..<12), "three lines show, one more is ready")
            XCTAssertEqual(state.layoutInfo.visibleItemsInfo[4].row, 1)
            XCTAssertEqual(state.layoutInfo.visibleItemsInfo[5].column, 2)
            for _ in 0..<4 { state.scrollBy(100); try settle(t) }
            XCTAssertTrue(log.alive.isSuperset(of: Set(9..<24)), "\(log.alive.sorted())")
            XCTAssertFalse(log.alive.contains(5))
        }
    }

    func testAStaggeredGridHasAWindowForEachLane() throws {
        let log = Log(), state = LazyStaggeredGridState()
        try runComposeUiTest(size: CGSize(width: 200, height: 300)) { t in
            try t.setContent {
                LazyVerticalStaggeredGrid(columns: .fixed(2), Modifier.fillMaxSize(), state: state, cacheWindow: .window(ahead: 150, behind: 150)) { scope in
                    scope.items(Array(0..<60), key: { $0 }) { i in log.item(i); Box(Modifier.fillMaxWidth().height(i % 2 == 0 ? 100 : 60)) }
                }
            }
            try settle(t)
            let shown = state.layoutInfo.visibleItemsInfo.map(\.index)
            XCTAssertTrue(log.alive.isSuperset(of: Set(0...(shown.last! + 2))), "\(log.alive.sorted()), \(shown) show")
            for _ in 0..<6 { state.scrollBy(100); try settle(t) }
            let first = state.layoutInfo.visibleItemsInfo.first!.index
            XCTAssertTrue(log.alive.contains(first - 1))
            XCTAssertFalse(log.alive.contains(0))
        }
    }

    /// An app's own strategy hears of every scroll and gets the size of what it asked for.
    func testAStrategyOfTheApps() throws {
        final class Mine: LazyListPrefetchStrategy {
            var deltas: [CGFloat] = [], sizes: [Int: CGFloat] = [:], updates = 0
            func onScroll(_ scope: LazyListPrefetchScope, _ delta: CGFloat, _ info: LazyListLayoutInfo) {
                deltas.append(delta)
                scope.schedulePrefetch(info.visibleItemsInfo.last!.index + 3) { r in self.sizes[r.index] = r.mainAxisSize }
            }
            func onVisibleItemsUpdated(_ scope: LazyListPrefetchScope, _ info: LazyListLayoutInfo) { updates += 1 }
            func onNestedPrefetch(_ scope: NestedPrefetchScope, _ first: Int) {}
        }
        let mine = Mine(), log = Log(), state = LazyListState()
        state.prefetchStrategy = mine
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                LazyColumn(Modifier.fillMaxSize(), state: state) { scope in
                    scope.items(Array(0..<20), key: { $0 }) { i in log.item(i); Box(Modifier.fillMaxWidth().height(100)) }
                }
            }
            try settle(t)
            XCTAssertGreaterThan(mine.updates, 0)
            state.scrollBy(10)
            try settle(t)
            XCTAssertEqual(mine.deltas, [-10])
            XCTAssertEqual(mine.sizes, [6: 100])
            XCTAssertTrue(log.alive.contains(6))
        }
    }

    /// A layout of the app's own asks for an item; when it is laid out it isn't composed again.
    func testACustomLazyLayout() throws {
        final class Items: LazyLayoutItemProvider {
            let log: Log
            init(_ log: Log) { self.log = log }
            var itemCount: Int { 10 }
            func Item(_ index: Int, key: AnyHashable) { log.item(index); Box(Modifier.size(50, CGFloat(20 + index))) }
        }
        let log = Log(), items = Items(log), prefetch = LazyLayoutPrefetchState(), shown = mutableStateOf(1)
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                LazyLayout(itemProvider: { items }, prefetchState: prefetch) { scope, _ in
                    let placeables = (0..<shown.value).flatMap { scope.measure($0, Constraints()) }
                    return scope.layout(300, 300) { _ in for p in placeables { p.place(x: 0, y: 0) } }
                }
            }
            try settle(t)
            XCTAssertEqual(log.alive, [0])
            var size: CGSize?
            prefetch.schedulePrecompositionAndPremeasure(1, Constraints()) { size = $0.getSize(0) }
            let dropped = prefetch.schedulePrecomposition(5)
            try settle(t)
            XCTAssertEqual(size, CGSize(width: 50, height: 21))
            XCTAssertEqual(log.alive, [0, 1, 5])
            dropped.cancel()
            XCTAssertEqual(log.alive, [0, 1])
            shown.value = 2
            try settle(t)
            XCTAssertEqual(log.composed[1], 1)
        }
    }

    func testUrgentRequestsGoFirst() {
        final class R: PrefetchRequest {
            let f: () -> Bool
            init(_ f: @escaping () -> Bool) { self.f = f }
            func execute(_ scope: PrefetchRequestScope) -> Bool { f() }
        }
        final class Time: PrefetchRequestScope { func availableTimeNanos() -> Int64 { 1 } }
        var order: [String] = [], left = 2, queue = PrefetchQueue()
        queue.add(R { order.append("low"); return false }, high: false)
        queue.add(R { order.append("high"); left -= 1; return left > 0 }, high: true)
        while !queue.isEmpty { _ = queue.runFirst(Time()) }
        XCTAssertEqual(order, ["high", "high", "low"])
    }

    func testAFirstLayoutOfZeroHeight() throws {
        let log = Log(), state = LazyListState(), height = mutableStateOf(CGFloat(0))
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                LazyColumn(Modifier.fillMaxWidth().height(height.value), state: state, cacheWindow: .window(ahead: 200)) { scope in
                    scope.items(Array(0..<20), key: { $0 }) { i in log.item(i); Box(Modifier.fillMaxWidth().height(100)) }
                }
            }
            try settle(t)
            height.value = 300
            try settle(t)
            XCTAssertEqual(log.alive, [0, 1, 2], "Google's window is filled once, at the first layout; after that a scroll fills it")
            state.scrollBy(10)
            try settle(t)
            XCTAssertTrue(log.alive.isSuperset(of: [0, 1, 2, 3, 4]), "\(log.alive)")
        }
    }
}
