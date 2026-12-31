import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// The focus rules of Compose's FocusTransactions, FocusRestorer, FocusRequester and FocusOwnerImpl.
@MainActor
final class CompareFocusTests: XCTestCase {
    private func ui(_ content: @escaping () -> Void, _ check: @escaping (ComposeUiTest, FocusOwner) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 600)) { t in
            try t.setContent { Column(Modifier.fillMaxSize(), content: content) }
            try t.waitForIdle()
            try check(t, try XCTUnwrap(t.view).focusOwner)
        }
    }
    private func box(_ r: FocusRequester, _ m: Modifier = Modifier.empty, _ content: @escaping () -> Void = {}) {
        Box(m.focusRequester(r).focusTarget().size(40, 40)) { content() }
    }

    func testARedirectAndACancelInFocusProperties() throws {
        let a = FocusRequester(), b = FocusRequester(), c = FocusRequester()
        var onC = false
        try ui({
            self.box(a, Modifier.focusProperties { $0.next = c; $0.down = FocusRequester.Cancel })
            self.box(b)
            self.box(c, Modifier.onFocusChanged { onC = $0.isFocused })
        }) { _, o in
            a.requestFocus()
            XCTAssertFalse(o.moveFocus(.down), "cancelled")
            XCTAssertTrue(o.moveFocus(.next))
            XCTAssertTrue(onC, "next went past b to c")
        }
    }

    func testArrowsRightToLeft() throws {
        let a = FocusRequester(), b = FocusRequester()
        var onB = false
        try ui({
            CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                Row { self.box(a); self.box(b, Modifier.onFocusChanged { onB = $0.isFocused }) }
            }
        }) { _, o in
            a.requestFocus()
            XCTAssertFalse(o.moveFocus(.right), "the first one is the rightmost")
            a.requestFocus()
            XCTAssertTrue(o.moveFocus(.left))
            XCTAssertTrue(onB)
        }
    }

    /// A focused item is pinned: scrolled out of a lazy list it stays composed and keeps its focus.
    func testAFocusedLazyItemStaysComposed() throws {
        let a = FocusRequester(), list = LazyListState()
        var alive = false, focused = false
        try ui({
            LazyColumn(Modifier.height(200), state: list) { s in
                s.items(count: 100) { i in
                    if i == 0 {
                        DisposableEffect(0) { alive = true; return { alive = false } }
                        self.box(a, Modifier.onFocusChanged { focused = $0.isFocused })
                    } else { Box(Modifier.size(40, 40)) {} }
                }
            }
        }) { t, _ in
            a.requestFocus()
            // What gains focus is brought into sight by a task: it runs while the item is still in sight, or it would scroll back.
            try t.waitForIdle()
            list.requestScrollToItem(50)
            try t.waitForIdle()
            XCTAssertEqual(list.firstVisibleItemIndex, 50)
            XCTAssertTrue(alive)
            XCTAssertTrue(focused)
        }
    }

    func testOrderOfTheCallbacks() throws {
        let a = FocusRequester(), b = FocusRequester()
        var log: [String] = []
        func says(_ n: String) -> Modifier { Modifier.onFocusChanged { log.append("\(n) \($0)") } }
        try ui({
            Column(says("P").focusGroup()) { self.box(a, says("a")) }
            Column(says("Q").focusGroup()) { self.box(b, says("b")) }
        }) { _, o in
            XCTAssertEqual(Set(log), ["P Inactive", "a Inactive", "Q Inactive", "b Inactive"])
            log = []
            XCTAssertTrue(a.requestFocus())
            XCTAssertEqual(log, ["P ActiveParent", "a Active"])
            log = []
            XCTAssertTrue(b.requestFocus())
            XCTAssertEqual(log, ["a Inactive", "P Inactive", "Q ActiveParent", "b Active"])
            log = []
            o.clearFocus(force: false)
            XCTAssertEqual(log, ["b Inactive", "Q Inactive"])
        }
    }

    func testCaptureHoldsAndFreeKeepsTheFocus() throws {
        let a = FocusRequester(), b = FocusRequester()
        var state = FocusState.inactive
        try ui({ self.box(a, Modifier.onFocusChanged { state = $0 }); self.box(b) }) { _, o in
            XCTAssertFalse(a.captureFocus(), "only the focused one")
            a.requestFocus()
            XCTAssertTrue(a.captureFocus()); XCTAssertTrue(state.isCaptured)
            XCTAssertFalse(b.requestFocus()); XCTAssertFalse(o.moveFocus(.next)); o.clearFocus(force: false)
            XCTAssertTrue(state.isCaptured)
            XCTAssertTrue(a.freeFocus()); XCTAssertEqual(state, .active)
            XCTAssertTrue(b.requestFocus())
        }
    }

    func testAGroupHandsTheRequestToAChild() throws {
        let g = FocusRequester(), a = FocusRequester(), b = FocusRequester()
        var first = FocusState.inactive, second = FocusState.inactive
        try ui({ Column(Modifier.focusRequester(g).focusGroup()) {
            self.box(a, Modifier.onFocusChanged { first = $0 }); self.box(b, Modifier.onFocusChanged { second = $0 })
        } }) { _, _ in
            XCTAssertTrue(g.requestFocus())
            XCTAssertEqual(first, .active, "the first child has it")
            XCTAssertEqual(second, .inactive)
        }
    }

    func testEnterAndExit() throws {
        let a = FocusRequester(), b = FocusRequester(), c = FocusRequester(), out = FocusRequester()
        let hold = mutableStateOf(false), shut = mutableStateOf(false)
        var seen: [String] = []
        try ui({
            self.box(out)
            Column(Modifier.focusProperties { p in
                p.onEnter = { seen.append("in \($0.requestedFocusDirection)"); if shut.value { $0.cancelFocusChange() } else { c.requestFocus() } }
                p.onExit = { seen.append("out \($0.requestedFocusDirection)"); if hold.value { $0.cancelFocusChange() } }
            }.focusGroup()) { self.box(a); self.box(b); self.box(c) }
        }) { _, o in
            func on(_ r: FocusRequester) -> Bool { r.findFocusTarget { $0.focusState.isFocused } }
            out.requestFocus()
            XCTAssertTrue(o.moveFocus(.next)); XCTAssertTrue(on(c), "the group chose"); XCTAssertEqual(seen, ["in Next"])
            XCTAssertTrue(a.requestFocus()); XCTAssertTrue(on(a), "inside it is free"); XCTAssertEqual(seen.count, 1)
            hold.value = true; seen = []
            XCTAssertFalse(out.requestFocus()); XCTAssertTrue(on(a)); XCTAssertEqual(seen, ["out Enter"])
            o.clearFocus(force: false); XCTAssertTrue(on(a))
            hold.value = false
            XCTAssertTrue(out.requestFocus())
            shut.value = true
            XCTAssertFalse(a.requestFocus()); XCTAssertTrue(on(out))
        }
    }

    func testRestorer() throws {
        let rs = (0..<3).map { _ in FocusRequester() }, out = FocusRequester(), g = FocusRequester()
        try ui({
            self.box(out)
            Row(Modifier.focusRequester(g).focusRestorer(rs[2]).focusGroup()) { for r in rs { self.box(r) } }
        }) { _, o in
            func on(_ r: FocusRequester) -> Bool { r.findFocusTarget { $0.focusState.isFocused } }
            out.requestFocus()
            XCTAssertTrue(o.moveFocus(.next)); XCTAssertTrue(on(rs[2]), "nothing remembered: the fallback")
            rs[1].requestFocus()
            out.requestFocus()
            XCTAssertTrue(o.moveFocus(.next)); XCTAssertTrue(on(rs[1]), "rows of one loop are told apart")
            XCTAssertTrue(g.saveFocusedChild()); rs[0].requestFocus()
            XCTAssertTrue(g.restoreFocusedChild()); XCTAssertTrue(on(rs[1]))
        }
    }

    /// A page that comes back gives the focus to the row that had it, if the page in between took the focus and the list asks for it again.
    func testRestorerAfterAnotherPage() throws {
        let page = mutableStateOf(0), g = FocusRequester(), other = FocusRequester(), rows = (0..<4).map { _ in FocusRequester() }
        try ui({
            let pages = rememberSaveableStateHolder()
            pages.SaveableStateProvider(page.value) {
                if page.value == 0 {
                    LazyColumn(Modifier.focusRequester(g).focusRestorer().height(300)) { s in s.items(count: 4) { i in self.box(rows[i]) } }
                    LaunchedEffect(true) { _ in g.requestFocus() }
                }
            }
            self.box(other)     // the other page's: there while the list goes, as in a transition
        }) { t, _ in
            func on(_ r: FocusRequester) -> Bool { r.findFocusTarget { $0.focusState.isFocused } }
            XCTAssertTrue(on(rows[0]), "the first time: the first row")
            rows[2].requestFocus(); XCTAssertTrue(on(rows[2]))
            other.requestFocus(); XCTAssertTrue(on(other))
            page.value = 1; try t.waitForIdle(); XCTAssertTrue(on(other))
            page.value = 0; try t.waitForIdle()
            XCTAssertTrue(on(rows[2]), "back where it was")
        }
    }

    func testLosingTheRightToIt() throws {
        let a = FocusRequester(), can = mutableStateOf(true), there = mutableStateOf(true)
        var log: [FocusState] = []
        try ui({
            Box(Modifier.onFocusChanged { log.append($0) }.focusProperties { $0.canFocus = can.value }.focusRequester(a).then(there.value ? Modifier.focusTarget() : Modifier.empty).size(20, 20)) {}
        }) { t, o in
            a.requestFocus(); XCTAssertEqual(log, [.inactive, .active])
            can.value = false; try t.waitForIdle()
            XCTAssertNil(o.focused); XCTAssertEqual(log.last, .inactive)
            can.value = true; try t.waitForIdle()
            a.requestFocus(); XCTAssertEqual(log.last, .active)
            there.value = false; try t.waitForIdle()
            XCTAssertNil(o.focused); XCTAssertEqual(log.last, .inactive, "the target is gone, who listens stays")
        }
    }

    func testKeys() throws {
        let a = FocusRequester()
        var log: [String] = []
        func keys(_ n: String) -> Modifier { Modifier.onPreviewKeyEvent { _ in log.append("pre \(n)"); return false }.onKeyEvent { _ in log.append(n); return false } }
        try ui({
            Box(keys("outer")) { Box(Modifier.focusRequester(a).focusTarget().then(keys("behind")).size(20, 20)) { Box(keys("child").focusTarget()) {} } }
        }) { _, o in
            _ = o.dispatchKeyEvent(KeyEvent(key: .A, type: .keyDown)); XCTAssertEqual(log, [], "nothing has the focus")
            a.requestFocus()
            _ = o.dispatchKeyEvent(KeyEvent(key: .B, type: .keyUp)); XCTAssertEqual(log, [], "pressed somewhere else")
            _ = o.dispatchKeyEvent(KeyEvent(key: .B, type: .keyDown)); XCTAssertEqual(log, ["pre outer", "pre behind", "behind", "outer"])
        }
    }

    /// The nested search of Compose: arrows stay in a group while it has something in that direction.
    func testArrowsInGroups() throws {
        let r = (0..<4).map { _ in FocusRequester() }
        try ui({
            Row(spacing: 10) {
                Column(Modifier.focusGroup()) { self.box(r[0]); self.box(r[1]) }
                Column(Modifier.focusGroup()) { self.box(r[2]); self.box(r[3]) }
            }
        }) { _, o in
            func on(_ i: Int) -> Bool { r[i].findFocusTarget { $0.focusState.isFocused } }
            r[0].requestFocus()
            XCTAssertTrue(o.moveFocus(.down)); XCTAssertTrue(on(1))
            XCTAssertTrue(o.moveFocus(.right)); XCTAssertTrue(on(3))
            XCTAssertTrue(o.moveFocus(.next)); XCTAssertTrue(on(0), "round again")
            XCTAssertTrue(o.moveFocus(.previous)); XCTAssertTrue(on(3))
            XCTAssertFalse(o.moveFocus(.right)); XCTAssertTrue(on(3))
        }
    }

    /// ScrollableNode's own focus target: at the end of a row the arrow does nothing, though another row has something further that way.
    func testTheFocusStaysAtTheEndOfARowThatScrolls() throws {
        let short = (0..<2).map { _ in FocusRequester() }; var seen = -1
        let state = LazyListState(), mode = InputModeManager.shared.current
        defer { InputModeManager.shared.set(mode) }
        try ui({
            Column(Modifier.fillMaxSize()) {
                Row(Modifier.horizontalScroll(rememberScrollState()), spacing: 10) { self.box(short[0]); self.box(short[1]) }
                LazyRow(Modifier.fillMaxWidth(), state: state) { l in
                    l.items(count: 60) { i in Box(Modifier.onFocusChanged { if $0.isFocused { seen = i } }.focusable().size(60, 40)) {} }
                }
            }
        }) { t, o in
            func on(_ i: Int) -> Bool { short[i].findFocusTarget { $0.focusState.isFocused } }
            InputModeManager.shared.set(.keyboard)      // on Apple only the keyboard's focus scrolls into sight
            short[0].requestFocus()
            XCTAssertTrue(o.moveFocus(.right)); XCTAssertTrue(on(1))
            XCTAssertFalse(o.moveFocus(.right), "not into the row below"); XCTAssertTrue(on(1))
            XCTAssertTrue(o.moveFocus(.down)); try t.waitForIdle(); let first = seen; XCTAssertGreaterThanOrEqual(first, 0)
            func isInSight() -> Bool { state.layoutInfo.visibleItemsInfo.contains { $0.index == seen && $0.offset >= -1 && $0.offset + $0.size <= 301 } }
            func follows() throws {
                do { try t.waitUntil(timeoutMillis: 2_000) { isInSight() } } catch {
                    XCTFail("film \(seen) isn't in sight: \(state.layoutInfo.visibleItemsInfo.map { "\($0.index)@\($0.offset)" }), \(InputModeManager.shared.current), focus \(String(describing: o.focused?.focusRect))"); throw error
                }
            }
            // Past what shows, one by one: each press finds the next, and the row follows.
            for k in 1...8 { XCTAssertTrue(o.moveFocus(.right)); try follows(); XCTAssertEqual(seen, first + k) }
            for _ in 0..<(first + 8) { XCTAssertTrue(o.moveFocus(.left)); try follows() }
            XCTAssertEqual(seen, 0)
            XCTAssertFalse(o.moveFocus(.left), "not into the row above"); XCTAssertEqual(seen, 0)
        }
    }
    /// Pressed faster than the row follows: the item that has the focus waits past the edge, and moves on when others come between.
    func testArrowsFasterThanTheRowScrolls() throws {
        var seen = -1; let first = FocusRequester()
        try ui({
            LazyRow(Modifier.fillMaxWidth()) { l in
                l.items(count: 60) { i in Box(Modifier.onFocusChanged { if $0.isFocused { seen = i } }.then(i == 0 ? Modifier.focusRequester(first) : Modifier.empty).focusable().size(60, 40)) {} }
            }
        }) { t, o in
            first.requestFocus()
            for k in 1...12 { XCTAssertTrue(o.moveFocus(.right)); XCTAssertEqual(seen, k) }
        }
    }
    func testAKeyKnowsHowOftenItRepeated() {
        XCTAssertEqual(KeyEvent(key: .A, type: .keyDown).repeatCount, 0)
        XCTAssertEqual(KeyEvent(key: .A, type: .keyDown, repeatCount: 2).repeatCount, 2)
    }
}
