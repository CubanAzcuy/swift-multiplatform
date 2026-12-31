import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformRuntime

/// Drawing, text and platform findings of the audit of 2026-12-25; the numbers are its own.
@MainActor
final class AuditFindingsDrawingTests: XCTestCase {
    /// 023-9
    func testAColourOutsideSRGBStaysItselfThroughInterpolation() {
        let wide = Color(red: -0.2, green: 1.05, blue: -0.1, colorSpace: .extendedSrgb)      // the answer is in the second colour's space
        let c = lerp(wide, wide, 0)
        XCTAssertEqual(c.r, wide.r, accuracy: 0.01)
        XCTAssertEqual(c.b, wide.b, accuracy: 0.01)
    }

    #if canImport(UIKit)        // Metal source; Android and Linux ask Skia for the uniforms
    /// 024-32
    func testACommentInsideTheUniformsMovesNothing() {
        let (fields, _) = RuntimeShader.parseUniforms("struct Uniforms {\n    float time; // seconds\n    float2 size;\n};")
        XCTAssertEqual(fields.count, 2)
        XCTAssertEqual(fields["size"]?.offset, 8)
    }
    #endif

    /// 027-3
    func testMinLinesAreAsTallAsThatManyLines() {
        let style = TextStyle(fontSize: .sp(20), lineHeight: .sp(30))
        let one = TextLayouter.shared.layout(TextLayoutInput(text: AnnotatedString("a"), style: style, minLines: 3, constraints: Constraints()))
        let three = TextLayouter.shared.layout(TextLayoutInput(text: AnnotatedString("a\nb\nc"), style: style, constraints: Constraints()))
        XCTAssertEqual(one.size.height, three.size.height, accuracy: 1)
    }

    /// 027-20
    func testMergingTheDefaultStyleChangesNothing() {
        let title = TextStyle(size: 34, role: .bold)
        let merged = title.merge(TextStyle.Default)
        XCTAssertEqual(merged.size, 34)
        XCTAssertEqual(merged.role.weight, title.role.weight)
    }

    /// textFieldMinSize: ten letters H of the field's style, in both kinds of field.
    func testAnEmptyFieldIsTenLettersWide() throws {
        try runComposeUiTest(size: CGSize(width: 390, height: 200)) { t in
            let style = TextStyle(size: 17), ten = TextLayouter.shared.layout(TextLayoutInput(text: AnnotatedString("HHHHHHHHHH"), style: style, constraints: Constraints())).size.width
            try t.setContent {
                Column {
                    Row { BasicTextField(state: rememberTextFieldState(), modifier: Modifier.testTag("line"), textStyle: style, lineLimits: .singleLine) }
                    Row { BasicTextField(value: "", onValueChange: { _ in }, modifier: Modifier.testTag("lines"), textStyle: style) }
                    Row { BasicTextField(value: "", onValueChange: { _ in }, modifier: Modifier.testTag("narrow").width(40), textStyle: style) }
                }
            }
            XCTAssertEqual(try t.onNodeWithTag("line").getUnclippedBoundsInRoot().width, ten, accuracy: 1)
            XCTAssertEqual(try t.onNodeWithTag("lines").getUnclippedBoundsInRoot().width, ten, accuracy: 1)
            XCTAssertEqual(try t.onNodeWithTag("narrow").getUnclippedBoundsInRoot().width, 40, accuracy: 0.5)
        }
    }

    #if canImport(UIKit)
    /// onImeActionPerformed: the handler is not asked about None and Default.
    func testTheKeyboardHandlerIsAskedOnlyAboutAnAction() {
        for (action, asked) in [(ImeAction.none, 0), (.default, 0), (.search, 1), (.done, 1)] {
            let c = TextFieldController(TextFieldState()); var calls = 0
            c.options = KeyboardOptions(imeAction: action); c.onImeAction = { _ in calls += 1 }
            c.inputImeAction()
            XCTAssertEqual(calls, asked, "\(action)")
        }
    }
    #endif
}
