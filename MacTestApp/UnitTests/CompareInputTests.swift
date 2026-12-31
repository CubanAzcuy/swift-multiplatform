import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Touch, nested scrolling, draw caches and alignment lines, as the comparison with Compose 1.13.1 has them.
@MainActor
final class CompareInputTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize()) { content() } }
            try check(t)
        }
    }

    // NodeCoordinator.speculativeHit: a touch on a child that lies outside its parent.
    func testTouchesOnAChildPastTheEdge() throws {
        for intercepts in [false, true] {
            var outer = 0, inner = 0
            try run({
                Box(Modifier.size(50, 50).testTag("parent").pointerInput(0) { s in
                    s.interceptOutOfBoundsChildEvents = intercepts
                    try await s.awaitPointerEventScope { a in while true { if try await a.awaitPointerEvent().type == .press { outer += 1 } } }
                }) {
                    Box(Modifier.offset(x: 100, y: 0).size(50, 50).testTag("child").pointerInput(0) { s in
                        try await s.awaitPointerEventScope { a in while true { if try await a.awaitPointerEvent().type == .press { inner += 1 } } }
                    }) {}
                }
            }) { t in
                // The handler says so once it has run, which is with its first event at the latest.
                try t.onNodeWithTag("parent").performTouchInput { $0.click(CGPoint(x: 25, y: 25)) }
                try t.waitForIdle()
                XCTAssertEqual(outer, 1); outer = 0
                try t.onNodeWithTag("child").performTouchInput { $0.click(CGPoint(x: 25, y: 25)) }
                try t.waitForIdle()
                XCTAssertEqual(inner, 1)
                XCTAssertEqual(outer > 0, intercepts)
            }
        }
    }

    // CacheDrawModifierNodeImpl.onLayoutDirectionChange / onDensityChange, and layers that live as long as the cache.
#if canImport(UIKit)
    func testDrawCacheIsBuiltAgain() throws {
        let rtl = mutableStateOf(false), density = mutableStateOf(CGFloat(1)), unrelated = mutableStateOf(0)
        var built: [LayoutDirection] = [], layers: [GraphicsLayer] = []
        try run({
            CompositionLocalProvider(LocalLayoutDirection.provides(rtl.value ? .rtl : .ltr), LocalDensity.provides(Density(density: density.value))) {
                Box(Modifier.size(50, 50).drawWithCache { c in
                    built.append(c.layoutDirection)
                    let l = c.obtainGraphicsLayer(); layers.append(l)
                    c.record(l) { $0.drawRect(.red) }
                    return c.onDrawBehind { _ in _ = unrelated.value }
                }) {}
            }
        }) { t in
            _ = try t.onRoot().captureToImage()
            XCTAssertEqual(built, [.ltr])
            unrelated.value = 1; try t.waitForIdle(); _ = try t.onRoot().captureToImage()
            XCTAssertEqual(built.count, 1, "what only the drawing reads builds nothing again")
            rtl.value = true; try t.waitForIdle(); _ = try t.onRoot().captureToImage()
            XCTAssertEqual(built.last, .rtl)
            let n = built.count
            density.value = 2; try t.waitForIdle(); _ = try t.onRoot().captureToImage()
            XCTAssertGreaterThan(built.count, n)
            XCTAssertTrue(layers.dropLast().allSatisfy(\.isReleased))
            XCTAssertFalse(layers.last!.isReleased)
        }
    }
#endif

    private final class Log: NestedScrollConnection {
        func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint { .zero }
        var after: [CGPoint] = []
        func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint { after.append(available); return .zero }
    }
    // NestedScrollNode: parents in the order of the modifiers, also a scroll on the dispatcher's own element.
    func testADispatcherReachesAScrollOnItsOwnElement() throws {
        let state = ScrollState(), d = NestedScrollDispatcher(), outer = Log(), own = Log()
        try run({
            Column(Modifier.size(100, 100).nestedScroll(outer).verticalScroll(state).nestedScroll(own, dispatcher: d)) { Spacer(Modifier.size(100, 130)) }
        }) { t in
            let used = d.dispatchPostScroll(consumed: .zero, available: CGPoint(x: 0, y: -50), source: .userInput)
            XCTAssertEqual(used.y, -30)
            XCTAssertEqual(state.value, 30)
            XCTAssertEqual(outer.after, [CGPoint(x: 0, y: -20)])
            XCTAssertEqual(own.after, [])
        }
    }

    // LayoutNodeAlignmentLines: offset { } and layers move a line on its way up; several contents hand theirs up too.
    func testLinesMoveWithOffsetsAndLayers() throws {
        var direct: CGFloat?, nested: CGFloat?, several: CGFloat?
        let line = HorizontalAlignmentLine(merger: { min($0, $1) })
        func leaf(_ m: Modifier = .empty) { Layout(m, content: {}) { s, _, _ in s.layout(20, 20, alignmentLines: [line: 5]) { _ in } } }
        func asked(_ got: @escaping (CGFloat?) -> Void, _ content: @escaping () -> Void) {
            Layout(content: content) { s, m, c in let p = m[0].measure(c); got(p[line]); return s.layout(100, 100) { _ in p.place(x: 0, y: 0) } }
        }
        try run({
            asked({ direct = $0 }) { leaf(Modifier.offset { CGPoint(x: 0, y: 7) }) }
            asked({ nested = $0 }) { Box { leaf(Modifier.offset { CGPoint(x: 0, y: 7) }) } }
            asked({ several = $0 }) {
                Layout(contents: [{ leaf() }, { leaf() }]) { s, m, c in
                    let a = m[0][0].measure(c), b = m[1][0].measure(c)
                    return s.layout(20, 60) { _ in a.place(x: 0, y: 30); b.place(x: 0, y: 10) }
                }
            }
        }) { _ in
            XCTAssertEqual(direct, 12)
            XCTAssertEqual(nested, 12)
            XCTAssertEqual(several, 15)
        }
    }

    private final class Dot: ModifierNode, DrawModifierNode {
        var drawn = 0
        func draw(_ scope: ContentDrawScope) { drawn += 1; scope.drawContent() }
    }
    private final class Host: DelegatingNode { }
    private struct HostElement: ModifierNodeElement {
        let host: Host
        static func == (a: Self, b: Self) -> Bool { a.host === b.host }
        func create() -> Host { host }
        func update(_ node: Host) {}
    }
    // DelegatingNode.autoInvalidateInsertedNode
#if canImport(UIKit)
    func testADelegateThatComesLaterDraws() throws {
        let host = Host(), dot = Dot()
        try run({ Box(Modifier.size(20, 20).then(HostElement(host: host))) {} }) { t in
            _ = try t.onRoot().captureToImage()
            host.delegate(dot); try t.waitForIdle(); _ = try t.onRoot().captureToImage()
            XCTAssertGreaterThan(dot.drawn, 0)
        }
    }
#endif

    private final class Told: ModifierNode, LayoutModifierNode {
        var value = 0, measured = 0
        override var shouldAutoInvalidate: Bool { false }
        func measure(_ m: Measurable, _ c: Constraints) -> MeasureResult { measured += 1; let p = m.measure(c); return layout(p.width, p.height) { _ in p.place(x: 0, y: 0) } }
    }
    private struct ToldElement: ModifierNodeElement {
        let node: Told, value: Int
        static func == (a: Self, b: Self) -> Bool { a.value == b.value }
        func create() -> Told { node }
        func update(_ n: Told) { n.value = value }
    }
    // Modifier.foldIn / foldOut / any / all, Node.shouldAutoInvalidate, Node.sideEffect
    func testElementsAndQuietNodes() throws {
        let node = Told(), m = Modifier.size(10, 10).alpha(0.5).then(ToldElement(node: node, value: 3))
        XCTAssertEqual(m.foldIn(0) { n, _ in n + 1 }, 3)
        XCTAssertEqual(m.foldOut(0) { _, n in n + 1 }, 3)
        // In order one way, and in the other the other way round.
        XCTAssertEqual(m.foldIn([Bool]()) { $0 + [$1.nodeElement(as: ToldElement.self) != nil] }, [false, false, true])
        XCTAssertEqual(m.foldOut([Bool]()) { $1 + [$0.nodeElement(as: ToldElement.self) != nil] }, [true, false, false])
        XCTAssertTrue(m.any { $0.nodeElement(as: ToldElement.self)?.value == 3 })
        XCTAssertFalse(m.all { $0.nodeElement(as: ToldElement.self) != nil })
        XCTAssertEqual(m.foldIn(Modifier.empty) { $0.then($1) }, m)
        let value = mutableStateOf(1); var effects = 0
        try run({ Box(Modifier.size(20, 20).then(ToldElement(node: node, value: value.value))) {} }) { t in
            let before = node.measured
            value.value = 2; try t.waitForIdle()
            XCTAssertEqual(node.value, 2)
            XCTAssertEqual(node.measured, before)
            node.sideEffect { effects += 1 }
            XCTAssertEqual(effects, 0)
            try t.waitForIdle()
            XCTAssertEqual(effects, 1)
        }
    }

    // MarqueeModifierNode: the delay, the way there, `iterations`, backwards, and only what overflows.
#if canImport(UIKit)
    func testMarqueeGoesAndStops() throws {
        for backwards in [false, true] {
            var xs: [CGFloat] = []
            try runComposeUiTest(size: CGSize(width: 300, height: 100)) { t in
                t.mainClock.autoAdvance = false
                try t.setContent {
                    Box(Modifier.width(100).basicMarquee(iterations: 1, initialDelayMillis: 160, spacing: MarqueeSpacing(20), velocity: backwards ? -100 : 100)) {
                        Box(Modifier.size(200, 20).then(DrawnAt { xs.append($0) })) {}
                    }
                }
                func at(_ ms: Int64) throws -> [CGFloat] {
                    t.mainClock.advanceTimeBy(ms); xs = []; _ = t.view?.captureImage(redrawAll: true); return Array(Set(xs)).sorted()
                }
                let start = try at(100)
                XCTAssertEqual(start, [0], "the delay")
                let late = try at(1560), x = try XCTUnwrap(late.first)       // about 1.5 seconds on, of 2.2
                // Forwards the end of one and the start of the next, 20 apart; backwards the first has left on the right.
                XCTAssertEqual(x, backwards ? -70 : -150, accuracy: 8)
                XCTAssertEqual(late.count, backwards ? 1 : 2)
                let end = try at(1000)
                XCTAssertEqual(end, [0])
            }
        }
    }
#endif
}
private struct DrawnAt: ModifierNodeElement {
    let told: (CGFloat) -> Void
    init(_ t: @escaping (CGFloat) -> Void) { told = t }
    static func == (a: Self, b: Self) -> Bool { false }
    func create() -> Node { Node(told) }
    func update(_ n: Node) { n.told = told }
    final class Node: ModifierNode, DrawModifierNode {
        var told: (CGFloat) -> Void
        init(_ t: @escaping (CGFloat) -> Void) { told = t }
        func draw(_ s: ContentDrawScope) { told(s.recorder.transform.tx); s.drawContent() }
    }
}
