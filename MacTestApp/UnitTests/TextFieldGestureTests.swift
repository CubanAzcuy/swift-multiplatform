import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Touches inside a field that already has focus, as UITextField handles them.
@MainActor
final class TextFieldGestureTests: XCTestCase {
    private func field(_ body: @MainActor (ComposeUiTest, TextFieldState, SemanticsNodeInteraction) throws -> Void) throws {
        var state: TextFieldState?
        try runComposeUiTest(size: CGSize(width: 300, height: 200)) { t in
            try t.setContent {
                let s = rememberTextFieldState("Hello brave world")
                state = s
                BasicTextField(state: s, modifier: Modifier.testTag("field").fillMaxWidth(), textStyle: TextStyle(size: 17), lineLimits: .singleLine)
            }
            let node = t.onNodeWithTag("field")
            try node.performTouchInput { $0.click(CGPoint(x: 6, y: $0.centerY)) }
            t.mainClock.advanceTimeBy(1200)
            try body(t, try XCTUnwrap(state), node)
        }
    }
    private func text(_ s: TextFieldState) -> String { String(decoding: Array(s.text.utf16)[s.selection.min..<s.selection.max], as: UTF16.self) }

    func testDoubleTapInAFocusedFieldSelectsTheWord() throws {
        for gap: Int64 in [40, 90, 200] {
            try field { t, s, node in
                try node.performTouchInput { $0.doubleClick(CGPoint(x: 65, y: $0.centerY), delayMillis: gap) }
                t.mainClock.advanceTimeBy(700)
                XCTAssertEqual(self.text(s), "brave", "taps \(gap) ms apart")
            }
        }
    }

    func testTapOnTheSelectionKeepsItAndPastTheEndDropsIt() throws {
        try field { t, s, node in
            try node.performTouchInput { $0.doubleClick(CGPoint(x: 65, y: $0.centerY), delayMillis: 90) }
            t.mainClock.advanceTimeBy(1000)
            try node.performTouchInput { $0.click(CGPoint(x: 65, y: $0.centerY)) }
            t.mainClock.advanceTimeBy(1000)
            #if canImport(UIKit)
            XCTAssertEqual(self.text(s), "brave")
            #else
            XCTAssertTrue(s.selection.collapsed, "Compose's tap puts the cursor there")
            XCTAssertTrue((6...11).contains(s.selection.start), "\(s.selection)")
            #endif
            try node.performTouchInput { $0.click(CGPoint(x: 250, y: $0.centerY)) }
            t.mainClock.advanceTimeBy(500)
            XCTAssertEqual(s.selection, TextRange(s.text.utf16.count, s.text.utf16.count))
        }
    }

    /// More lines than the field shows, limited by lines or by height: a finger, typing and a selection set elsewhere reach them all.
    func testAFieldWithALimitScrollsToItsOtherLines() throws {
        let text = (1...8).map { "Line \($0)" }.joined(separator: "\n")
        for byHeight in [false, true] {
            try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
                var state: TextFieldState?, scroll: ScrollState?, lines = 0
                try t.setContent {
                    let s = rememberTextFieldState(text), r = rememberScrollState()
                    state = s; scroll = r
                    Column {
                        BasicTextField(state: s, modifier: byHeight ? Modifier.testTag("field").fillMaxWidth().height(62) : Modifier.testTag("field").fillMaxWidth(),
                                       textStyle: TextStyle(size: 17), lineLimits: .multiLine(minHeightInLines: 1, maxHeightInLines: byHeight ? .max : 3),
                                       onTextLayout: { lines = $0.lineCount }, scrollState: r)
                        BasicText("Line 1\nLine 2\nLine 3", modifier: Modifier.testTag("three"), style: TextStyle(size: 17))
                    }
                }
                let s = try XCTUnwrap(state), r = try XCTUnwrap(scroll), node = t.onNodeWithTag("field")
                let height = try node.fetchSemanticsNode().boundsInRoot.height
                if !byHeight { XCTAssertEqual(height, try t.onNodeWithTag("three").fetchSemanticsNode().boundsInRoot.height, accuracy: 1) }
                XCTAssertEqual(lines, 8)
                XCTAssertEqual(r.value, 0, "nothing moves before the field has focus")
                try node.performTouchInput { $0.click(CGPoint(x: 60, y: 10)) }
                t.mainClock.advanceTimeBy(1200)
                XCTAssertEqual(s.selection, TextRange(6, 6))
                XCTAssertEqual(r.value, 0, accuracy: 0.5)

                try node.performTouchInput { $0.swipe(start: CGPoint(x: 150, y: 55), end: CGPoint(x: 150, y: 5), durationMillis: 400) }
                t.mainClock.advanceTimeBy(2000)
                XCTAssertGreaterThan(r.value, 20, "a finger scrolls it")
                XCTAssertEqual(s.selection, TextRange(6, 6), "and leaves the cursor")

                try node.performTextInput("0")
                t.mainClock.advanceTimeBy(500)
                XCTAssertLessThan(r.value, 5, "typing shows the cursor's line")

                try node.performTextInputSelection(TextRange(s.text.utf16.count, s.text.utf16.count))
                t.mainClock.advanceTimeBy(500)
                XCTAssertGreaterThan(r.maxValue, 60)
                XCTAssertEqual(r.value, r.maxValue, accuracy: 2, "the last line shows")
                try node.performTouchInput { $0.click(CGPoint(x: 2, y: height - 8)) }
                t.mainClock.advanceTimeBy(1200)
                XCTAssertEqual(s.selection.start, s.text.range(of: "Line 8").map { $0.lowerBound.utf16Offset(in: s.text) }, "a tap lands on the line that shows there")
            }
        }
    }

    /// Semantics keep which end moves, as Compose's `TextSelectionRange`.
    func testSemanticsKnowWhichWayTextIsSelected() throws {
        try field { t, s, node in
            s.edit { $0.selection = TextRange(11, 6) }
            try t.waitForIdle()
            XCTAssertEqual(try node.fetchSemanticsNode().config.textSelectionRange, TextRange(11, 6))
        }
    }

    /// A link that is none, or that nothing opens, is an error for the app.
    func testALinkNothingOpensThrows() throws {
        var handler: (any UriHandler)?
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent { handler = LocalUriHandler.current; Box(Modifier.size(10)) {} }
            let h = try XCTUnwrap(handler)
            XCTAssertThrowsError(try h.openUri("no link at all")) { XCTAssertEqual(($0 as? UriNotOpened)?.uri, "no link at all") }
            #if os(Android)
            XCTAssertThrowsError(try h.openUri("nothing-opens-this://here"))
            #endif
        }
    }

#if canImport(UIKit)
    /// UITextView: a tap goes to the nearer edge of the word, a long press between any two letters.
    func testATapGoesToTheEdgeOfAWord() throws {
        try field { t, s, node in
            let l = try self.layout(node)
            // The first letter counts for the word's start, the others for its end, and the end for the next word.
            for (from, to, next) in [(0, 5, 6), (6, 11, 12), (12, 17, 17)] {
                for (o, want) in [(from, from), (from + 1, from), (from + 2, to), (to - 1, to), (to, next)] {
                    try node.performTouchInput { $0.click(CGPoint(x: l.getCursorRect(o < 6 ? 17 : 0).midX, y: $0.centerY)) }
                    t.mainClock.advanceTimeBy(1000)
                    try node.performTouchInput { $0.click(CGPoint(x: l.getCursorRect(o).midX, y: $0.centerY)) }
                    t.mainClock.advanceTimeBy(1000)
                    XCTAssertEqual(s.selection, TextRange(want, want), "at \(o)")
                }
            }
            // Where the cursor already is, it stays (UITextView): after a word too.
            for o in [10, 11] {
                try node.performTouchInput { $0.click(CGPoint(x: l.getCursorRect(o).midX, y: $0.centerY)) }
                t.mainClock.advanceTimeBy(1000)
                XCTAssertEqual(s.selection, TextRange(11, 11), "again at \(o)")
            }
        }
    }

    /// The empty part of a field takes every touch the text takes, as in Compose, whose field listens on all of it.
    func testTouchesBesideAndUnderTheText() throws {
        var state: TextFieldState?
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                let s = rememberTextFieldState("one two three")
                state = s
                BasicTextField(state: s, modifier: Modifier.testTag("field").size(300, 200), textStyle: TextStyle(size: 17))
            }
            let s = try XCTUnwrap(state), node = t.onNodeWithTag("field"), l = try self.layout(node), mid = l.getLineBottom(0) / 2, end = s.text.utf16.count
            let inTwo = (l.getCursorRect(5).midX + l.getCursorRect(6).midX) / 2 - 1
            try node.performTouchInput { $0.click(CGPoint(x: 280, y: mid)) }
            t.mainClock.advanceTimeBy(1000)
            XCTAssertEqual(s.selection, TextRange(end, end), "a tap beside it")
            try node.performTouchInput { $0.click(CGPoint(x: 10, y: 150)) }
            t.mainClock.advanceTimeBy(1000)
            XCTAssertEqual(s.selection, TextRange(end, end), "a tap under it")
            try node.performTouchInput { i in
                i.down(CGPoint(x: 280, y: mid)); i.advanceEventTime(800)
                for k in 1...12 { i.moveTo(CGPoint(x: 280 + (inTwo - 280) * CGFloat(k) / 12, y: mid)) }
                i.up()
            }
            t.mainClock.advanceTimeBy(700)
            XCTAssertEqual(s.selection, TextRange(5, 5), "held beside it and moved into a word")
            try node.performTouchInput { i in for _ in 0..<2 { i.click(CGPoint(x: 20, y: 120)); i.advanceEventTime(90) } }
            t.mainClock.advanceTimeBy(1000)
            XCTAssertEqual(self.text(s), "three", "two taps under it")
            try node.performTouchInput { i in for _ in 0..<3 { i.click(CGPoint(x: 150, y: 120)); i.advanceEventTime(90) } }
            t.mainClock.advanceTimeBy(700)
            XCTAssertEqual(self.text(s), s.text, "three taps under it")
        }
    }

    /// A finger that rests on the knob under a selected word before it moves keeps the selection.
    func testRestingOnAHandleKeepsTheSelection() throws {
        try field { t, s, node in
            try node.performTouchInput { $0.doubleClick(CGPoint(x: 65, y: $0.centerY), delayMillis: 90) }
            t.mainClock.advanceTimeBy(700)
            let root = try node.fetchSemanticsNode().boundsInRoot, end = try self.layout(node).getCursorRect(11).midX
            try t.onRoot().performTouchInput { i in
                i.down(CGPoint(x: root.minX + end, y: root.maxY - 1)); i.advanceEventTime(900); i.up()
            }
            t.mainClock.advanceTimeBy(700)
            XCTAssertEqual(self.text(s), "brave")
        }
    }

    /// UITextView's stops, seen in EditingUITests: an emoji is one, "don't" is one word.
    func testStopsOfTheKeysThatGoByWord() {
        let t = "one don't three \u{1F600} five" as NSString
        var at = t.length, back: [Int] = []
        for _ in 0..<6 { at = TextWords.stop(from: at, back: true, in: t); back.append(at) }
        XCTAssertEqual(back, [19, 16, 10, 4, 0, 0])
        var on: [Int] = []
        for _ in 0..<6 { at = TextWords.stop(from: at, back: false, in: t); on.append(at) }
        XCTAssertEqual(on, [3, 9, 15, 18, 23, 23])
        let d = "one, two - 3.5 (four)" as NSString
        at = d.length; back = []
        for _ in 0..<5 { at = TextWords.stop(from: at, back: true, in: d); back.append(at) }
        XCTAssertEqual(back, [16, 11, 9, 5, 0], "a dash between spaces is one, a comma or bracket on a word is not")
        XCTAssertEqual(TextWords.apart("two", over: NSRange(location: 3, length: 0), in: "one"), " two")
        XCTAssertEqual(TextWords.apart("two", over: NSRange(location: 0, length: 0), in: "one"), "two ")
        XCTAssertEqual(TextWords.apart(", two", over: NSRange(location: 3, length: 0), in: "one"), ", two")
        XCTAssertEqual(TextWords.apart("two", over: NSRange(location: 1, length: 0), in: "one"), " two ", "in a word")
        // Apple's own places for taps along "a one wonderful three" at 28 points: by the nearest place between two letters.
        let line = "a one wonderful three" as NSString
        XCTAssertEqual((0...21).map { TextWords.tapped($0, in: line) }, [0, 2, 2, 2, 5, 6, 6, 6, 15, 15, 15, 15, 15, 15, 15, 16, 16, 16, 21, 21, 21, 21])
        XCTAssertNil(TextWords.around(3, in: t)); XCTAssertEqual(TextWords.around(6, in: t), NSRange(location: 4, length: 5))
        XCTAssertNil(TextWords.around(2, in: "\u{4ECA}\u{65E5}\u{306F}\u{5929}\u{6C17}" as NSString), "no spaces between words: a tap goes between any two letters")
    }
    private func layout(_ node: SemanticsNodeInteraction) throws -> TextLayoutResult {
        var found: [TextLayoutResult] = []
        _ = try node.fetchSemanticsNode().config.getOrNull(SemanticsActions.GetTextLayoutResult)?.action?(&found)
        return try XCTUnwrap(found.first)
    }
#endif

    func testTripleTapSelectsEverything() throws {
        try field { t, s, node in
            try node.performTouchInput { i in for _ in 0..<3 { i.click(CGPoint(x: 65, y: i.centerY)); i.advanceEventTime(90) } }
            t.mainClock.advanceTimeBy(700)
            XCTAssertEqual(self.text(s), s.text)
        }
    }

    /// UITextField: a long press moves the cursor with the loupe; nothing is selected. Compose selects by words.
    func testLongPressAndDragMovesTheCursor() throws {
        try field { t, s, node in
            try node.performTouchInput { i in
                i.down(CGPoint(x: 20, y: i.centerY)); i.advanceEventTime(800)
                for x in stride(from: CGFloat(24), through: 66, by: 6) { i.moveTo(CGPoint(x: x, y: i.centerY)) }
                i.up()
            }
            t.mainClock.advanceTimeBy(700)
            #if canImport(UIKit)
            XCTAssertTrue(s.selection.collapsed, "selected \(self.text(s))")
            XCTAssertGreaterThan(s.selection.start, 6)
            #else
            XCTAssertEqual(self.text(s), "Hello brave")
            #endif
        }
    }

    #if !canImport(UIKit)
    /// Android's own fields: held beside the text the finger moves the cursor, also back over the text, and leaves it where it is lifted.
    func testAHoldBesideTheTextMovesTheCursor() throws {
        try field { t, s, node in
            func hold(_ x: CGFloat, to end: CGFloat, _ check: () -> Void = {}) throws {
                try node.performTouchInput { i in
                    i.down(CGPoint(x: x, y: i.centerY)); i.advanceEventTime(800)
                    for k in 1...10 { i.moveTo(CGPoint(x: x + (end - x) * CGFloat(k) / 10, y: i.centerY)) }
                }
                check()
                try node.performTouchInput { $0.up() }
                t.mainClock.advanceTimeBy(700)
            }
            let n = s.text.utf16.count
            try hold(250, to: 65) { XCTAssertTrue(s.selection.collapsed, "while it moves: \(s.selection)") }
            XCTAssertTrue(s.selection.collapsed, "selected \(self.text(s))")
            XCTAssertTrue((6..<11).contains(s.selection.start), "\(s.selection)")
            try hold(250, to: 290)
            XCTAssertEqual(s.selection, TextRange(n))
            // On the last letter, with the cursor behind it from a tap.
            try node.performTouchInput { $0.click(CGPoint(x: 250, y: $0.centerY)) }
            t.mainClock.advanceTimeBy(900)
            var layouts: [TextLayoutResult] = []
            _ = try XCTUnwrap(node.fetchSemanticsNode().config.getOrNull(SemanticsActions.GetTextLayoutResult)?.action)(&layouts)
            let end = try XCTUnwrap(layouts.first).getLineRight(0)
            try hold(end - 4, to: 65)
            XCTAssertTrue(s.selection.collapsed, "selected \(self.text(s))")
            XCTAssertTrue((6..<11).contains(s.selection.start), "\(s.selection)")
            // On a word away from the cursor: it is selected, as before.
            try hold(20, to: 66)
            XCTAssertEqual(self.text(s), "Hello brave")
        }
    }

    /// Type, hold the cursor line at the end, slide into the word, let go: the cursor is there and nothing is selected. No tap comes
    /// between, so the cursor's handle, which typing hides, doesn't show.
    func testHoldingTheCursorRightAfterTypingMovesIt() throws {
        try field { t, s, node in
            try node.performTouchInput { $0.click(CGPoint(x: 250, y: $0.centerY)) }
            t.mainClock.advanceTimeBy(900)
            for finger in [CGFloat(-12), -4, 0, 4, 12] {
                try node.performTextInput("m")
                t.mainClock.advanceTimeBy(900)
                let n = s.text.utf16.count
                XCTAssertEqual(s.selection, TextRange(n))
                var layouts: [TextLayoutResult] = []
                _ = try XCTUnwrap(node.fetchSemanticsNode().config.getOrNull(SemanticsActions.GetTextLayoutResult)?.action)(&layouts)
                let from = try XCTUnwrap(layouts.first).getLineRight(0) + finger
                try node.performTouchInput { i in
                    i.down(CGPoint(x: from, y: i.centerY)); i.advanceEventTime(800)
                    for k in 1...10 { i.moveTo(CGPoint(x: from + (65 - from) * CGFloat(k) / 10, y: i.centerY)) }
                    i.up()
                }
                t.mainClock.advanceTimeBy(700)
                XCTAssertTrue(s.selection.collapsed && (6..<11).contains(s.selection.start), "finger \(finger) from the cursor: \(s.selection)")
                try node.performTouchInput { $0.click(CGPoint(x: 285, y: $0.centerY)) }
                t.mainClock.advanceTimeBy(900)
            }
        }
    }

    /// Grabbing the cursor and moving at once, without a hold: on the cursor, on a word and beside the text. Up and down stays the page's.
    func testAFingerThatSlidesTakesTheCursorAlong() throws {
        try field { t, s, node in
            func slide(_ from: CGPoint, by d: CGPoint) throws {
                try node.performTouchInput { i in
                    i.down(from)
                    for k in 1...12 { i.moveTo(CGPoint(x: from.x + d.x * CGFloat(k) / 12, y: from.y + d.y * CGFloat(k) / 12)) }
                    i.up()
                }
                t.mainClock.advanceTimeBy(700)
            }
            let n = s.text.utf16.count
            var y: CGFloat = 0
            try node.performTouchInput { y = $0.centerY; $0.click(CGPoint(x: 250, y: y)) }
            t.mainClock.advanceTimeBy(900)
            XCTAssertEqual(s.selection, TextRange(n))
            for from in [CGFloat(250), 130] {
                try slide(CGPoint(x: from, y: y), by: CGPoint(x: 65 - from, y: 0))
                XCTAssertTrue(s.selection.collapsed && (6..<11).contains(s.selection.start), "from \(from): \(s.selection)")
            }
            try slide(CGPoint(x: 65, y: y), by: CGPoint(x: 220, y: 0))
            XCTAssertEqual(s.selection, TextRange(n), "to the right end")
            try slide(CGPoint(x: 65, y: y), by: CGPoint(x: 4, y: 40))
            XCTAssertEqual(s.selection, TextRange(n), "a slide down is not for the cursor")
        }
    }

    /// The same in every kind of field there is. Two tests: one of both takes longer than the Android runner waits for a test.
    func testEveryFieldMovesItsCursorByAHoldBesideTheText() throws { try everyFieldMovesItsCursor(scrolls: false) }
    func testEveryFieldInAScrollingPageMovesItsCursorByAHold() throws { try everyFieldMovesItsCursor(scrolls: true) }
    private func everyFieldMovesItsCursor(scrolls: Bool) throws {
        let wide = Modifier.empty.testTag("field").width(280), text = "one two three"
        let kinds: [(String, () -> Void)] = [
            ("BasicTextField, state, many lines", { BasicTextField(state: rememberTextFieldState(text), modifier: wide) }),
            ("BasicTextField, String", { let v = remember { mutableStateOf(text) }; BasicTextField(value: v.value, onValueChange: { v.value = $0 }, modifier: wide) }),
            ("BasicTextField, TextFieldValue", { let v = remember { mutableStateOf(TextFieldValue(text: text)) }; BasicTextField(value: v.value, onValueChange: { v.value = $0 }, modifier: wide) }),
            ("BasicSecureTextField", { BasicSecureTextField(state: rememberTextFieldState(text), modifier: wide) }),
            ("TextField, String", { let v = remember { mutableStateOf(text) }; SwiftMultiplatformMaterial3.TextField(value: v.value, onValueChange: { v.value = $0 }, modifier: wide, singleLine: true) }),
            ("TextField, state", { SwiftMultiplatformMaterial3.TextField(state: rememberTextFieldState(text), modifier: wide) }),
            ("OutlinedTextField, String", { let v = remember { mutableStateOf(text) }; SwiftMultiplatformMaterial3.OutlinedTextField(value: v.value, onValueChange: { v.value = $0 }, modifier: wide) }),
            ("OutlinedTextField, state", { SwiftMultiplatformMaterial3.OutlinedTextField(state: rememberTextFieldState(text), modifier: wide) }),
            ("OutlinedSecureTextField", { OutlinedSecureTextField(state: rememberTextFieldState(text), modifier: wide) }),
        ]
        for (name, field) in kinds {
            try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
                try t.setContent {
                    // Also in a page that scrolls, which would take the finger's way sideways or up.
                    Column(scrolls ? Modifier.empty.verticalScroll(rememberScrollState()) : .empty) { field(); if scrolls { Box(Modifier.empty.size(10, 900)) } }
                }
                try t.waitForIdle()
                let node = t.onNodeWithTag("field")
                func selection() throws -> TextRange { try XCTUnwrap(node.fetchSemanticsNode().config.getOrNull(SemanticsProperties.TextSelectionRange)) }
                // Twice: the first finds the field without the focus.
                // The third time without a hold: the finger moves at once.
                for round in 1...3 {
                    try node.performTouchInput { i in
                        i.down(CGPoint(x: 250, y: i.centerY)); if round < 3 { i.advanceEventTime(800) }
                        for k in 1...10 { i.moveTo(CGPoint(x: 250 - 21 * CGFloat(k), y: i.centerY + CGFloat(k % 3))) }
                        i.up()
                    }
                    t.mainClock.advanceTimeBy(700)
                    let r = try selection()
                    XCTAssertTrue(r.collapsed && r.start < text.utf16.count, "\(name), scrolls: \(scrolls), round \(round): \(r)")
                }
            }
        }
    }
    #endif

    func testBothHandlesDrag() throws {
        try field { t, s, node in
            try node.performTouchInput { $0.doubleClick(CGPoint(x: 65, y: $0.centerY), delayMillis: 90) }
            t.mainClock.advanceTimeBy(700)
            XCTAssertEqual(self.text(s), "brave")
            let root = try node.fetchSemanticsNode().boundsInRoot
            #if canImport(UIKit)
            func drag(from: CGPoint, to: CGFloat) throws {
                try t.onRoot().performTouchInput { i in
                    i.down(from); i.advanceEventTime(60)
                    for k in 1...12 { i.moveTo(CGPoint(x: from.x + (to - from.x) * CGFloat(k) / 12, y: from.y)) }
                    i.up()
                }
                t.mainClock.advanceTimeBy(500)
            }
            try drag(from: CGPoint(x: 87, y: root.maxY + 6), to: 200)
            XCTAssertEqual(self.text(s), "brave world")
            try drag(from: CGPoint(x: 46, y: root.minY + 2), to: 0)
            XCTAssertEqual(self.text(s), s.text)
            #else
            // Android's handles are windows of their own: the finger is put on them through what those windows call. 1 is the start, 2 the end.
            _ = root
            let view = try XCTUnwrap(t.view)
            @MainActor func pull(_ handle: Int32, by dx: CGFloat) {
                let px = Float(dx * t.density.density)
                view.handleTouch(handle, 0, xPx: 0, yPx: 0, slopPx: 0)
                for k in 1...12 { view.handleTouch(handle, 2, xPx: px * Float(k) / 12, yPx: 0, slopPx: 0) }
                view.handleTouch(handle, 1, xPx: px, yPx: 0, slopPx: 0)
                t.mainClock.advanceTimeBy(500)
            }
            pull(2, by: 120)
            XCTAssertEqual(self.text(s), "brave world")
            pull(1, by: -90)
            XCTAssertEqual(self.text(s), s.text)
            #endif
        }
    }

#if canImport(UIKit)
    /// Prints how long UIKit's text views want a press.
    func testNativePressDurations() throws {
        let w = UIWindow(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        let v = UITextView(frame: CGRect(x: 0, y: 0, width: 300, height: 100)), f = UITextField(frame: CGRect(x: 0, y: 120, width: 300, height: 40))
        v.text = "Hello brave world"; v.isEditable = false; f.text = v.text
        w.addSubview(v); w.addSubview(f); w.isHidden = false
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        var durations: [TimeInterval] = []
        func dump(_ x: UIView, _ name: String) {
            for g in x.gestureRecognizers ?? [] {
                if let l = g as? UILongPressGestureRecognizer { durations.append(l.minimumPressDuration); print("PRESS \(name) \(type(of: x)) \(type(of: g)) \(g.name ?? "-") \(l.minimumPressDuration) \(l.allowableMovement)") }
            }
            x.subviews.forEach { dump($0, name) }
        }
        dump(v, "view"); dump(f, "field")
        XCTAssertTrue(!durations.isEmpty && durations.allSatisfy { $0 >= 0 && $0 < 2 }, "\(durations)")
    }
#endif

    /// A word of emoji is never cut inside one.
    func testDoubleTapOnEmojiSelectsWholeOnes() throws {
        let family = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}"
        var state: TextFieldState?
        try runComposeUiTest(size: CGSize(width: 300, height: 200)) { t in
            try t.setContent {
                let s = rememberTextFieldState(family + family + " brave")
                state = s
                BasicTextField(state: s, modifier: Modifier.testTag("field").fillMaxWidth(), textStyle: TextStyle(size: 17), lineLimits: .singleLine)
            }
            try t.onNodeWithTag("field").performTouchInput { $0.doubleClick(CGPoint(x: 12, y: $0.centerY), delayMillis: 90) }
            t.mainClock.advanceTimeBy(700)
            let s = try XCTUnwrap(state)
            XCTAssertFalse(s.selection.collapsed)
            XCTAssertEqual(s.selection.min % family.utf16.count, 0)
            XCTAssertEqual(s.selection.max % family.utf16.count, 0)
        }
    }
}
