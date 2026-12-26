/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: after androidx compose runtime's MovableContentTests.kt, plus a property test.
import XCTest
@testable import SwiftMultiplatformRuntime

// MARK: - Helpers

/// One lifetime of movable content's state.
private final class Life: RememberObserver {
    static var made: [Life] = []
    static var events: [String] = []
    let serial: Int
    let content: Int
    var remembered = 0, forgotten = 0, abandoned = 0
    var effectStarts = 0, effectStops = 0
    init(_ content: Int) {
        self.content = content
        serial = Life.made.count
        Life.made.append(self)
    }
    func onRemembered() { remembered += 1; Life.events.append("+\(serial)") }
    func onForgotten() { forgotten += 1; Life.events.append("-\(serial)") }
    func onAbandoned() { abandoned += 1 }
    var isAlive: Bool { remembered == 1 && forgotten == 0 && effectStarts == 1 && effectStops == 0 }
    var isGone: Bool { remembered == 1 && forgotten == 1 && effectStarts == 1 && effectStops == 1 }

    static func reset() { made = []; events = [] }
}

/// Remembers a `Life`, with an effect on it.
@discardableResult
private func life(_ content: Int = 0) -> Life {
    let o = remember { Life(content) }
    DisposableEffect(o.serial) { o.effectStarts += 1; return { o.effectStops += 1 } }
    return o
}

/// A composition of its own inside another one, as a lazy item or a SubcomposeLayout slot is.
private final class Sub: RememberObserver {
    let node: TNode
    var composition: Composition?
    init(_ name: String, _ context: CompositionContext) {
        node = TNode(name)
        composition = Composition(rootNode: node, applier: TApplier(node), parent: context)
    }
    func onRemembered() {}
    func onForgotten() { composition?.disposeReleasingMovableContent(); composition = nil }
    func onAbandoned() { onForgotten() }
}

/// Composed after the composition around it is applied (Compose's `Subcompose`).
private func Subcompose(_ name: String = "sub", keep: (Sub) -> Void = { _ in },
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        content: @escaping () -> Void) {
    let context = rememberCompositionContext()
    let sub = remember(file: file, line: line, column: column) { Sub(name, context) }
    keep(sub)
    sub.composition?.parentLocals = context.locals
    SideEffect { sub.composition?.setContent(content) }
    // The sub's root shows up in the parent's tree.
    let c = Composer.current!
    _ = c.startNode(siteKey(file, line, column &+ 1000)) { sub.node }
    c.endNode()
}

private func all(_ node: TNode) -> [TNode] { [node] + node.children.flatMap(all) }
private func text(_ node: TNode) -> [String] { all(node).map(\.text).filter { !$0.isEmpty } }

// MARK: - Tests

/// Ours: what moves keeps its state and effects. Google's MovableContentTests are in their own file.
final class MovableContentMoveTests: XCTestCase {
    private var root: TNode!
    private var recomposer: Recomposer!
    private var comp: Composition!

    override func setUp() {
        root = TNode("root")
        recomposer = Recomposer()
        comp = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        Life.reset()
    }
    override func tearDown() { comp.dispose(); recomposer.cancel() }

    private func settle() {
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        comp.table.validate()
    }

    private func node(_ name: String) -> TNode? { all(root).first { $0.name == name } }

    private func assertOneLife(_ step: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(Life.made.count, 1, "state recreated \(step)", file: file, line: line)
        XCTAssertTrue(Life.made.allSatisfy(\.isAlive), "state or effect torn down \(step)", file: file, line: line)
    }

    // moveContent_subcompose
    func testMovesBetweenParentAndSubcompositions() {
        let position = mutableStateOf(0)
        comp.setContent {
            let content = remember { movableContentOf { life(); Container("marker") { Leaf("value") } } }
            Container("main") { if position.value == 0 { content() } }
            Subcompose("one") { if position.value == 1 { content() } }
            Subcompose("two") { if position.value == 2 { content() } }
        }
        let marker = node("marker")
        XCTAssertNotNil(marker)
        for (step, p) in [1, 2, 1, 0, 2, 0, 1].enumerated() {
            position.value = p
            settle()
            XCTAssertTrue(node("marker") === marker, "node moved, step \(step)")
            let places = ["main", "one", "two"]
            for (i, name) in places.enumerated() {
                XCTAssertEqual(text(node(name)!), i == p ? ["value"] : [], "\(name), step \(step)")
            }
            assertOneLife("step \(step)")
        }
        position.value = 3
        settle()
        XCTAssertNil(node("marker"))
        XCTAssertTrue(Life.made[0].isGone)
    }

    // subcomposeLifetime_with_movable_content
    func testLifetimeAcrossSubcompositionsMatchesUses() {
        let main = mutableStateOf(false), one = mutableStateOf(false), two = mutableStateOf(false)
        comp.setContent {
            let content = remember { movableContentOf { life() } }
            if main.value { content() }
            Subcompose("one") { if one.value { content() } }
            Subcompose("two") { if two.value { content() } }
        }
        func alive() -> Int { Life.made.filter(\.isAlive).count }
        func check(_ expected: Int, _ step: String) {
            settle()
            XCTAssertEqual(alive(), expected, step)
            XCTAssertTrue(Life.made.allSatisfy { $0.isAlive || $0.isGone }, step)
        }
        check(0, "unused")
        main.value = true; check(1, "main")
        one.value = true; two.value = true; check(3, "everywhere")
        main.value = false; check(2, "left main")
        one.value = false; check(1, "left one")
        let before = Life.made.filter(\.isAlive)[0]
        two.value = false; one.value = true; check(1, "two -> one")
        XCTAssertTrue(before.isAlive, "moved, not recreated")
        one.value = false; check(0, "gone")
    }

    // deferredSubcompose_conditional_*, movableContent_movingContentOutOfDeferredSubcomposition
    func testMovesIntoAndOutOfASubcompositionThatAppears() {
        for nested in [false, true] {
            tearDown(); setUp()
            let inSub = mutableStateOf(false), state = mutableStateOf("one")
            comp.setContent {
                let content = remember { movableContentOf { life(); Container("m") { Leaf("state \(state.value)") } } }
                if !inSub.value { content() }
                if inSub.value {
                    Subcompose { if nested { Container("column") { content() } } else { content() } }
                }
            }
            let m = node("m")
            for step in 0..<4 {
                inSub.value.toggle()
                if step == 0 { state.value = "two" }
                settle()
                XCTAssertTrue(node("m") === m, "step \(step) nested \(nested)")
                XCTAssertEqual(text(root), ["state two"], "step \(step)")
                assertOneLife("step \(step)")
            }
        }
    }

    // moveContentBetweenSubcompositions
    func testMovesFromARemovedSubcompositionIntoANewOne() {
        let first = mutableStateOf(true)
        comp.setContent {
            let content = remember { movableContentOf { life(); Leaf("text") } }
            if first.value { Subcompose("one") { content() } } else { Subcompose("two") { content() } }
        }
        for step in 0..<3 {
            first.value.toggle()
            settle()
            XCTAssertEqual(text(root), ["text"])
            assertOneLife("step \(step)")
        }
    }

    /// The order a lazy layout has: its items are composed while it is measured, after the recomposer's passes.
    func testMovesInEitherOrderDuringLayout() {
        var placed = 0
        let page = mutableStateOf(0)
        let items = [TNode("i0"), TNode("i1")].map { n in
            (n, Composition(rootNode: n, applier: TApplier(n), recomposer: recomposer))
        }
        defer { items.forEach { $0.1.dispose() } }
        var content: MovableContent<Void>!
        comp.setContent {
            content = remember { movableContentOf { life(); Container("m") { Leaf("x") } } }
            Container("page") { if page.value == 0 { content() } }
        }
        let m = node("m")
        func frame(_ to: Int, order: [Int]) {
            placed = to
            page.value = to
            Snapshot.sendApplyNotifications()
            recomposer.performRecompose(deferMovableContent: true)
            for i in order { items[i].1.setContent { if placed == i + 1 { content() } } }
            _ = recomposer.finishMovableContent()
            let found = [root!] + items.map(\.0)
            for (k, n) in found.enumerated() {
                XCTAssertEqual(all(n).contains { $0 === m }, k == to, "place \(k) after moving to \(to), \(order)")
            }
            assertOneLife("to \(to) \(order)")
        }
        frame(0, order: [0, 1])
        for order in [[0, 1], [1, 0]] {
            for to in [1, 2, 1, 0, 2, 0] { frame(to, order: order) }
        }
    }

    // parameterPassingThroughDeferredSubcompose, movableContentParameters_changedParameter
    func testEachPlaceHasItsOwnArguments() {
        let flip = mutableStateOf(false)
        let seen = mutableStateOf(0)
        comp.setContent {
            let content = remember { movableContentOf { (p: String) in life(); Leaf("\(p) \(seen.value)") } }
            if flip.value {
                content("main")
            } else {
                Subcompose { content("sub") }
            }
        }
        for step in 0..<5 {
            flip.value.toggle()
            settle()
            XCTAssertEqual(text(root), [(flip.value ? "main " : "sub ") + "\(seen.value)"], "step \(step)")
            seen.value += 1
            settle()
            XCTAssertEqual(text(root), [(flip.value ? "main " : "sub ") + "\(seen.value)"], "arguments kept, \(step)")
            assertOneLife()
        }
    }

    /// As from two `@Composable` functions, whose statements each have a call site: what moved runs again at the new place, and later on.
    func testPlacesWithCallSitesOfTheirOwn() {
        let flip = mutableStateOf(false), seen = mutableStateOf(0), hosted = mutableStateOf("")
        comp.setContent {
            let content = remember { movableContentOf { (p: String) in life(); Leaf("\(p) \(seen.value)") } }
            let now = flip.value
            withCallSiteValue(11) { Subcompose { withCallSiteValue(12) { if !now { content("row" + hosted.value) } } } }
            withCallSiteValue(13) { if now { Container("page") { withCallSiteValue(14) { content("page" + hosted.value) } } } }
        }
        settle()
        for step in 0..<6 {
            flip.value.toggle()
            if step % 2 == 0 { seen.value += 1 }        // changed in the same frame, too
            settle()
            XCTAssertEqual(text(root), [(flip.value ? "page" : "row") + hosted.value + " \(seen.value)"], "step \(step)")
            seen.value += 1; settle()
            hosted.value += "."; settle()
            XCTAssertEqual(text(root), [(flip.value ? "page" : "row") + hosted.value + " \(seen.value)"], "again, \(step)")
            assertOneLife("\(step)")
        }
    }

    func testTwoPlacesKeepTheirArgumentsApart() {
        let tick = mutableStateOf(0)
        comp.setContent {
            let content = remember { movableContentOf { (p: String) in Leaf("\(p) \(tick.value)") } }
            content("a")
            content("b")
        }
        tick.value = 1
        settle()
        XCTAssertEqual(text(root), ["a 1", "b 1"])
    }

    // compositionLocalsShouldBeAvailable(InNestedContent), movableContentInvalidatesCompositionLocalCache
    func testLocalsComeFromTheNewPlace() {
        let local = staticCompositionLocalOf { "default" }
        let dynamic = compositionLocalOf { "default" }
        let position = mutableStateOf(0)
        comp.setContent {
            let inner = remember { movableContentOf { life(1); Leaf("inner \(local.current) \(dynamic.current)") } }
            let outer = remember { movableContentOf {
                life(0)
                Leaf("outer \(local.current)")
                CompositionLocalProvider(dynamic.provides("d\(local.current)")) { inner() }
            } }
            CompositionLocalProvider(local.provides("page")) { if position.value == 0 { outer() } }
            CompositionLocalProvider(local.provides("sub")) {
                Subcompose { if position.value == 1 { outer() } }
            }
        }
        for step in 0..<4 {
            let place = position.value == 0 ? "page" : "sub"
            XCTAssertEqual(text(root), ["outer \(place)", "inner \(place) d\(place)"], "step \(step)")
            position.value = 1 - position.value
            settle()
        }
        XCTAssertEqual(Life.made.count, 2)
        XCTAssertTrue(Life.made.allSatisfy(\.isAlive))
    }

    // movableContentOfTheSameFunctionShouldHaveStableKeys, keyInsideMovableContentShouldntChangeWhenRecomposed
    func testSaveableKeysDoNotChangeOnAMove() {
        let position = mutableStateOf(0)
        var hashes: [Int] = []
        comp.setContent {
            let content = remember { movableContentOf { hashes.append(Composer.current!.currentCompositeKeyHash) } }
            if position.value == 0 { Container("a") { content() } }
            Subcompose { if position.value == 1 { content() } }
        }
        position.value = 1; settle()
        position.value = 0; settle()
        XCTAssertEqual(hashes.count, 3)
        XCTAssertEqual(Set(hashes).count, 1)
    }

    func testSaveableValueMovesToTheNewRegistry() {
        let position = mutableStateOf(0)
        let page = SaveableStateRegistry(), item = SaveableStateRegistry()
        var state: MutableState<Int>!
        comp.setContent {
            let content = remember { movableContentOf { state = rememberSaveable { mutableStateOf(1) } } }
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(page)) { if position.value == 0 { content() } }
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(item)) {
                Subcompose { if position.value == 1 { content() } }
            }
        }
        let first = state!
        state.value = 7
        position.value = 1
        settle()
        XCTAssertTrue(state === first, "the value moved")
        XCTAssertTrue(page.performSave().isEmpty, "left the old registry")
        XCTAssertEqual(item.performSave().values.compactMap { $0 as? Int }, [7])
    }

    // invalidationsMoveWithContent, stateChangesWhilePendingMove
    func testWritesMadeWhileMovingAreSeen() {
        let position = mutableStateOf(0), value = mutableStateOf(0)
        var scope: RecomposeScope?
        var plain = 0
        comp.setContent {
            let content = remember { movableContentOf {
                life()
                Restartable(0) { scope = Composer.current!.currentRecomposeScope; Leaf("\(value.value) \(plain)") }
            } }
            if position.value == 0 { content() }
            Subcompose {
                if position.value == 1 {
                    content()
                    SideEffect { plain = 2; scope?.invalidate() }
                }
            }
        }
        position.value = 1
        value.value = 5
        settle()
        XCTAssertEqual(text(root), ["5 2"])
        value.value = 6
        settle()
        XCTAssertEqual(text(root), ["6 2"])
        assertOneLife()
    }

    /// Below the body only what would have run anyway runs after a move, as in Compose.
    func testAMoveRunsOnlyWhatChanged() {
        let place = staticCompositionLocalOf { 0 }
        let position = mutableStateOf(0), value = mutableStateOf(0), other = mutableStateOf(0)
        var runs = [0, 0, 0]
        comp.setContent {
            let content = remember { movableContentOf {
                runs[0] += 1
                Restartable(0) { runs[1] += 1; Leaf("a\(value.value)") }
                Restartable(1) { runs[2] += 1; Leaf("b\(other.value)") }
            } }
            if position.value == 0 { content() }
            Container("box") { if position.value == 1 { content() } }
            Subcompose { if position.value == 2 { content() } }
            CompositionLocalProvider(place.provides(1)) { if position.value == 3 { content() } }
        }
        XCTAssertEqual(runs, [1, 1, 1])
        position.value = 1; settle()
        XCTAssertEqual(runs[1...], [1, 1], "in the same composition")
        let before = runs
        position.value = 2; settle()
        XCTAssertEqual(runs, [before[0] + 1, 1, 1], "to another composition")

        value.value = 1; settle()
        XCTAssertEqual(text(root), ["a1", "b0"], "still watches its state after the move")
        XCTAssertEqual(runs[1...], [2, 1])

        position.value = 0; value.value = 2; settle()
        XCTAssertEqual(text(root), ["a2", "b0"], "a change in the same frame as the move")
        XCTAssertEqual(runs[1...], [3, 1])

        position.value = 2; settle()
        let still = runs
        position.value = 3; settle()
        XCTAssertEqual(runs, still.map { $0 + 1 }, "other locals: everything runs")
        other.value = 5; settle()
        XCTAssertEqual(text(root), ["a2", "b5"])
    }

    /// State that changes after the content has left and before it has arrived.
    func testAChangeOnTheWayIsSeen() {
        let position = mutableStateOf(0), value = mutableStateOf(0)
        comp.setContent {
            let content = remember { movableContentOf { life(); Restartable(0) { Leaf("\(value.value)") } } }
            if position.value == 0 { content() }
            Subcompose {
                if position.value == 1 { content(); SideEffect { value.value += 1; Snapshot.sendApplyNotifications() } }
            }
        }
        for step in 1...3 {
            position.value = 1; settle()
            XCTAssertEqual(text(root), ["\(step)"])
            position.value = 0; settle()
            XCTAssertEqual(text(root), ["\(step)"])
        }
        assertOneLife()
    }

    // movableContent_moveRow, movingChildOfDeletedNode
    func testMovesOutOfDeletedNodes() {
        let index = mutableStateOf(0)
        comp.setContent {
            let content = remember { movableContentOf { life(); Leaf("t") } }
            for i in index.value...3 { key("a\(i)") { Container("a") { content() } } }
            for i in 0...index.value { key("b\(i)") { Container("b") { content() } } }
        }
        XCTAssertEqual(Life.made.count, 5)
        for i in 1...3 {
            index.value = i
            settle()
            XCTAssertEqual(text(root), Array(repeating: "t", count: 5), "\(i)")
            XCTAssertEqual(Life.made.count, 5, "every state found a place")
            XCTAssertTrue(Life.made.allSatisfy(\.isAlive))
        }
    }

    // movableContent_rememberOrdering: what nobody takes is forgotten after the frame's other changes.
    func testRememberOrder() {
        let include = mutableStateOf(true), key = mutableStateOf(0)
        comp.setContent {
            let content = remember { movableContentOf { life(1); life(2) } }
            if include.value { content() }
            _ = remember(key.value) { Life(9) }
        }
        key.value = 1; settle()
        Life.events = []
        include.value = false
        key.value = 2
        settle()
        XCTAssertEqual(Life.events, ["-3", "+4", "-1", "-0"])
    }

    // movableContent_nestedMovableContent
    func testNestedContentMovesWithItsContainer() {
        let position = mutableStateOf(0), showNested = mutableStateOf(true)
        comp.setContent {
            let nested = remember { movableContentOf { life(1); Container("n") { Leaf("nested") } } }
            let host = remember { movableContentOf { life(0); Container("h") { if showNested.value { nested() } } } }
            if position.value == 0 { host() }
            Subcompose { if position.value == 1 { Container("wrap") { host() } } }
        }
        let n = node("n"), h = node("h")
        for step in 0..<4 {
            position.value = 1 - position.value
            settle()
            XCTAssertTrue(node("n") === n && node("h") === h, "step \(step)")
            XCTAssertEqual(text(root), ["nested"])
            XCTAssertEqual(Life.made.count, 2)
            XCTAssertTrue(Life.made.allSatisfy(\.isAlive))
        }
        showNested.value = false
        position.value = 1 - position.value
        settle()
        XCTAssertNil(node("n"))
        XCTAssertEqual(Life.made.filter(\.isGone).map(\.content), [1])
    }

    // movableContent_nestedMovableContent_direct / _simpleMove: only the nested content survives its container.
    func testNestedContentLeavesAContainerThatIsDiscarded() {
        for (target, wrapped) in [(1, false), (2, false), (1, true), (2, true)] {
            tearDown(); setUp()
            let position = mutableStateOf(0)
            comp.setContent {
                let nested = remember { movableContentOf { life(1); Container("n") { Leaf("nested") } } }
                let host = remember { movableContentOf { life(0); Container("h") { nested() } } }
                if position.value == 0 {
                    if wrapped { Container("w") { host() } } else { host() }
                }
                if position.value == 1 { Container("page") { nested() } }
                Subcompose { if position.value == 2 { nested() } }
            }
            let n = node("n")
            position.value = target
            settle()
            XCTAssertTrue(node("n") === n, "\(target) \(wrapped)")
            XCTAssertNil(node("h"))
            XCTAssertEqual(all(root).filter { $0 === n }.count, 1)
            XCTAssertEqual(Life.made.count, 2, "\(target) \(wrapped)")
            XCTAssertEqual(Life.made.first { $0.content == 1 }?.isAlive, true)
            XCTAssertEqual(Life.made.first { $0.content == 0 }?.isGone, true)
        }
    }

    // movableContentReactivated: a deactivated composition keeps no movable state, and takes what is on its way.
    func testReusedCompositions() {
        let onPage = mutableStateOf(true)
        let itemRoot = TNode("item")
        let item = Composition(rootNode: itemRoot, applier: TApplier(itemRoot), recomposer: recomposer)
        defer { item.dispose() }
        var content: MovableContent<Void>!
        var other: Life?
        comp.setContent {
            content = remember { movableContentOf { life(); Container("m") { Leaf("m") } } }
            if onPage.value { content() }
        }
        let m = node("m")
        item.setContent { other = life(1) }
        // The pooled item is composed again for the key that shows the content.
        item.deactivate()
        onPage.value = false
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose(deferMovableContent: true)
        item.setContentWithReuse { content() }
        _ = recomposer.finishMovableContent()
        XCTAssertTrue(all(itemRoot).contains { $0 === m })
        XCTAssertTrue(Life.made[0].isAlive)
        // Recycled: disposed as anything else in it, and nothing foreign stays for the next key.
        item.deactivate()
        _ = recomposer.finishMovableContent()
        XCTAssertTrue(Life.made[0].isGone)
        XCTAssertFalse(all(itemRoot).contains { $0 === m })
        item.setContentWithReuse { other = life(2); content() }
        XCTAssertEqual(other?.content, 2)
        XCTAssertEqual(other?.isAlive, true)
        XCTAssertEqual(Life.made.filter { $0.content == 0 }.count, 2, "no stale state")
        XCTAssertEqual(text(itemRoot), ["m"])
        XCTAssertFalse(all(itemRoot).contains { $0 === m })
    }

    func testDisposingACompositionLetsItsContentMove() {
        let onPage = mutableStateOf(false)
        comp.setContent {
            let content = remember { movableContentOf { life(); Container("m") { Leaf("m") } } }
            if onPage.value { content() } else { Subcompose { content() } }
        }
        settle()
        let m = node("m")
        onPage.value = true
        settle()
        XCTAssertTrue(node("m") === m)
        assertOneLife()
    }

    func testInactiveReusableContentHostKeepsNothingAndTakesWhatMoves() {
        let onPage = mutableStateOf(false), active = mutableStateOf(true)
        comp.setContent {
            let content = remember { movableContentOf { life(); Container("m") { Leaf("m") } } }
            ReusableContentHost(active.value) { content() }
            if onPage.value { Container("page") { content() } }
        }
        active.value = false
        settle()
        XCTAssertTrue(Life.made[0].isGone)
        onPage.value = true
        settle()
        XCTAssertEqual(Life.made.count, 2)
        let m = all(node("page")!).first { $0.name == "m" }
        // The host comes back as the page lets go: the content moves into it.
        active.value = true
        onPage.value = false
        settle()
        XCTAssertTrue(node("m") === m)
        XCTAssertEqual(Life.made.count, 2)
        XCTAssertTrue(Life.made[1].isAlive)
        XCTAssertEqual(text(root), ["m"])
    }

    func testAnotherRecomposerStartsFresh() {
        let otherRoot = TNode("other"), otherRecomposer = Recomposer()
        let other = Composition(rootNode: otherRoot, applier: TApplier(otherRoot), recomposer: otherRecomposer)
        defer { other.dispose() }
        let here = mutableStateOf(true)
        let content = movableContentOf { life(); Leaf("m") }
        comp.setContent { if here.value { content() } }
        other.setContent { if !here.value { content() } }
        here.value = false
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        otherRecomposer.performRecompose()
        XCTAssertEqual(Life.made.count, 2)
        XCTAssertTrue(Life.made[0].isGone && Life.made[1].isAlive)
    }

    func testAbandonedPrecompositionTakesNothing() {
        let itemRoot = TNode("item")
        let item = Composition(rootNode: itemRoot, applier: TApplier(itemRoot), recomposer: recomposer)
        defer { item.dispose() }
        var content: MovableContent<Void>!
        comp.setContent {
            content = remember { movableContentOf { life(); Leaf("m") } }
            content()
        }
        item.precompose({ content() }, reuse: false).abandon()
        settle()
        assertOneLife()
        XCTAssertEqual(text(root), ["m"])
        XCTAssertEqual(text(itemRoot), [])
        XCTAssertFalse(recomposer.hasPendingWork)
    }

    func testRemovedCompositionIsNotKeptAlive() {
        weak var gone: Composition?
        weak var goneNode: TNode?
        let onPage = mutableStateOf(false)
        comp.setContent {
            let content = remember { movableContentOf { life(); Leaf("m") } }
            if onPage.value { content() }
        }
        var content: MovableContent<Void>? = movableContentOf { life(); Leaf("n") }
        autoreleasepool {
            let n = TNode("item")
            let item = Composition(rootNode: n, applier: TApplier(n), recomposer: recomposer)
            gone = item; goneNode = n
            let shown = content!
            item.setContent { shown() }
            item.disposeReleasingMovableContent()
        }
        _ = recomposer.finishMovableContent()
        content = nil
        XCTAssertNil(gone)
        XCTAssertNil(goneNode)
        XCTAssertEqual(Life.made.count, 1, "the content composed")
        XCTAssertTrue(Life.made.allSatisfy(\.isGone))
    }

    @MainActor
    func testLaunchedEffectIsNotRestarted() async {
        let position = mutableStateOf(0)
        var starts = 0, ends = 0
        comp.setContent {
            let content = remember { movableContentOf {
                LaunchedEffect(0) { _ in
                    starts += 1
                    defer { ends += 1 }
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                }
            } }
            if position.value == 0 { content() }
            Subcompose { if position.value == 1 { content() } }
        }
        for p in [1, 0, 1] {
            position.value = p
            settle()
            for _ in 0..<20 { await Task.yield() }
        }
        XCTAssertEqual(starts, 1)
        XCTAssertEqual(ends, 0)
        position.value = 2
        settle()
        for _ in 0..<100 where ends == 0 { try? await Task.sleep(nanoseconds: 1_000_000) }
        XCTAssertEqual(ends, 1)
    }
}

// MARK: - Property test

private let PlaceLocal = staticCompositionLocalOf { -1 }

extension MovableContentMoveTests {
    /// A screen taken down between the pass that let the content go and the layout that would receive it.
    func testDisposingWhileContentIsOnItsWay() {
        let otherRoot = TNode("other"), otherRecomposer = Recomposer()
        let other = Composition(rootNode: otherRoot, applier: TApplier(otherRoot), recomposer: otherRecomposer)
        let here = mutableStateOf(true)
        other.setContent {
            let content = remember { movableContentOf { _ = life(); Leaf("m") } }
            if here.value { content() }
        }
        here.value = false
        Snapshot.sendApplyNotifications()
        otherRecomposer.performRecompose(deferMovableContent: true)
        other.dispose()
        _ = otherRecomposer.finishMovableContent()
        XCTAssertEqual(Life.made.count, 1)
        XCTAssertTrue(Life.made.allSatisfy(\.isGone))
        XCTAssertFalse(otherRecomposer.movableStore.hasWork)
    }
}

final class MovableContentPropertyTests: XCTestCase {
    /// Places 0–1 are in the parent composition, 2–3 in subcompositions that follow state, 4–6 in compositions made
    /// "during layout" (in a random order, some disposed and made anew, some deactivated and reused). Three contents
    /// move, appear twice and leave at random. Model: a place that keeps a content keeps its instance; instances of
    /// places left go to places newly taken (any of them); the rest are forgotten once and the others composed anew.
    func testRandomMovesBetweenCompositions() {
        var rng = SeededRNG(seed: 11)
        let contents = 3, places = 7
        var moved = 0, fresh = 0
        for trial in 0..<300 {
            Life.reset()
            let root = TNode("root")
            let recomposer = Recomposer()
            let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
            let state = (0..<places).map { _ in mutableStateOf([Int]()) }
            var plain = Array(repeating: [Int](), count: places)
            var movable: [MovableContent<Int>] = []
            /// The instance last composed at a place, per content.
            var seen: [Int: Life] = [:]
            var node: [Int: TNode] = [:]            // by instance
            var wrong: [String] = []
            func show(_ place: Int, _ list: [Int]) {
                for c in list {
                    key(c) {
                        if place % 2 == 0 { Container("p\(place)") { movable[c](place) } } else { movable[c](place) }
                    }
                }
            }
            comp.setContent {
                movable = remember {
                    (0..<contents).map { c in
                        movableContentOf { (place: Int) in
                            let o = life(c)
                            if PlaceLocal.current != place { wrong.append("local \(PlaceLocal.current) at \(place)") }
                            if o.content != c { wrong.append("content \(o.content) in \(c)") }
                            seen[place * contents + c] = o
                            let n = Composer.current!.startNode(siteKey(#fileID, #line, #column)) { TNode("m") } as! TNode
                            node[o.serial] = node[o.serial] ?? n
                            Composer.current!.recordUpdate { n.text = "\(c) \(place) \(o.serial)" }
                            Restartable(0) { life(c + 100) }
                            Composer.current!.endNode()
                        }
                    }
                }
                for p in 0..<2 { CompositionLocalProvider(PlaceLocal.provides(p)) { show(p, state[p].value) } }
                for p in 2..<4 {
                    CompositionLocalProvider(PlaceLocal.provides(p)) {
                        Subcompose("s\(p)") { show(p, state[p].value) }
                    }
                }
            }
            var layout: [Int: (TNode, Composition)] = [:]
            func make(_ p: Int) -> (TNode, Composition) {
                let n = TNode("l\(p)")
                return (n, Composition(rootNode: n, applier: TApplier(n), recomposer: recomposer,
                                       parentLocals: [ObjectIdentifier(PlaceLocal): p]))
            }
            var shown = Array(repeating: Set<Int>(), count: places)

            for step in 0..<12 {
                var next = Array(repeating: [Int](), count: places)
                for c in 0..<contents {
                    let copies = [0, 1, 1, 1, 1, 2, 3][rng.int(0...6)]
                    for p in Array(0..<places).shuffled(using: &rng).prefix(copies) { next[p].append(c) }
                }
                for p in 0..<places { next[p].shuffle(using: &rng) }
                for p in 0..<4 { state[p].value = next[p] }
                plain = next
                let before = seen
                let alive = Set(Life.made.filter(\.isAlive).map(\.serial))
                let held = shown                        // `shown` forgets the places deactivated below

                Snapshot.sendApplyNotifications()
                recomposer.performRecompose(deferMovableContent: true)
                for p in Array(4..<places).shuffled(using: &rng) {
                    if let old = layout[p], rng.int(0...5) == 0 {
                        if rng.int(0...1) == 0 {
                            old.1.disposeReleasingMovableContent()
                            layout[p] = nil
                        } else {
                            old.1.deactivate()                                 // recycled, then used again
                            shown[p] = []
                        }
                    }
                    if next[p].isEmpty, rng.int(0...1) == 0 {
                        layout[p]?.1.disposeReleasingMovableContent()
                        layout[p] = nil
                        continue
                    }
                    let l = layout[p] ?? make(p)
                    let wasDeactivated = l.1.isDeactivated
                    layout[p] = l
                    let list = plain[p]
                    if wasDeactivated { l.1.setContentWithReuse { show(p, list) } } else { l.1.setContent { show(p, list) } }
                }
                _ = recomposer.finishMovableContent()

                let context = "trial \(trial) step \(step) \(next)"
                comp.table.validate()
                layout.values.forEach { $0.1.table.validate() }
                XCTAssertFalse(recomposer.movableStore.hasWork, context)

                // The node tree of every place.
                let found = (all(root) + layout.values.flatMap { all($0.0) }).filter { $0.name == "m" }
                XCTAssertEqual(found.count, next.reduce(0) { $0 + $1.count }, "nodes, \(context)")
                XCTAssertEqual(Set(found.map(ObjectIdentifier.init)).count, found.count, "a node twice, \(context)")

                var current = Set<Int>()
                for p in 0..<places {
                    for c in next[p] {
                        let o = seen[p * contents + c]!
                        XCTAssertTrue(o.isAlive, "place \(p) content \(c) instance \(o.serial), \(context)")
                        XCTAssertTrue(current.insert(o.serial).inserted, "one instance at two places, \(context)")
                        XCTAssertTrue(found.contains { $0 === node[o.serial] && $0.text == "\(c) \(p) \(o.serial)" },
                                      "node of \(o.serial) at \(p), \(context)")
                        if shown[p].contains(c) {
                            XCTAssertTrue(o === before[p * contents + c], "stayed and changed, \(context)")
                        }
                    }
                }
                // Per content: as many old instances survive as there are places to hold them.
                for c in 0..<contents {
                    let had = (0..<places).filter { held[$0].contains(c) }.map { before[$0 * contents + c]!.serial }
                    let has = (0..<places).filter { next[$0].contains(c) }.map { seen[$0 * contents + c]!.serial }
                    let survived = Set(had).intersection(has).count
                    XCTAssertEqual(survived, min(had.count, has.count), "content \(c) \(had) -> \(has), \(context)")
                    moved += survived
                    fresh += has.count - survived
                }
                for o in Life.made where o.content < contents {
                    if current.contains(o.serial) { continue }
                    XCTAssertTrue(o.isGone, "instance \(o.serial) r\(o.remembered) f\(o.forgotten), was alive "
                                  + "\(alive.contains(o.serial)), \(context)")
                }
                XCTAssertEqual(Life.made.filter(\.isAlive).count, current.count * 2, "nested restart scopes, \(context)")
                XCTAssertEqual(wrong, [], context)
                shown = next.map(Set.init)
                if (testRun?.failureCount ?? 0) > 0 { return }
            }
            comp.dispose()
            layout.values.forEach { $0.1.disposeReleasingMovableContent() }
            _ = recomposer.finishMovableContent()
            XCTAssertTrue(Life.made.allSatisfy { $0.remembered == $0.forgotten && $0.remembered <= 1
                && $0.effectStarts == $0.effectStops }, "trial \(trial): unbalanced")
            if (testRun?.failureCount ?? 0) > 0 { return }
        }
        XCTAssertGreaterThan(moved, 3000, "the test moves content")
        XCTAssertGreaterThan(fresh, 1000)
    }
}
