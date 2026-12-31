import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// BringIntoViewRequester, and focused text fields that stay above the keyboard.
@MainActor
final class BringIntoViewTests: XCTestCase {
    private let size = CGSize(width: 390, height: 844)

    private func bounds(_ t: ComposeUiTest, _ tag: String) throws -> CGRect { try t.onNodeWithTag(tag).fetchSemanticsNode().boundsInRoot }

    private func bring(_ t: ComposeUiTest, _ r: BringIntoViewRequester, _ rect: CGRect? = nil) throws {
        var done = false
        Task { @MainActor in await r.bringIntoView(rect); done = true }
        try t.waitUntil(timeoutMillis: 3_000) { done }
        try t.waitForIdle()
    }

#if canImport(UIKit)
    private func snapKeyboard(_ t: ComposeUiTest, _ height: CGFloat) throws {
        let h = t.view!.windowInsets
        h.imeTarget.value = height
        h.imeAnimation.snapTo(Float(height))
        try t.waitForIdle()
    }
#endif

    private func page(_ s: ScrollState, _ r: [Int: BringIntoViewRequester], reverse: Bool = false) {
        Column(Modifier.fillMaxWidth().height(400).verticalScroll(s, reverseScrolling: reverse).testTag("page")) {
            for i in 0..<30 {
                key(i) { Box(r[i].map { Modifier.size(100, 50).bringIntoViewRequester($0) } ?? Modifier.size(100, 50)) }
            }
        }
    }

    func testScrollDistance() {
        let spec = DefaultBringIntoViewSpec()
        XCTAssertEqual(spec.calculateScrollDistance(offset: 10, size: 50, containerSize: 100), 0, "visible")
        XCTAssertEqual(spec.calculateScrollDistance(offset: -30, size: 50, containerSize: 100), -30, "above")
        XCTAssertEqual(spec.calculateScrollDistance(offset: 90, size: 50, containerSize: 100), 40, "below")
        XCTAssertEqual(spec.calculateScrollDistance(offset: 120, size: 300, containerSize: 100), 120, "larger: show its start")
        XCTAssertEqual(spec.calculateScrollDistance(offset: -250, size: 300, containerSize: 100), -50, "larger: show its end")
        XCTAssertEqual(spec.calculateScrollDistance(offset: -20, size: 300, containerSize: 100), 0, "covering")
    }

    func testVerticalScrollBelowAboveAndVisible() throws {
        let s = ScrollState(), r = [2: BringIntoViewRequester(), 20: BringIntoViewRequester()]
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.page(s, r) }
            try bring(t, r[2]!)
            XCTAssertEqual(s.value, 0, "already visible")
            try bring(t, r[20]!)
            XCTAssertEqual(s.value, 1050 - 400, accuracy: 0.5, "bottom at the bottom edge")
            try bring(t, r[2]!)
            XCTAssertEqual(s.value, 100, accuracy: 0.5, "top at the top edge")
        }
    }

    func testReverseScrolling() throws {
        let s = ScrollState(), r = [2: BringIntoViewRequester()]
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.page(s, r, reverse: true) }
            // Reversed content starts at its end (value 0 shows items 22...29).
            try bring(t, r[2]!)
            XCTAssertEqual(s.value, 1100 - 100, accuracy: 0.5)
        }
    }

    func testLazyColumnPartlyVisibleItemAndReverseLayout() throws {
        for reverse in [false, true] {
            let s = LazyListState(), r = BringIntoViewRequester()
            try runComposeUiTest(size: size) { t in
                try t.setContent {
                    LazyColumn(Modifier.fillMaxWidth().height(420).testTag("list"), state: s, reverseLayout: reverse) {
                        $0.items(Array(0..<30)) { i in
                            Box(i == 8 ? Modifier.size(100, 50).bringIntoViewRequester(r).testTag("item") : Modifier.size(100, 50))
                        }
                    }
                }
                try bring(t, r)
                let item = try bounds(t, "item"), list = try bounds(t, "list")
                XCTAssertEqual(reverse ? item.minY : item.maxY, reverse ? list.minY : list.maxY, accuracy: 0.5, "reverse \(reverse)")
            }
        }
    }

    func testRightToLeftLazyRow() throws {
        let s = LazyListState(), r = BringIntoViewRequester()
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    LazyRow(Modifier.width(350).height(50).testTag("list"), state: s) {
                        $0.items(Array(0..<30)) { i in
                            Box(i == 3 ? Modifier.size(100, 50).bringIntoViewRequester(r).testTag("item") : Modifier.size(100, 50))
                        }
                    }
                }
            }
            try bring(t, r)
            XCTAssertEqual(try bounds(t, "item").minX, try bounds(t, "list").minX, accuracy: 0.5)
        }
    }

    func testNestedHorizontalInsideVerticalBothMove() throws {
        let outer = ScrollState(), inner = ScrollState(), r = BringIntoViewRequester()
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                Column(Modifier.fillMaxWidth().height(400).verticalScroll(outer)) {
                    Spacer(Modifier.height(500))
                    Row(Modifier.fillMaxWidth().horizontalScroll(inner)) {
                        for i in 0..<10 {
                            key(i) { Box(i == 6 ? Modifier.size(100, 50).bringIntoViewRequester(r) : Modifier.size(100, 50)) }
                        }
                    }
                    Spacer(Modifier.height(500))
                }
            }
            try bring(t, r)
            XCTAssertEqual(inner.value, 700 - 390, accuracy: 0.5)
            XCTAssertEqual(outer.value, 550 - 400, accuracy: 0.5)
        }
    }

    func testRectArgumentShowsOnlyThatPart() throws {
        let s = ScrollState(), r = BringIntoViewRequester()
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                Column(Modifier.fillMaxWidth().height(400).verticalScroll(s)) {
                    Spacer(Modifier.height(300))
                    Box(Modifier.size(100, 600).bringIntoViewRequester(r))
                    Spacer(Modifier.height(500))
                }
            }
            try bring(t, r, CGRect(x: 0, y: 500, width: 10, height: 20))
            XCTAssertEqual(s.value, 820 - 400, accuracy: 0.5)
        }
    }

    private func form(_ s: ScrollState, _ state: TextFieldState, _ focus: FocusRequester, above: CGFloat, below: CGFloat,
                      imePadding: Bool, singleLine: Bool = true) {
        let base = Modifier.fillMaxSize()
        Column((imePadding ? base.imePadding() : base).verticalScroll(s)) {
            Spacer(Modifier.height(above))
            BasicTextField(state: state, modifier: Modifier.fillMaxWidth().focusRequester(focus).testTag("field"),
                           lineLimits: singleLine ? .singleLine : .Default)
            Spacer(Modifier.height(below))
        }
    }

    private func focus(_ t: ComposeUiTest, _ f: FocusRequester) throws {
        try t.waitForIdle()
        XCTAssertTrue(f.requestFocus())
        try t.waitForIdle()
    }

#if canImport(UIKit)
    func testFocusedFieldEndsAboveKeyboard() throws {
        let s = ScrollState(), f = FocusRequester()
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.form(s, TextFieldState(initialText: "Hi"), f, above: 700, below: 600, imePadding: false) }
            try focus(t, f)
            XCTAssertEqual(s.value, 0, "visible without the keyboard")
            try snapKeyboard(t, 300)
            XCTAssertEqual(try bounds(t, "field").maxY, 844 - 300, accuracy: 0.5)
        }
    }
#endif

#if canImport(UIKit)
    /// The page has no scroll room until imePadding() shrinks it, along the keyboard's animation.
    func testFocusedFieldFollowsAnimatingKeyboardWithImePadding() throws {
        let s = ScrollState(), f = FocusRequester(), state = TextFieldState(initialText: "Hi")
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.form(s, state, f, above: 800, below: 0, imePadding: true) }
            try focus(t, f)
            let h = t.view!.windowInsets
            t.mainClock.autoAdvance = false
            h.imeTarget.value = 300
            FrameClock.$current.withValue(t.view!.recomposer.frameClock) {
                _ = Task { @MainActor in await h.imeAnimation.animateTo(300, animationSpec: .tween(durationMillis: 250, easing: .keyboard)) }
            }
            t.mainClock.advanceTimeBy(128)
            XCTAssertGreaterThan(h.imeAnimation.value, 0)
            XCTAssertLessThan(h.imeAnimation.value, 300)
            XCTAssertGreaterThan(s.value, 40, "moves with the keyboard, not after it")
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try bounds(t, "field").maxY, 844 - 300, accuracy: 0.5)
        }
    }

    /// The real notification path stores the target before the animation.
    func testKeyboardNotificationSetsTarget() throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent { Box(Modifier.size(10)) }
            let v = t.view!
            let end = v.convert(CGRect(x: 0, y: 544, width: 390, height: 300), to: nil)
            v.keyboardWillChange(Notification(name: UIResponder.keyboardWillChangeFrameNotification, userInfo: [
                UIResponder.keyboardFrameEndUserInfoKey: NSValue(cgRect: end),
                UIResponder.keyboardAnimationDurationUserInfoKey: 0.0]))
            XCTAssertEqual(v.windowInsets.imeTarget.value, 300)
            v.imeTask?.cancel()
        }
    }
#endif

#if canImport(UIKit)
    func testMultiLineCaretOnLastLineScrollsIntoView() throws {
        let s = ScrollState(), f = FocusRequester()
        let state = TextFieldState(initialText: (1...60).map { "line \($0)" }.joined(separator: "\n"), initialSelection: TextRange(0))
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.form(s, state, f, above: 0, below: 400, imePadding: false, singleLine: false) }
            try focus(t, f)
            try snapKeyboard(t, 300)
            XCTAssertEqual(s.value, 0, "the caret on the first line is visible")
            state.edit { $0.placeCursorAtEnd() }
            try t.waitForIdle()
            // The last line ends at the field's bottom (no room for the spare 8 pt below it).
            XCTAssertEqual(try bounds(t, "field").maxY, 844 - 300, accuracy: 0.5)
        }
    }
#endif

#if canImport(UIKit)
    func testUserScrollIsNotUndoneUntilTyping() throws {
        let s = ScrollState(), f = FocusRequester(), state = TextFieldState(initialText: "Hi")
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.form(s, state, f, above: 700, below: 900, imePadding: false) }
            try focus(t, f)
            try snapKeyboard(t, 300)
            let shown = s.value
            XCTAssertGreaterThan(shown, 0)
            t.view!.performScrollDrag(at: CGPoint(x: 200, y: 200), delta: 150, releaseVelocity: 0)
            try t.waitForIdle()
            XCTAssertEqual(s.value, shown - 150, accuracy: 1, "left where the finger put it")
            state.edit { $0.append("!") }
            try t.waitForIdle()
            XCTAssertEqual(try bounds(t, "field").maxY, 844 - 300, accuracy: 0.5, "typing shows the caret again")
        }
    }

    func testDragWinsOverARunningScroll() throws {
        let s = ScrollState(), r = [20: BringIntoViewRequester()]
        try runComposeUiTest(size: size) { t in
            try t.setContent { self.page(s, r) }
            t.mainClock.autoAdvance = false
            Task { @MainActor in await r[20]!.bringIntoView() }
            // Frame by frame until it is under way: on a loaded machine the task can start a few frames late.
            try t.mainClock.advanceTimeUntil(timeoutMillis: 1_000) { s.value > 0 }
            XCTAssertLessThan(s.value, 640)
            t.view!.performScrollDrag(at: CGPoint(x: 50, y: 200), delta: 30, releaseVelocity: 0)
            let left = s.value
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(s.value, left, accuracy: 0.5)
        }
    }
#endif
}
