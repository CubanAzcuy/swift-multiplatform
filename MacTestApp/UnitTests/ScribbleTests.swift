import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// 8.3.15: Scribble finds Compose text fields through UIIndirectScribbleInteraction, focuses the one written
/// into, and writes through the view's UITextInput; Writing Tools traits follow the field.
@MainActor
final class ScribbleTests: XCTestCase {
    func testScribbleFocusesAndWritesIntoField() throws {
        var a: TextFieldState?, b: TextFieldState?
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Column(spacing: 20) {
                    let sa = rememberTextFieldState(); let _ = { a = sa }()
                    let sb = rememberTextFieldState(); let _ = { b = sb }()
                    BasicTextField(state: sa, modifier: Modifier.fillMaxWidth().height(40).testTag("a"))
                    BasicTextField(state: sb, modifier: Modifier.fillMaxWidth().height(40).testTag("b"))
                    BasicTextField(value: "off", onValueChange: { _ in }, modifier: Modifier.fillMaxWidth().height(40), enabled: false)
                }
            }
            let view = try XCTUnwrap(t.view)
            let bridge = view.scribbleBridge
            let interaction = UIIndirectScribbleInteraction(delegate: bridge)
            var ids: [ObjectIdentifier] = []
            bridge.indirectScribbleInteraction(interaction, requestElementsIn: view.bounds) { ids = $0 }
            XCTAssertEqual(ids.count, 2, "editable, enabled fields only")
            let bRect = try t.onNodeWithTag("b").fetchSemanticsNode().boundsInRoot
            var inB: [ObjectIdentifier] = []
            bridge.indirectScribbleInteraction(interaction, requestElementsIn: bRect.insetBy(dx: 5, dy: 5)) { inB = $0 }
            XCTAssertEqual(inB.count, 1)
            let idB = try XCTUnwrap(inB.first)
            XCTAssertEqual(bridge.indirectScribbleInteraction(interaction, frameForElement: idB), bRect)
            XCTAssertFalse(bridge.indirectScribbleInteraction(interaction, isElementFocused: idB))

            var responder: (UIResponder & UITextInput)?
            bridge.indirectScribbleInteraction(interaction, focusElementIfNeeded: idB, referencePoint: CGPoint(x: bRect.midX, y: bRect.midY)) { responder = $0 }
            try t.waitForIdle()
            let input = try XCTUnwrap(responder, "Scribble gets the text input responder")
            XCTAssertTrue(bridge.indirectScribbleInteraction(interaction, isElementFocused: idB))
            input.insertText("hi")                 // what Scribble does with recognised handwriting
            try t.waitForIdle()
            XCTAssertEqual(b?.text, "hi"); XCTAssertEqual(a?.text, "")

            if #available(iOS 18.0, macCatalyst 18.0, *) {
                let host = try XCTUnwrap(input as? TextInputHostView)
                XCTAssertEqual(host.writingToolsBehavior, .default)
                XCTAssertEqual(host.allowedWritingToolsResultOptions, [.plainText])
            }
        }
    }
}
