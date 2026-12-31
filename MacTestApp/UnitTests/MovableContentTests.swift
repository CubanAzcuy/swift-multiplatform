import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// What happened to the movable content since the test began.
private final class MovableLog {
    var made = 0, disposed = 0, effects = 0, launched = 0, cancelled = 0, views = 0, released = 0
    var focus: [Bool] = []
    var counters: [MutableState<Int>] = []
#if canImport(UIKit)
    var view: UIView?
#endif
    let requester = FocusRequester()
}

#if canImport(UIKit)
/// Something like a player: state, effects, a native view and a focusable node.
private func player(_ log: MovableLog, _ name: String = "player") -> MovableContent<Void> {
    movableContentOf {
        let counter = remember { () -> MutableState<Int> in
            log.made += 1
            let s = mutableStateOf(0)
            log.counters.append(s)
            return s
        }
        DisposableEffect(0) { log.effects += 1; return { log.disposed += 1 } }
        LaunchedEffect(0) { _ in
            log.launched += 1
            do { while true { try await Task.sleep(nanoseconds: 1_000_000_000) } } catch { log.cancelled += 1 }
        }
        Column(.testTag(name)) {
            Text("\(name) \(counter.value)", modifier: .height(30))
            Box(.size(100, 30).focusRequester(log.requester).onFocusChanged { log.focus.append($0.isFocused) }.focusable())
            UIKitView(factory: { () -> UIView in
                log.views += 1
                let v = UIView()
                log.view = v
                return v
            }, modifier: .size(100, 40), onRelease: { _ in log.released += 1 })
        }
    }
}
#endif

/// `movableContentOf` across compositions: page, lazy items and SubcomposeLayout slots.
final class MovableContentLazyTests: XCTestCase {
    private let size = CGSize(width: 390, height: 844)

#if canImport(UIKit)
    private func assertKept(_ log: MovableLog, _ step: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual([log.made, log.effects, log.disposed, log.views, log.released], [1, 1, 0, 1, 0],
                       "made, effects, disposed, views, released: \(step)", file: file, line: line)
        XCTAssertEqual([log.launched, log.cancelled], [1, 0], "launched, cancelled: \(step)", file: file, line: line)
        XCTAssertNotNil(log.view?.window, "native view in the window: \(step)", file: file, line: line)
    }

    /// Page to item, item to item and back, with the items reading where it is themselves, or getting it from the page
    /// (their compositions are then only made again during layout).
    @MainActor func testMovesBetweenPageAndLazyItems() throws {
        for readByItems in [true, false] {
            let log = MovableLog()
            let place = mutableStateOf(-1)               // -1: the page; else the item
            try runComposeUiTest(size: size) { t in
                try t.setContent {
                    let content = remember { player(log) }
                    let fromPage = readByItems ? -2 : place.value
                    Column {
                        Box(.testTag("page").fillMaxWidth().height(120)) { if place.value == -1 { content() } }
                        LazyColumn(Modifier.fillMaxSize()) { scope in
                            scope.items(Array(0..<6), key: { $0 }) { i in
                                Column(.testTag("item\(i)").fillMaxWidth()) {
                                    Text("row \(i)", modifier: .height(20))
                                    if (readByItems ? place.value : fromPage) == i { content() }
                                }
                            }
                        }
                    }
                }
                try t.waitForIdle()
                let node = try t.onNodeWithTag("player").fetchSemanticsNode().node.layoutNode
                let view = log.view
                log.requester.requestFocus()
                try t.waitForIdle()
                XCTAssertEqual(log.focus.last, true)
                log.counters[0].value = 5
                for to in [1, 3, 0, -1, 2, -1, 4, 5, 1, -1] {
                    place.value = to
                    try t.waitForIdle()
                    let step = "to \(to), read by items \(readByItems)"
                    assertKept(log, step)
                    XCTAssertTrue(try t.onNodeWithTag("player").fetchSemanticsNode().node.layoutNode === node, "same node, \(step)")
                    XCTAssertTrue(log.view === view, step)
                    try t.onNodeWithText("player 5").assertExists()
                    let inside = to < 0 ? "page" : "item\(to)"
                    try t.onNode(hasTestTag("player").and(hasAnyAncestor(hasTestTag(inside)))).assertExists()
                    let top = try t.onNodeWithTag(inside).getBoundsInRoot(), own = try t.onNodeWithTag("player").getBoundsInRoot()
                    XCTAssertTrue(top.insetBy(dx: -1, dy: -1).contains(own), "laid out inside \(inside): \(own) \(top), \(step)")
                    XCTAssertEqual(own.height, 100, accuracy: 1, step)
                }
                XCTAssertEqual(log.focus.filter { !$0 }.count, log.focus.first == false ? 1 : 0, "focus lost on the way: \(log.focus)")
            }
            for _ in 0..<50 where log.cancelled == 0 { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01)) }
            XCTAssertEqual([log.disposed, log.released, log.cancelled], [1, 1, 1], "disposed once with the test's view")
        }
    }

    @MainActor func testScrollingOutDisposesAndReuseBringsNothingAlong() throws {
        let log = MovableLog()
        var list: LazyListState?
        var rows: [Int: Int] = [:]                      // row -> the value its plain content remembers
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let content = remember { player(log) }
                let s = rememberLazyListState(); list = s
                LazyColumn(Modifier.fillMaxSize(), state: s) { scope in
                    scope.items(Array(0..<200), key: { $0 }) { i in
                        Column(.height(120)) {
                            if i == 1 { content() } else {
                                let own = remember { i }
                                let _ = rows[i] = own
                                Text("row \(i)")
                            }
                        }
                    }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual([log.made, log.disposed], [1, 0])
            log.counters[0].value = 9
            for target in [50, 120] {
                list?.scrollToItem(target)
                try t.waitForIdle()
                XCTAssertEqual([log.disposed, log.released, log.cancelled], [log.made, log.views, log.launched], "at \(target)")
                XCTAssertEqual(log.made, 1)
                try t.onNodeWithTag("player").assertDoesNotExist()
                XCTAssertTrue(rows.allSatisfy { $0.key == $0.value }, "a reused item got another's state: \(rows)")
            }
            list?.scrollToItem(0)
            try t.waitForIdle()
            XCTAssertEqual([log.made, log.disposed], [2, 1], "starts fresh, as before")
            try t.onNodeWithText("player 0").assertExists()
        }
    }

    /// The item's composition is reused for another key while the content moves to the page.
    @MainActor func testLeavesAnItemThatGoesAway() throws {
        let log = MovableLog()
        let data = mutableStateOf([0, 1, 2]), onPage = mutableStateOf(false)
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let content = remember { player(log) }
                let page = onPage.value
                Column {
                    if page { content() }
                    LazyColumn(Modifier.fillMaxSize()) { scope in
                        scope.items(data.value, key: { $0 }) { i in
                            Column { Text("row \(i)"); if i == 1 && !page { content() } }
                        }
                    }
                }
            }
            try t.waitForIdle()
            // The row leaves the data as the page takes the content.
            data.value = [0, 2]; onPage.value = true
            try t.waitForIdle()
            assertKept(log, "row removed")
            // And back into a row that is new.
            data.value = [0, 3, 1, 2]; onPage.value = false
            try t.waitForIdle()
            assertKept(log, "row inserted")
            // The whole list goes as the page takes it.
            data.value = [1]
            try t.waitForIdle()
            onPage.value = true; data.value = []
            try t.waitForIdle()
            assertKept(log, "list emptied")
        }
    }

    @MainActor func testMovesBetweenAListThatComesAndGoes() throws {
        let log = MovableLog()
        let inList = mutableStateOf(false)
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let content = remember { player(log) }
                if inList.value {
                    LazyColumn(Modifier.fillMaxSize()) { $0.item { content() } }
                } else {
                    content()
                }
            }
            try t.waitForIdle()
            for step in 0..<3 {          // ends in the list
                inList.value.toggle()
                try t.waitForIdle()
                assertKept(log, "step \(step)")
                try t.onNodeWithTag("player").assertExists()
            }
        }
        // Disposing the view forgets what a list's item holds, at once.
        XCTAssertEqual([log.disposed, log.released], [1, 1])
    }

    @MainActor func testMovesBetweenSubcomposeSlots() throws {
        let log = MovableLog()
        let place = mutableStateOf(0)
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let content = remember { player(log) }
                // Read here: a measure policy by itself doesn't have its slots composed again.
                let extra = place.value == 2
                SubcomposeLayout { scope, constraints in
                    var nodes: [Measurable] = []
                    // Slot 2 is only there while it holds the content.
                    for slot in [0, 1] + (extra ? [2] : []) {
                        nodes += scope.subcompose(slot) { Column(.testTag("slot\(slot)")) { Text("slot \(slot)"); if place.value == slot { content() } } }
                    }
                    let placed = nodes.map { $0.measure(constraints.copy(minHeight: 0)) }
                    return scope.layout(constraints.maxW, constraints.maxH) { _ in
                        var y: CGFloat = 0
                        for n in placed { n.place(x: 0, y: y); y += n.height }
                    }
                }
            }
            try t.waitForIdle()
            for to in [1, 2, 0, 2, 1, 0] {
                place.value = to
                try t.waitForIdle()
                assertKept(log, "to \(to)")
                try t.onNode(hasTestTag("player").and(hasAnyAncestor(hasTestTag("slot\(to)")))).assertExists()
            }
        }
    }

    @MainActor func testNestedMovableContentAcrossItems() throws {
        let log = MovableLog()
        var outerMade = 0
        let place = mutableStateOf(0), alone = mutableStateOf(false)
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let inner = remember { player(log) }
                let outer = remember { movableContentOf {
                    _ = remember { () -> Int in outerMade += 1; return 0 }
                    Column(.testTag("outer")) { if !alone.value { inner() } }
                } }
                Column {
                    if place.value == 0 { outer() }
                    if alone.value { Column(.testTag("page")) { inner() } }
                    LazyColumn(Modifier.fillMaxSize()) { scope in
                        scope.items(Array(1..<4), key: { $0 }) { i in
                            Column(.testTag("item\(i)")) { Text("row \(i)"); if place.value == i { outer() } }
                        }
                    }
                }
            }
            try t.waitForIdle()
            for to in [2, 1, 0, 3] {
                place.value = to
                try t.waitForIdle()
                assertKept(log, "to \(to)")
                XCTAssertEqual(outerMade, 1)
                try t.onNode(hasTestTag("player").and(hasAnyAncestor(hasTestTag("outer")))).assertExists()
            }
            // The inner one leaves the outer one, which goes.
            alone.value = true; place.value = -1
            try t.waitForIdle()
            assertKept(log, "inner alone")
            try t.onNode(hasTestTag("player").and(hasAnyAncestor(hasTestTag("page")))).assertExists()
            try t.onNodeWithTag("outer").assertDoesNotExist()
        }
    }
#endif

    /// A subcomposition inside movable content recomposes while the content is between its two places: a node it adds then has no root to
    /// register its rect callback with.
    @MainActor func testLayoutRectCallbackInMovedContent() throws {
        let place = mutableStateOf(0), shown = mutableStateOf(false)
        var tops: [CGFloat] = []
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let content = remember { movableContentOf {
                    BoxWithConstraints { _ in
                        if shown.value { Box(.size(50, 20).onLayoutRectChanged(debounceMillis: 0) { tops.append($0.boundsInRoot.minY) }) }
                    }
                } }
                Column {
                    Box(.fillMaxWidth().height(100)) { if place.value == 0 { content() } }
                    Box(.fillMaxWidth().height(100)) { if place.value == 1 { content() } }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(tops, [])
            // In one frame: the content leaves its place, and its subcomposition adds the node.
            place.value = 1; shown.value = true
            try t.waitForIdle()
            XCTAssertEqual(tops.last ?? -1, 100, accuracy: 1, "told at the new place: \(tops)")
            place.value = 0
            try t.waitForIdle()
            XCTAssertEqual(tops.last ?? -1, 0, accuracy: 1, "told after the next move: \(tops)")
        }
    }

    /// A node added while movable content is between its two places has no root: its side effect waits for one.
    @MainActor func testSideEffectInMovedContent() throws {
        let place = mutableStateOf(0), shown = mutableStateOf(false)
        var effects = 0
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let content = remember { movableContentOf {
                    BoxWithConstraints { _ in
                        if shown.value { Box(Modifier.size(50, 20).then(EffectOnAttach { effects += 1 })) }
                    }
                } }
                Column {
                    Box(.fillMaxWidth().height(100)) { if place.value == 0 { content() } }
                    Box(.fillMaxWidth().height(100)) { if place.value == 1 { content() } }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(effects, 0)
            // In one frame: the content leaves its place, and its subcomposition adds the node.
            place.value = 1; shown.value = true
            try t.waitForIdle()
            XCTAssertEqual(effects, 1)
            place.value = 0
            try t.waitForIdle()
            XCTAssertEqual(effects, 1)
        }
    }

    /// `onVisibilityChanged` added while movable content is between its two places is told when its element is no longer placed.
    @MainActor func testVisibilityInMovedContentIsToldWhenUnplaced() throws {
        let place = mutableStateOf(0), shown = mutableStateOf(false), hidden = mutableStateOf(false)
        var told: [Bool] = []
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let content = remember { movableContentOf {
                    BoxWithConstraints { _ in
                        if shown.value {
                            Layout(content: { Box(.size(50, 20).onVisibilityChanged(minFractionVisible: 0) { told.append($0) }) }) { s, m, c in
                                let p = m[0].measure(c), gone = hidden.value
                                return s.layout(50, 20) { _ in if !gone { p.place(x: 0, y: 0) } }
                            }
                        }
                    }
                } }
                Column {
                    Box(.fillMaxWidth().height(100)) { if place.value == 0 { content() } }
                    Box(.fillMaxWidth().height(100)) { if place.value == 1 { content() } }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(told, [])
            // In one frame: the content leaves its place, and its subcomposition adds the node.
            place.value = 1; shown.value = true
            try t.waitForIdle()
            XCTAssertEqual(told, [true], "seen at the new place")
            hidden.value = true
            try t.waitForIdle()
            XCTAssertEqual(told, [true, false], "told it is no longer placed")
        }
    }

    /// A slot kept for reuse gives its nodes to the next one, not its state, and its effects end when it leaves (as a lazy list's rows).
    @MainActor func testAPooledSlotKeepsNoStateForAnotherId() throws {
        let id = mutableStateOf("a")
        var made: [String] = [], disposed: [String] = [], shown = ""
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                let state = remember { SubcomposeLayoutState(slotReusePolicy: SubcomposeSlotReusePolicy(maxSlotsToRetainForReuse: 2)) }
                let now = id.value
                SubcomposeLayout(state: state) { scope, c in
                    let m = scope.subcompose(now) {
                        let mine = remember { () -> String in made.append(now); return now }
                        DisposableEffect(0) { { disposed.append(mine) } }
                        shown = mine
                        Text("slot \(mine)")
                    }.map { $0.measure(c) }
                    return scope.layout(200, 50) { _ in m.forEach { $0.place(x: 0, y: 0) } }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(shown, "a")
            for next in ["b", "c", "a"] {
                id.value = next
                try t.waitForIdle()
                XCTAssertEqual(shown, next)
                try t.onNodeWithText("slot \(next)").assertExists()
            }
            XCTAssertEqual(made, ["a", "b", "c", "a"])
            XCTAssertEqual(disposed, ["a", "b", "c"])
        }
    }
}

/// Asks for a side effect as it is attached.
private struct EffectOnAttach: ModifierNodeElement {
    let effect: () -> Void
    init(_ effect: @escaping () -> Void) { self.effect = effect }
    static func == (a: Self, b: Self) -> Bool { true }
    func create() -> Node { Node(effect) }
    func update(_ n: Node) {}
    final class Node: ModifierNode {
        let effect: () -> Void
        init(_ effect: @escaping () -> Void) { self.effect = effect }
        override func onAttach() { sideEffect(effect) }
    }
}
