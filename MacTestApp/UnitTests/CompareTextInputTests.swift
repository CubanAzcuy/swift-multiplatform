#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Text input sessions (PlatformTextInputModifierNode.kt).
@MainActor
final class CompareTextInputTests: XCTestCase {
    private func spin() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2)) }
#if canImport(UIKit)
    private func client(_ view: ComposeView) -> PlatformTextInputClient? {
        view.subviews.compactMap { $0 as? TextInputHostView }.first?.client
    }
#endif

    private final class Gate: PlatformTextInputInterceptor {
        var passes: Bool
        var requests = 0, ended = 0
        init(passes: Bool) { self.passes = passes }
        func interceptStartInputMethod(_ request: any PlatformTextInputMethodRequest, nextHandler: any PlatformTextInputSession) async throws -> Never {
            requests += 1
            defer { ended += 1 }
            if passes { try await nextHandler.startInputMethod(request) }
            while true { try await Task.sleep(nanoseconds: 1_000_000_000) }
        }
    }

    private func checkInterceptor(passes: Bool, stateField: Bool) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 200)) { t in
            let gate = Gate(passes: passes)
            var focus: FocusManager?
            try t.setContent {
                focus = LocalFocusManager.current
                let s = rememberTextFieldState()
                InterceptPlatformTextInput(gate) {
                    if stateField { BasicTextField(state: s, modifier: Modifier.testTag("field").fillMaxWidth()) }
                    else { BasicTextField(value: "", onValueChange: { _ in }, modifier: Modifier.testTag("field").fillMaxWidth()) }
                }
            }
            try t.onNodeWithTag("field").performClick()
            try t.waitForIdle(); self.spin()
            XCTAssertEqual(gate.requests, 1)
#if canImport(UIKit)
            let view = try XCTUnwrap(t.view)
            XCTAssertEqual(self.client(view) != nil, passes, "the keyboard's client is there only when the request is passed on")
#endif
            focus?.clearFocus()
            try t.waitForIdle(); self.spin()
#if canImport(UIKit)
            XCTAssertNil(self.client(view))
#endif
            XCTAssertEqual(gate.ended, 1, "losing the focus cancels the session")
        }
    }

    func testInterceptorPassesTheStateField() throws { try checkInterceptor(passes: true, stateField: true) }
    func testInterceptorBlocksTheStateField() throws { try checkInterceptor(passes: false, stateField: true) }
    func testInterceptorPassesTheValueField() throws { try checkInterceptor(passes: true, stateField: false) }
    func testInterceptorBlocksTheValueField() throws { try checkInterceptor(passes: false, stateField: false) }

#if canImport(UIKit)
    private final class KeyView: UIView, UIKeyInput {
        var typed = ""
        var hasText: Bool { !typed.isEmpty }
        func insertText(_ text: String) { typed += text }
        func deleteBackward() {}
        override var canBecomeFirstResponder: Bool { true }
    }
    private final class OwnRequest: PlatformTextInputMethodRequest {
        let view = KeyView()
        func createInputView() -> any UIView & UIKeyInput { view }
    }
#endif
    private final class EditorNode: ModifierNode, PlatformTextInputModifierNode {}
    private final class Holder { var node: EditorNode? }
    private struct EditorElement: ModifierNodeElement {
        let holder: Holder
        static func == (a: Self, b: Self) -> Bool { a.holder === b.holder }
        func create() -> EditorNode { let n = EditorNode(); holder.node = n; return n }
        func update(_ node: EditorNode) {}
    }

#if canImport(UIKit)
    func testAnAppsOwnEditorGetsTheKeyboard() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 200)) { t in
            let holder = Holder(), request = OwnRequest()
            try t.setContent { Box(Modifier.size(100).then(EditorElement(holder: holder))) {} }
            try t.waitForIdle()
            let node = try XCTUnwrap(holder.node)
            let session = Task { @MainActor in
                do { try await node.establishTextInputSession { try await $0.startInputMethod(request) } } catch {}
            }
            self.spin()
            XCTAssertNotNil(request.view.superview)
            session.cancel()
            self.spin()
            XCTAssertNil(request.view.superview)
        }
    }
#endif

    // BasicTextField's scrollState and Compose's onTextLayout.
    func testTheFieldsScrollStateAndTextLayout() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 100)) { t in
            var scroll: ScrollState?, width: CGFloat = 0
            try t.setContent {
                let s = rememberTextFieldState(String(repeating: "word ", count: 30))
                let st = rememberScrollState()
                scroll = st
                BasicTextField(state: s, modifier: Modifier.testTag("f").width(100), lineLimits: .singleLine,
                               onTextLayout: { _, result in width = result()?.size.width ?? 0 }, scrollState: st)
            }
            try t.waitForIdle()
            let state = try XCTUnwrap(scroll)
            XCTAssertGreaterThan(width, 100)
            XCTAssertGreaterThan(state.maxValue, 0)
            state.scrollTo(state.maxValue)
            try t.waitForIdle()
            XCTAssertEqual(state.value, state.maxValue)
        }
    }

    // Savers.kt: the styles come back.
    func testASavedAnnotatedStringKeepsItsStyles() throws {
        let style = SpanStyle(color: .red, fontSize: .sp(20), fontWeight: .bold, fontStyle: .normal, textDecoration: TextDecoration.none,
                              localeList: LocaleList("de"), fontSynthesis: FontSynthesis.None)
        let a = AnnotatedString("hello", spanStyles: [.init(style, start: 0, end: 5)],
                                paragraphStyles: [.init(ParagraphStyle(textAlign: .center, lineHeight: .em(2)), start: 0, end: 5)],
                                stringAnnotations: [.init("x", start: 1, end: 2, tag: "t")],
                                linkAnnotations: [.init(.url("https://example.com"), start: 0, end: 1)])
        let saved = try XCTUnwrap(AnnotatedString.Saver.save(a))
        XCTAssertEqual(AnnotatedString.Saver.restore(saved), a)
        let v = TextFieldValue(text: "abc", selection: TextRange(1, 2))
        XCTAssertEqual(TextFieldValue.Saver.restore(try XCTUnwrap(TextFieldValue.Saver.save(v))), v)
    }

    // EditProcessor.kt
    func testEditCommands() {
        let p = EditProcessor()
        p.reset(TextFieldValue(text: "ab", selection: TextRange(2)))
        var v = p.apply([SetComposingTextCommand("cd", 1)])
        XCTAssertEqual(v.text, "abcd"); XCTAssertEqual(v.composition, TextRange(2, 4)); XCTAssertEqual(v.selection, TextRange(4))
        v = p.apply([CommitTextCommand("\u{1F600}", 1)])
        XCTAssertEqual(v.text, "ab\u{1F600}"); XCTAssertNil(v.composition)
        v = p.apply([BackspaceCommand()])
        XCTAssertEqual(v.text, "ab")
        v = p.apply([MoveCursorCommand(-1), DeleteSurroundingTextInCodePointsCommand(5, 5)])
        XCTAssertEqual(v.text, "")
    }

    // HandwritingGesture.android.kt: a deleted word takes the space that would be left.
    func testHandwritingDeletionTakesTheSpaces() {
        XCTAssertEqual(adjustHandwritingDeleteGestureRange(TextRange(4, 7), "one two, three"), TextRange(3, 7))
        XCTAssertEqual(adjustHandwritingDeleteGestureRange(TextRange(0, 3), "one two"), TextRange(0, 4))
        XCTAssertEqual(rangeOfWhitespaces("a  b", 2), TextRange(1, 3))
        let removed = removingWhitespace("ab c d", TextRange(1, 6))
        XCTAssertEqual(removed?.0, TextRange(2, 5))
        XCTAssertEqual(removed?.1, "c")
    }

    // Html.android.kt with Android's compact mode.
    func testFromHtml() {
        let a = AnnotatedString.fromHtml("<p>One  <b>two</b> &amp;\n <a href=\"https://x.y\">three</a></p><ul><li>a</li><li>b</li></ul>")
        XCTAssertEqual(a.text, "One two & three\nab")
        XCTAssertEqual(a.spanStyles.map { [$0.start, $0.end] }, [[4, 7]])
        XCTAssertEqual(a.linkAnnotations.map { [$0.start, $0.end] }, [[10, 15]])
        XCTAssertEqual(a.bulletAnnotations.map { [$0.start, $0.end] }, [[16, 17], [17, 18]])
        XCTAssertEqual(AnnotatedString.fromHtml("x<br/><font color=\"#ff0000\">y</font>").spanStyles.first?.item.color, Color(1, 0, 0, 1))
    }
}
