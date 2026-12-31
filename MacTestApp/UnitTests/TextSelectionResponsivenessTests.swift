#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

// T01: text selection responsiveness. Single taps place the caret on the frame the finger lifts (no
// 300 ms double-tap delay), double taps still select the word, SelectionContainer never steals scroll
// gestures across the container (only the 44x44 handle hit targets claim .drag), and caret blinks /
// handle drags never re-record the text's glyph layers.

@MainActor
final class TextSelectionResponsivenessTests: XCTestCase {

    // MARK: BasicTextField taps

    func testSingleTapPlacesCaretImmediately() throws {
        var state: TextFieldState?
        try runComposeUiTest(size: CGSize(width: 300, height: 80)) { t in
            try t.setContent {
                let s = rememberTextFieldState("1234567")
                state = s
                BasicTextField(state: s, modifier: Modifier.testTag("field").fillMaxWidth(), textStyle: TextStyle(size: 20))
            }
            // A tap near the start of the text (local coordinates): the caret must be there right after 50 ms of virtual
            // time (the old detector waited out the whole 300 ms double-tap window before calling onTap).
            try t.onNodeWithTag("field").performTouchInput {
                $0.click(CGPoint(x: 6, y: $0.centerY))
            }
            t.mainClock.advanceTimeBy(50, ignoreFrameDuration: true)
            let s = try XCTUnwrap(state)
            XCTAssertNotEqual(s.selection.start, 7, "the caret moved to the tap point immediately")
            XCTAssertLessThanOrEqual(s.selection.start, 1, "caret near the left edge of the text")
            XCTAssertTrue(s.selection.collapsed)
        }
    }

    func testDoubleTapSelectsWord() throws {
        var state: TextFieldState?
        try runComposeUiTest(size: CGSize(width: 300, height: 80)) { t in
            try t.setContent {
                let s = rememberTextFieldState("1234567 hello")
                state = s
                BasicTextField(state: s, modifier: Modifier.testTag("field").fillMaxWidth(), textStyle: TextStyle(size: 20))
            }
            try t.onNodeWithTag("field").performTouchInput {
                $0.doubleClick(CGPoint(x: 30, y: $0.centerY), delayMillis: 120)
            }
            t.mainClock.advanceTimeBy(50, ignoreFrameDuration: true)
            let s = try XCTUnwrap(state)
            XCTAssertGreaterThan(s.selection.length, 0, "double tap selected the word under the tap")
            XCTAssertNotEqual(s.selection.length, s.text.utf16.count, "the word, not the whole text")
        }
    }

    func testTripleTapSelectsLineInSingleLineField() throws {
        var state: TextFieldState?
        try runComposeUiTest(size: CGSize(width: 300, height: 80)) { t in
            try t.setContent {
                let s = rememberTextFieldState("1234567 hello")
                state = s
                BasicTextField(state: s, modifier: Modifier.testTag("field").fillMaxWidth(),
                               textStyle: TextStyle(size: 20), lineLimits: .singleLine)
            }
            try t.onNodeWithTag("field").performTouchInput {
                $0.click(CGPoint(x: 30, y: $0.centerY))
                $0.advanceEventTime(120)
                $0.click(CGPoint(x: 30, y: $0.centerY))
                $0.advanceEventTime(120)
                $0.click(CGPoint(x: 30, y: $0.centerY))
            }
            t.mainClock.advanceTimeBy(50, ignoreFrameDuration: true)
            let s = try XCTUnwrap(state)
            XCTAssertEqual(s.selection.length, s.text.utf16.count, "a third tap selects the whole single-line text")
        }
    }

    // MARK: SelectionContainer vs scrolling

    func testSwipeOverSelectableTextScrolls() throws {
        let scroll = ScrollState()
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Column(Modifier.fillMaxSize().verticalScroll(scroll).testTag("scroller")) {
                    SelectionContainer(Modifier.testTag("sel")) {
                        Column(spacing: 12) {
                            for i in 0..<24 {
                                Text("Selectable line number \(i)", modifier: Modifier.testTag("line\(i)"), size: 20)
                            }
                        }
                    }
                }
            }
            try t.waitForIdle()
            // Swipe vertically over plain (unselected) selectable text: it must scroll (visibleBounds
            // of a scrolled Column is the full content height, so swipe inside the 300 pt viewport!).
            try t.onRoot().performTouchInput {
                $0.swipe(start: CGPoint(x: 150, y: 260), end: CGPoint(x: 150, y: 40))
            }
            try t.waitForIdle()
            XCTAssertGreaterThan(scroll.value, 50, "the swipe scrolled over selectable text instead of being stolen")
        }
    }

    // MARK: SelectionContainer selection

    func testLongPressSelectsWordAndMenuIsCenteredAboveSelection() throws {
        var manager: SelectionManager?
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                SelectionContainer(Modifier.testTag("sel")) {
                    // The manager is only reachable through the composition local inside the container.
                    manager = LocalSelectionRegistrar.current
                    Column(spacing: 0) {
                        Text("Hello world", modifier: Modifier.testTag("a"), size: 20)
                        Text("Second line", modifier: Modifier.testTag("b"), size: 20)
                    }
                }
            }
            let a = try t.onNodeWithTag("a").fetchSemanticsNode().boundsInRoot
            // Long press on "Hello" selects the word.
            try t.onNodeWithTag("sel").performTouchInput { $0.longClick(CGPoint(x: a.minX + 12, y: a.midY)) }
            try t.waitForIdle()
            let m = try XCTUnwrap(manager)
            XCTAssertEqual(m.selectedText(), "Hello")
            let rect = try XCTUnwrap(m.selectionBounds(), "the selection union rect exists")
            let point = try XCTUnwrap(m.selectionMenuPoint())
            // The menu anchor is the union's top-center, not a caret's minX.
            XCTAssertEqual(point.x, rect.midX, accuracy: 0.5)
            XCTAssertEqual(point.y, rect.minY, accuracy: 0.5)
            XCTAssertGreaterThan(point.x - rect.minX, rect.width * 0.25, "centered above the word, not at its left edge")
            XCTAssertLessThan(point.x - rect.minX, rect.width * 0.75, "centered above the word, not at its right edge")
            // Dragging the end handle's ball (below the line) by one line's height moves its end into the second text extends the selection across texts.
            let b = try t.onNodeWithTag("b").fetchSemanticsNode().boundsInRoot
            let endHandle = CGPoint(x: rect.maxX, y: rect.maxY + 4)
            #if os(Android) || os(Linux)
            // Android's handle is a window of its own (AndroidSelectionHandles.android.kt, a Popup), so no touch on "sel" reaches it:
            // the finger is put on it through what that window calls. MotionEvent's down, move and up; 2 is the end handle.
            let view = try XCTUnwrap(t.view), dx = b.minX + 40 - rect.maxX, dy = b.midY - rect.midY, px = Float(t.density.density)
            view.handleTouch(2, 0, xPx: 0, yPx: 0, slopPx: 0)
            view.handleTouch(2, 2, xPx: Float(dx) * px, yPx: Float(dy) * px, slopPx: 0)
            view.handleTouch(2, 2, xPx: Float(dx + 1) * px, yPx: Float(dy) * px, slopPx: 0)
            view.handleTouch(2, 1, xPx: Float(dx + 1) * px, yPx: Float(dy) * px, slopPx: 0)
            _ = endHandle
            #else
            let below = endHandle.y - rect.midY   // finger to caret: kept while dragging
            try t.onNodeWithTag("sel").performTouchInput { s in
                s.down(endHandle)
                s.moveTo(CGPoint(x: b.minX + 40, y: b.midY + below), delayMillis: 16)
                s.moveTo(CGPoint(x: b.minX + 41, y: b.midY + below), delayMillis: 16)
                s.up()
            }
            #endif
            try t.waitForIdle()
            XCTAssertTrue(m.selectedText().hasPrefix("Hello world\nSe"), "handle drag extended the selection across texts")
            let extended = try XCTUnwrap(m.selectionBounds())
            let extendedPoint = try XCTUnwrap(m.selectionMenuPoint())
            XCTAssertEqual(extendedPoint.x, extended.midX, accuracy: 0.5)
        }
    }

    func testDoubleTapSelectsWordAndTripleTapParagraph() throws {
        var manager: SelectionManager?
        try runComposeUiTest(size: CGSize(width: 300, height: 200)) { t in
            try t.setContent {
                SelectionContainer(Modifier.testTag("sel")) {
                    manager = LocalSelectionRegistrar.current
                    Text("Hello brave world\nSecond paragraph", modifier: Modifier.testTag("a"), size: 20)
                }
            }
            let a = try t.onNodeWithTag("a").fetchSemanticsNode().boundsInRoot
            let p = CGPoint(x: a.minX + 75, y: a.minY + 12)
            func tap(_ n: Int) throws {
                try t.onNodeWithTag("sel").performTouchInput { s in
                    for i in 0..<n {
                        if i > 0 { s.advanceEventTime(80) }
                        s.down(p); s.advanceEventTime(30); s.up()
                    }
                }
                try t.waitForIdle()
            }
            let m = try XCTUnwrap(manager)
            try tap(2)
            XCTAssertEqual(m.selectedText(), "brave")
            m.clearSelection()
            t.mainClock.advanceTimeBy(600)
            try tap(3)
            XCTAssertEqual(m.selectedText(), "Hello brave world")
        }
    }

    /// Right to left the first word is at the right; an emoji of several code points is selected whole.
    func testDoubleTapSelectsRightToLeftWordsAndWholeEmoji() throws {
        var manager: SelectionManager?
        let family = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}"
        try runComposeUiTest(size: CGSize(width: 300, height: 200)) { t in
            try t.setContent {
                SelectionContainer(Modifier.testTag("sel")) {
                    manager = LocalSelectionRegistrar.current
                    Column {
                        CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) { Text("مرحبا بالعالم", modifier: Modifier.testTag("a").fillMaxWidth(), size: 20) }
                        Text(family + " ok", modifier: Modifier.testTag("e"), size: 20)
                    }
                }
            }
            let a = try t.onNodeWithTag("a").fetchSemanticsNode().boundsInRoot, e = try t.onNodeWithTag("e").fetchSemanticsNode().boundsInRoot
            let m = try XCTUnwrap(manager)
            func doubleTap(_ p: CGPoint) throws {
                try t.onNodeWithTag("sel").performTouchInput { s in
                    for i in 0..<2 {
                        if i > 0 { s.advanceEventTime(80) }
                        s.down(p); s.advanceEventTime(30); s.up()
                    }
                }
                try t.waitForIdle()
            }
            try doubleTap(CGPoint(x: a.maxX - 15, y: a.midY))
            XCTAssertEqual(m.selectedText(), "مرحبا")
            m.clearSelection()
            t.mainClock.advanceTimeBy(600)
            try doubleTap(CGPoint(x: e.minX + 8, y: e.midY))
            XCTAssertEqual(m.selectedText(), family)
        }
    }

#if canImport(UIKit)
    /// The handles' 44 pt touch targets are bigger than a line of text: they must not make the text or the field taller.
    func testSelectingDoesNotChangeSize() throws {
        let text = mutableStateOf("Hello brave world")
        try runComposeUiTest(size: CGSize(width: 300, height: 200)) { t in
            try t.setContent {
                Column(spacing: 0) {
                    TextField("Name", text: text, style: .roundedBorder, modifier: Modifier.testTag("field"))
                    SelectionContainer(Modifier.testTag("sel")) { Text("Hello brave world", size: 17) }
                }
            }
            for tag in ["field", "sel"] {
                let before = try t.onNodeWithTag(tag).fetchSemanticsNode().boundsInRoot
                try t.onNodeWithTag(tag).performTouchInput { $0.doubleClick(CGPoint(x: 70, y: $0.centerY), delayMillis: 100) }
                try t.waitForIdle()
                let after = try t.onNodeWithTag(tag).fetchSemanticsNode().boundsInRoot
                XCTAssertEqual(before.height, after.height, accuracy: 0.01, tag)
            }
        }
    }

    /// The finger rests on the ball, half a line below the text: moving it sideways must not move the end to
    /// the next line, and resting for longer than a long press must not cancel the drag.
    func testHandleDragKeepsFingerOffsetAfterResting() throws {
        var manager: SelectionManager?
        try runComposeUiTest(size: CGSize(width: 300, height: 200)) { t in
            try t.setContent {
                SelectionContainer(Modifier.testTag("sel")) {
                    manager = LocalSelectionRegistrar.current
                    Text("Hello brave world\nSecond paragraph\nThird paragraph", modifier: Modifier.testTag("a"), size: 20)
                }
            }
            let a = try t.onNodeWithTag("a").fetchSemanticsNode().boundsInRoot
            try t.onNodeWithTag("sel").performTouchInput { $0.longClick(CGPoint(x: a.minX + 12, y: a.minY + 12)) }
            try t.waitForIdle()
            let m = try XCTUnwrap(manager)
            XCTAssertEqual(m.selectedText(), "Hello")
            let r = try XCTUnwrap(m.selectionBounds())
            let ball = CGPoint(x: r.maxX, y: r.maxY + SelectionMetrics.knobOffset)
            try t.onNodeWithTag("sel").performTouchInput { s in
                s.down(ball)
                s.advanceEventTime(700)
                for i in 1...10 { s.moveTo(CGPoint(x: ball.x + CGFloat(i) * 12, y: ball.y), delayMillis: 16) }
                s.up()
            }
            try t.waitForIdle()
            XCTAssertEqual(m.selectedText(), "Hello brave world")
        }
    }
#endif

    // MARK: Glyph layers stay recorded

#if canImport(UIKit)
    func testHandleDragDoesNotReRecordTextLayers() throws {
        var manager: SelectionManager?
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                SelectionContainer(Modifier.testTag("sel")) {
                    manager = LocalSelectionRegistrar.current
                    Column(spacing: 0) {
                        Text("Hello world", modifier: Modifier.testTag("a"), size: 20)
                        Text("Second line", modifier: Modifier.testTag("b"), size: 20)
                        Text("Third line", modifier: Modifier.testTag("c"), size: 20)
                        Text("Fourth line", modifier: Modifier.testTag("d"), size: 20)
                        Text("Fifth line", modifier: Modifier.testTag("e"), size: 20)
                        Text("Sixth line", modifier: Modifier.testTag("f"), size: 20)
                    }
                }
            }
            try t.waitForIdle()
            let view = try XCTUnwrap(t.view)
            try t.onNodeWithTag("sel").performCustomAccessibilityActionWithLabel("Select All")
            try t.waitForIdle()
            let m = try XCTUnwrap(manager)
            let all = m.selectedText().count
            XCTAssertGreaterThan(all, 0)
            // Drag the end handle's ball, below the end of the last line, up to the first; every drag frame
            // must re-record only the two rect-only overlay layers, never the six text layers.
            var perFrame: [Int] = []
            let first = try t.onNodeWithTag("a").fetchSemanticsNode().boundsInRoot
            let last = try t.onNodeWithTag("f").fetchSemanticsNode().boundsInRoot
            let ball = CGPoint(x: last.maxX, y: last.maxY + 4), below = ball.y - last.midY
            try t.onNodeWithTag("sel").performTouchInput { $0.down(ball) }
            for i in 1...10 {
                let part = CGFloat(i) / 10
                try t.waitForIdle()
                view.lastFrameRecordedLayers = 0      // else a step that draws nothing shows the count of the frame before
                try t.onNodeWithTag("sel").performTouchInput { s in
                    s.moveTo(CGPoint(x: ball.x + (first.minX + 40 - ball.x) * part, y: ball.y + (first.midY + below - ball.y) * part), delayMillis: 16)
                }
                try t.waitForIdle()
                perFrame.append(view.lastFrameRecordedLayers)
            }
            try t.onNodeWithTag("sel").performTouchInput { $0.up() }
            try t.waitForIdle()
            XCTAssertLessThan(m.selectedText().count, all, "the drag moved the end handle")
            XCTAssertTrue(perFrame.contains { $0 > 0 }, "some frame recorded")
            for (i, n) in perFrame.enumerated() where n > 0 {
                XCTAssertLessThanOrEqual(n, 3, "drag frame \(i) re-recorded \(n) layers (expected only the overlays)")
            }
        }
    }

    func testCaretBlinkDoesNotReRecordGlyphLayers() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 80)) { t in
            try t.setContent {
                let s = rememberTextFieldState("1234567")
                BasicTextField(state: s, modifier: Modifier.testTag("field").fillMaxWidth(), textStyle: TextStyle(size: 20))
            }
            try t.onNodeWithTag("field").performTouchInput { $0.click(CGPoint(x: 6, y: $0.centerY)) }
            try t.waitForIdle()
            let view = try XCTUnwrap(t.view)
            // First draw frame records the initial 3 layers (root, highlight/spell, caret overlay) and registers
            // CaretBlink.shared.tick on ONLY the caret overlay's RenderNode.
            view.runTestFrame(nanos: t.mainClock.nanos, sendClock: true, draw: true)
            // Fire one blink tick across the 0.5s boundary: ONLY the 1 rect-only caret overlay layer marks dirty & re-records!
            t.mainClock.advanceTimeBy(600)
            CaretBlink.shared.bumpTick()
            view.runTestFrame(nanos: t.mainClock.nanos, sendClock: true, draw: true)
            XCTAssertEqual(view.lastFrameRecordedLayers, 1, "a blink tick re-records only the 1 caret overlay layer, never glyphs")
        }
    }
#endif
}
#endif
