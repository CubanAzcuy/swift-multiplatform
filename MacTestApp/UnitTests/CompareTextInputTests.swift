import UIKit
import XCTest
@testable import SwiftMultiplatform

/// Text input sessions (PlatformTextInputModifierNode.kt).
@MainActor
final class CompareTextInputTests: XCTestCase {
    private func spin() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2)) }
    private func client(_ view: ComposeView) -> PlatformTextInputClient? {
        view.subviews.compactMap { $0 as? TextInputHostView }.first?.client
    }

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
            let view = try XCTUnwrap(t.view)
            XCTAssertEqual(gate.requests, 1)
            XCTAssertEqual(self.client(view) != nil, passes, "the keyboard's client is there only when the request is passed on")
            focus?.clearFocus()
            try t.waitForIdle(); self.spin()
            XCTAssertNil(self.client(view))
            XCTAssertEqual(gate.ended, 1, "losing the focus cancels the session")
        }
    }

    func testInterceptorPassesTheStateField() throws { try checkInterceptor(passes: true, stateField: true) }
    func testInterceptorBlocksTheStateField() throws { try checkInterceptor(passes: false, stateField: true) }
    func testInterceptorPassesTheValueField() throws { try checkInterceptor(passes: true, stateField: false) }
    func testInterceptorBlocksTheValueField() throws { try checkInterceptor(passes: false, stateField: false) }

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
    private final class EditorNode: ModifierNode, PlatformTextInputModifierNode {}
    private final class Holder { var node: EditorNode? }
    private struct EditorElement: ModifierNodeElement {
        let holder: Holder
        static func == (a: Self, b: Self) -> Bool { a.holder === b.holder }
        func create() -> EditorNode { let n = EditorNode(); holder.node = n; return n }
        func update(_ node: EditorNode) {}
    }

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
}
